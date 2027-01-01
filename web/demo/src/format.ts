//  Datum, Entfernung und Mehrzahl.

const months = ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"];

/** „2027-01-01“ wird zu „1. Januar 2027“. */
export function longDate(iso: string): string {
  const [y, m, d] = iso.split("-").map(Number);
  return d ? `${d}. ${months[m! - 1]} ${y}` : m ? `${months[m - 1]} ${y}` : iso;
}

export const shortDate = (iso: string) => iso.split("-").reverse().join(".");

/** Gemessen wird vom Ort, nicht von der Haustür: Unter 5 km wäre eine Zahl zu genau. */
export const distance = (km: number) => (km < 5 ? "unter 5 km" : `ca. ${km} km`);

export const criteria = (count: number) => (count === 1 ? "1 Kriterium" : `${count} Kriterien`);
export const studies = (count: number) => (count === 0 ? "Keine Studie" : count === 1 ? "1 Studie" : `${count} Studien`);

const space = "\u00a0";
/** Hält zusammen, was nicht getrennt werden soll: „10 %“, „24. November“, „61 Jahre“, „Frau A.“ */
export const tidy = (text: string) =>
  text
    .replace(/(\d) (?=%|Jahren?\b|km\b|[\p{L}µ]{1,3}\/|Punkten?\b)/gu, `$1${space}`)
    .replace(new RegExp(`(\\d\\.) (?=${months.join("|")})`, "g"), `$1${space}`)
    .replace(/\b(Frau|Herrn?|Stadium|ECOG) (?=[A-Z\d])/g, `$1${space}`);
