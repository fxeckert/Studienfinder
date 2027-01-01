//  Thema einer Studie für das Symbol. Wie TrialTopic.swift: zuerst die MeSH-Krankheitsbereiche des Registers, dann die
//  Diagnosecodes der Einschlusskriterien. Kommen mehrere Themen infrage, bleibt es bei „Allgemein“.
import type { Topic } from "../../src/model.ts";

const areaTopics: Record<string, Topic> = {
  "Respiratory Tract Diseases": "lung",
  "Cardiovascular Diseases": "heart",
  "Nervous System Diseases": "nerves",
  "Mental Disorders": "nerves",
  "Hemic and Lymphatic Diseases": "blood",
  "Digestive System Diseases": "digestion",
  "Stomatognathic Diseases": "digestion",
  "Urogenital Diseases": "kidneys",
  "Female Urogenital Diseases and Pregnancy Complications": "kidneys",
  "Male Urogenital Diseases": "kidneys",
  "Musculoskeletal Diseases": "bones",
  "Eye Diseases": "senses",
  "Otorhinolaryngologic Diseases": "senses",
};

export function topicFor(areas: string[], meshTerms: string[], diagnosisCodes: string[]): Topic {
  const byArea = new Set(areas.map((a) => areaTopics[a]).filter((t) => t !== undefined));
  if (meshTerms.some((t) => /breast/i.test(t))) byArea.add("breast");
  const byCode = new Set(diagnosisCodes.map(topicForICD).filter((t) => t !== undefined));
  return decide(byArea) ?? decide(byCode) ?? (areas.includes("Skin and Connective Tissue Diseases") ? "skin" : "general");
}

const decide = (topics: Set<Topic>): Topic | undefined => (topics.size > 1 ? "general" : [...topics][0]);

function topicForICD(code: string): Topic | undefined {
  const m = /^([A-Z])(\d\d)/.exec(code.trim().toUpperCase());
  if (!m) return undefined;
  const n = Number(m[2]), within = (low: number, high: number) => n >= low && n <= high;
  switch (m[1]) {
    case "C":
      if (within(0, 26)) return "digestion";
      if (within(30, 39)) return "lung";
      if (within(40, 41)) return "bones";
      if (within(43, 44)) return "skin";
      if (n === 50) return "breast";
      if (within(51, 68)) return "kidneys";
      if (n === 69) return "senses";
      if (within(70, 72)) return "nerves";
      return within(81, 96) ? "blood" : undefined;
    case "D": return within(50, 77) ? "blood" : undefined;
    case "F": case "G": return "nerves";
    case "H": return "senses";
    case "I": return "heart";
    case "J": return "lung";
    case "K": return "digestion";
    case "L": return "skin";
    case "M": return "bones";
    case "N": case "O": return "kidneys";
    default: return undefined;
  }
}
