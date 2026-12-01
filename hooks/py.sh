#!/usr/bin/env bash
# Runs Python 3 under whatever name this machine has it: python3, python, or py -3.
# On Windows `python3` is usually the Microsoft Store stub, which runs nothing and
# exits with an error, while `python` or the `py` launcher is the real one.
#
#   hooks/py.sh script.py args...      hooks/py.sh -c 'print(1)'
for candidate in python3 python "py -3"; do
  # shellcheck disable=SC2086
  if $candidate -c 'import sys; raise SystemExit(0 if sys.version_info >= (3, 8) else 1)' >/dev/null 2>&1; then
    # shellcheck disable=SC2086
    exec $candidate "$@"
  fi
done
echo "No Python 3.8 or newer was found (tried python3, python and py -3)." >&2
exit 127
