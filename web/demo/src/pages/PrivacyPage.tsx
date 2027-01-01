import { Layout } from "../components/Layout.tsx";
import { links } from "../site.ts";

export const PrivacyPage = () => (
  <Layout page="text">
    <div className="wrap prose">
      <h1>Datenschutz</h1>
      <p className="lead">
        Diese Seite setzt keine Cookies, speichert nichts in Ihrem Browser, zählt keine Besuche und lädt nichts von fremden Servern. Eigene
        Gesundheitsangaben können Sie hier nicht eingeben.
      </p>

      <h2>Aufruf der Seite</h2>
      <p>
        Die Seite liegt bei GitHub Pages, einem Dienst der GitHub, Inc., 88 Colin P. Kelly Jr. Street, San Francisco, CA 94107, USA. Um Ihnen
        eine Seite zu schicken, muss GitHub die IP&#8209;Adresse Ihres Geräts verarbeiten. Nach Angaben von GitHub wird sie außerdem{" "}
        <a href="https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages#data-collection">
          aus Sicherheitsgründen gespeichert
        </a>
        . Mehr dazu steht in der{" "}
        <a href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">Datenschutzerklärung von GitHub</a>.
        Rechtsgrundlage ist das berechtigte Interesse, die Seite anzubieten (Art. 6 Abs. 1 Buchst.&nbsp;f&nbsp;DSGVO).
      </p>
      <p>
        GitHub sieht dabei auch, welche Seite Sie öffnen, zum Beispiel das Beispiel zu Lungenkrebs. Welche Studie Sie dort ansehen, bleibt in
        Ihrem Browser.
      </p>

      <h2>Nachrechnen im Browser</h2>
      <p>
        Auf der Seite „So funktioniert es“ kann Ihr Browser die Beispiele selbst berechnen. Dafür lädt er weitere Dateien von derselben
        Adresse. Das Ergebnis wird nirgendwohin geschickt.
      </p>

      <h2>Links zum Register</h2>
      <p>
        Links zu den Studien führen zu ClinicalTrials.gov, einem Dienst der U.S. National Library of Medicine. Dort gelten deren Regeln. Ihr
        Browser teilt dem Register nicht mit, von welcher Seite Sie kommen.
      </p>

      <h2>E-Mail und Ihre Rechte</h2>
      <p>
        Wenn Sie eine E-Mail schreiben, werden Nachricht und Adresse nur für die Antwort verwendet. Sie können Auskunft über Ihre Daten
        verlangen, sie berichtigen oder löschen lassen, der Verarbeitung widersprechen und sich bei einer Datenschutzbehörde beschweren.
      </p>
      <p>
        Verantwortlich ist Felix Eckert, <a href={`mailto:${links.email}`}>{links.email}</a>. Weitere Angaben stehen im{" "}
        <a href={links.imprint}>Impressum</a>.
      </p>
    </div>
  </Layout>
);
