//  Erzeugt die PNG-Bilder in public/. Nur nötig, wenn sich Logo, Startbild oder App-Symbol ändern.
//  Aufruf nach npm run build: node tools/images.ts [chrome]   („chrome“ nimmt das installierte Chrome statt Playwrights Chromium)
import fs from "node:fs";
import path from "node:path";
import { chromium } from "playwright";
import { base } from "../src/site.ts";
import { serve } from "./serve.ts";

const root = path.resolve(import.meta.dirname, ".."), file = (name: string) => path.join(root, "public", name);
const appIcon = path.resolve(root, "../../ios/Studienfinder/Resources/Assets.xcassets/AppIcon.appiconset/AppIcon.png");
const image = (source: string, type: string) => `data:${type};base64,${fs.readFileSync(source).toString("base64")}`;

const server = await serve(4180);
const browser = await chromium.launch({ channel: process.argv[2] });
const shoot = async (name: string, size: number, source: string) => {
  const page = await browser.newPage({ viewport: { width: size, height: size } });
  await page.setContent(`<body style="margin:0"><img src="${source}" width="${size}" height="${size}" style="display:block">`);
  await page.screenshot({ path: file(name), omitBackground: true });
};
await shoot("favicon.png", 48, image(file("favicon.svg"), "image/svg+xml"));
await shoot("apple-touch-icon.png", 180, image(appIcon, "image/png"));

// Vorschaubild für geteilte Links: die Startseite ohne Navigation und Karten
const page = await browser.newPage({ viewport: { width: 1200, height: 630 }, bypassCSP: true, colorScheme: "light" });
await page.goto(`http://localhost:4180${base}`);
await page.addStyleTag({
  content: `
    body { overflow: hidden }
    main > :not(.hero), .hero .lead, .site-header nav, .site-footer { display: none }
    .page-home { background: var(--sky) }
    .site-header .wrap, .hero .wrap { max-width: none; padding-inline: 4rem }
    .site-header .brand { zoom: 1.6; margin-top: 1.1rem }
    .hero { --scale: 1.38; --shift: 330px; position: static; padding-block: 1.5rem 0 }
    .hero h1 { max-width: 8em; font-size: 5.25rem }
    .landscape { bottom: calc(-152px * var(--scale)) }`,
});
await page.screenshot({ path: file("vorschau.png") });

await browser.close();
server.close();
