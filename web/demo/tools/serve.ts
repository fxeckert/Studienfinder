//  Liefert dist/ so aus wie GitHub Pages. Aufruf: node tools/serve.ts [Port]; auch von tools/check.ts benutzt.
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { base } from "../src/site.ts";

const dist = path.resolve(import.meta.dirname, "../dist");
const types: Record<string, string> = {
  ".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8", ".json": "application/json",
  ".svg": "image/svg+xml", ".png": "image/png", ".xml": "application/xml", ".wasm": "application/wasm",
};

export function serve(port: number): Promise<http.Server> {
  const server = http.createServer((request, response) => {
    const { pathname } = new URL(request.url!, "http://localhost");
    if (pathname === base.slice(0, -1) || pathname === "/") return void response.writeHead(301, { location: base }).end();
    let file = path.join(dist, decodeURIComponent(pathname.slice(base.length - 1)));
    if (fs.existsSync(file) && fs.statSync(file).isDirectory()) {
      if (!pathname.endsWith("/")) return void response.writeHead(301, { location: `${pathname}/` }).end();
      file = path.join(file, "index.html");
    }
    const found = pathname.startsWith(base) && file.startsWith(dist) && fs.existsSync(file);
    if (!found) file = path.join(dist, "404.html");
    response.writeHead(found ? 200 : 404, { "content-type": types[path.extname(file)] ?? "application/octet-stream" });
    fs.createReadStream(file).pipe(response);
  });
  return new Promise((resolve) => server.listen(port, "127.0.0.1", () => resolve(server)));
}

if (process.argv[1] === import.meta.filename) {
  const port = Number(process.argv[2] ?? 4179);
  await serve(port);
  console.log(`http://localhost:${port}${base}`);
}
