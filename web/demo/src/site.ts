//  Adressen an einer Stelle. Beim Veröffentlichen setzt der Workflow SITE_ORIGIN, falls die Seite einmal umzieht.

export const base = "/Studienfinder/";
export const href = (path: string) => base + path;

export const links = {
  source: "https://github.com/fxeckert/Studienfinder",
  author: "https://fxeckert.github.io/",
  imprint: "https://fxeckert.github.io/imprint",
  register: "https://clinicaltrials.gov/",
  email: "contact@felixeckert.com",
};
