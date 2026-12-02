#!/usr/bin/env python3
"""Build Mandaza's bundled Tangles payload from tangles/source/.

Tangles is Luke Steuber's puzzle from lukeslp/game-riffs (loop/, MIT), synced
into tangles/source/ by scripts/sync-tangles.sh. Mandaza plays it as a bonus in
a web view on iPhone, iPad and Android. This script is the only thing that
writes the payload, android/app/src/main/assets/tangles/: Android serves it as
assets, and the iOS target bundles the same folder (project.yml). It changes
the game in exactly these ways, each asserted, so a change in game-riffs that
moves a target stops the export instead of shipping a half-applied payload:

1. Copies the files the web game lists in runtime.json, minus:
   - og.png, the social card, only for links to the web page;
   - bridge-client.js, which reaches a desktop eye tracker on 127.0.0.1;
   - the six set pages (octagons/index.html and the rest), share pages for
     the web that only lead to each other. In the app the sets play on
     experiments.html, as they do from Tangles' own Settings.
   It adds LICENSE.txt (Tangles' MIT license), licenses.html and
   mandaza-shell.js from tangles/shell/.
2. In index.html and experiments.html: removes the byline comment, the
   GoatCounter <script> and the social-card <meta>s; replaces the
   Content-Security-Policy with one that limits every script, style, font,
   image and connection to the bundled files; links mandaza-shell.js first;
   and replaces each sheet's footer (links to the web games index and
   lukesteuber.com) with the author credit and a link to licenses.html.
   Under that policy the shared control frame hides Access's camera rows
   (no 'wasm-unsafe-eval') and its eye-tracker row (no ws://127.0.0.1), so
   access.js's one fetch, a same-origin HEAD for the camera model, and its
   loading of bridge-client.js can never run. Switch access still works.
3. In controls.js: the frame's Home button, which leads to the web games
   index, leads back to Mandaza instead (mandaza://tangles/close, which the
   app's web view catches) and is named "Back to Mandaza".
4. In loop.js: a saved picture no longer carries the
   "lukesteuber.com/minimal/" stamp (the call and its one-line definition
   go), as Mandaza's own saves carry none. The web page's play counter,
   tally(), which sends GoatCounter events on the web (game-riffs from
   December 2026 on), becomes an empty function, so the payload names no
   counter at all; its calls stay and do nothing. A snapshot synced before
   it has no tally() to empty.

It also copies Tangles' MIT license and the IBM Plex font license into
LICENSES/ and the Android app's Open-source notices (assets/licenses/).

Usage (from the repository root):
    python3 scripts/export-tangles.py            # write the payload and tangles/PAYLOAD.txt
    python3 scripts/export-tangles.py --check    # rebuild in a temporary folder; fail if it differs
"""

from __future__ import annotations

import argparse
import hashlib
import html
import json
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "tangles" / "source"
SHELL = ROOT / "tangles" / "shell"
OUT = ROOT / "android" / "app" / "src" / "main" / "assets" / "tangles"
RECORD = ROOT / "tangles" / "PAYLOAD.txt"
# Tangles' notices beside Mandaza's own: the repository's LICENSES/ and the
# Android app's Open-source notices (assets/licenses/), as copies of the
# synced files.
NOTICES = {
    "LICENSE": ("LICENSES/Tangles-MIT.txt", "android/app/src/main/assets/licenses/Tangles-MIT.txt"),
    "fonts/OFL.txt": ("LICENSES/IBM-Plex-OFL-1.1.txt", "android/app/src/main/assets/licenses/IBM-Plex-OFL-1.1.txt"),
}

LEFT_OUT = {"og.png", "bridge-client.js"}
SET_PAGES = {f"{d}/index.html" for d in ("octagons", "hexagons-squares", "dodecagons", "hexagons-triangles", "squares", "triangles")}
NOT_EXPECTED = {"pwa.js", "sw.js", "manifest.webmanifest", "scores.js", "score-clock.js"}
PAGES = ("index.html", "experiments.html")
SHELL_FILES = ("mandaza-shell.js",)

