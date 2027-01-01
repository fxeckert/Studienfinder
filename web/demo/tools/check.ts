//  Prüft die fertige Seite (dist/) in echten Browsern: Barrierefreiheit, Bedienung, schmale Fenster, Datenschutz.
//  Aufruf nach npm run build: node tools/check.ts [chrome | chromium | firefox | webkit …]   ohne Angabe die drei von Playwright
import fs from "node:fs";
import type { AddressInfo } from "node:net";
import path from "node:path";
import { AxeBuilder } from "@axe-core/playwright";
import { chromium, firefox, webkit, type Browser, type BrowserContextOptions, type Page } from "playwright";
import type { Result, Trial } from "../src/model.ts";
import { base } from "../src/site.ts";
import { serve } from "./serve.ts";

const launchers = {
  chrome: () => chromium.launch({ channel: "chrome" }),
  chromium: () => chromium.launch(),
  firefox: () => firefox.launch(),
  webkit: () => webkit.launch(),
};
type Name = keyof typeof launchers;

const root = path.resolve(import.meta.dirname, "..");
const generated = (file: string) => JSON.parse(fs.readFileSync(path.join(root, "src/generated", file), "utf8"));
const result: Result = generated("lungenkrebs.json"), trials: Record<string, Trial> = generated("trials.json");
const first = (result.matches.find((m) => m.section === "possible") ?? result.matches[0]!).id;
const unlikely = result.matches.filter((m) => m.section === "unlikely").map((m) => m.id);
const [one, two, three, farDown] = [unlikely[0]!, unlikely[1]!, unlikely[2]!, unlikely.at(-1)!];

const sitemap = fs.readFileSync(path.join(root, "dist/sitemap.xml"), "utf8");
const pages = Array.from(sitemap.matchAll(/<loc>(.*?)<\/loc>/g), (m) => new URL(m[1]!).pathname);
const missing = `${base}gibt-es-nicht/`;

const server = await serve(0);
const origin = `http://localhost:${(server.address() as AddressInfo).port}`;
const desktop = { viewport: { width: 1280, height: 900 } }, phone = { viewport: { width: 390, height: 844 } };

