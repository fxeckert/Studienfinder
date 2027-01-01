//  Startbild der App (StartLandscape.swift), zu den Seiten und nach unten verlängert. Die App-Szene liegt bei x = 0 bis 358, y = 0 bis 318.

const Tree = ({ x, y, r, color }: { x: number; y: number; r: number; color: "a" | "b" }) => (
  <>
    <rect x={x - r / 6} y={y} width={r / 3} height={r * 1.8} fill="var(--brown)" />
    <circle cx={x} cy={y} r={r} fill={`var(--tree-${color})`} />
  </>
);

const conversation = (
  <>
    <rect x="236" y="170" width="38" height="5" rx="2.5" fill="var(--brown)" />
    <rect x="240" y="175" width="3" height="9" fill="var(--brown)" />
    <rect x="267" y="175" width="3" height="9" fill="var(--brown)" />
    <rect x="238" y="154" width="12" height="17" rx="6" fill="var(--sun)" />
    <circle cx="244" cy="147" r="6" fill="var(--skin)" />
    <rect x="260" y="154" width="12" height="17" rx="6" fill="var(--clothes-blue)" />
    <circle cx="266" cy="147" r="6" fill="var(--brown)" />
    <rect x="214" y="116" width="34" height="22" rx="10" fill="var(--paper)" />
    <path d="M224 137L222 145L232 137Z" fill="var(--paper)" />
    <circle cx="223" cy="127" r="2.4" fill="var(--teal)" />
    <circle cx="231" cy="127" r="2.4" fill="var(--teal)" />
    <circle cx="239" cy="127" r="2.4" fill="var(--teal)" />
    <rect x="258" y="106" width="38" height="24" rx="11" fill="var(--sun)" />
    <path d="M282 129L286 137L276 129Z" fill="var(--sun)" />
    <path d="M266 115H288M266 121H281" stroke="var(--ink-on-light)" strokeWidth="2.2" />
  </>
);

/** Zwei Menschen auf der Bank (ConversationScene in der App). */
export const Conversation = () => (
  <svg className="art conversation" viewBox="170 30 188 170" width="188" height="170" aria-hidden="true">
    <rect x="170" y="30" width="188" height="170" fill="var(--sky)" />
    <circle cx="320" cy="74" r="30" fill="var(--sun-halo)" />
    <circle cx="320" cy="74" r="20" fill="var(--sun)" />
    <g opacity="var(--cloud-opacity-far)">
      <circle cx="190" cy="48" r="9" fill="var(--cloud)" />
      <circle cx="203" cy="43" r="12" fill="var(--cloud)" />
      <rect x="181" y="47" width="34" height="10" rx="5" fill="var(--cloud)" />
    </g>
    <path d="M0 192C60 158 120 158 180 182S300 168 358 158V318H0Z" fill="var(--hill-back)" />
    {conversation}
  </svg>
);

