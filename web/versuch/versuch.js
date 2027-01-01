//  Versuchsseite: lädt Engine und Studienpakete, gleicht drei fiktive Personen ab und misst die Zeiten.
import { Engine } from "./engine.js";

const people = [["P1-nsclc-egfr", "Lungenkrebs"], ["P2-mamma-hr-pos", "Brustkrebs"], ["P3-als", "ALS"]];
const $ = (id) => document.getElementById(id);
const unzip = async (response) =>
  new Uint8Array(await new Response((await response).body.pipeThrough(new DecompressionStream("gzip"))).arrayBuffer());
// Abschnitte und Reihenfolge wie in der App (`ResultSection`)
const sections = [
  ["Möglicherweise passend", ["eligible", "possibly_eligible"]],
  ["Wahrscheinlich nicht passend", ["not_eligible", "diagnosis_mismatch"]],
  ["Anderer Krankheitsbereich", ["area_mismatch"]],
];
// Bei Ausschlusskriterien heißt „erfüllt“: Der Ausschlussgrund liegt nicht vor.
const absent = { "erfüllt": "Ausschlussgrund liegt nicht vor", "nicht erfüllt": "Ausschlussgrund liegt vor", "unbekannt": "Ausschlussgrund unbekannt" };
const now = new Date();
const today = [now.getFullYear(), now.getMonth() + 1, now.getDate()];

window.messung = (async () => {
  const manifest = await (await fetch("daten/manifest.json")).json();
  const loading = {
    engine: Engine.load(fetch("modul/StudienfinderWeb.wasm")),
    packs: Promise.all(manifest.packs.map((pack) => unzip(fetch(`daten/${pack.path.split("/").pop()}`)))),
    profiles: Promise.all(people.map(async ([id]) => (await fetch(`profile/${id}.json`)).text())),
  };
  const engine = await loading.engine, packs = await loading.packs, profiles = await loading.profiles;
  const loaded = performance.now();
  for (const pack of packs) if (engine.addPack(pack) < 0) throw new Error("Studienpaket nicht lesbar");
  const decoded = performance.now();

  function show(index) {
    const start = performance.now();
    const matches = engine.match(profiles[index], today);
    const took = performance.now() - start;
    [...$("personen").children].forEach((b, i) => b.setAttribute("aria-pressed", i === index));
    $("studien").replaceChildren(...sections.map(([title, states]) => section(title, matches.filter((m) => states.includes(m.status)))));
    return { took, matches };
  }
  people.forEach(([, label], i) => {
    const button = Object.assign(document.createElement("button"), { textContent: label, onclick: () => show(i) });
    $("personen").append(button);
  });
  const first = show(0);
  const ready = performance.now();
  const all = people.map((_, i) => engine.match(profiles[i], today).map((m) => `${m.nct_id} ${m.status}`));
  const asOf = new Date(manifest.data_as_of).toLocaleDateString("de-DE", { dateStyle: "long" });
  $("messung").textContent = `Bereit nach ${Math.round(ready)} ms, Abgleich mit ${first.matches.length} Studien in ${Math.round(first.took)} ms. Datenstand: ${asOf}.`;
  window.grosserKatalog = () => large(engine, packs, profiles[0]);
  const textMs = performance.getEntriesByName("first-contentful-paint")[0]?.startTime;
  return { textMs, loadedMs: loaded, decodeMs: decoded - loaded, matchMs: first.took, readyMs: ready, memoryMB: engine.memoryMB, imports: engine.imports, all };
})();

/// Wie schwer wäre der ganze Bestand? Dieselben 25 Studien werden 103-mal geladen (2.575).
function large(engine, packs, profile) {
  const start = performance.now();
  for (let i = 0; i < 102; i++) for (const pack of packs) engine.addPack(pack);
  const decoded = performance.now();
  const trials = engine.match(profile, today, false).length;
  return { trials, decodeMs: decoded - start, matchMs: performance.now() - decoded, memoryMB: engine.memoryMB };
}

function add(to, tag, textContent = "", props = {}) {
  return to.appendChild(Object.assign(document.createElement(tag), { textContent, ...props }));
}

function section(title, matches) {
  const box = document.createElement("section");
  add(box, "h2", `${title} (${matches.length})`);
  add(box, "ul").append(...matches.map(item));
  return box;
}

function item(match) {
  const li = document.createElement("li");
  add(li, "strong", match.title, { lang: "en" });
  add(li, "p", [match.status_de, match.city && `${match.city}, ${match.km} km`, match.nct_id].filter(Boolean).join(" · "));
  if (match.note) add(li, "p", match.note);
  const details = add(li, "details");
  add(details, "summary", `${match.criteria.length} Kriterien`);
  const list = add(details, "ul");
  for (const c of match.criteria) add(list, "li", `${c.exclusion ? absent[c.met_de] : c.met_de}: ${c.summary_de}${c.reasons.length ? ` (${c.reasons.join("; ")})` : ""}`);
  return li;
}
