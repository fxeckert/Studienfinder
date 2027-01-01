//  Führt alle gemeinsamen Testfälle (conformance/) mit dem WebAssembly-Modul in echten Browsern aus.
//  Aufruf: node web/engine/check/check.mjs <Ordner mit StudienfinderWebSuite.wasm> [chrome | chromium | firefox | webkit …]
import fs from "node:fs";
import http from "node:http";
import { createRequire } from "node:module";
import path from "node:path";

const here = import.meta.dirname, root = path.resolve(here, "../../..");
const { chromium, firefox, webkit } = createRequire(path.join(root, "web/demo/package.json"))("playwright");
const suite = path.join(root, "conformance");
const folders = { "/modul/": path.resolve(process.argv[2] ?? "modul"), "/suite/": suite, "/": here };
const types = { ".wasm": "application/wasm", ".js": "text/javascript", ".json": "application/json", ".html": "text/html" };
const names = ["trials.json", "match-cases.json", "ranking-cases.json", "criterion-cases.json", "unit-cases.json",
  ...fs.readdirSync(path.join(suite, "profiles")).map((f) => `profiles/${f}`)];

const server = http.createServer((request, response) => {
  const url = new URL(request.url, "http://localhost").pathname;
  if (url === "/suite/dateien.json") return response.writeHead(200, { "content-type": types[".json"] }).end(JSON.stringify(names));
  const prefix = Object.keys(folders).find((p) => url.startsWith(p));
  const file = url === "/engine.js" ? path.join(here, "../engine.js") : path.join(folders[prefix], url.slice(prefix.length));
  if (!fs.statSync(file, { throwIfNoEntry: false })?.isFile()) return response.writeHead(404).end();
  response.writeHead(200, { "content-type": types[path.extname(file)] ?? "application/octet-stream" }).end(fs.readFileSync(file));
}).listen(0, "127.0.0.1");
await new Promise((ready) => server.once("listening", ready));
const base = `http://127.0.0.1:${server.address().port}`;

const launchers = {
  chrome: () => chromium.launch({ channel: "chrome" }),
  chromium: () => chromium.launch(),
  firefox: () => firefox.launch(),
  webkit: () => webkit.launch(),
};
const wanted = process.argv.slice(3);
const passed = await Promise.all((wanted.length ? wanted : ["chromium", "firefox", "webkit"]).map(async (name) => {
  const browser = await launchers[name]();
  try {
    const tab = await browser.newPage();
    tab.on("pageerror", (e) => console.log(name, String(e)));
    await tab.goto(`${base}/suite.html`);
    const r = await tab.evaluate(() => window.ergebnis);
    console.log(`${name} ${browser.version()}: ${r.error ?? `${r.passed} von ${r.total} Testfällen bestanden, ${r.seconds.toFixed(1)} s`}`);
    return r.total > 0 && r.passed === r.total;
  } finally { await browser.close(); }
}));
server.close();
process.exit(passed.every(Boolean) ? 0 : 1);
