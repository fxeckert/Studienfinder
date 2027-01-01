import { Layout } from "../components/Layout.tsx";
import { href } from "../site.ts";

export const NotFoundPage = () => (
  <Layout page="text">
    <div className="wrap prose">
      <h1>Diese Seite gibt es nicht</h1>
      <p className="lead">Vielleicht ist die Adresse nicht ganz richtig, oder die Seite ist umgezogen.</p>
      <p>
        <a href={href("")}>Zur Startseite mit den drei Beispielen</a>
      </p>
    </div>
  </Layout>
);
