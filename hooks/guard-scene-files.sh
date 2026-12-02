#!/usr/bin/env bash
# Starts guard-scene-files.py with the Python this machine has (see py.sh).
# Without one the guard cannot judge the edit: it lets it through and says why.
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
"$HERE/py.sh" "$HERE/guard-scene-files.py"
code=$?
if [ "$code" -eq 127 ]; then
  echo "[godot-agent-skills] scene-file guard skipped: no Python 3 on this machine." >&2
  exit 0
fi
exit "$code"
