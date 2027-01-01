import react from "@vitejs/plugin-react";
import { defineConfig } from "vite";

export default defineConfig({
  base: "/Studienfinder/",
  plugins: [react()],
  build: {
    target: ["chrome111", "firefox114", "safari16.4"],
    manifest: true,
    // Die Datei-Prüfsumme im Namen macht jede Fassung eindeutig; als Text eingebettet wird nichts (Inhaltsrichtlinie).
    assetsInlineLimit: 0,
    modulePreload: { polyfill: false },
  },
  server: { port: 4179, strictPort: true },
  preview: { port: 4179, strictPort: true },
});
