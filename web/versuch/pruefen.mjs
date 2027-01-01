//  Prüft die Module in drei Browsern: ganze Konformitätssuite, Startzeit, Größe.
//  Aufruf: node pruefen.mjs <Ordner mit den .wasm-Dateien>   Ergebnis: ergebnis.json
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import zlib from "node:zlib";
import { chromium, firefox, webkit } from "playwright";

const here = import.meta.dirname, root = path.resolve(here, "../..");
const modules = path.resolve(process.argv[2] ?? "modul");
const folders = {
  "/modul/": modules,
  "/daten/": path.join(root, "ios/Studienfinder/Resources/Snapshot"),
  "/profile/": path.join(root, "ios/Studienfinder/Resources/ExampleProfiles"),
  "/suite/": path.join(root, "conformance"),
  "/": here,
};
const types = { ".wasm": "application/wasm", ".js": "text/javascript", ".json": "application/json", ".html": "text/html", ".css": "text/css", ".gz": "application/gzip" };
const packed = new Map();

const server = http.createServer((request, response) => {
  const url = new URL(request.url, "http://localhost").pathname;
  if (url === "/suite/dateien.json") {
    const names = ["trials.json", "match-cases.json", "ranking-cases.json", "criterion-cases.json", "unit-cases.json",
      ...fs.readdirSync(path.join(folders["/suite/"], "profiles")).map((f) => `profiles/${f}`)];
    return response.writeHead(200, { "content-type": "application/json" }).end(JSON.stringify(names));
  }
  const prefix = Object.keys(folders).find((p) => url.startsWith(p));
  const file = path.join(folders[prefix], url.slice(prefix.length) || "index.html");
  if (!file.startsWith(folders[prefix]) || !fs.existsSync(file)) return response.writeHead(404).end();
  const type = types[path.extname(file)] ?? "application/octet-stream", headers = { "content-type": type, "cache-control": "max-age=3600" };
  if (type === "application/gzip") return response.writeHead(200, headers).end(fs.readFileSync(file));
  if (!packed.has(file)) packed.set(file, zlib.gzipSync(fs.readFileSync(file), { level: 9 }));
  response.writeHead(200, { ...headers, "content-encoding": "gzip" }).end(packed.get(file));
}).listen(0);
const base = `http://localhost:${server.address().port}`;

const size = (file) => {
  const data = fs.readFileSync(file);
  return { raw: data.length, gzip: zlib.gzipSync(data, { level: 9 }).length, brotli: zlib.brotliCompressSync(data).length };
};
const result = { sizes: {}, suite: {}, start: {} };
for (const f of fs.readdirSync(modules).filter((f) => f.endsWith(".wasm"))) result.sizes[f] = size(path.join(modules, f));

async function open(context, page, name) {
  const tab = await context.newPage(), problems = [];
  tab.on("pageerror", (e) => problems.push(String(e)));
  tab.on("console", (m) => problems.push(m.text()));
  tab.on("request", (r) => { if (!r.url().startsWith(base)) problems.push(`fremde Adresse: ${r.url()}`); });
  return { tab, problems, run: async () => { await tab.goto(`${base}/${page}`); return tab.evaluate((n) => window[n], name); } };
}

// Suite und Seite in allen drei Browsern gleichzeitig
await Promise.all([["Chromium", chromium], ["Firefox", firefox], ["WebKit", webkit]].map(async ([name, type]) => {
  const browser = await type.launch();
  try {
    for (const [page, key, target] of [["suite.html", "ergebnis", "suite"], ["index.html", "messung", "start"]]) {
      const { run, problems } = await open(await browser.newContext(), page, key);
      try { result[target][name] = await run(); } catch (e) { result[target][name] = { error: String(e).slice(0, 600) }; }
      if (problems.length) result[target][name].messages = problems.slice(0, 5);
    }
  } finally { result.start[name] ??= {}; result.start[name].version = browser.version(); await browser.close(); }
}));

// Startzeit unter schlechteren Bedingungen: Median aus drei Läufen (im langsamsten Netz einer, dort zählt fast nur
// die Übertragung); jeweils danach ein zweiter Besuch mit Zwischenspeicher
const browser = await chromium.launch();
result.conditions = [];
for (const [label, cpu, mbit, latency] of [["Laptop, schnelles Netz", 1, 0, 0], ["Telefon (4× langsamer), 50 Mbit/s", 4, 50, 30], ["Telefon (4× langsamer), 10 Mbit/s", 4, 10, 40], ["Telefon (4× langsamer), 1,6 Mbit/s", 4, 1.6, 150]]) {
  const first = [], second = [];
  for (let i = 0; i < (mbit && mbit < 5 ? 1 : 3); i++) {
    const context = await browser.newContext(), { tab, run } = await open(context, "index.html", "messung");
    const cdp = await context.newCDPSession(tab);
    await cdp.send("Network.enable");
    await cdp.send("Emulation.setCPUThrottlingRate", { rate: cpu });
    if (mbit) await cdp.send("Network.emulateNetworkConditions", { offline: false, latency, downloadThroughput: mbit * 125000, uploadThroughput: mbit * 60000 });
    first.push(await run()); second.push(await run());
    await context.close();
  }
  const median = (list, key) => Math.round(list.map((r) => r[key]).sort((a, b) => a - b)[list.length >> 1]);
  result.conditions.push({ label, textMs: median(first, "textMs"), firstMs: median(first, "readyMs"), secondMs: median(second, "readyMs"), decodeMs: median(first, "decodeMs"), matchMs: median(first, "matchMs") });
}
const { tab, run } = await open(await browser.newContext(), "index.html", "messung");
await run();
result.large = await tab.evaluate(() => window.grosserKatalog());
await browser.close(); server.close();
fs.writeFileSync("ergebnis.json", JSON.stringify(result, null, 1));

for (const [name, r] of Object.entries(result.suite)) console.log(name, result.start[name].version, r.error ?? `${r.passed}/${r.total} in ${r.seconds.toFixed(1)} s`, r.messages ?? "");
console.table(Object.fromEntries(Object.entries(result.sizes).map(([k, v]) => [k, Object.fromEntries(Object.entries(v).map(([a, b]) => [a, (b / 1e6).toFixed(2) + " MB"]))])));
console.table(Object.fromEntries(Object.entries(result.start).map(([k, r]) => [k, { textMs: Math.round(r.textMs), readyMs: Math.round(r.readyMs), decodeMs: Math.round(r.decodeMs), matchMs: Math.round(r.matchMs) }])));
console.table(result.conditions); console.log(result.large);
const reports = Object.values(result.suite), lists = Object.values(result.start).map((r) => JSON.stringify(r.all));
process.exit(reports.every((r) => r.total > 0 && r.passed === r.total) && lists.every((l) => l && l === lists[0]) ? 0 : 1);
