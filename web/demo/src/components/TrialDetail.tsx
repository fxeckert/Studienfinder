import type { Ref } from "react";
import type { Example } from "../examples.ts";
import { distance, longDate, tidy } from "../format.ts";
import { OutcomeSymbol, SectionSymbol } from "../illustrations/Symbols.tsx";
import { TrialScene } from "../illustrations/TrialScene.tsx";
import type { CriterionMatch, CriterionText, Match, Outcome, Trial } from "../model.ts";
import { MandatoryNotice } from "./Common.tsx";
import { Chevron, External } from "./Icons.tsx";
import { Place, sectionTexts } from "./TrialList.tsx";

const groups: { title: string; text: string; has: (c: CriterionMatch) => boolean }[] = [
  {
    title: "Nicht erfüllt",
    text: "Nach den Angaben spricht das gegen eine Teilnahme.",
    has: (c) => c.outcome === "notMet",
  },
  {
    title: "Angabe fehlt",
    text: "Mit dieser Angabe ließe sich das Kriterium prüfen.",
    has: (c) => c.open === "information",
  },
  {
    title: "Klärt das Studienzentrum",
    text: "Das lässt sich nicht automatisch prüfen.",
    has: (c) => c.open === "centre",
  },
  {
    title: "Erfüllt",
    text: "Nach den Angaben spricht hier nichts gegen eine Teilnahme.",
    has: (c) => c.outcome === "met",
  },
];

interface Props {
  example: Example;
  match: Match;
  trial: Trial;
  heading: Ref<HTMLHeadingElement>;
}

export const TrialDetail = ({ example, match, trial, heading }: Props) => {
  const count = (outcome: Outcome) => match.criteria.filter((c) => c.outcome === outcome).length;
  return (
    <article className="detail" aria-labelledby="studie">
      <TrialScene topic={trial.topic} />
      <h2 id="studie" lang="en" ref={heading} tabIndex={-1}>
        {trial.title}
      </h2>
      <p className="trial-meta">{[trial.acronym, match.id, trial.phase, trial.kind].filter(Boolean).join("\u00a0· ")}</p>
      <p className="detail-facts">
        <span className="status">
          <SectionSymbol section={match.section} /> {sectionTexts[match.section].title}
        </span>
        <Place match={match} />
      </p>
      <p className="why">
        {match.reason ??
          (match.section === "possible"
            ? `Laut den Angaben von ${example.name} sind alle Kriterien erfüllt oder noch offen.`
            : sectionTexts.otherArea.text.replace("Diese Studien suchen", "Diese Studie sucht"))}
      </p>
      <MandatoryNotice />

      <h3>Kriterien nach den Angaben von {example.name}</h3>
      <ul className="tiles">
        <Tile outcome="open" count={count("open")} label="offen" />
        <Tile outcome="met" count={count("met")} label="erfüllt" />
        <Tile outcome="notMet" count={count("notMet")} label="nicht erfüllt" />
      </ul>
      {match.cohort && (
        <p className="cohort">
          Die Studie hat Teilgruppen. Ausgewertet ist Teilgruppe {match.cohort}, denn dort sind die wenigsten Kriterien nicht erfüllt.
        </p>
      )}
      {groups.map(({ title, text, has }) => {
        const own = match.criteria.filter(has);
        return (
          own.length > 0 && (
            <section key={title} className="criteria">
              <h4>
                {title} <span className="count">{own.length}</span>
              </h4>
              <p className="section-text">{text}</p>
              <ul>
                {own.map((c) => (
                  <Criterion key={c.id} criterion={c} text={trial.criteria[c.id]!} />
                ))}
              </ul>
            </section>
          )
        );
      })}

      <h3>Studienzentren in Deutschland</h3>
      <Sites match={match} trial={trial} />

      <h3>Angaben im Register</h3>
      <dl className="facts register">
        {trial.sponsor && (
          <div>
            <dt>Auftraggeber</dt>
            <dd lang="en">{trial.sponsor}</dd>
          </div>
        )}
        <div>
          <dt>Zuletzt geändert</dt>
          <dd>{longDate(trial.updated)}</dd>
        </div>
      </dl>
      {trial.description && (
        <details className="plain">
          <summary>
            Kurzbeschreibung auf Englisch
            <Chevron />
          </summary>
          <p className="original" lang="en">
            {trial.description}
          </p>
        </details>
      )}
      <p>
        <a className="text-link" href={`https://clinicaltrials.gov/study/${trial.id}`} rel="noreferrer">
          {trial.id} bei ClinicalTrials.gov, auf Englisch <External />
        </a>
      </p>
    </article>
  );
};

const Tile = ({ outcome, count, label }: { outcome: Outcome; count: number; label: string }) => (
  <li>
    <OutcomeSymbol outcome={outcome} />
    <strong>{count}</strong> <span>{label}</span>
  </li>
);

const kindOf = ({ exclusion }: CriterionText, outcome: Outcome) =>
  !exclusion ? "Voraussetzung" : `Ausschlussgrund${{ met: ", liegt nicht vor", notMet: ", liegt vor", open: "" }[outcome]}`;

const Criterion = ({ criterion, text }: { criterion: CriterionMatch; text: CriterionText }) => {
  const heading = (
    <>
      <span className="criterion-kind">{kindOf(text, criterion.outcome)}</span>
      <span className="criterion-title">{text.summary}</span>
      <span className="criterion-reason">{tidy(criterion.reason)}</span>
    </>
  );
  if (!text.original && !criterion.details.length) return <li className="criterion criterion-flat">{heading}</li>;
  return (
    <li className="criterion">
      <details>
        <summary>
          {heading}
          <Chevron />
        </summary>
        {criterion.details.length > 0 && (
          <>
            <h5>Einzeln geprüft</h5>
            <ul className="conditions">
              {criterion.details.map((d, i) => (
                <li key={i}>
                  {d.name && <span lang="en">{d.name}</span>}
                  {tidy(d.text)}
                </li>
              ))}
            </ul>
          </>
        )}
        {text.original && (
          <>
            <h5>Originaltext</h5>
            <blockquote className="original" lang="en">
              {text.original}
            </blockquote>
          </>
        )}
      </details>
    </li>
  );
};

const shownSites = 5;

const Sites = ({ match, trial }: { match: Match; trial: Trial }) => {
  const sites = trial.sites
    .map((site, i) => ({ ...site, km: match.sitesKm[i] ?? null }))
    .sort((a, b) => Number(b.recruiting) - Number(a.recruiting) || (a.km ?? Infinity) - (b.km ?? Infinity));
  const list = (items: typeof sites) => (
    <ul className="sites">
      {items.map((site, i) => (
        <li key={i}>
          <strong lang="en">{site.name}</strong>
          <span>
            {site.city}
            {site.km !== null && ` · ${distance(site.km)}`}
          </span>
          {!site.recruiting && <span className="site-status">{site.status}</span>}
        </li>
      ))}
    </ul>
  );
  return (
    <>
      {list(sites.slice(0, shownSites))}
      {sites.length > shownSites && (
        <details className="plain">
          <summary>
            {sites.length - shownSites === 1 ? "1 weiteres Zentrum" : `${sites.length - shownSites} weitere Zentren`}
            <Chevron />
          </summary>
          {list(sites.slice(shownSites))}
        </details>
      )}
    </>
  );
};
