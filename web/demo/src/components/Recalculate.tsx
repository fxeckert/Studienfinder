//  „Im Browser nachrechnen“: lädt das Modul der App, rechnet die drei Beispiele durch und vergleicht mit den Ergebnissen der Seite.
import { useRef, useState } from "react";
import { Engine } from "../../../engine/engine.js";
import { examples, referenceDate } from "../examples.ts";
import moduleUrl from "../generated/engine/StudienfinderWeb.wasm?url";
import trialsUrl from "../generated/engine/trials.json?url";

const profiles = import.meta.glob<string>("../generated/engine/{lungenkrebs,brustkrebs,als}.json", { query: "?url", import: "default", eager: true });

type State =
  | { step: "idle" | "running" | "failed" }
  | { step: "done"; milliseconds: number; results: { name: string; disease: string; same: boolean }[] };

const text = async (url: string) => {
  const response = await fetch(url);
  if (!response.ok) throw new Error(`${response.status} ${url}`);
  return response.text();
};

async function sha256(value: string) {
  const hash = await crypto.subtle.digest("SHA-256", new TextEncoder().encode(value));
  return Array.from(new Uint8Array(hash), (byte) => byte.toString(16).padStart(2, "0")).join("");
}

export function Recalculate({ digests }: { digests: Record<string, string> }) {
  const [state, setState] = useState<State>({ step: "idle" });
  const output = useRef<HTMLDivElement>(null);

  async function run() {
    setState({ step: "running" });
    try {
      const [engine, trials, ...inputs] = await Promise.all([
        fetch(moduleUrl).then((response) => Engine.load(response)),
        text(trialsUrl),
        ...examples.map((e) => text(profiles[`../generated/engine/${e.slug}.json`]!)),
      ]);
      const start = performance.now();
      engine.addPack(trials);
      const date = referenceDate.split("-").map(Number) as [number, number, number];
      const outputs = inputs.map((profile) => engine.matchText(profile, date) ?? "");
      const milliseconds = performance.now() - start;
      const results = await Promise.all(
        examples.map(async (e, i) => ({ name: e.name, disease: e.disease, same: (await sha256(outputs[i]!)) === digests[e.slug] })),
      );
      setState({ step: "done", milliseconds, results });
    } catch (error) {
      console.error(error);
      setState({ step: "failed" });
    }
  }

  return (
    <div className="recalculate">
      <button type="button" className="primary" onClick={run} disabled={state.step === "running"}>
        {state.step === "running" ? "Rechnet …" : state.step === "done" ? "Noch einmal rechnen" : "Im Browser nachrechnen"}
      </button>
      <div ref={output} role="status">
        {state.step === "failed" && <p>Das hat nicht geklappt. Vielleicht ist die Verbindung unterbrochen. Versuchen Sie es noch einmal.</p>}
        {state.step === "done" && (
          <>
            <p>In {Math.max(1, Math.round(state.milliseconds))} Millisekunden auf Ihrem Gerät berechnet:</p>
            <ul>
              {state.results.map((r) => (
                <li key={r.name}>
                  {r.name}, {r.disease}: {r.same ? "gleiches Ergebnis wie auf dieser Seite" : "anderes Ergebnis als auf dieser Seite"}
                </li>
              ))}
            </ul>
          </>
        )}
      </div>
    </div>
  );
}
