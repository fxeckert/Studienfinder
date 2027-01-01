//  Ergebnis eines Beispiels. Breite Fenster zeigen Liste und Studie nebeneinander, schmale eine nach der anderen.
//  Welche Studie offen ist, steht nur im Verlauf des Browsers (history.state), nie in der Adresse.
import { useEffect, useRef, useState } from "react";
import { flushSync } from "react-dom";
import { Facts, FictionalBadge, MandatoryNotice } from "../components/Common.tsx";
import { ArrowLeft, Chevron } from "../components/Icons.tsx";
import { Layout } from "../components/Layout.tsx";
import { TrialDetail } from "../components/TrialDetail.tsx";
import { TrialList } from "../components/TrialList.tsx";
import { ageOf, examples, type Example } from "../examples.ts";
import { OrganPictogram } from "../illustrations/OrganPictogram.tsx";
import { tidy } from "../format.ts";
import type { Result, Trial } from "../model.ts";
import { href } from "../site.ts";

interface ViewState {
  trial?: string;
  /** Wo die Liste stand, bevor die Studie geöffnet wurde. */
  listScroll?: number;
}

const sideBySide = () => matchMedia("(min-width: 62em)").matches;
const readState = (): ViewState => (history.state as ViewState | null) ?? {};

export function ExamplePage({ example, result, trials }: { example: Example; result: Result; trials: Record<string, Trial> }) {
  const [open, setOpen] = useState<string | null>(null);
  const heading = useRef<HTMLHeadingElement>(null);
  const byId = (id: string | null) => result.matches.find((m) => m.id === id);
  const first = result.matches.find((m) => m.section === "possible") ?? result.matches[0]!;
  const match = byId(open) ?? first;

  useEffect(() => {
    const show = () => {
      const { trial = null, listScroll } = readState();
      flushSync(() => setOpen(trial));
      if (sideBySide()) return;
      // Erst nach dem eigenen Scrollen des Browsers, sonst überschreibt er die Stelle.
      requestAnimationFrame(() => scrollTo(0, trial ? 0 : (listScroll ?? 0)));
    };
    if (byId(readState().trial ?? null)) show();
    addEventListener("popstate", show);
    return () => removeEventListener("popstate", show);
  }, []);

  function select(id: string) {
    const state = readState();
    if (state.trial) history.replaceState({ trial: id }, "");
    else {
      history.replaceState({ listScroll: scrollY } satisfies ViewState, "");
      history.pushState({ trial: id } satisfies ViewState, "");
    }
    flushSync(() => setOpen(id));
    if (sideBySide()) heading.current?.closest("article")?.scrollIntoView({ block: "nearest" });
    else {
      scrollTo(0, 0);
      heading.current?.focus({ preventScroll: true });
    }
  }

  function backToList() {
    const id = open;
    addEventListener("popstate", () => document.querySelector<HTMLElement>(`[data-trial="${id}"] button`)?.focus({ preventScroll: true }), { once: true });
    history.back();
  }

  return (
    <Layout page="example">
      <div className="wrap" data-view={open ? "detail" : "list"}>
        <div className="person">
          <OrganPictogram topic={example.topic} />
          <div className="person-head">
            <p>
              <FictionalBadge /> Keine echten Patientendaten
            </p>
            <h1>{tidy(`${example.name}, ${ageOf(example)} Jahre`)}, {example.disease}</h1>
          </div>
          <div className="person-facts">
            <Facts example={example} />
            <details className="plain">
              <summary>
                Alle Angaben von {example.name}
                <Chevron />
              </summary>
              <Facts example={example} />
            </details>
          </div>
        </div>

        <MandatoryNotice />
        <noscript>
          <p className="noscript">Ohne JavaScript lassen sich die Studien in der Liste nicht öffnen.</p>
        </noscript>
        <div className="result">
          <div className="list">
            <p className="order">Nach Entfernung sortiert. Die Reihenfolge ist keine Empfehlung.</p>
            <TrialList matches={result.matches} trials={trials} selected={match.id} onSelect={select} />
          </div>
          <div className="detail-column">
            <button type="button" className="back" onClick={backToList}>
              <ArrowLeft /> Alle Studien für {example.name}
            </button>
            <TrialDetail key={match.id} example={example} match={match} trial={trials[match.id]!} heading={heading} />
          </div>
        </div>

        <nav className="others" aria-labelledby="andere">
          <h2 id="andere">Andere Beispiele</h2>
          <ul>
            {examples
              .filter((e) => e.slug !== example.slug)
              .map((e) => (
                <li key={e.slug}>
                  <a href={href(`${e.slug}/`)}>
                    <OrganPictogram topic={e.topic} />
                    <span>
                      <strong>{e.disease}</strong> {e.name}, {ageOf(e)} Jahre
                    </span>
                  </a>
                </li>
              ))}
          </ul>
        </nav>
      </div>
    </Layout>
  );
}
