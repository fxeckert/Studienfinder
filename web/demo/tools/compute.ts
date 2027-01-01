//  Rechnet die drei Beispiele mit der Engine der App durch und schreibt die Anzeigedaten nach src/generated/.
//  Das Modul baut .github/workflows/web.yml; für lokale Läufe liegt es unter module/StudienfinderWeb.wasm.
//  Aufruf: node tools/compute.ts
import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { Engine } from "../../engine/engine.js";
import { ageOf, examples, referenceDate } from "../src/examples.ts";
import type { EngineMatch, Result, Trial } from "../src/model.ts";
import { presentMatch, presentTrial, type RegistryTrial } from "./present/present.ts";

const root = path.resolve(import.meta.dirname, ".."), generated = path.join(root, "src/generated"), engineFiles = path.join(generated, "engine");
const module = path.join(root, "module/StudienfinderWeb.wasm");
const read = (file: string) => fs.readFileSync(file, "utf8");
const write = (file: string, data: unknown) => fs.writeFileSync(file, JSON.stringify(data));

interface Catalog {
  stand: string;
  trials: RegistryTrial[];
  fehlen: { nct_id: string; title: string; grund: string }[];
}
const catalog: Catalog = JSON.parse(read(path.join(root, "data/trials.json")));
const byId = new Map(catalog.trials.map((t) => [t.nct_id, t]));
fs.rmSync(generated, { recursive: true, force: true });
fs.mkdirSync(engineFiles, { recursive: true });

// Was „Im Browser nachrechnen“ lädt: dasselbe Modul, dieselben Studien, dieselben Profile.
const pack = JSON.stringify({ trials: catalog.trials });
fs.writeFileSync(path.join(engineFiles, "trials.json"), pack);
fs.copyFileSync(module, path.join(engineFiles, "StudienfinderWeb.wasm"));

const engine = await Engine.load(fs.readFileSync(module));
if (engine.addPack(pack) !== catalog.trials.length) throw new Error("Das Modul kann die Studien nicht lesen.");

const digests: Record<string, string> = {};
const date = referenceDate.split("-").map(Number) as [number, number, number];
const areas = new Map<string, string[]>();
for (const example of examples) {
  const profile = read(path.join(root, "../../ios/Studienfinder/Resources/ExampleProfiles", `${example.profile}.json`));
  const facts = JSON.parse(profile) as { birth_date: string; home: { city: string }; fictional: boolean };
  if (!facts.fictional || facts.birth_date !== example.birthDate || facts.home.city !== example.city) {
    throw new Error(`${example.slug}: src/examples.ts passt nicht zum Profil.`);
  }
  fs.writeFileSync(path.join(engineFiles, `${example.slug}.json`), profile);

  const output = engine.matchText(profile, date);
  if (!output) throw new Error(`${example.slug}: Das Modul kann das Profil nicht lesen.`);
  const matches: EngineMatch[] = JSON.parse(output);
  for (const m of matches) areas.set(m.nct_id, m.areas);
  const result: Result = {
    digest: createHash("sha256").update(output).digest("hex"),
    matches: matches
      .map((m) => presentMatch(m, byId.get(m.nct_id)!, ageOf(example)))
      // Nach Entfernung, ohne Entfernung zuletzt: dieselbe Reihenfolge wie in der App, ausdrücklich keine Empfehlung.
      .sort((a, b) => (a.km ?? Infinity) - (b.km ?? Infinity) || a.id.localeCompare(b.id)),
  };
  digests[example.slug] = result.digest;
  write(path.join(generated, `${example.slug}.json`), result);
  const count = (s: string) => result.matches.filter((m) => m.section === s).length;
  console.log(`${example.name}: ${count("possible")} möglicherweise, ${count("unlikely")} wahrscheinlich nicht, ${count("otherArea")} anderer Bereich`);
}

const trials: Record<string, Trial> = Object.fromEntries(catalog.trials.map((t) => [t.nct_id, presentTrial(t, areas.get(t.nct_id) ?? [])]));
write(path.join(generated, "trials.json"), trials);
write(path.join(generated, "digests.json"), digests);
write(path.join(generated, "catalog.json"), {
  date: catalog.stand,
  trials: catalog.trials.length,
  criteria: catalog.trials.reduce((n, t) => n + t.rules.criteria.length, 0),
  excluded: catalog.fehlen.map((f) => ({ id: f.nct_id, title: f.title, reason: f.grund })),
});
