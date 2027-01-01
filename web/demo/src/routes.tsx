//  Alle Seiten der Demo. Was `interactive` ist, bekommt JavaScript; der Rest ist reines HTML.
import type { ReactNode } from "react";
import { examples, ageOf } from "./examples.ts";
import type { Result, Trial } from "./model.ts";

export interface Route {
  path: string;
  title: string;
  description: string;
  interactive: boolean;
  /** Im Testbetrieb und beim Vorrechnen: lädt Seite und Daten. */
  load: () => Promise<ReactNode>;
}

const results = import.meta.glob<Result>("./generated/{lungenkrebs,brustkrebs,als}.json", { import: "default" });
const loadResult = (slug: string) => results[`./generated/${slug}.json`]!();
const loadAll = async () => Object.fromEntries(await Promise.all(examples.map(async (e) => [e.slug, await loadResult(e.slug)] as const)));

export const routes: Route[] = [
  {
    path: "",
    title: "Studienfinder: klinische Studien mit Begründung abgleichen",
    description:
      "Der Studienfinder vergleicht Angaben zur Gesundheit mit den Kriterien klinischer Studien in Deutschland. Die Web-Demo zeigt es an drei erfundenen Beispielen.",
    interactive: false,
    load: async () => {
      const [{ HomePage }, all] = await Promise.all([import("./pages/HomePage.tsx"), loadAll()]);
      return <HomePage results={all} />;
    },
  },
  ...examples.map(
    (example): Route => ({
      path: `${example.slug}/`,
      title: `Fiktives Beispiel: ${example.name}, ${example.disease} | Studienfinder`,
      description: `Welche klinischen Studien könnten zu ${example.name} passen, ${ageOf(example)} Jahre, ${example.disease}, ${example.city}? Ein erfundenes Beispiel mit echten Studien und einer Begründung zu jedem Kriterium.`,
      interactive: true,
      load: async () => {
        const [{ ExamplePage }, trials, result] = await Promise.all([
          import("./pages/ExamplePage.tsx"),
          import("./generated/trials.json"),
          loadResult(example.slug),
        ]);
        return <ExamplePage example={example} result={result} trials={trials.default as unknown as Record<string, Trial>} />;
      },
    }),
  ),
  {
    path: "so-funktionierts/",
    title: "So funktioniert der Studienfinder",
    description:
      "Woher die Studien kommen, was die KI macht und was nicht, wie gut die Regeln sind und was fehlt. Mit Rechenprobe im eigenen Browser.",
    interactive: true,
    load: async () => {
      const [{ MethodPage }, all] = await Promise.all([import("./pages/MethodPage.tsx"), import("./generated/digests.json")]);
      return <MethodPage digests={all.default} />;
    },
  },
  {
    path: "datenschutz/",
    title: "Datenschutz | Studienfinder",
    description: "Die Web-Demo des Studienfinders setzt keine Cookies, speichert nichts und lädt nichts von fremden Servern.",
    interactive: false,
    load: async () => {
      const { PrivacyPage } = await import("./pages/PrivacyPage.tsx");
      return <PrivacyPage />;
    },
  },
];

export const notFound: Route = {
  path: "404.html",
  title: "Seite nicht gefunden | Studienfinder",
  description: "Diese Seite gibt es nicht.",
  interactive: false,
  load: async () => {
    const { NotFoundPage } = await import("./pages/NotFoundPage.tsx");
    return <NotFoundPage />;
  },
};