export const Landscape = () => (
  <svg className="art landscape" viewBox="-1500 0 3400 478" preserveAspectRatio="xMidYMax slice" aria-hidden="true">
    <g className="sun">
      <circle cx="304" cy="48" r="34" fill="var(--sun-halo)" />
      <circle cx="304" cy="48" r="22" fill="var(--sun)" />
    </g>
    <g className="cloud-near" opacity="var(--cloud-opacity)">
      <circle cx="70" cy="86" r="13" fill="var(--cloud)" />
      <circle cx="88" cy="79" r="17" fill="var(--cloud)" />
      <circle cx="106" cy="88" r="11" fill="var(--cloud)" />
      <rect x="57" y="86" width="60" height="13" rx="6.5" fill="var(--cloud)" />
    </g>
    <g className="cloud-far" opacity="var(--cloud-opacity-far)">
      <circle cx="190" cy="48" r="9" fill="var(--cloud)" />
      <circle cx="203" cy="43" r="12" fill="var(--cloud)" />
      <rect x="181" y="47" width="34" height="10" rx="5" fill="var(--cloud)" />
    </g>
    <g className="cloud-side" opacity="var(--cloud-opacity-far)">
      <circle cx="470" cy="104" r="10" fill="var(--cloud)" />
      <circle cx="485" cy="98" r="14" fill="var(--cloud)" />
      <rect x="460" y="103" width="40" height="11" rx="5.5" fill="var(--cloud)" />
    </g>

    <path
      d="M-1500 178C-1380 150 -1240 146 -1100 172S-860 196 -700 170S-440 150 -300 178S-60 226 0 192C60 158 120 158 180 182S300 168 358 158S560 136 700 168S980 192 1120 164S1500 150 1900 176V478H-1500Z"
      fill="var(--hill-back)"
    />
    {conversation}
    <path
      d="M-1500 236C-1340 206 -1180 214 -1020 232S-720 236 -560 216S-260 200 -180 236S-80 266 0 232C80 198 160 204 220 222S320 220 358 208S560 190 700 214S1000 236 1160 210S1560 200 1900 226V478H-1500Z"
      fill="var(--hill-mid)"
    />
    <Tree x={-420} y={186} r={11} color="a" />
    <Tree x={-384} y={194} r={8} color="b" />
    <Tree x={-150} y={222} r={10} color="b" />
    <Tree x={470} y={180} r={10} color="b" />
    <Tree x={610} y={186} r={13} color="a" />
    <Tree x={642} y={196} r={9} color="b" />
    <Tree x={-780} y={212} r={12} color="a" />
    <Tree x={-960} y={208} r={9} color="b" />
    <Tree x={900} y={212} r={12} color="a" />
    <path
      d="M-1500 262C-1300 244 -1100 250 -900 266S-500 262 -340 254S-100 296 0 272C100 248 220 256 358 264S700 274 900 256S1400 250 1900 268V478H-1500Z"
      fill="var(--hill-front)"
    />
    <path d="M206 478C190 410 158 380 168 330C172 300 246 296 238 268" stroke="var(--path)" strokeWidth="28" />
    <path d="M238 268C232 248 198 238 214 218" stroke="var(--path)" strokeWidth="16" />
    <path d="M214 218C226 202 254 198 254 184" stroke="var(--path)" strokeWidth="9" />
    <path d="M206 478C190 410 158 380 168 330C172 300 246 296 238 268C232 248 198 238 214 218C226 202 254 198 254 186" stroke="var(--path-dash)" strokeWidth="2" strokeDasharray="5 7" strokeLinecap="butt" />
    <rect x="58" y="214" width="4" height="16" fill="var(--brown)" />
    <circle cx="60" cy="208" r="12" fill="var(--tree-a)" />
    <rect x="94" y="206" width="4" height="14" fill="var(--brown)" />
    <circle cx="96" cy="201" r="9" fill="var(--tree-b)" />
    <rect x="318" y="222" width="4" height="16" fill="var(--brown)" />
    <circle cx="320" cy="216" r="12" fill="var(--tree-a)" />
    <rect x="104" y="238" width="5" height="44" rx="2" fill="var(--clothes-blue)" />
    <path d="M109 242H142L150 249L142 256H109Z" fill="var(--sun)" />
    <path d="M104 262H76L68 268L76 274H104Z" fill="var(--paper)" />
    <path d="M197 296L191 314" stroke="var(--stroke-ink)" strokeWidth="5" />
    <path d="M205 296L212 313" stroke="var(--stroke-ink)" strokeWidth="5" />
    <rect x="181" y="266" width="11" height="22" rx="4" fill="var(--sun)" />
    <rect x="188" y="262" width="22" height="38" rx="10" fill="var(--clothes-blue)" />
    <path d="M207 272L215 288" stroke="var(--skin)" strokeWidth="4" />
    <circle cx="200" cy="251" r="10" fill="var(--skin)" />
    <path d="M190 250A10 10 0 0 1 210 249Q200 244 190 250Z" fill="var(--hair-grey)" />
    <path d="M152 262L157 270L152 274L147 270Z" fill="var(--sun)" />
    <circle cx="152" cy="290" r="16" fill="var(--teal)" />
    <circle cx="152" cy="291" r="11" fill="var(--paper)" />
    <circle cx="148" cy="289" r="1.8" fill="var(--ink-on-light)" />
    <circle cx="156" cy="289" r="1.8" fill="var(--ink-on-light)" />
    <path d="M148 294Q152 297 156 294" stroke="var(--ink-on-light)" strokeWidth="1.6" />
  </svg>
);
