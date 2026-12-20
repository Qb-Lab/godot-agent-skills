#!/usr/bin/env bash
# Tests the judge of tools/anticrunch_states.gd (skills/game-director/scripts) alone, with a real
# headless Godot and no window: every run of unreal-agent-skills' judge tests, pinned in
# judge-cases/ by pin_cases.py with what states.py made of it, is judged again by the GDScript
# judge (-- judge <folder>), which must agree: the same exit (2 for a run it cannot judge, else 0 or
# 10) and the same ids, but for the rules only one engine has (polished-mvp phase 14b). Every
# shared rule has a case that fails it there. A difference that is meant is listed in
# judge-cases-known.txt with its reason, and must then be exactly that.
#
#   GODOT_BIN=/path/to/godot tests/states/judge.sh [case ...]
#
# Where unreal-agent-skills is checked out beside this repo, it also says when states.py or its
# tests changed since the cases were pinned: pin them again then.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS="$HERE/../../skills/game-director/scripts"
CASES="$HERE/judge-cases"
GODOT="${GODOT_BIN:-}"
[ -n "$GODOT" ] || GODOT="$(command -v godot || command -v godot4 || true)"
[ -n "$GODOT" ] || { echo "Godot was not found. Set GODOT_BIN to its full path." >&2; exit 127; }
PY="$HERE/../../hooks/py.sh"
OWN='^(input-enhanced|input-actions|input-raw-.*|hud-.*|ui-draw-.*|.*-theme|.*-override|settings-volume-bus|playthrough-.*)$'

WORK="$(mktemp -d "${TMPDIR:-/tmp}/states-judge.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT
P="$WORK/project"
mkdir -p "$P/tools"; cp "$TOOLS/anticrunch_states.gd" "$P/tools/"
printf 'config_version=5\n\n[application]\n\nconfig/name="StatesJudge"\n' > "$P/project.godot"
"$GODOT" --headless --path "$P" --import >/dev/null 2>&1

UNREAL="$HERE/../../../unreal-agent-skills/skills/unreal-verify"
if [ -f "$UNREAL/scripts/states.py" ]; then
  now="$(cat "$UNREAL/tests/test_states.py" "$UNREAL/scripts/states.py" | "$PY" -c 'import hashlib,sys; print(hashlib.sha1(sys.stdin.buffer.read()).hexdigest())')"
  [ "$now" = "$(tr -d '\r\n' < "$CASES/PINNED")" ] \
    || echo "note: states.py or test_states.py changed since the cases were pinned: run pin_cases.py again"
fi

ids() { "$PY" -c 'import json,sys; [print(f["id"]) for f in sorted(json.load(open(sys.argv[1]))["findings"], key=lambda f: f["id"])]' "$1" | tr -d '\r'; }
known() { grep -v '^#' "$HERE/judge-cases-known.txt" | grep "^$1 " | sed 's/^[^ ]* //'; }

only=("$@")
ran=0; wrong=0
for dir in "$CASES"/*/; do
  name="$(basename "$dir")"
  if [ "${#only[@]}" -gt 0 ]; then
    hit=0; for one in "${only[@]}"; do [ "$one" = "$name" ] && hit=1; done; [ "$hit" -eq 1 ] || continue
  fi
  Q="$WORK/case"; rm -rf "$Q"; cp -r "$dir" "$Q"; rm -f "$Q/expected.json"
  out="$("$GODOT" --headless --path "$P" --script res://tools/anticrunch_states.gd -- judge "$Q" 2>&1)"; code=$?
  want="$("$PY" -c 'import json,sys; print(json.load(open(sys.argv[1]))["exit"])' "$dir/expected.json" | tr -d '\r')"
  theirs="$("$PY" -c 'import json,sys; [print(i) for i in (json.load(open(sys.argv[1]))["ids"] or [])]' "$dir/expected.json" | tr -d '\r' | grep -Ev "$OWN")"
  ours=""
  if [ "$code" -ne 2 ] && [ -f "$Q/.anticrunch/work/final/states.json" ]; then ours="$(ids "$Q/.anticrunch/work/final/states.json" | grep -Ev "$OWN")"; fi
  ran=$((ran + 1))
  meant="$(known "$name")"
  if [ -n "$meant" ]; then
    # A meant difference: states.py could not judge the run, and the GDScript judge says why as
    # findings of the play-through (`playthrough-<size>`), judging what was reached.
    gotall="$( [ -f "$Q/.anticrunch/work/final/states.json" ] && ids "$Q/.anticrunch/work/final/states.json" | tr '\n' ' ')"
    if [ "$want" = 2 ] && [ "$code" -eq 10 ] && printf '%s' "$gotall" | grep -qE "$meant"; then echo "ok    $name (meant: $meant)"
    else wrong=$((wrong + 1)); echo "WRONG $name: meant to differ as '$meant'; states.py $want, the GDScript judge $code: $gotall"; fi
    continue
  fi
  # The exit of what both judge: 10 when a shared finding is left, else 0, whatever one engine's own rules add.
  shared=0; [ -n "$ours" ] && shared=10
  owed=0; [ -n "$theirs" ] && owed=10
  if { [ "$want" = 2 ] && [ "$code" -eq 2 ]; } || { [ "$want" != 2 ] && [ "$code" -ne 2 ] && [ "$shared" -eq "$owed" ] && [ "$ours" = "$theirs" ]; }; then
    echo "ok    $name"
  else
    wrong=$((wrong + 1))
    echo "WRONG $name: states.py exit $want, the GDScript judge exit $code"
    diff <(printf '%s\n' "$theirs") <(printf '%s\n' "$ours") | sed 's/^/      /'
    printf '%s\n' "$out" | grep -E '^STATES: the states could not' | sed 's/^/      /'
  fi
done
echo "$ran cases, $wrong wrong"
[ "$wrong" -eq 0 ] && [ "$ran" -gt 0 ]
