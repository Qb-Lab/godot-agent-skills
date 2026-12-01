#!/usr/bin/env bash
# Runs registry.py with the Python this machine has: python3, python, or py -3.
# On Windows `python3` is usually the Microsoft Store stub, which runs nothing.
#
#   bash registry.sh status        bash registry.sh show ENV_PROP_CHAIR_01
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
for candidate in python3 python "py -3"; do
  # shellcheck disable=SC2086
  if $candidate -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 8) else 1)' >/dev/null 2>&1; then
    # shellcheck disable=SC2086
    exec $candidate "$HERE/registry.py" "$@"
  fi
done
echo "registry: no Python 3.8 or newer was found (tried python3, python and py -3)." >&2
exit 127