BYLINE = re.compile(r"<!-- Loop[^>]*\. By Luke Steuber\. -->\n")
ANALYTICS = re.compile(r'<script data-goatcounter="[^"]*" async src="https://stats\.dr\.eamer\.dev/count\.js"></script>\n')
CARD_META = re.compile(r'<meta (property="og:[a-z:_]+"|name="twitter:[a-z:_]+") content="[^"]*">\n')
WEB_CSP = re.compile(r'<meta http-equiv="Content-Security-Policy" content="[^"]*">')
CSP = (
    "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; "
    "font-src 'self'; connect-src 'self' blob: data:; media-src 'none'; object-src 'none'; frame-src 'none'; "
    "worker-src 'none'; base-uri 'none'"
)
CSP_META = f'<meta http-equiv="Content-Security-Policy" content="{CSP}">'
WEB_FOOTER = '<footer class="sheet-foot"><a href="https://lukesteuber.com/minimal/">All games</a> · <a href="https://lukesteuber.com">lukesteuber.com</a></footer>'
APP_FOOTER = '<footer class="sheet-foot">Tangles by Luke Steuber · <a href="./licenses.html">Licenses</a></footer>'
SHELL_SCRIPT = '<script src="./mandaza-shell.js"></script>\n'
OFF_DEVICE = re.compile(r'\b(src|href|action)\s*=\s*["\']?\s*(https?:|wss?:)?//', re.I)

CONTROLS_EDITS = [
    ("const gamesIndex = 'https://lukesteuber.com/minimal/';", "const gamesIndex = 'mandaza://tangles/close';", "controls.js games index"),
    ("home.setAttribute('aria-label', 'Home');", "home.setAttribute('aria-label', 'Back to Mandaza');", "controls.js Home label"),
    ("home.title = 'All games';", "home.title = 'Back to Mandaza';", "controls.js Home title"),
]
# The stamp's own one-line definition goes too, so the payload names no web address.
STAMP = re.compile(r"^  function stampMinimal\(canvas,ink\)\{[^\n]*\}\n", re.M)
# The web page's play counter (game-riffs from December 1, 2026 on). Its calls stay; the definition becomes empty.
TALLY = re.compile(r"^  function tally\(name\)\{try\{window\.goatcounter&&window\.goatcounter\.count&&window\.goatcounter\.count\(\{path:'loop/'\+name,title:'Tangles '\+name,event:true\}\);\}catch\(_\)\{\}\}\n", re.M)
TALLY_OFF = "  function tally() {}\n"
LOOP_EDITS = [
    ("await frameStep(); ox.drawImage(lines, 0, 0); stampMinimal(out, '#fff');", "await frameStep(); ox.drawImage(lines, 0, 0);", "loop.js picture stamp"),
]


def die(message: str) -> None:
    print(f"export-tangles: {message}", file=sys.stderr)
    sys.exit(1)


def replace_once(text: str, old: str, new: str, what: str) -> str:
    count = text.count(old)
    if count != 1:
        die(f"{what}: expected exactly one match, found {count}. Tangles changed; update scripts/export-tangles.py.")
    return text.replace(old, new)


def sub_once(text: str, pattern: re.Pattern, new: str, what: str) -> str:
    found = len(pattern.findall(text))
    if found != 1:
        die(f"{what}: expected exactly one match, found {found}. Tangles changed; update scripts/export-tangles.py.")
    return pattern.sub(lambda _m: new, text)


def payload_files() -> list[str]:
    runtime = json.loads((SOURCE / "runtime.json").read_text())
    listed = set(runtime["files"]) | {runtime["entry"]}
    unexpected = NOT_EXPECTED & listed
    if unexpected:
        die(f"runtime.json now lists {sorted(unexpected)}; teach this script what to do with them")
    missing = (LEFT_OUT | SET_PAGES) - listed
    if missing:
        die(f"runtime.json no longer lists {sorted(missing)}; check what became of them")
    return sorted(listed - LEFT_OUT - SET_PAGES)


