//  Führt die ganze Konformitätssuite im Browser aus.
import { Engine } from "./engine.js";

window.ergebnis = (async () => {
  const names = await (await fetch("suite/dateien.json")).json();
  const [engine, ...files] = await Promise.all([
    Engine.load(fetch("modul/StudienfinderWebSuite.wasm")),
    ...names.map(async (name) => [name, new Uint8Array(await (await fetch(`suite/${name}`)).arrayBuffer())]),
  ]);
  for (const [name, data] of files) engine.addFile(name, data);
  const start = performance.now();
  const report = engine.runSuite();
  document.getElementById("bericht").textContent = report.summary ?? report.error;
  return { ...report, seconds: (performance.now() - start) / 1000, memoryMB: engine.memoryMB };
})();
