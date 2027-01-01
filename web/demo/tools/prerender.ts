//  Schreibt nach `vite build` aus jeder Seite fertiges HTML in dist/: Inhalt, Kopfdaten, Inhaltsrichtlinie, Sitemap.
//  Aufruf: node tools/prerender.ts (Teil von npm run build). SITE_ORIGIN setzt die Adresse, unter der die Seite liegt.
import fs from "node:fs";
import path from "node:path";
import { base, links } from "../src/site.ts";
import type { Route } from "../src/routes.tsx";

interface Server {
  routes: Route[];
  notFound: Route;
  render: (route: Route) => Promise<string>;
}
interface Chunk {
  file: string;
  name?: string;
  imports?: string[];
}

const root = path.resolve(import.meta.dirname, ".."), dist = path.join(root, "dist");
const origin = (process.env.SITE_ORIGIN ?? "https://fxeckert.github.io").replace(/\/$/, "");
const server: Server = await import(path.join(root, ".server/server.js"));
const template = fs.readFileSync(path.join(dist, "index.html"), "utf8");
const manifest: Record<string, Chunk> = JSON.parse(fs.readFileSync(path.join(dist, ".vite/manifest.json"), "utf8"));

const escape = (text: string) => text.replaceAll("&", "&amp;").replaceAll('"', "&quot;").replaceAll("<", "&lt;");

// Nur eigene Dateien, keine eingebetteten Skripte oder Stile. Das Modul der Engine braucht 'wasm-unsafe-eval'.
const policy = (interactive: boolean) =>
  [
    "default-src 'none'",
    `script-src ${interactive ? "'self' 'wasm-unsafe-eval'" : "'none'"}`,
    "style-src 'self'",
    "img-src 'self'",
    `connect-src ${interactive ? "'self'" : "'none'"}`,
    "base-uri 'none'",
    "form-action 'none'",
  ].join("; ");

/** Was eine Seite gleich braucht, soll der Browser nicht erst nach und nach entdecken. */
function preloads(route: Route): string[] {
  const wanted = route.path === "so-funktionierts/"
    ? ["src/pages/MethodPage.tsx", "src/generated/digests.json"]
    : ["src/pages/ExamplePage.tsx", "src/generated/trials.json", `src/generated/${route.path.slice(0, -1)}.json`];
  const files = new Set<string>();
  const add = (key: string) => {
    const chunk = manifest[key];
    if (!chunk) throw new Error(`${key} fehlt im Verzeichnis von Vite.`);
    if (files.has(chunk.file)) return;
    files.add(chunk.file);
    chunk.imports?.forEach(add);
  };
  wanted.forEach(add);
  return [...files];
}

function head(route: Route): string {
  const url = `${origin}${base}${route.path}`, image = `${origin}${base}vorschau.png`;
  const isPage = route !== server.notFound;
  return [
    `<meta http-equiv="Content-Security-Policy" content="${policy(route.interactive)}" />`,
    `<meta name="referrer" content="no-referrer" />`,
    `<title>${escape(route.title)}</title>`,
    `<meta name="description" content="${escape(route.description)}" />`,
    ...(isPage
      ? [
          `<link rel="canonical" href="${url}" />`,
          `<meta property="og:type" content="website" />`,
          `<meta property="og:site_name" content="Studienfinder" />`,
          `<meta property="og:locale" content="de_DE" />`,
          `<meta property="og:url" content="${url}" />`,
          `<meta property="og:title" content="${escape(route.title)}" />`,
          `<meta property="og:description" content="${escape(route.description)}" />`,
          `<meta property="og:image" content="${image}" />`,
          `<meta property="og:image:width" content="1200" />`,
          `<meta property="og:image:height" content="630" />`,
          `<meta property="og:image:alt" content="Zeichnung: Ein Mensch geht einen Weg durch Hügel, auf einer Bank sprechen zwei andere." />`,
          `<meta name="twitter:card" content="summary_large_image" />`,
        ]
      : [`<meta name="robots" content="noindex" />`]),
    ...(route.interactive ? preloads(route).map((file) => `<link rel="modulepreload" href="${base}${file}" />`) : []),
    ...(route.path === ""
      ? [
          `<script type="application/ld+json">${JSON.stringify({
            "@context": "https://schema.org",
            "@type": "WebSite",
            name: "Studienfinder",
            url,
            inLanguage: "de",
            description: route.description,
            author: { "@type": "Person", name: "Felix Eckert", url: links.author },
          }).replaceAll("<", "\\u003c")}</script>`,
        ]
      : []),
  ].join("\n    ");
}

for (const route of [...server.routes, server.notFound]) {
  const html = template
    .replace("<!--head-->", () => head(route))
    .replace(/\s*<script type="module"[^>]*><\/script>/, (script) => (route.interactive ? script : ""))
    .replace(/\s*<link rel="modulepreload" crossorigin[^>]*>/g, "")
    .replaceAll(" crossorigin", "");
  // Der Inhalt kommt zuletzt, damit keine Ersetzung ihn verändert.
  const [before, after] = html.split("<!--app-->") as [string, string];
  const file = path.join(dist, route.path.endsWith(".html") ? route.path : `${route.path}index.html`);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, before + (await server.render(route)) + after);
}

fs.writeFileSync(
  path.join(dist, "sitemap.xml"),
  `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${server.routes
    .map((r) => `  <url><loc>${origin}${base}${r.path}</loc></url>`)
    .join("\n")}\n</urlset>\n`,
);
fs.rmSync(path.join(dist, ".vite"), { recursive: true });
fs.rmSync(path.join(root, ".server"), { recursive: true });
console.log(`${server.routes.length} Seiten und 404.html für ${origin}${base}`);
