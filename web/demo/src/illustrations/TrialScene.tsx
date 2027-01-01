//  Gezeichnet wie in ios/Studienfinder/DesignSystem/Illustrations; die Farben stehen in styles/tokens.css.
import type { Topic } from "../model.ts";
import { glyphs } from "./OrganPictogram.tsx";

export const TrialScene = ({ topic }: { topic: Topic }) => (
  <svg className="art trial-scene" viewBox="-421 0 1200 104" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
    <rect x="-421" width="1200" height="104" fill="var(--sky)" />
    <circle cx="300" cy="26" r="13" fill="var(--sun)" />
    <g opacity="var(--cloud-opacity)">
      <circle cx="58" cy="28" r="9" fill="var(--cloud)" />
      <circle cx="70" cy="23" r="12" fill="var(--cloud)" />
      <rect x="49" y="28" width="34" height="9" rx="4.5" fill="var(--cloud)" />
      <circle cx="248" cy="40" r="7" fill="var(--cloud)" />
      <circle cx="258" cy="36" r="9" fill="var(--cloud)" />
      <rect x="241" y="40" width="26" height="7" rx="3.5" fill="var(--cloud)" />
      <circle cx="446" cy="26" r="9" fill="var(--cloud)" />
      <circle cx="459" cy="20" r="12" fill="var(--cloud)" />
      <rect x="437" y="26" width="36" height="9" rx="4.5" fill="var(--cloud)" />
    </g>
    <path d="M-421 84C-330 66 -220 58 -140 72S-70 96 0 78C70 60 130 64 179 72S290 68 358 62S520 52 600 66S720 76 779 70V104H-421Z" fill="var(--hill-back)" />
    <path d="M-421 90C-320 80 -200 82 -120 92S-90 104 0 92C90 80 250 82 358 88S600 92 779 84V104H-421Z" fill="var(--hill-mid)" />
    <rect x="54" y="74" width="3" height="12" fill="var(--brown)" />
    <circle cx="55.5" cy="70" r="9" fill="var(--tree-a)" />
    <rect x="306" y="66" width="3" height="12" fill="var(--brown)" />
    <circle cx="307.5" cy="62" r="9" fill="var(--tree-b)" />
    <rect x="-62.5" y="74" width="3" height="12" fill="var(--brown)" />
    <circle cx="-61" cy="69" r="10" fill="var(--tree-b)" />
    <rect x="448.5" y="60" width="3" height="12" fill="var(--brown)" />
    <circle cx="450" cy="55" r="10" fill="var(--tree-a)" />
    <circle cx="179" cy="48" r="36" fill="var(--paper)" />
    <g transform="translate(143.9 12.9) scale(1.35)">{glyphs[topic]}</g>
  </svg>
);
