//  Die drei erfundenen Beispiele. `facts` fasst das Profil aus ios/Studienfinder/Resources/ExampleProfiles in
//  Alltagssprache zusammen; gerechnet wird mit dem Profil selbst.
import type { Topic } from "./model.ts";

/** Stichtag für Alter, Fristen und Laborwerte der Beispiele. Er bleibt fest, damit die Beispiele nicht altern. */
export const referenceDate = "2027-01-01";

export interface Example {
  slug: string;
  profile: string;
  name: string;
  birthDate: string;
  disease: string;
  city: string;
  topic: Topic;
  teaser: string;
  facts: [label: string, text: string][];
}

export const examples: Example[] = [
  {
    slug: "lungenkrebs",
    profile: "P1-nsclc-egfr",
    name: "Frau A.",
    birthDate: "1965-06-14",
    disease: "Lungenkrebs",
    city: "Köln",
    topic: "lung",
    teaser: "Der Krebs hat in die Knochen gestreut. Eine Behandlung hat noch nicht begonnen.",
    facts: [
      ["Erkrankung", "Adenokarzinom der Lunge, Stadium IVA, festgestellt im Oktober 2026"],
      ["Metastasen", "In den Knochen, keine im Gehirn"],
      ["Tumormerkmale", "EGFR: Exon-19-Deletion. PD-L1: 10 %. ALK, ROS1 und KRAS: unverändert"],
      ["Behandlungen", "Noch keine"],
      ["Allgemeinzustand", "ECOG 1: nur bei größerer Anstrengung eingeschränkt"],
      ["Laborwerte", "Blutbild, Niere und Leber vom 24. November 2026, im Normbereich"],
      ["Außerdem", "Bluthochdruck seit 2018"],
    ],
  },
  {
    slug: "brustkrebs",
    profile: "P2-mamma-hr-pos",
    name: "Frau B.",
    birthDate: "1972-02-03",
    disease: "Brustkrebs",
    city: "Frankfurt am Main",
    topic: "breast",
    teaser: "Der Krebs ist zurückgekehrt und unter der letzten Behandlung weiter gewachsen.",
    facts: [
      ["Erkrankung", "Invasives Mammakarzinom links, Stadium IV, zuerst festgestellt im Januar 2019"],
      ["Metastasen", "In Knochen und Leber, keine im Gehirn"],
      ["Tumormerkmale", "ER 90 %, PR 40 %, HER2 niedrig. Vererbte BRCA2-Mutation. BRCA1, PIK3CA und ESR1: unverändert"],
      ["Behandlungen", "2019 Operation, Chemotherapie und Bestrahlung, bis 2024 Tamoxifen, von Februar 2025 bis September 2026 Letrozol mit Ribociclib"],
      ["Allgemeinzustand", "ECOG 0: im Alltag nicht eingeschränkt"],
      ["Laborwerte", "Vom 28. November 2026: Leberwerte leicht erhöht, sonst im Normbereich"],
      ["Außerdem", "Schilddrüsenunterfunktion seit 2015"],
    ],
  },
  {
    slug: "als",
    profile: "P3-als",
    name: "Herr C.",
    birthDate: "1968-09-30",
    disease: "ALS",
    city: "München",
    topic: "nerves",
    teaser: "Die Nervenerkrankung begann vor knapp einem Jahr. Seit Juni nimmt er Riluzol.",
    facts: [
      ["Erkrankung", "Amyotrophe Lateralsklerose, nicht vererbt, Beginn im Januar 2026"],
      ["Gene", "SOD1, C9orf72 und FUS: unverändert"],
      ["Behandlungen", "Riluzol seit Juni 2026"],
      ["Atmung", "Vitalkapazität 78 % des Sollwerts im November 2026"],
      ["Alltag", "ALSFRS-R: 39 von 48 Punkten im November 2026"],
      ["Nicht vorhanden", "Luftröhrenschnitt, Demenz"],
      ["Außerdem", "Erhöhtes Cholesterin seit 2020"],
    ],
  },
];

/** Alter in vollendeten Jahren am Stichtag. */
export function ageOf(example: Example): number {
  const [by, bm, bd] = example.birthDate.split("-").map(Number) as [number, number, number];
  const [y, m, d] = referenceDate.split("-").map(Number) as [number, number, number];
  return y - by - (m < bm || (m === bm && d < bd) ? 1 : 0);
}