def page(text: str, name: str) -> str:
    text = sub_once(text, BYLINE, "", f"{name} byline comment")
    if name == "index.html":
        text = sub_once(text, ANALYTICS, "", f"{name} GoatCounter <script>")
        cards = len(CARD_META.findall(text))
        if cards < 4:
            die(f"{name} social-card <meta>s: expected several, found {cards}. Tangles changed; update scripts/export-tangles.py.")
        text = CARD_META.sub("", text)
    else:
        # experiments.html counts web visits from game-riffs PR 302 on; a
        # snapshot synced before that has no tag. Either way none ships.
        found = len(ANALYTICS.findall(text))
        if found > 1:
            die(f"{name} GoatCounter <script>: expected at most one, found {found}. Tangles changed; update scripts/export-tangles.py.")
        text = ANALYTICS.sub("", text)
    for gone in ('property="og:', 'name="twitter:', "goatcounter"):
        if gone in text:
            die(f"{name} still has {gone!r}; update scripts/export-tangles.py")
    text = sub_once(text, WEB_CSP, CSP_META + "\n" + SHELL_SCRIPT.rstrip("\n"), f"{name} Content-Security-Policy <meta>")
    if text.count(WEB_FOOTER) != 2:
        die(f"{name}: expected the two sheet footers, found {text.count(WEB_FOOTER)}. Tangles changed; update scripts/export-tangles.py.")
    text = text.replace(WEB_FOOTER, APP_FOOTER)
    bad = [m.group(0) for m in OFF_DEVICE.finditer(text)]
    if bad:
        die(f"{name} still loads or links something off the device: {bad}")
    for gone in ("stats.dr.eamer.dev", "og.png", "127.0.0.1", "lukesteuber.com", "bridge-client"):
        if gone in text:
            die(f"{name} still refers to {gone}")
    return text


def unwrap(text: str) -> list[str]:
    """A license's paragraphs, rejoined: the files are wrapped for an 80-column
    page, so lines inside a paragraph join with a space, while a list item
    starts a line of its own. No words are dropped."""
    item = re.compile(r"^(-|\*|\([0-9a-zA-Z]+\)|[0-9]+\.)\s")
    out = []
    for para in re.split(r"\n[ \t]*\n", text.replace("\r\n", "\n").strip()):
        lines = [l.strip() for l in para.splitlines() if l.strip()]
        joined = lines[0]
        for line in lines[1:]:
            joined += ("\n" if item.match(line) else " ") + line
        out.append(joined)
    return out


def licenses_page(source: Path) -> str:
    def block(title: str, path: Path) -> str:
        paragraphs = "".join(f'<p class="notice">{html.escape(p)}</p>\n' for p in unwrap(path.read_text()))
        return f'<h2>{html.escape(title)}</h2>\n{paragraphs}'
    template = (SHELL / "licenses.html").read_text()
    body = block("Tangles · MIT License", source / "LICENSE") + block("IBM Plex Sans and IBM Plex Mono · SIL Open Font License 1.1", source / "fonts" / "OFL.txt")
    return replace_once(template, "<!-- notices -->\n", body, "tangles/shell/licenses.html notices marker")


