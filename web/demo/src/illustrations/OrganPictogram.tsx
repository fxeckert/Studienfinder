//  Gezeichnet wie in ios/Studienfinder/DesignSystem/Illustrations; die Farben stehen in styles/tokens.css.
import type { ReactNode } from "react";
import type { Topic } from "../model.ts";

const head = "M18 42V35C13 31 12 24 15 19C19 12 29 9 35 14C40 18 41 24 38 29L40 34H35V42";
const bean = "M18 14C11 14 9 24 12 30C14 35 20 36 22 32C23 29 20 27 20 24C20 21 23 19 22 16C21 14 20 14 18 14Z";
const eye = "M8 26C14 16 38 16 44 26C38 36 14 36 8 26Z";

export const glyphs: Record<Topic, ReactNode> = {
  lung: (
    <>
      <path d="M22 17C15 17 10 27 10 35C10 40 13 42 17 41L22.5 39.5C23.5 39 24 38 24 37V20C24 18 23 17 22 17Z" fill="var(--lung)" />
      <path d="M30 17C37 17 42 27 42 35C42 40 39 42 35 41L29.5 39.5C28.5 39 28 38 28 37V20C28 18 29 17 30 17Z" fill="var(--lung)" />
      <path d="M26 9V23M26 22L19 29M26 22L33 29" stroke="var(--stroke-on-light)" strokeWidth="2.8" />
    </>
  ),
  breast: (
    <>
      <circle cx="26" cy="10.5" r="6" fill="var(--teal)" />
      <path d="M26 19C31.5 19 36.4 19.6 39.8 21.2C42.6 22.5 44 25 44 28.2V46H8V28.2C8 25 9.4 22.5 12.2 21.2C15.6 19.6 20.5 19 26 19Z" fill="var(--teal)" />
      <circle cx="32.5" cy="31.5" r="5.5" stroke="var(--on-teal)" strokeWidth="2" strokeDasharray="3 2.2" strokeLinecap="butt" />
    </>
  ),
  blood: (
    <>
      <circle cx="20" cy="30" r="9" fill="var(--teal-light)" />
      <circle cx="32" cy="30" r="9" fill="var(--teal)" opacity="0.85" />
      <circle cx="26" cy="20" r="9" fill="var(--lung)" />
    </>
  ),
  nerves: (
    <>
      <path d={head} fill="var(--paper)" />
      <path d={head} stroke="var(--stroke-on-light)" strokeWidth="2" />
      <path d="M24 22L31 20L28 28Z" stroke="var(--teal)" strokeWidth="1.4" />
      <circle cx="24" cy="22" r="2.2" fill="var(--teal)" />
      <circle cx="31" cy="20" r="2.2" fill="var(--teal)" />
      <circle cx="28" cy="28" r="2.2" fill="var(--teal)" />
    </>
  ),
  heart: (
    <>
      <path d="M26 40C26 40 12 31 12 22A7 7 0 0 1 26 19A7 7 0 0 1 40 22C40 31 26 40 26 40Z" fill="var(--teal)" />
      <path d="M18 22A4 4 0 0 1 22 18" stroke="var(--paper)" strokeWidth="2" />
    </>
  ),
  digestion: (
    <>
      <path d="M20 12C20 20 14 22 14 30C14 38 22 42 30 40C38 38 40 30 34 26C30 23 30 18 32 12" stroke="var(--teal)" strokeWidth="4" />
      <circle cx="32" cy="12" r="2.5" fill="var(--teal-light)" />
    </>
  ),
  skin: (
    <>
      <path d="M10 20Q18 15 26 20T42 20M10 28Q18 23 26 28T42 28" stroke="var(--teal)" strokeWidth="2.6" />
      <path d="M10 36Q18 31 26 36T42 36" stroke="var(--teal-light)" strokeWidth="2.6" />
    </>
  ),
  kidneys: (
    <>
      <path d={bean} fill="var(--teal)" />
      <path transform="matrix(-1 0 0 1 52 0)" d={bean} fill="var(--teal)" />
      <path d="M22 32L26 40L30 32" stroke="var(--stroke)" strokeWidth="2" />
    </>
  ),
  bones: (
    <>
      <circle cx="15" cy="15" r="5" fill="var(--stroke-on-light)" />
      <circle cx="19" cy="11" r="5" fill="var(--stroke-on-light)" />
      <circle cx="37" cy="37" r="5" fill="var(--stroke-on-light)" />
      <circle cx="33" cy="41" r="5" fill="var(--stroke-on-light)" />
      <path d="M18 18L34 34" stroke="var(--stroke-on-light)" strokeWidth="8" />
      <circle cx="15" cy="15" r="3" fill="var(--paper)" />
      <circle cx="19" cy="11" r="3" fill="var(--paper)" />
      <circle cx="37" cy="37" r="3" fill="var(--paper)" />
      <circle cx="33" cy="41" r="3" fill="var(--paper)" />
      <path d="M18 18L34 34" stroke="var(--paper)" strokeWidth="4" />
    </>
  ),
  senses: (
    <>
      <path d={eye} fill="var(--paper)" />
      <path d={eye} stroke="var(--stroke-on-light)" strokeWidth="2" />
      <circle cx="26" cy="26" r="6" fill="var(--teal)" />
      <circle cx="26" cy="26" r="2.5" fill="var(--ink-on-light)" />
    </>
  ),
  general: (
    <>
      <circle cx="26" cy="26" r="16" fill="var(--paper)" />
      <circle cx="26" cy="26" r="16" stroke="var(--stroke-on-light)" strokeWidth="2" />
      <path d="M26 12L30 26L26 40L22 26Z" fill="var(--teal)" />
      <circle cx="26" cy="26" r="2.5" fill="var(--sun)" />
    </>
  ),
};

export const OrganPictogram = ({ topic }: { topic: Topic }) => (
  <svg className="art pictogram" viewBox="0 0 52 52" width="52" height="52" aria-hidden="true">
    <rect width="52" height="52" rx="14" fill="var(--picto-tile)" />
    {glyphs[topic]}
  </svg>
);
