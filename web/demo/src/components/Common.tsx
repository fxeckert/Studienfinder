import type { Example } from "../examples.ts";
import { ageOf } from "../examples.ts";
import catalog from "../generated/catalog.json";
import { shortDate, tidy } from "../format.ts";
import { Building } from "./Icons.tsx";

export const FictionalBadge = () => <span className="fictional">Fiktiv</span>;

/** Pflichthinweis, wie in der App vor jeder Ergebnisliste und in jeder Studie. */
export const MandatoryNotice = () => (
  <div className="notice">
    <Building />
    <p>
      <strong>Die Eignung prüft nur das Studienzentrum</strong>
      <span>Stand: {shortDate(catalog.date)} · Von KI aufbereitet, maßgeblich ist der Originaltext</span>
    </p>
  </div>
);

export const Facts = ({ example }: { example: Example }) => (
  <dl className="facts">
    <div>
      <dt>Alter und Wohnort</dt>
      <dd>{tidy(`${ageOf(example)} Jahre, ${example.city}`)}</dd>
    </div>
    {example.facts.map(([label, text]) => (
      <div key={label}>
        <dt>{label}</dt>
        <dd>{tidy(text)}</dd>
      </div>
    ))}
  </dl>
);
