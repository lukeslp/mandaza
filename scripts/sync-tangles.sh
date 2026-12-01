#!/usr/bin/env bash
# Copy Tangles from lukeslp/game-riffs (loop/, MIT, by Luke Steuber) at one
# commit into tangles/source/, rewrite tangles/SOURCE.json, and commit it as
# "Tangles: sync from game-riffs <sha>". scripts/export-tangles.py builds the
# app payload from that folder.
#
# Usage: scripts/sync-tangles.sh <commit> [game-riffs checkout]
#   The checkout defaults to ~/workspace/game-riffs. Only `git fetch` and
#   `git archive` run there: its branch and working tree are never touched, so
#   another session can keep using it.
#
# Only the files the web game serves (loop/runtime.json), its README and the
# repository's LICENSE are copied. The development searches and browser tests
# stay in game-riffs.
set -euo pipefail
commit="${1:?usage: scripts/sync-tangles.sh <commit> [game-riffs checkout]}"
riffs="${2:-$HOME/workspace/game-riffs}"
repo="$(cd "$(dirname "$0")/.." && pwd)"
dest="$repo/tangles/source"

git -C "$riffs" fetch -q origin 2>/dev/null || true
full="$(git -C "$riffs" rev-parse --verify "${commit}^{commit}")"
short="$(git -C "$riffs" rev-parse --short=7 "$full")"
[ -z "$(git -C "$repo" status --porcelain -- tangles/source tangles/SOURCE.json)" ] || {
  echo "tangles/source or tangles/SOURCE.json has local changes; stopping." >&2; exit 1; }

tmp="$(mktemp -d)"
# macOS /bin/bash 3.2 hands an EXIT trap $?=0 after some errors, so success is
# marked explicitly (_done=1) and any other exit counts as a failure.
trap 'rc=$?; rm -rf "$tmp"; [ "${_done:-}" = 1 ] || [ "$rc" -ne 0 ] || rc=1; exit "$rc"' EXIT
git -C "$riffs" archive "$full" loop LICENSE | tar -x -C "$tmp"

python3 - "$tmp" "$dest" "$repo" "$full" <<'PY'
import datetime, hashlib, json, pathlib, shutil, sys
tmp, dest, repo = (pathlib.Path(a) for a in sys.argv[1:4])
commit = sys.argv[4]
loop = tmp / "loop"
runtime = json.loads((loop / "runtime.json").read_text())
names = sorted(set(runtime["files"]) | {runtime["entry"], "runtime.json", "README.md"})
if dest.exists():
    shutil.rmtree(dest)
for name in names:
    src = loop / name
    if not src.is_file():
        sys.exit(f"sync-tangles: loop/runtime.json lists {name}, which is not in the commit")
    out = dest / name
    out.parent.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(src, out)
shutil.copyfile(tmp / "LICENSE", dest / "LICENSE")
# sha256sum lines: a "name": "checksum" map trips secret scanners on access.js.
files = [f"{hashlib.sha256(p.read_bytes()).hexdigest()}  {p.relative_to(repo).as_posix()}"
         for p in sorted(dest.rglob("*")) if p.is_file()]
doc = {
    "repository": "https://github.com/lukeslp/game-riffs",
    "directory": "loop",
    "commit": commit,
    "snapshotDate": datetime.date.today().isoformat(),
    "license": "MIT, Luke Steuber (LICENSE); fonts/ under the SIL Open Font License 1.1 (fonts/OFL.txt)",
    "role": "Tangles' web game, played as Mandaza's bonus. Development and the web release stay in game-riffs.",
    "files": files,
}
(repo / "tangles" / "SOURCE.json").write_text(json.dumps(doc, indent=2) + "\n")
PY

git -C "$repo" add -A -- tangles/source tangles/SOURCE.json
if git -C "$repo" diff --cached --quiet; then echo "Already at game-riffs $short."; _done=1; exit 0; fi
git -C "$repo" commit -s -q -m "Tangles: sync from game-riffs $short" -- tangles/source tangles/SOURCE.json
_done=1
echo "Synced tangles/source from game-riffs $short. Next: python3 scripts/export-tangles.py"
