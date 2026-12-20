#!/usr/bin/env bash
# Keeps the product's old name out of this repo. Anticrunch was called Kiln until 2026-12-02;
# nothing active may use that name: no file's text, no file or folder name, no branch.
#
#   scripts/check-no-kiln.sh                     the tracked files (what CI runs)
#   scripts/check-no-kiln.sh --commit <commit>   the files of a commit instead of the checkout
#   scripts/check-no-kiln.sh --branches          the branch names, local and remote
#   scripts/check-no-kiln.sh --all               the tracked files, then the branch names
#
# It exits 0 when the name is gone, 1 when it found it (it says where), 2 when it could not look.
#
# The same file, byte for byte, is in every Anticrunch repo: change it in all of them. What may
# keep the name is listed by path in scripts/check-no-kiln.allow, one file a line; a repo without
# that file allows nothing. The list lets a file's text keep the name, never its path. This script
# and that list are the guard itself: they, and their names in other files, do not count.
#
# Binary files are read too, as plain bytes: the name inside compressed data is not found.
set -uo pipefail
export LC_ALL=C

SCRIPT="scripts/check-no-kiln.sh"
ALLOW="scripts/check-no-kiln.allow"

give_up() {
  echo "check-no-kiln: $1" >&2
  exit 2
}

cd "$(dirname "${BASH_SOURCE[0]}")/.." || give_up "the repo's folder cannot be opened"
git rev-parse --git-dir > /dev/null 2>&1 || give_up "this is not a git repo, so there are no tracked files to check"

# An argument that would be ignored is refused: what it asked for would not have been checked.
case "${1:-}" in --commit) most=2 ;; *) most=1 ;; esac
[ "$#" -le "$most" ] || give_up "too many arguments: $* (one option at a time: --commit <commit>, --branches, --all, or nothing)"

files=yes
branches=no
commit=""
case "${1:-}" in
  "") [ "$#" -eq 0 ] || give_up "an empty option says nothing" ;;
  --commit)
    [ -n "${2:-}" ] || give_up "--commit needs a commit"
    commit="$(git rev-parse --verify --quiet "$2^{commit}")" || give_up "there is no commit $2"
    ;;
  --branches) files=no; branches=yes ;;
  --all) branches=yes ;;
  *) give_up "unknown option $1 (use --commit <commit>, --branches or --all, or nothing)" ;;
esac

failed=0

# The text of one tracked file, its lines with the name only.
lines_of() {
  if [ -n "$commit" ]; then
    git grep --no-color -a -h -i -e kiln "$commit" -- ":(top,literal)$1"
  else
    git grep --no-color -a -h -i -e kiln -- ":(top,literal)$1"
  fi
}

check_files() {
  local listed found allowed="" code path bad_paths="" bad_files=""

  if [ -n "$commit" ]; then
    listed="$(git -c core.quotePath=off ls-tree -r --name-only "$commit")" || give_up "git could not list the files"
    found="$(git -c core.quotePath=off grep --no-color -l -a -i -e kiln "$commit" --)"
    code=$?
    found="$(printf '%s\n' "$found" | sed "s/^$commit://")"
    if git cat-file -e "$commit:$ALLOW" 2> /dev/null; then
      allowed="$(git show "$commit:$ALLOW")" || give_up "$ALLOW cannot be read"
    fi
  else
    listed="$(git -c core.quotePath=off ls-files)" || give_up "git could not list the files"
    found="$(git -c core.quotePath=off grep --no-color -l -a -i -e kiln --)"
    code=$?
    if [ -f "$ALLOW" ]; then
      allowed="$(cat "$ALLOW")" || give_up "$ALLOW cannot be read"
    fi
  fi
  [ "$code" -le 1 ] || give_up "git could not search the files"
  [ -n "$listed" ] || give_up "no file is tracked here, so nothing was checked"
  allowed="$(printf '%s\n' "$allowed" | tr -d '\r' | sed 's/^[[:space:]]*//; s/[[:space:]]*$//' | grep -v '^#')"

  while IFS= read -r path; do
    case "$path" in "" | "$SCRIPT" | "$ALLOW") continue ;; esac
    bad_paths="$bad_paths  $path"$'\n'
  done <<< "$(printf '%s\n' "$listed" | grep -i kiln)"

  while IFS= read -r path; do
    case "$path" in "" | "$SCRIPT" | "$ALLOW") continue ;; esac
    if printf '%s\n' "$allowed" | grep -Fxq -- "$path"; then continue; fi
    [ "$(lines_of "$path" | grep -aic kiln)" -gt 0 ] || give_up "$path could not be read"
    # A file may name the guard itself (a CI step, a validator).
    if [ "$(lines_of "$path" | sed 's/check-no-kiln\.sh//g; s/check-no-kiln\.allow//g' | grep -aic kiln)" = 0 ]; then
      continue
    fi
    bad_files="$bad_files  $path"$'\n'
  done <<< "$found"

  if [ -n "$bad_paths" ]; then
    printf 'FAIL: the old name "Kiln" is in the path of a tracked file. Rename it to Anticrunch:\n%s' "$bad_paths"
    failed=1
  fi
  if [ -n "$bad_files" ]; then
    printf 'FAIL: the old name "Kiln" is in the text of a tracked file. Write Anticrunch (git grep -n -i kiln shows the lines):\n%s' "$bad_files"
    failed=1
  fi
  if [ -z "$bad_paths$bad_files" ]; then
    echo "ok: no tracked file uses the old name${commit:+ (commit $commit)}"
  fi
}

check_branches() {
  local refs ref bad=""
  refs="$(git for-each-ref --format='%(refname)' refs/heads refs/remotes)" || give_up "git could not list the branches"
  while IFS= read -r ref; do
    case "$ref" in
      "") ;;
      refs/heads/*) bad="$bad  ${ref#refs/heads/} (local)"$'\n' ;;
      *) bad="$bad  ${ref#refs/remotes/} (remote)"$'\n' ;;
    esac
  done <<< "$(printf '%s\n' "$refs" | grep -i kiln)"
  if [ -n "$bad" ]; then
    printf 'FAIL: the old name "Kiln" is in the name of a branch. Delete it, or rename it to anticrunch-...:\n%s' "$bad"
    failed=1
  else
    echo "ok: no branch uses the old name (remote branches as of the last fetch)"
  fi
}

if [ "$files" = yes ]; then check_files; fi
if [ "$branches" = yes ]; then
  check_branches
else
  echo "note: branch names were not checked (--branches checks them)"
fi
exit "$failed"
