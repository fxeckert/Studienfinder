import type { ReactNode } from "react";
import { criteria, distance } from "../format.ts";
import { OrganPictogram } from "../illustrations/OrganPictogram.tsx";
import { SectionSymbol } from "../illustrations/Symbols.tsx";
import type { Match, Section, Trial } from "../model.ts";
import { Chevron, Pin } from "./Icons.tsx";

export const sectionTexts: Record<Section, { title: string; text: string }> = {
  possible: {
    title: "Möglicherweise passend",
    text: "Alle Kriterien sind laut den Angaben erfüllt oder noch offen.",
  },
  unlikely: {
    title: "Wahrscheinlich nicht passend",
    text: "Die Erkrankung oder mindestens ein Kriterium passt laut den Angaben nicht. Der Grund steht dabei.",
  },
  otherArea: {
    title: "Anderer Krankheitsbereich",
    text: "Diese Studien suchen Menschen mit einer ganz anderen Erkrankung.",
  },
};

interface Props {
  matches: Match[];
  trials: Record<string, Trial>;
  selected: string;
  onSelect: (id: string) => void;
}

export const TrialList = (props: Props) => (
  <>
    {(["possible", "unlikely"] as const).map((section) => (
      <ListSection key={section} section={section} {...props} />
    ))}
    <ListSection section="otherArea" collapsed {...props} />
  </>
);

const ListSection = ({ section, collapsed, matches, ...rest }: Props & { section: Section; collapsed?: boolean }) => {
  const own = matches.filter((m) => m.section === section);
  const { title, text } = sectionTexts[section];
  const heading = (
    <>
      <SectionSymbol section={section} />
      <h2 id={`abschnitt-${section}`}>{title}</h2>
      <span className="count" aria-label={own.length === 1 ? "1 Studie" : `${own.length} Studien`}>
        {own.length}
      </span>
    </>
  );
  const body: ReactNode = (
    <>
      <p className="section-text">{text}</p>
      <ul className="trial-cards">
        {own.map((match) => (
          <TrialCard key={match.id} match={match} {...rest} />
        ))}
      </ul>
    </>
  );
  return (
    <section className="list-section" aria-labelledby={`abschnitt-${section}`}>
      {collapsed ? (
        <details>
          <summary className="section-head">
            {heading}
            <Chevron />
          </summary>
          {body}
        </details>
      ) : (
        <>
          <div className="section-head">{heading}</div>
          {body}
        </>
      )}
    </section>
  );
};

const TrialCard = ({ match, trials, selected, onSelect }: Omit<Props, "matches"> & { match: Match }) => {
  const trial = trials[match.id]!;
  const open = match.criteria.filter((c) => c.outcome === "open").length;
  return (
    <li className="trial-card" data-trial={match.id} data-selected={selected === match.id || undefined}>
      <OrganPictogram topic={trial.topic} />
      <h3 lang="en">
        <button type="button" onClick={() => onSelect(match.id)} aria-current={selected === match.id || undefined}>
          {trial.title}
        </button>
      </h3>
      <p className="trial-meta">{[trial.acronym, match.id, trial.phase].filter(Boolean).join("\u00a0· ")}</p>
      {match.reason && <p className="trial-reason">{match.reason}</p>}
      <p className="trial-facts">
        {match.section === "possible" && <span>{criteria(open)} offen</span>}
        <Place match={match} />
      </p>
    </li>
  );
};

export const Place = ({ match }: { match: Match }) =>
  match.city && (
    <span className="place">
      <Pin /> {match.city}
      {match.km !== null && ` · ${distance(match.km)}`}
    </span>
  );