async function checkBrowser(browser: Browser): Promise<{ checks: number; problems: string[] }> {
  const problems: string[] = [];
  let checks = 0;
  const expect = (fine: boolean, problem: string) => {
    checks++;
    if (!fine) problems.push(problem);
  };

  /** Öffnet einen eigenen Kontext, prüft nebenbei Fehler und fremde Adressen und am Ende, ob etwas gespeichert wurde. */
  async function visit(label: string, options: BrowserContextOptions, steps: (page: Page) => Promise<void>) {
    const context = await browser.newContext({ baseURL: origin, reducedMotion: "reduce", ...options });
    try {
      const page = await context.newPage();
      page.setDefaultTimeout(15_000);
      const where = () => `${label} ${page.url().replace(origin, "")}`;
      page.on("pageerror", (error) => problems.push(`${where()}: ${error.message}`));
      page.on("console", (message) => {
        // Fehlende Dateien meldet schon „response“, mit Adresse.
        if (["error", "warning"].includes(message.type()) && !message.text().startsWith("Failed to load resource")) problems.push(`${where()}: Konsole: ${message.text()}`);
      });
      page.on("request", (request) => {
        if (!request.url().startsWith(`${origin}/`) && !request.url().startsWith("data:")) problems.push(`${where()}: fremde Adresse ${request.url()}`);
      });
      page.on("response", (response) => {
        if (response.status() >= 400 && !response.url().endsWith(missing)) problems.push(`${where()}: ${response.status()} ${response.url()}`);
      });
      await steps(page);
      if (options.javaScriptEnabled !== false) {
        const stored = await page.evaluate(async () => localStorage.length + sessionStorage.length + (await indexedDB.databases()).length);
        expect(stored === 0 && (await context.cookies()).length === 0, `${where()}: Im Browser wurde etwas gespeichert.`);
      }
    } catch (error) {
      problems.push(`${label}: ${String(error).split("\n").slice(0, 3).join(" ")}`);
    } finally {
      await context.close();
    }
  }

  async function accessible(page: Page, label: string) {
    const { violations } = await new AxeBuilder({ page }).withTags(["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa", "best-practice"]).analyze();
    expect(violations.length === 0, violations.map((v) => `${label}: ${v.id}: ${v.nodes.map((n) => n.target.join(" ")).slice(0, 3).join(", ")}`).join("\n"));
  }
  const fits = async (page: Page, label: string) => {
    const width = await page.evaluate(() => document.documentElement.scrollWidth - innerWidth);
    expect(width <= 0, `${label}: ${width} px zu breit`);
  };
  /** Wartet, bis React die Bedienung übernommen hat. Das kann nach dem Laden noch einen Augenblick dauern. */
  const ready = (page: Page) => page.waitForFunction(() => Object.keys(document.getElementById("app")!).some((key) => key.startsWith("__reactContainer")));
  const shows = (page: Page, id: string) =>
    page.locator("article h2", { hasText: trials[id]!.title }).waitFor({ timeout: 5_000 }).then(() => true, () => false);
  const openTrial = (page: Page, id: string) => page.locator(`[data-trial="${id}"] button`).click();

  // Die drei Beispiele sind gleich aufgebaut. Zwei davon genügen in einer Ansicht.
  const everyPage = [desktop, phone].flatMap((size) =>
    (["light", "dark"] as const).map((colorScheme) =>
      visit(`${size.viewport.width} px ${colorScheme}`, { ...size, colorScheme }, async (page) => {
        for (const address of [...pages, missing]) {
          if (/brustkrebs|als/.test(address) && !(size === desktop && colorScheme === "light")) continue;
          await page.goto(address);
          const label = `${size.viewport.width} px ${colorScheme} ${address}`;
          await page.evaluate(() => document.querySelectorAll("details").forEach((d) => (d.open = true)));
          await accessible(page, label);
          await fits(page, label);
        }
      }),
    ),
  );

  // WCAG 1.4.10: 320 px entsprechen 400 % Vergrößerung. Dazu doppelte Schriftgröße.
  const narrow = [
    visit("320 px", { viewport: { width: 320, height: 640 } }, async (page) => {
      for (const address of [...pages, missing]) {
        await page.goto(address);
        await fits(page, `320 px ${address}`);
      }
      await page.goto(`${base}lungenkrebs/`);
      await ready(page);
      await openTrial(page, one);
      expect(await shows(page, one), "320 px: Die gewählte Studie erscheint nicht.");
      await page.evaluate(() => document.querySelectorAll("details").forEach((d) => (d.open = true)));
      await fits(page, "320 px, offene Studie");
    }),
    visit("doppelte Schrift", { viewport: { width: 640, height: 800 }, bypassCSP: true }, async (page) => {
      for (const address of [...pages, missing]) {
        await page.goto(address);
        await page.addStyleTag({ content: "html { font-size: 200% }" });
        await fits(page, `doppelte Schrift ${address}`);
      }
    }),
  ];

  const sideBySide = visit("breites Fenster", desktop, async (page) => {
    await page.goto(`${base}lungenkrebs/`);
    await ready(page);
    const address = page.url();
    expect(await shows(page, first), "Breit: Zuerst sollte die erste mögliche Studie offen sein.");
    await openTrial(page, two);
    expect(await shows(page, two), "Breit: Die gewählte Studie erscheint nicht.");
    expect(page.url() === address, "Breit: Die Wahl steht in der Adresse.");
    await accessible(page, "offene Studie, breit");
    await page.reload();
    await ready(page);
    expect(await shows(page, two), "Breit: Nach dem Neuladen ist eine andere Studie offen.");
    await openTrial(page, three);
    await page.goBack();
    expect(await shows(page, first), "Breit: Zurück führt nicht zum Anfang.");
  });

  const oneAfterTheOther = visit("Telefon", phone, async (page) => {
    await page.goto(`${base}lungenkrebs/`);
    await ready(page);
    const card = page.locator(`[data-trial="${farDown}"]`), list = page.locator(".list"), detail = page.locator("article.detail");
    await card.scrollIntoViewIfNeeded();
    const before = await page.evaluate(() => scrollY);
    await openTrial(page, farDown);
    expect(before > 300 && (await page.evaluate(() => scrollY)) === 0, "Telefon: Die Studie beginnt nicht oben.");
    expect((await detail.isVisible()) && !(await list.isVisible()), "Telefon: Liste und Studie sind gleichzeitig zu sehen.");
    expect(await page.evaluate(() => document.activeElement?.id === "studie"), "Telefon: Der Fokus liegt nicht auf dem Titel.");
    await accessible(page, "offene Studie, Telefon");
    await page.reload();
    await ready(page);
    expect(await shows(page, farDown), "Telefon: Nach dem Neuladen fehlt die Studie.");
    await page.getByRole("button", { name: /^Alle Studien für/ }).click();
    await list.waitFor();
    await page.waitForFunction((y) => Math.abs(scrollY - y) < 3, before).catch(() => problems.push("Telefon: Die Liste steht an anderer Stelle."));
    expect(await card.locator("button").evaluate((b) => b === document.activeElement), "Telefon: Der Fokus kehrt nicht zur Karte zurück.");
  });

  const keyboard = visit("Tastatur", desktop, async (page) => {
    await page.goto(`${base}lungenkrebs/`);
    await ready(page);
    await page.locator("body").press("Tab");
    const skip = page.locator(".skip");
    if (await skip.evaluate((link) => link === document.activeElement)) {
      expect(await skip.evaluate((link) => link.getBoundingClientRect().top >= 0), "Tastatur: Der Sprunglink ist nicht zu sehen.");
      await page.keyboard.press("Enter");
      expect(await page.evaluate(() => document.activeElement?.id === "inhalt"), "Tastatur: Der Sprunglink führt nicht zum Inhalt.");
      // Safari springt mit Tab nur zu Feldern, solange Links nicht eingestellt sind.
    } else expect(browser.browserType() === webkit, "Tastatur: Der Sprunglink kommt nicht zuerst.");
    await page.locator(`[data-trial="${one}"] button`).focus();
    await page.keyboard.press("Enter");
    expect(await shows(page, one), "Tastatur: Die Eingabetaste öffnet die Studie nicht.");
    const criterion = page.locator("article .criterion summary").first();
    await criterion.focus();
    await page.keyboard.press("Enter");
    expect(await criterion.evaluate((s) => (s.parentElement as HTMLDetailsElement).open), "Tastatur: Ein Kriterium lässt sich nicht öffnen.");
  });

  const recalculate = visit("Nachrechnen", phone, async (page) => {
    await page.goto(`${base}so-funktionierts/`);
    await ready(page);
    await page.getByRole("button", { name: "Im Browser nachrechnen" }).click();
    await page.getByRole("button", { name: "Noch einmal rechnen" }).waitFor({ timeout: 40_000 });
    const answer = await page.getByRole("status").innerText();
    expect(answer.match(/gleiches Ergebnis/g)?.length === 3, `Nachrechnen: ${answer}`);
    await accessible(page, "nach dem Nachrechnen");
  });

  const withoutScript = visit("ohne JavaScript", { ...desktop, javaScriptEnabled: false }, async (page) => {
    await page.goto(`${base}lungenkrebs/`);
    expect((await page.locator("[data-trial]").count()) === result.matches.length, "Ohne JavaScript fehlen Studien.");
    expect(await page.locator("p.noscript").isVisible(), "Ohne JavaScript fehlt der Hinweis.");
    expect(await shows(page, first), "Ohne JavaScript fehlt die erste Studie.");
  });

  const links = visit("Links", desktop, async (page) => {
    const targets = new Set<string>();
    for (const address of [...pages, missing]) {
      await page.goto(address);
      for (const link of await page.locator("a[href]").evaluateAll((all) => all.map((a) => (a as HTMLAnchorElement).href))) targets.add(link);
    }
    for (const target of targets) {
      if (!target.startsWith(origin)) {
        expect(/^(https:\/\/|mailto:)/.test(target), `Link ${target}`);
        continue;
      }
      const { pathname, hash } = new URL(target), response = await page.request.get(pathname);
      if (pathname === missing) continue;
      expect(response.ok() && (!hash || (await response.text()).includes(`id="${hash.slice(1)}"`)), `Link ${pathname}${hash}`);
    }
  });

  await Promise.all([...everyPage, ...narrow, sideBySide, oneAfterTheOther, keyboard, recalculate, withoutScript, links]);
  return { checks, problems: problems.filter(Boolean) };
}

const wanted = process.argv.slice(2) as Name[];
const passed = await Promise.all(
  (wanted.length ? wanted : (["chromium", "firefox", "webkit"] as Name[])).map(async (name) => {
    const browser = await launchers[name]();
    const start = performance.now(), { checks, problems } = await checkBrowser(browser);
    console.log(
      `${name} ${browser.version()}: ${checks} Prüfungen, ${problems.length || "keine"} Probleme, ${((performance.now() - start) / 1000).toFixed(0)} s`,
    );
    problems.forEach((problem) => console.log(`  ✖ ${problem}`));
    await browser.close();
    return problems.length === 0;
  }),
);
server.close();
process.exit(passed.every(Boolean) ? 0 : 1);
