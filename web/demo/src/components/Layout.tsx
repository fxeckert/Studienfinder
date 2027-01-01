import type { ReactNode } from "react";
import catalog from "../generated/catalog.json";
import { longDate } from "../format.ts";
import { AppLogo } from "../illustrations/AppLogo.tsx";
import { href, links } from "../site.ts";

export const Layout = ({ page, children }: { page: "home" | "example" | "text"; children: ReactNode }) => (
  <div className={`page page-${page}`}>
    <a className="skip" href="#inhalt">
      Zum Inhalt springen
    </a>
    <header className="site-header">
      <div className="wrap">
        <a className="brand" href={href("")}>
          <AppLogo />
          Studienfinder
        </a>
        <nav aria-label="Hauptmenü">
          <a href={href("#beispiele")}>Beispiele</a>
          <a href={href("so-funktionierts/")}>So funktioniert es</a>
        </nav>
      </div>
    </header>
    <main id="inhalt" tabIndex={-1}>
      {children}
    </main>
    <footer className="site-footer">
      <div className="wrap">
        <p className="safety">Kein Medizinprodukt, keine ärztliche Beratung. Im Notfall: 112.</p>
        <p>
          Studiendaten: ClinicalTrials.gov, U.S. National Library of Medicine, Stand {longDate(catalog.date)}. Auswahl, deutsche
          Kurzfassungen und Regeln sind eine eigene Bearbeitung. Die National Library of Medicine ist dafür nicht verantwortlich und
          befürwortet diese Seite nicht.
        </p>
        <nav aria-label="Weitere Seiten">
          <a href={href("datenschutz/")}>Datenschutz</a>
          <a href={links.imprint}>Impressum</a>
          <a href={links.source}>Quellcode</a>
          <a href={links.author}>Felix Eckert</a>
        </nav>
      </div>
    </footer>
  </div>
);
