import { createRoot, hydrateRoot } from "react-dom/client";
import { notFound, routes } from "./routes.tsx";
import { base } from "./site.ts";

const path = location.pathname.slice(base.length).replace(/index\.html$/, "");
const route = routes.find((r) => r.path === path || r.path === `${path}/`) ?? notFound;
const root = document.getElementById("app")!;
const page = await route.load();
if (root.firstElementChild) hydrateRoot(root, page);
else createRoot(root).render(page);