def export(out: Path) -> list[str]:
    files = payload_files()
    if out.exists():
        shutil.rmtree(out)
    out.mkdir(parents=True)
    for rel in files:
        src = SOURCE / rel
        if not src.is_file():
            die(f"runtime.json lists {rel}, which is not in tangles/source")
        dest = out / rel
        dest.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(src, dest)
    for name in SHELL_FILES:
        shutil.copyfile(SHELL / name, out / name)
    shutil.copyfile(SOURCE / "LICENSE", out / "LICENSE.txt")
    (out / "licenses.html").write_text(licenses_page(SOURCE))

    for name in PAGES:
        (out / name).write_text(page((out / name).read_text(), name))

    controls = (out / "controls.js").read_text()
    for old, new, what in CONTROLS_EDITS:
        controls = replace_once(controls, old, new, what)
    if "byId('minimal-home')" not in controls:
        die("controls.js no longer checks for #minimal-home; find how the web Home button works now, then update scripts/export-tangles.py")
    (out / "controls.js").write_text(controls)

    loop = (out / "loop.js").read_text()
    for old, new, what in LOOP_EDITS:
        loop = replace_once(loop, old, new, what)
    loop = sub_once(loop, STAMP, "", "loop.js stampMinimal() definition")
    # A snapshot synced before December 1, 2026 has no tally(); one from then on has exactly one.
    tallies = len(TALLY.findall(loop))
    if tallies > 1:
        die(f"loop.js tally() definition: expected at most one, found {tallies}. Tangles changed; update scripts/export-tangles.py.")
    loop = TALLY.sub(lambda _m: TALLY_OFF, loop)
    (out / "loop.js").write_text(loop)

    # Nothing left in the payload may name a host, a socket or the web index,
    # except access.js's camera and tracker code, which the policy above keeps
    # from running, and the font license's own web address.
    # (SVG and XML namespace names are not addresses anything loads.)
    allowed = {"access.js", "fonts/OFL.txt", "licenses.html"}
    namespaces = re.compile(r"https?://www\.w3\.org/[^\s'\"`]*")
    for path in sorted(p for p in out.rglob("*") if p.is_file() and p.suffix in {".html", ".js", ".css", ".txt"}):
        rel = path.relative_to(out).as_posix()
        if rel in allowed:
            continue
        text = namespaces.sub("", path.read_text())
        for needle in ("lukesteuber.com", "stats.dr.eamer.dev", "goatcounter", "127.0.0.1", "ws://", "wss://", "http://", "https://"):
            # controls.js names 127.0.0.1 only in the comment over trackerAllowed().
            if needle in text and not (rel == "controls.js" and needle == "127.0.0.1" and text.count(needle) == 1 and "connect to 127.0.0.1." in text):
                die(f"{rel} still contains {needle!r}")
    return sorted(p.relative_to(out).as_posix() for p in out.rglob("*") if p.is_file())


def git(*args: str) -> str:
    return subprocess.run(["git", "-C", str(ROOT), *args], check=True, capture_output=True, text=True).stdout.strip()


def manifest(out: Path) -> list[str]:
    return [f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(out).as_posix()}"
            for p in sorted(out.rglob("*")) if p.is_file()]


def record(out: Path) -> None:
    source = json.loads((ROOT / "tangles" / "SOURCE.json").read_text())
    lines = [
        "# Tangles payload provenance. Do not hand-edit android/app/src/main/assets/tangles/.",
        "#",
        "# Regenerate from the repository root:",
        "#   python3 scripts/export-tangles.py",
        "# Check it with --check. scripts/export-tangles.py lists every deliberate",
        "# difference from the web game.",
        "",
        f"upstream        {source['repository']} {source['directory']}/ at {source['commit']}",
        f"source_commit   {git('log', '-1', '--format=%H', '--', 'tangles/source', 'tangles/SOURCE.json') or 'uncommitted'}",
        f"shell_commit    {git('log', '-1', '--format=%H', '--', 'tangles/shell', 'scripts/export-tangles.py') or 'uncommitted'}",
        "",
        *manifest(out),
    ]
    RECORD.write_text("\n".join(lines) + "\n")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--check", action="store_true", help="rebuild in a temporary folder and compare with the committed payload")
    args = parser.parse_args()
    if args.check:
        with tempfile.TemporaryDirectory() as tmp:
            fresh = Path(tmp) / "tangles"
            export(fresh)
            want, have = manifest(fresh), manifest(OUT) if OUT.exists() else []
            if want != have:
                for line in sorted(set(want) ^ set(have)):
                    print(f"  differs: {line}", file=sys.stderr)
                die("the payload differs from what tangles/source and tangles/shell build; run scripts/export-tangles.py")
            recorded = [l for l in RECORD.read_text().splitlines() if re.match(r"^[0-9a-f]{64}  ", l)] if RECORD.exists() else []
            if recorded != want:
                die("tangles/PAYLOAD.txt does not list the payload's checksums; run scripts/export-tangles.py")
            for src, copies in NOTICES.items():
                for dest in copies:
                    if not (ROOT / dest).is_file() or (ROOT / dest).read_bytes() != (SOURCE / src).read_bytes():
                        die(f"{dest} is not a copy of tangles/source/{src}; run scripts/export-tangles.py")
        print(f"export-tangles: payload matches ({len(want)} files)")
        return
    files = export(OUT)
    for src, copies in NOTICES.items():
        for dest in copies:
            shutil.copyfile(SOURCE / src, ROOT / dest)
    record(OUT)
    print(f"export-tangles: {len(files)} files -> {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
