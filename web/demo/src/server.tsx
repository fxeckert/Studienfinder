//  Nur für tools/prerender.ts: macht aus jeder Seite fertiges HTML.
import { renderToStaticMarkup, renderToString } from "react-dom/server";
import type { Route } from "./routes.tsx";

export { notFound, routes } from "./routes.tsx";
export const render = async (route: Route) => (route.interactive ? renderToString : renderToStaticMarkup)(await route.load());
