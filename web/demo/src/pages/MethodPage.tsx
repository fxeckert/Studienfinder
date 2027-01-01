import { Layout } from "../components/Layout.tsx";
import { Recalculate } from "../components/Recalculate.tsx";
import { criteria, longDate } from "../format.ts";
import catalog from "../generated/catalog.json";
import { Conversation } from "../illustrations/Landscape.tsx";
import { SectionSymbol } from "../illustrations/Symbols.tsx";
import { sectionTexts } from "../components/TrialList.tsx";
import { links } from "../site.ts";

export const MethodPage = ({ digests }: { digests: Record<string, string> }) => (
  <Layout page="text">
    <div className="wrap prose">
      <Conversation />
      <h1>So funktioniert der Studienfinder</h1>
      <p className="lead">
        Vom englischen Registertext bis zur Antwort sind es vier Schritte. Eine KI ist nur an einem davon beteiligt, und die Angaben eines
        Menschen sieht sie nie.
      </p>

      <ol className="method">
        <li>
          <h2>Studien auswählen</h2>
          <p>
            Infrage kommen Studien, die Teilnehmende suchen und mindestens ein Studienzentrum in Deutschland haben. Sie stammen aus dem
            öffentlichen Register ClinicalTrials.gov. Für diese Demo sind es {catalog.trials}, Stand {longDate(catalog.date)}.
          </p>
        </li>
        <li>
          <h2>Kriterien in Regeln übersetzen</h2>
          <p>
            Wer teilnehmen darf, steht im Register als Fließtext, auf Englisch. Ein KI-Sprachmodell macht daraus einmal für alle prüfbare
            Regeln und deutsche Kurzfassungen. Der Originaltext steht bei jedem Kriterium dabei und ist maßgeblich.
          </p>
        </li>
        <li>
          <h2>Regeln mit den Angaben vergleichen</h2>
          <p>
            Das übernimmt fest programmierter Code, ohne KI. In der App läuft er auf dem iPhone, und das Gesundheitsprofil verlässt das Gerät
            nicht.
          </p>
        </li>
        <li>
          <h2>Offenes offen lassen</h2>
          <p>
            Fehlt eine Angabe oder lässt sich ein Kriterium nicht automatisch prüfen, bleibt es offen. Bei Grunderkrankung und Vortherapien
            gilt das vorerst auch für ein „nicht erfüllt“, denn diese Regeln enthalten häufiger Fehler und sind noch nicht fachlich geprüft.
            Passt die Grunderkrankung nicht, steht die Studie trotzdem unter „Wahrscheinlich nicht passend“, mit Grund.
          </p>
        </li>
      </ol>

      <h2>Die drei Abschnitte</h2>
      <dl className="sections">
        {(["possible", "unlikely", "otherArea"] as const).map((section) => (
          <div key={section}>
            <dt>
              <SectionSymbol section={section} /> {sectionTexts[section].title}
            </dt>
            <dd>{sectionTexts[section].text}</dd>
          </div>
        ))}
      </dl>
      <p>
        „Passend“ ohne Einschränkung sagt der Studienfinder nie. Ob jemand teilnehmen kann, prüft nur das Studienzentrum. Innerhalb der
        Abschnitte zählt allein die Entfernung, die Reihenfolge ist keine Empfehlung.
      </p>

      <h2 id="nachrechnen">Selbst nachrechnen</h2>
      <p>
        Die Ergebnisse dieser Demo sind vorab berechnet, mit demselben Swift-Code wie in der App. Ihr Browser kann die Rechnung wiederholen
        und mit dieser Seite vergleichen. Dafür lädt er rund 3 MB. Alter und Fristen gelten immer für den 1. Januar 2027, damit die
        erfundenen Laborwerte nicht veralten.
      </p>
      <Recalculate digests={digests} />

      <h2>Wie gut die Regeln sind</h2>
      <p>
        In einer ersten Prüfung wurden alle 394 Kriterien aus 25 Studien einzeln bewertet. 81,5 % waren korrekt. 14,7 % waren ungenau und
        lassen schlimmstenfalls etwas offen, das sich hätte klären lassen. 2,0 % hatten einen schweren Fehler: Sie hätten jemandem eine
        sichere Antwort gegeben, und sie wäre falsch gewesen.
      </p>
      <p>
        Geprüft haben dabei ebenfalls KI-Systeme. Eine zweite, unabhängige Bewertung von 8&nbsp;Studien stimmte in 89,5 % der Urteile überein
        (Cohens κ = 0,65). Die Prüfung durch Ärztinnen und Ärzte steht noch aus. Der{" "}
        <a href={`${links.source}/blob/main/docs/stufe-1-bericht.md`}>Bericht dazu</a> ist öffentlich.
      </p>

      <h2>Welche Studien hier fehlen</h2>
      <p>
        Der Testkatalog umfasst {catalog.trials + catalog.excluded.length} Studien. Diese {catalog.excluded.length} zeigt die Demo nicht:
      </p>
      <ul className="excluded">
        {catalog.excluded.map((trial) => (
          <li key={trial.id}>
            <strong lang="en">{trial.title}</strong>
            <span>
              {trial.id}. {trial.reason}
            </span>
          </li>
        ))}
      </ul>

      <h2>Quelle und Änderungen</h2>
      <p>
        Die Studiendaten stammen von <a href={links.register}>ClinicalTrials.gov</a> (U.S. National Library of Medicine), abgerufen am{" "}
        {longDate(catalog.date)}. Geändert wurde:
      </p>
      <ul>
        <li>Auswahl: Gezeigt werden nur ausgewählte Studien und nur ihre Zentren in Deutschland.</li>
        <li>Mit KI aufbereitet: {criteria(catalog.criteria)} als prüfbare Regeln und deutsche Kurzfassungen. Sie können Fehler enthalten.</li>
        <li>Berechnet: die Entfernung zwischen Wohnort und Studienzentrum, als Luftlinie.</li>
        <li>Weggelassen: Namen, Telefonnummern und E-Mail-Adressen von Kontaktpersonen. Sie stehen im Register.</li>
        <li>Unverändert: Titel, Kurzbeschreibung und Kriterientext auf Englisch.</li>
      </ul>
      <p>
        ClinicalTrials.gov ist für diese Aufbereitung nicht verantwortlich. Die National Library of Medicine befürwortet weder diese Seite
        noch die App.
      </p>
    </div>
  </Layout>
);
