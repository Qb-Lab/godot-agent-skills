#!/usr/bin/env bash
# UserPromptSubmit hook — the control layer.
#
# A router SKILL.md only routes if it wins a triggering contest against every other
# installed pack's router. This does not: it runs on every prompt, before the model
# sees anything, and its stdout is added to the prompt as context.
#
# Full rules once per session; a one-line reminder after that, to stay cheap.
set -uo pipefail

payload="$(cat)"

find_root() {
  local d="${CLAUDE_PROJECT_DIR:-$PWD}"
  for _ in 1 2 3 4 5; do
    [ -f "$d/project.godot" ] && { printf '%s' "$d"; return 0; }
    [ "$d" = "/" ] && break
    d="$(dirname "$d")"
  done
  return 1
}

ROOT="$(find_root)" || exit 0   # not a Godot project — stay silent

VERSION="$(grep -m1 '^config/features' "$ROOT/project.godot" 2>/dev/null \
           | grep -oE '4\.[0-9]+' | head -1)"
: "${VERSION:=unknown}"

SID="$(printf '%s' "$payload" \
       | "$(dirname "${BASH_SOURCE[0]}")/py.sh" -c 'import json,sys;print(json.load(sys.stdin).get("session_id","x"))' 2>/dev/null || echo x)"
STATE="${TMPDIR:-/tmp}/godot-agent-skills-$SID.seen"

if [ -f "$STATE" ]; then
  echo "[godot-agent-skills] Godot $VERSION project. Standing rules still apply: verify before claiming done; no structural .tscn/.tres edits by hand; treat non-$VERSION API advice as unverified."
  exit 0
fi
: > "$STATE"

# The rules themselves are one file, which Anticrunch also gives to Codex and to its own
# agent, where no hook runs. Never write a second copy of them here.
RULES="$(dirname "${BASH_SOURCE[0]}")/../skills/using-godot-skills/standing-rules.md"

echo "[godot-agent-skills] Godot project detected at $ROOT — engine version $VERSION."
echo
echo "Standing rules for this session. These come from the installed control layer, not from a"
echo "skill that may or may not have loaded. Two hooks enforce rules 1 and 2: a Stop hook blocks"
echo "the turn if source files changed and nothing was verified, and a PreToolUse hook denies"
echo "structural edits of scene files."
echo
if [ -f "$RULES" ]; then
  cat "$RULES"
else
  echo "The rules could not be read from $RULES: reinstall godot-agent-skills. Until then: verify"
  echo "before claiming done; no structural .tscn/.tres edits by hand; check every API against $VERSION."
fi
