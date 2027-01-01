import { FictionalBadge } from "../components/Common.tsx";
import { ArrowRight, Pin } from "../components/Icons.tsx";
import { Layout } from "../components/Layout.tsx";
import { ageOf, examples } from "../examples.ts";
import { longDate, studies } from "../format.ts";
import catalog from "../generated/catalog.json";
import { Landscape } from "../illustrations/Landscape.tsx";
import { OrganPictogram } from "../illustrations/OrganPictogram.tsx";
import { OutcomeSymbol } from "../illustrations/Symbols.tsx";
import type { Result } from "../model.ts";
import { href, links } from "../site.ts";

export const HomePage = ({ results }: { results: Record<string, Result> }) => (
  <Layout page="home">
    <section className="hero">
      <Landscape />
      <div className="wrap">
        <h1>Welche Studie könnte passen?</h1>
        <p className="lead">
          Der Studienfinder vergleicht Angaben zur Gesundheit mit den Kriterien klinischer Studien in Deutschland und begründet jede
          Antwort. Hier an drei erfundenen Menschen und {catalog.trials}&nbsp;echten Studien.
        </p>
      </div>
    </section>

    <section className="examples" id="beispiele" aria-labelledby="beispiele-titel">
      <div className="wrap">
        <h2 id="beispiele-titel" className="visually-hidden">
          Die drei Beispiele
        </h2>
        <ul>
          {examples.map((example) => {
            const possible = results[example.slug]!.matches.filter((m) => m.section === "possible").length;
            return (
              <li key={example.slug} className="example-card">
                <div className="example-top">
                  <OrganPictogram topic={example.topic} />
                  <FictionalBadge />
                </div>
                <h3>
                  <a href={href(`${example.slug}/`)}>{example.disease}</a>
                </h3>
                <p className="example-person">
                  {example.name}, {ageOf(example)} Jahre
                  <span className="place">
                    <Pin /> {example.city}
                  </span>
                </p>
                <p>{example.teaser}</p>
                <p className="example-result">
                  {studies(possible)} möglicherweise passend
                  <ArrowRight />
                </p>
              </li>
            );
          })}
        </ul>
      </div>
    </section>

    <section className="wrap steps" aria-labelledby="ablauf">
      <h2 id="ablauf">Vom Registertext zur Begründung</h2>
      <ol>
        <li>
          <h3>Angaben</h3>
          <p>Diagnose, Befunde, Behandlungen und Laborwerte. Je mehr bekannt ist, desto weniger bleibt offen.</p>
        </li>
        <li>
          <h3>Abgleich</h3>
          <p>
            Jedes Kriterium wird einzeln geprüft, nach festen Regeln. Die Regeln stammen aus den Originaltexten des Registers, übersetzt von
            einer KI.
          </p>
        </li>
        <li>
          <h3>Antwort</h3>
          <ul className="outcomes">
            <li>
              <OutcomeSymbol outcome="met" /> Erfüllt, mit Begründung
            </li>
            <li>
              <OutcomeSymbol outcome="notMet" /> Nicht erfüllt, mit Begründung
            </li>
            <li>
              <OutcomeSymbol outcome="open" /> Offen: Es fehlt etwas, oder nur das Studienzentrum kann es klären
            </li>
          </ul>
        </li>
      </ol>
      <p>
        <a className="text-link" href={href("so-funktionierts/")}>
          So funktioniert es im Einzelnen <ArrowRight />
        </a>
      </p>
    </section>

    <section className="wrap truth" aria-labelledby="echt">
      <h2 id="echt">Was hier echt ist und was nicht</h2>
      <dl>
        <div>
          <dt>Echt</dt>
          <dd>
            Die {catalog.trials} Studien mit ihren {catalog.criteria} Kriterien und ihren Zentren, aus dem Register ClinicalTrials.gov vom{" "}
            {longDate(catalog.date)}. Gerechnet hat derselbe Code wie in der App.
          </dd>
        </div>
        <div>
          <dt>Erfunden</dt>
          <dd>Frau A., Frau B. und Herr C. mit allen ihren Angaben.</dd>
        </div>
        <div>
          <dt>Nicht möglich</dt>
          <dd>
            Eigene Angaben eingeben. Diese Seite zeigt nur, wie der Studienfinder arbeitet. Suchen Sie selbst eine Studie, sprechen Sie mit
            Ihrer Ärztin oder Ihrem Arzt.
          </dd>
        </div>
      </dl>
    </section>

    <section className="wrap about" aria-labelledby="app">
      <div>
        <h2 id="app">Die App dahinter</h2>
        <p>
          Der Studienfinder entsteht als App für das iPhone. Dort bleibt das Gesundheitsprofil auf dem Gerät: Die App lädt für alle denselben
          Katalog und vergleicht selbst. Sie ist noch in Entwicklung und nicht im App Store.
        </p>
        <p>
          Entwickelt von <a href={links.author}>Felix Eckert</a>. Der <a href={links.source}>Quellcode</a> ist öffentlich.
        </p>
      </div>
      <div lang="en">
        <h2>In English</h2>
        <p>
          Studienfinder compares a person’s health details with the criteria of clinical trials in Germany and gives a reason for every single
          criterion. This demo uses {catalog.trials} real trials and three invented patients. It is in German, like the app.
        </p>
      </div>
    </section>
  </Layout>
);
