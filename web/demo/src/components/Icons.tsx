//  Kleine Linienzeichen. Sie sind Beiwerk: Der Text daneben sagt dasselbe.
import type { ReactNode } from "react";

const Icon = ({ children, size = 20 }: { children: ReactNode; size?: number }) => (
  <svg className="art icon" viewBox="0 0 20 20" width={size} height={size} stroke="currentColor" strokeWidth="1.8" aria-hidden="true">
    {children}
  </svg>
);

export const Pin = () => (
  <Icon size={16}>
    <path d="M10 18S4 12.4 4 8a6 6 0 0 1 12 0c0 4.4-6 10-6 10Z" fill="currentColor" stroke="none" />
    <circle cx="10" cy="8" r="2.2" fill="var(--card)" stroke="none" />
  </Icon>
);
export const ArrowRight = () => (
  <Icon>
    <path d="M4 10h12M11 5l5 5-5 5" />
  </Icon>
);
export const ArrowLeft = () => (
  <Icon>
    <path d="M16 10H4M9 5l-5 5 5 5" />
  </Icon>
);
export const Chevron = () => (
  <Icon>
    <path d="M5 7.5l5 5 5-5" />
  </Icon>
);
export const External = () => (
  <Icon size={16}>
    <path d="M8 5H4.5v10.5H15V12M11.5 4H16v4.5M16 4l-7 7" />
  </Icon>
);
export const Building = () => (
  <svg className="art notice-icon" viewBox="0 0 36 36" width="36" height="36" aria-hidden="true">
    <circle cx="18" cy="18" r="18" fill="var(--sun)" />
    <path d="M10 27V11.5A1.5 1.5 0 0 1 11.5 10h8a1.5 1.5 0 0 1 1.5 1.5V27Zm12.5 0V16H25a1.5 1.5 0 0 1 1.5 1.5V27Z" fill="var(--on-sun)" />
    <path d="M13 14h1.5M16.5 14H18M13 17.5h1.5M16.5 17.5H18M13 21h1.5M16.5 21H18" stroke="var(--sun)" strokeWidth="1.8" />
  </svg>
);
