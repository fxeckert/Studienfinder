//  Gezeichnet wie in ios/Studienfinder/DesignSystem/Illustrations; die Farben stehen in styles/tokens.css.
import type { ReactNode } from "react";
import type { Outcome, Section } from "../model.ts";

const sheet = (
  <>
    <rect x="10" y="8" width="16" height="21" rx="3" fill="var(--tile)" />
    <path d="M13 8H23A3 3 0 0 1 26 11V26A3 3 0 0 1 23 29H13A3 3 0 0 1 10 26V11A3 3 0 0 1 13 8Z" stroke="var(--stroke)" strokeWidth="2.2" />
    <path d="M14 14H22M14 18.5H19" stroke="var(--stroke)" strokeWidth="2.2" />
  </>
);

const sections: Record<Section, ReactNode> = {
  possible: (
    <>
      {sheet}
      <circle cx="25" cy="24" r="6" fill="var(--card)" />
      <circle cx="25" cy="24" r="6" stroke="var(--stroke-ink)" strokeWidth="2.6" />
      <path d="M29.5 28.5L32.5 31.5" stroke="var(--stroke-ink)" strokeWidth="3.2" />
    </>
  ),
  unlikely: (
    <>
      {sheet}
      <circle cx="26" cy="26" r="7" fill="var(--card)" />
      <circle cx="26" cy="26" r="7" stroke="var(--stroke-ink)" strokeWidth="2.6" />
      <path d="M22.5 26H29.5" stroke="var(--stroke-ink)" strokeWidth="2.6" />
    </>
  ),
  otherArea: (
    <>
      <path d="M8 12L15 9.5L23 12L31 9.5V27L23 29.5L15 27L8 29.5Z" fill="var(--tile)" />
      <path d="M8 12L15 9.5L23 12L31 9.5V27L23 29.5L15 27L8 29.5Z" stroke="var(--stroke)" strokeWidth="2.2" />
      <path d="M15 9.5V27M23 12V29.5" stroke="var(--stroke)" strokeWidth="2.2" />
      <circle cx="27" cy="18" r="2.8" fill="var(--stroke-ink)" />
    </>
  ),
};

export const SectionSymbol = ({ section }: { section: Section }) => (
  <svg className="art" viewBox="0 0 40 40" width="40" height="40" aria-hidden="true">
    <circle cx="20" cy="20" r="19.5" fill="var(--card)" />
    <circle cx="20" cy="20" r="19.5" stroke="var(--border)" strokeWidth="1" />
    {sections[section]}
  </svg>
);

const outcomes: Record<Outcome, ReactNode> = {
  open: (
    <>
      <path d="M15.3 15.4C15.3 14.4 16.1 13.8 17 13.8C17.9 13.8 18.7 14.4 18.7 15.3C18.7 16.4 17 16.6 17 17.9" stroke="var(--ink)" strokeWidth="1.8" />
      <circle cx="17" cy="19.9" r="1.05" fill="var(--ink)" />
    </>
  ),
  met: (
    <>
      <path d="M14.6 17.2L16.3 18.9L19.4 15.3" stroke="var(--ink)" strokeWidth="2" />
    </>
  ),
  notMet: (
    <>
      <path d="M14.5 17H19.5" stroke="var(--ink)" strokeWidth="2" />
    </>
  ),
};

export const OutcomeSymbol = ({ outcome }: { outcome: Outcome }) => (
  <svg className="art" viewBox="0 0 24 24" width="28" height="28" aria-hidden="true">
    <rect x="3" y="2" width="13" height="17" rx="2" fill="var(--card)" />
    <path d="M5 2H14A2 2 0 0 1 16 4V17A2 2 0 0 1 14 19H5A2 2 0 0 1 3 17V4A2 2 0 0 1 5 2Z" stroke="var(--stroke)" strokeWidth="1.9" />
    <path d="M6 7H13M6 10.5H10.5" stroke="var(--stroke)" strokeWidth="1.9" />
    <circle cx="17" cy="17" r="5.5" fill="var(--card)" />
    <circle cx="17" cy="17" r="5.5" stroke="var(--ink)" strokeWidth="1.9" />
    {outcomes[outcome]}
  </svg>
);
