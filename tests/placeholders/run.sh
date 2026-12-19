#!/usr/bin/env bash
# Tests tools/anticrunch_placeholders.gd (skills/game-director/scripts) with a real Godot, on copies
# of the fixture beside this file (project/): with its stand-ins, it must find each of them and no
# more, let the allowed one stand and say what it saw of each asset (expected.json); finished by
# finish.py, as art items would, it must find nothing; an allow list or an asset list it cannot
# read stops it.
#
#   GODOT_BIN=/path/to/godot tests/placeholders/run.sh [case ...]
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS="$HERE/../../skills/game-director/scripts"
GODOT="${GODOT_BIN:-}"
[ -n "$GODOT" ] || GODOT="$(command -v godot || command -v godot4 || true)"
[ -n "$GODOT" ] || { echo "Godot was not found. Set GODOT_BIN to its full path." >&2; exit 127; }
PY="$HERE/../../hooks/py.sh"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/placeholders.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT
P="$WORK/project"
only=("$@")
ran=0; wrong=0

wanted() {
  [ "${#only[@]}" -eq 0 ] && return 0
  local one; for one in "${only[@]}"; do [ "$one" = "$1" ] && return 0; done
  return 1
}

copy() {
  rm -rf "${P:?}"; mkdir -p "$P"
  tar -C "$HERE/project" --exclude=./.godot -cf - . | tar -C "$P" -xf -
  mkdir -p "$P/tools"; cp "$TOOLS"/anticrunch_*.gd "$P/tools/"
}

audit() { # name, the exit code wanted, then a check of the report (a function), or nothing
  local name="$1" want="$2" out code
  "$GODOT" --headless --path "$P" --import >/dev/null 2>&1
  out="$("$GODOT" --headless --fixed-fps 60 --path "$P" --script res://tools/anticrunch_placeholders.gd 2>&1)"; code=$?
  ran=$((ran + 1))
  if [ "$code" -ne "$want" ]; then
    wrong=$((wrong + 1)); echo "WRONG $name: exit $code, wanted $want"
    printf '%s\n' "$out" | grep -E '^(PLACEHOLDER|ASSET|ALLOWED)' | head -20 | sed 's/^/      /'
    return
  fi
  if [ -n "${3:-}" ] && ! "$3"; then wrong=$((wrong + 1)); echo "WRONG $name: the report is not as expected"; return; fi
  echo "ok    $name"
}

as_expected() { # the report is expected.json, finding by finding
  "$PY" - "$P/.anticrunch/work/audit/placeholders.json" "$HERE/expected.json" <<'PY'
import json, sys
got, want = (json.load(open(path, encoding="utf-8")) for path in sys.argv[1:])
if got != want:
    for key in ("findings", "allowed", "assets"):
        if got.get(key) != want.get(key):
            print("      %s: got %s" % (key, json.dumps(got.get(key))))
    sys.exit(1)
PY
}

clean() { # nothing found, the allowed key not found any more, every asset in the game
  "$PY" - "$P/.anticrunch/work/audit/placeholders.json" <<'PY'
import json, sys
report = json.load(open(sys.argv[1], encoding="utf-8"))
assets = {one["id"]: one for one in report.get("assets", [])}
fine = (report["findings"] == [] and [one["id"] for one in report["allowed"]] == ["level:Level/Key"]
        and assets["player"] == {"id": "player", "importStatus": "imported", "placeholder": False}
        and assets["enemy"] == {"id": "enemy", "importStatus": "imported", "placeholder": False})
if not fine:
    print("      %s" % json.dumps(report))
sys.exit(0 if fine else 1)
PY
}

key_found() { # the key among the findings, and nothing allowed
  "$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); sys.exit(0 if "level:Level/Key" in [f["id"] for f in r["findings"]] and r["allowed"] == [] else 1)' "$P/.anticrunch/work/audit/placeholders.json"
}

if wanted stand-ins; then copy; audit stand-ins 10 as_expected; fi
if wanted finished; then copy; "$PY" "$HERE/finish.py" "$P"; audit finished 0 clean; fi
if wanted no-allow-list; then # without the allow list, the key is a finding too
  copy; rm "$P/art/allowed-placeholders.txt"
  audit no-allow-list 10 key_found
fi
if wanted allow-bad-line; then copy; echo "level:Level/Coin because" >> "$P/art/allowed-placeholders.txt"; audit allow-bad-line 2; fi
if wanted assets-unreadable; then copy; echo "{ not json" > "$P/.anticrunch/assets.json"; audit assets-unreadable 2; fi

echo "$ran cases, $wrong wrong"
[ "$wrong" -eq 0 ]
