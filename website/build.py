"""Baut die statische Website nach dist/: Startseite, Hilfe, Datenschutz und Impressum.

Datenschutz und Impressum werden aus den Entwürfen in docs/store/ erzeugt, damit es nur eine Textquelle gibt.
Aufruf: python3 website/build.py
"""

import html
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parent
DOCS = ROOT.parent / "docs" / "store"
OUT = ROOT / "dist"

PAGE = """<!DOCTYPE html>
<html lang="de"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title} – Studienfinder</title><link rel="stylesheet" href="style.css"></head>
<body><header><a class="brand" href="index.html">Studienfinder</a>
<nav><a href="support.html">Hilfe</a><a href="datenschutz.html">Datenschutz</a><a href="impressum.html">Impressum</a></nav></header>
<main>
{body}
</main>
<footer>© 2026 [Rechtsträger] · Entwurf – Platzhalter in eckigen Klammern vor Veröffentlichung ersetzen</footer>
</body></html>
"""


def inline(text: str) -> str:
    t = html.escape(text, quote=False)
    t = re.sub(r"\*\*(.+?)\*\*", r"<strong>\1</strong>", t)
    t = re.sub(r"`(.+?)`", r"<code>\1</code>", t)
    t = re.sub(r"\[([^\]]+)\]\((https?://[^)]+)\)", r'<a href="\2">\1</a>', t)
    return t


def md_to_html(md: str) -> str:
    out, para, in_list = [], [], False

    def flush():
        nonlocal para
        if para:
            out.append(f"<p>{inline(' '.join(para))}</p>")
            para = []

    for line in md.splitlines():
        s = line.rstrip()
        if not s:
            flush()
            if in_list:
                out.append("</ul>")
                in_list = False
            continue
        if m := re.match(r"^(#{1,4})\s+(.*)$", s):
            flush()
            lvl = len(m.group(1))
            out.append(f"<h{lvl}>{inline(m.group(2))}</h{lvl}>")
        elif s.startswith("> "):
            flush()
            out.append(f"<blockquote>{inline(s[2:])}</blockquote>")
        elif re.match(r"^[-*] ", s):
            flush()
            if not in_list:
                out.append("<ul>")
                in_list = True
            out.append(f"<li>{inline(s[2:])}</li>")
        else:
            para.append(s)
    flush()
    if in_list:
        out.append("</ul>")
    return "\n".join(out)


def main() -> None:
    OUT.mkdir(exist_ok=True)
    (OUT / "style.css").write_text((ROOT / "src" / "style.css").read_text())
    pages = {
        "index.html": ("Start", (ROOT / "src" / "index.html").read_text()),
        "support.html": ("Hilfe", (ROOT / "src" / "support.html").read_text()),
        "datenschutz.html": ("Datenschutz", md_to_html((DOCS / "datenschutzerklaerung-entwurf.md").read_text())),
        "impressum.html": ("Impressum", md_to_html((DOCS / "impressum-vorlage.md").read_text())),
    }
    for name, (title, body) in pages.items():
        (OUT / name).write_text(PAGE.format(title=title, body=body))
    print(f"{len(pages)} Seiten → {OUT}")


if __name__ == "__main__":
    main()
