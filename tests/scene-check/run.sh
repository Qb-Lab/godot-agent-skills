#!/usr/bin/env bash
# Tests tools/anticrunch_scenecheck.gd (skills/game-director/scripts) with a real
# Godot, on copies of the project beside this file: as it is, healthy in other
# ways, and broken in one way each. Every broken copy must be refused, with the
# file and the reason; a healthy one must pass, from a first import too.
#
#   GODOT_BIN=/path/to/godot tests/scene-check/run.sh [case ...] [-- folder ...]
#
# Cases are named as below; without any, all run. Each folder after `--` is the
# folder of a real project that must pass: it is copied without .godot and .git,
# and left as it is. Exit 0 when everything came out as it should.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CHECK="$HERE/../../skills/game-director/scripts/anticrunch_scenecheck.gd"
GODOT="${GODOT_BIN:-}"
[ -n "$GODOT" ] || GODOT="$(command -v godot || command -v godot4 || true)"
[ -n "$GODOT" ] || { echo "Godot was not found. Set GODOT_BIN to its full path." >&2; exit 127; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/scene-check.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT

only=(); real=()
while [ $# -gt 0 ]; do
  if [ "$1" = -- ]; then shift; real=("$@"); break; fi
  only+=("$1"); shift
done

ran=0; wrong=0
P="$WORK/project"

copy() { # from: into $P
  rm -rf "${P:?}"; mkdir -p "$P"
  tar -C "$1" --exclude=./.godot --exclude=./.git -cf - . | tar -C "$P" -xf -
  mkdir -p "$P/tools"; cp "$CHECK" "$P/tools/"
}

judge() { # name, the exit code wanted, words that must be in the output
  local name="$1" want="$2" words="$3" out code
  out="$("$GODOT" --headless --path "$P" --script res://tools/anticrunch_scenecheck.gd 2>&1)"; code=$?
  ran=$((ran + 1))
  if [ "$code" -eq "$want" ] && printf '%s' "$out" | grep -qF -- "$words"; then
    echo "ok    $name"
  else
    wrong=$((wrong + 1))
    echo "WRONG $name: exit $code, wanted $want with: $words"
    printf '%s\n' "$out" | grep -v '^$' | tail -15 | sed 's/^/      /'
  fi
}

wanted() {
  [ "${#only[@]}" -eq 0 ] && return 0
  local one; for one in "${only[@]}"; do [ "$one" = "$1" ] && return 0; done
  return 1
}

healthy() { # name, how the copy differs (a function), words
  wanted "$1" || return 0
  copy "$HERE/project"; (cd "$P" && "$2"); judge "$1" 0 "SCENECHECK passed${3:-}"
}

broken() { # name, how it is broken (a function), the words of the finding
  wanted "$1" || return 0
  copy "$HERE/project"; (cd "$P" && "$2"); judge "$1" 1 "$3"
}

# sed -i is not the same everywhere.
change() { sed "$2" "$1" > "$1.new" && mv "$1.new" "$1"; }

# ----- healthy -------------------------------------------------------------------

as_it_is() { :; }
# GT1's way: a project whose scenes were saved by scripts has no uid anywhere.
without_uids() {
  local f
  for f in actors/*.tscn levels/*.tscn ui/*.tres; do change "$f" 's/ uid="uid:[^"]*"//'; done
  find . -name '*.uid' -exec rm {} +
}
# The .uid files are made anew on each computer: no script has the uid its scenes name.
uids_not_in_git() { echo '*.uid' > .gitignore; find . -name '*.uid' -exec rm {} +; }
# Moved in the editor: the uid finds the file, the path beside it is the old one.
moved_with_its_uid() {
  mkdir bodies; mv actors/walker.gd bodies/walker.gd; mv actors/walker.gd.uid bodies/walker.gd.uid
}
windows_line_ends() { change levels/level.tscn 's/$/\r/'; }
# An addon's scripts and scenes are its author's.
broken_addon() { mkdir -p addons/x; echo 'extends Gone' > addons/x/x.gd; : > addons/x/x.tscn; }

# What a Godot project may hold beside its game: editor scripts, templates, an
# abstract class, a warning made an error by nobody, a scene saved with comments.
editor_and_other_scripts() {
  mkdir -p dev script_templates/Node
  printf '@tool\nextends EditorScript\n\nfunc _run() -> void:\n\tprint(EditorInterface.get_edited_scene_root())\n' > dev/build.gd
  printf '@tool\nextends EditorPlugin\n' > dev/plugin.gd
  printf 'extends SceneTree\n\nfunc _init() -> void:\n\tquit(3)\n' > dev/runs_alone.gd
  printf '@abstract\nclass_name Shape\nextends Node\n\n@abstract func area() -> float\n' > dev/shape.gd
  printf 'extends Node\n\nfunc _ready() -> void:\n\tvar unused := 1\n\tvar half := 1 / 2\n' > dev/warns.gd
  printf 'extends _BASE_\n\nfunc _ready() -> void:\n\tpass\n' > script_templates/Node/mine.gd
  change actors/walker.tscn 's/^\[node name="Area"/; a note [ left here\n&/'
}

healthy as-it-is as_it_is ": 4 scenes and resources, 5 scripts"
healthy without-uids without_uids
healthy uids-not-in-git uids_not_in_git
healthy moved-with-its-uid moved_with_its_uid
healthy windows-line-ends windows_line_ends
healthy broken-addon broken_addon
healthy editor-and-other-scripts editor_and_other_scripts

# ----- broken --------------------------------------------------------------------

ext_gone() { change levels/level.tscn 's#res://props/lamp.gltf#res://props/lantern.gltf#'; }
ext_gone_uid_too() { change actors/walker.tscn 's#uid://xvbgl12vsrqq#uid://xvbgl12vsrqa#; s#walker.gd#runner.gd#'; }
ext_letter_case() { change ui/theme.tres 's#ui/panel.svg#ui/Panel.svg#'; }
ext_id_twice() { change levels/level.tscn 's/id="2_flyer"\]/id="1_walker"]/'; }
ext_id_unknown() { change levels/level.tscn 's/ExtResource("4_theme")/ExtResource("5_theme")/'; }
sub_id_twice() {
  change actors/walker.tscn 's/^size = .*/&\n\n[sub_resource type="CircleShape2D" id="RectangleShape2D_body"]\nradius = 4.0/'
}
sub_id_unknown() { change actors/walker.tscn 's/SubResource("RectangleShape2D_body")/SubResource("RectangleShape2D_head")/'; }
uid_of_no_file() { change actors/walker.tscn 's#uid://xvbgl12vsrqq#uid://xvbgl12vsrqa#'; }
uid_of_another() { change levels/level.tscn 's#uid://bflyerscene01#uid://bwalkerscene1#'; }
uid_of_two() { cp actors/walker.tscn actors/runner.tscn; }
cut_in_a_line() { head -c 560 levels/level.tscn > x; mv x levels/level.tscn; }
cut_in_a_script() { head -c 900 levels/level.tscn > x; mv x levels/level.tscn; }
cut_in_a_name() { head -n 14 actors/walker.tscn > x; printf 'spe' >> x; mv x actors/walker.tscn; }
cut_before_the_nodes() { head -n 7 actors/walker.tscn > x; mv x actors/walker.tscn; }
cut_tres() { head -n 6 ui/theme.tres > x; mv x ui/theme.tres; }
cut_to_nothing() { : > actors/flyer.tscn; }
parent_node_gone() { change actors/walker.tscn 's/name="Area"/name="Body"/'; }
connection_to_nothing() { change levels/level.tscn 's/from="Walker"/from="Runner"/'; }
value_godot_cannot_read() { change actors/walker.tscn 's/type="RectangleShape2D" id/type="SquareShape2D" id/'; }
script_deleted() { rm actors/walker.gd actors/walker.gd.uid; }
script_parent_gone() { rm actors/actor.gd actors/actor.gd.uid; }
class_gone() { change actors/actor.gd 's/^class_name Actor$//'; }
script_does_not_compile() { echo 'func x(:' >> score.gd; }
autoload_gone() { change project.godot 's#res://score.gd#res://scores.gd#'; }

broken ext-gone ext_gone 'levels/level.tscn:5: res://props/lantern.gltf is not there'
broken ext-gone-uid-too ext_gone_uid_too 'res://actors/runner.gd is not there and no file has uid://xvbgl12vsrqa'
broken ext-letter-case ext_letter_case 'the letter case differs'
broken ext-id-twice ext_id_twice 'levels/level.tscn:4: the ext_resource id "1_walker" is declared twice'
broken ext-id-unknown ext_id_unknown 'ExtResource("5_theme") is used, and no [ext_resource] has that id'
broken sub-id-twice sub_id_twice 'the sub_resource id "RectangleShape2D_body" is declared twice'
broken sub-id-unknown sub_id_unknown 'SubResource("RectangleShape2D_head") is used, and no [sub_resource] has that id'
broken uid-of-no-file uid_of_no_file "uid://xvbgl12vsrqa is no file's uid"
broken uid-of-another uid_of_another 'uid://bwalkerscene1 is the uid of res://actors/walker.tscn, not of res://actors/flyer.tscn'
broken uid-of-two uid_of_two 'Two files with one uid'
broken cut-in-a-line cut_in_a_line 'levels/level.tscn: the file is cut short'
broken cut-in-a-script cut_in_a_script 'levels/level.tscn: the file is cut short'
broken cut-in-a-name cut_in_a_name 'actors/walker.tscn: the file is cut short: it ends in "spe"'
broken cut-before-the-nodes cut_before_the_nodes 'actors/walker.tscn: it has no [node]'
broken cut-tres cut_tres 'ui/theme.tres: it has no [resource]'
broken cut-to-nothing cut_to_nothing 'actors/flyer.tscn: it does not start with [gd_scene ...]'
broken parent-node-gone parent_node_gone 'the node "Shape" has the parent "Area"'
broken connection-to-nothing connection_to_nothing 'the connection of "hurt" has from="Runner"'
broken value-godot-cannot-read value_godot_cannot_read 'actors/walker.tscn: Godot cannot load it'
broken script-deleted script_deleted 'actors/walker.tscn:3: res://actors/walker.gd is not there'
broken script-parent-gone script_parent_gone 'actors/walker.gd: the script does not compile'
broken class-gone class_gone 'actors/flyer.gd: the script does not compile'
broken script-does-not-compile script_does_not_compile 'score.gd: the script does not compile'
broken autoload-gone autoload_gone 'project.godot: the autoload Score is res://scores.gd, which is not there'

# ----- real projects -------------------------------------------------------------

for folder in ${real[@]+"${real[@]}"}; do
  copy "$folder"; judge "$folder" 0 "SCENECHECK passed"
done

echo "$ran cases, $wrong wrong"
[ "$wrong" -eq 0 ] && [ "$ran" -gt 0 ]
