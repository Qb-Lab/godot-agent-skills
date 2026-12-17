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
    printf '%s\n' "$out" | grep -v '^$' | grep -E '^(SCENECHECK|  - )' | head -15 | sed 's/^/      /'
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
uids_not_in_git() {
  echo '*.uid' > .gitignore; find . -name '*.uid' -exec rm {} +
  # Godot makes the same one again for the same path here: another computer made this one.
  echo 'uid://c8fxwq4h2mtpa' > actors/walker.gd.uid
}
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

# What a healthy scene may hold that looks like one of the slips below.
looks_like_a_slip() {
  mkdir -p slips; cat > slips/odd.tscn <<'TSCN'
[gd_scene load_steps=5 format=3]

[ext_resource type="PackedScene" uid="uid://bwalkerscene1" path="res://actors/walker.tscn" id="1"]
[ext_resource type="Script" path="res://slips/odd.gd" id="2"]
[ext_resource type="Texture2D" path="res://ui/panel.svg" id="3"]
; a real comment, with a # and a " in it

[sub_resource type="RectangleShape2D" id="4"]
extents = Vector2(7, 9)

[node name="Odd" type="Node2D"]
script = ExtResource("2")
left_over = 3
picture = ExtResource("3")
target = NodePath("Later")
speed = 60 ; a comment after a value, with a # and // and a "
metadata/link = "http://x/#y // z"
metadata/a#b = 4

[node name="Later" parent="." instance_placeholder="res://actors/walker.tscn"]

[node name="Walker" parent="." instance=ExtResource("1")]
speed = 12.0

[node name="Shape" parent="Walker/Area" index="0"]
shape = SubResource("4")

[node name="Words" type="Label" parent="."]
text = "one
# two
// three
position = four"
modulate = "red"

[node name = "Spaced" type = "Sprite2D" parent = "."]
texture = ExtResource("3")

[node name="Press" type="Button" parent="."]

[node name="Old" type="Sprite" parent="."]
texture = ExtResource("3")

[connection signal="pressed" from="Press" to="." method="_on_press"]
[connection signal="pressed" from="Press" to="Walker" method="hit"]
[connection signal="pressed" from="Press" to="Words" method="queue_free"]
[connection signal="hurt" from="Walker" to="Later" method="_whatever"]

[editable path="Walker"]
TSCN
  printf 'extends CanvasItem\n\n@export var picture: Texture2D\n@export var target: Node\n@export var speed := 1.5\n\nfunc _on_press() -> void:\n\tpass\n' > slips/odd.gd
}
# The types of an extension that is not built for this computer are unknown here only.
type_of_an_extension() {
  mkdir -p addons/ext
  printf '[configuration]\nentry_symbol = "x"\ncompatibility_minimum = "4.1"\n\n[libraries]\nweb.debug.wasm32 = "res://addons/ext/x.wasm"\n' > addons/ext/x.gdextension
  change actors/walker.tscn 's/type="Area2D"/type="SuperArea"/'
}
# A game in C#, checked by a Godot that has none.
scripts_in_csharp() {
  echo 'using Godot; public partial class Coin : Node2D { }' > actors/Coin.cs
  printf '[gd_scene load_steps=2 format=3]\n\n[ext_resource type="Script" path="res://actors/Coin.cs" id="1"]\n\n[node name="Coin" type="Node2D"]\nscript = ExtResource("1")\nWorth = 3\n' > actors/coin.tscn
}
# A scene that is an imported model with a node of it changed, and one more hung into it.
inherits_a_model() {
  printf '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="res://props/lamp.gltf" id="1"]\n\n[node name="Lamp" instance=ExtResource("1")]\n\n[node name="Post" parent="." index="0"]\nvisible = false\n\n[node name="Glow" type="OmniLight3D" parent="Post/Bulb" index="0"]\nlight_energy = 2.0\n' > props/lit_lamp.tscn
}
with_a_bom() { { printf '\357\273\277'; cat actors/walker.gd; } > x; mv x actors/walker.gd; }
project_inside() { mkdir -p old/game; echo 'config_version=5' > old/game/project.godot; echo 'extends Gone' > old/game/a.gd; : > old/game/a.tscn; }
# Every file as Godot writes it, which is not how it was typed.
saved_by_godot() {
  cat > ../save.gd <<'GD'
extends SceneTree
func _init() -> void:
	for path in ["res://actors/walker.tscn", "res://actors/flyer.tscn", "res://levels/level.tscn", "res://ui/theme.tres"]:
		ResourceSaver.save(load(path), path)
	quit()
GD
  "$GODOT" --headless --path . --import >/dev/null 2>&1
  "$GODOT" --headless --path . --script "$(pwd)/../save.gd" >/dev/null 2>&1
}
# What only the editor writes, and what earlier versions of Godot 4 wrote.
saved_by_the_editor() { mkdir -p editor; cp "$HERE"/editor/* editor/; }
# Scripts and scenes that need each other, in folders where the script comes first,
# where the scene does, and where they lie together. Every one works in a game.
scene() { # file, its script, more resources, more lines of the root
  printf '[gd_scene format=3]\n\n[ext_resource type="Script" path="res://%s" id="1"]\n%s\n\n[node name="R" type="Node2D"]\nscript = ExtResource("1")\n%s\n' "$2" "${3:-}" "${4:-}" > "$1"
}
gun() { # folder of the scripts, folder of the scenes; shot.gd is the caller's
  mkdir -p "$1" "$2"; printf 'class_name Gun\nextends Resource\n@export var shot: PackedScene\n@export var damage := 1\n' > "$1/gun.gd"
  printf '[gd_resource type="Resource" script_class="Gun" format=3]\n\n[ext_resource type="Script" path="res://%s/gun.gd" id="1"]\n[ext_resource type="PackedScene" path="res://%s/shot.tscn" id="2"]\n\n[resource]\nscript = ExtResource("1")\nshot = ExtResource("2")\ndamage = 7\n' "$1" "$2" > "$2/gun.tres"
  scene "$2/shot.tscn" "$1/shot.gd"
}
# The same project as a game uses it: each scene made, and what its script preloads read.
reads() { # name of the case just judged, folder of the scenes
  wanted "$1" || return 0
  cat > "$P/reads.gd" <<GD
extends SceneTree
func _initialize() -> void:
	var made := {}
	for name in ["player", "bullet", "blob", "deck", "card", "shot", "all"]:
		made[name] = load("res://$2/%s.tscn" % name).instantiate()
	var whole: bool = made.player.BULLET.instantiate().get_script() != null and made.blob.ME.instantiate().get_script() != null
	whole = whole and made.deck.CARD.instantiate().get_script() != null and made.card.DECK.new() is Node2D
	whole = whole and made.shot.NOTE.get_meta("note") == 4 and made.shot.gun().damage == 7 and made.shot.gun().shot.instantiate() != null
	print("READS ", whole)
	quit()
GD
  ran=$((ran + 1))
  if timeout 60 "$GODOT" --headless --path "$P" --script res://reads.gd 2>&1 | grep -q 'READS true'; then echo "ok    $1, and it plays"
  else wrong=$((wrong + 1)); echo "WRONG $1: what it preloads is not whole in a game"; fi
}
need_each_other() { # folder of the scripts, folder of the scenes
  local a="$1" b="$2"; mkdir -p "$a" "$b"
  printf 'class_name Player\nextends Node2D\nconst BULLET := preload("res://%s/bullet.tscn")\n' "$b" > "$a/player.gd"
  printf 'class_name Bullet\nextends Node2D\nsignal gone\nvar shooter: Player\nfunc fly() -> void:\n\tpass\n' > "$a/bullet.gd"
  scene "$b/player.tscn" "$a/player.gd"; scene "$b/bullet.tscn" "$a/bullet.gd"
  # A scene whose script makes more of it.
  printf 'extends Node2D\nconst ME := preload("res://%s/blob.tscn")\n' "$b" > "$a/blob.gd"; scene "$b/blob.tscn" "$a/blob.gd"
  printf 'class_name Deck\nextends Node2D\nconst CARD := preload("res://%s/card.tscn")\n' "$b" > "$a/deck.gd"; scene "$b/deck.tscn" "$a/deck.gd"
  printf 'extends Node2D\nconst DECK := preload("res://%s/deck.gd")\n' "$a" > "$a/card.gd"; scene "$b/card.tscn" "$a/card.gd"
  # A resource that names the scene whose script uses it, by load(), and one with nothing in it but a note.
  gun "$a" "$b"; printf '[gd_resource type="Resource" format=3]\n\n[resource]\nmetadata/note = 4\n' > "$b/note.tres"
  printf 'extends Node2D\nconst NOTE := preload("res://%s/note.tres")\nfunc gun() -> Gun:\n\treturn load("res://%s/gun.tres")\n' "$b" "$b" > "$a/shot.gd"
  # One that uses the others: what is wrong with them only by order must not spread to it.
  printf '[gd_scene format=3]\n\n[ext_resource type="PackedScene" path="res://%s/bullet.tscn" id="1"]\n\n[node name="All" type="Node2D"]\n\n[node name="B" parent="." instance=ExtResource("1")]\n\n[connection signal="gone" from="B" to="B" method="fly"]\n' "$b" > "$b/all.tscn"
  # And classes that name each other, and an autoload that uses both and is used by them.
  printf 'class_name Cat\nextends Node\nvar foe: Dog\nfunc at(d: Dog) -> Cat:\n\treturn d.foe\n' > "$a/cat.gd"
  printf 'class_name Dog\nextends Node\nvar foe: Cat\nfunc at(c: Cat) -> Dog:\n\treturn c.foe\n' > "$a/dog.gd"
  printf 'extends Node\nvar points := 0\nvar last: Bullet\nconst WALKER := preload("res://actors/walker.tscn")\n' > score.gd
}
script_folder_first() { need_each_other a_scripts z_scenes; }
scene_folder_first() { need_each_other z_scripts a_scenes; }
in_one_folder() { need_each_other things things; }
signal_made_by_the_script() {
  mkdir -p odd; printf 'extends Node2D\nfunc _init() -> void:\n\tadd_user_signal("blown")\n' > odd/horn.gd
  scene odd/horn.tscn odd/horn.gd '' '[connection signal="blown" from="." to="." method="queue_free"]'
}
editor_node_in_a_tool() { mkdir -p dev; printf '[gd_scene format=3]\n\n[node name="T" type="EditorFileDialog"]\n' > dev/tool.tscn; }
# Its class is used by the game too.
addon_autoloaded() {
  mkdir -p addons/log; printf 'class_name LogBook\nextends Node\n' > addons/log/log.gd
  printf 'extends LogBook\n' > actors/diary.gd
  change project.godot 's#^Score=.*#&\nLog="*res://addons/log/log.gd"#'
}

healthy as-it-is as_it_is ": 4 scenes and resources, 5 scripts"
healthy without-uids without_uids
healthy uids-not-in-git uids_not_in_git
healthy moved-with-its-uid moved_with_its_uid
healthy windows-line-ends windows_line_ends
healthy broken-addon broken_addon
healthy editor-and-other-scripts editor_and_other_scripts
healthy looks-like-a-slip looks_like_a_slip
healthy type-of-an-extension type_of_an_extension
healthy scripts-in-csharp scripts_in_csharp
healthy addon-autoloaded addon_autoloaded
healthy inherits-a-model inherits_a_model
healthy with-a-bom with_a_bom
healthy project-inside project_inside
healthy saved-by-godot saved_by_godot
healthy saved-by-the-editor saved_by_the_editor
healthy script-folder-first script_folder_first; reads script-folder-first z_scenes
healthy scene-folder-first scene_folder_first; reads scene-folder-first a_scenes
healthy in-one-folder in_one_folder; reads in-one-folder things
healthy signal-made-by-the-script signal_made_by_the_script
healthy editor-node-in-a-tool editor_node_in_a_tool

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

addon_autoloaded_broken() { addon_autoloaded; echo 'extends Gone' > addons/log/log.gd; }

# Scenes that the main scene does not reach, with the slips a model makes when it
# types one. Godot makes something of nearly all of them, and says nothing.
EXT='[ext_resource type="PackedScene" uid="uid://bwalkerscene1" path="res://actors/walker.tscn" id="1"]
[ext_resource type="Texture2D" path="res://ui/panel.svg" id="2"]
[ext_resource type="Script" uid="uid://xvbgl12vsrqq" path="res://actors/walker.gd" id="3"]
'
ROOT='[node name="Boss" type="Node2D"]
'
boss() { printf '[gd_scene format=3]\n\n%s\n%s\n' "$EXT" "$1" > levels/boss.tscn; }
slip() { # name, the nodes of the scene, the words of the finding
  wanted "$1" || return 0
  copy "$HERE/project"; (cd "$P" && boss "$2"); judge "$1" 1 "$3"
}

slip root-with-parent '[node name="Boss" type="Node2D" parent="."]' 'levels/boss.tscn:7: the first node, "Boss", has a parent'
slip root-without-type '[node name="Boss"]' 'levels/boss.tscn:7: the root "Boss" has no type'
slip instance-a-path "$ROOT"'[node name="W" parent="." instance="res://actors/walker.tscn"]' 'levels/boss.tscn:8: the instance of "W" is res://actors/walker.tscn, which is no scene'
slip instance-an-id "$ROOT"'[node name="W" parent="." instance="1"]' 'levels/boss.tscn:8: the instance of "W" is 1, which is no scene'
slip instance-a-picture "$ROOT"'[node name="W" parent="." instance=ExtResource("2")]' 'levels/boss.tscn:8: the instance of "W" is ExtResource("2"), which is no scene'
slip type-unknown "$ROOT"'[node name="S" type="AnimatedSprite2" parent="."]' 'levels/boss.tscn:8: the node "S" is a AnimatedSprite2, and Godot has no such type'
slip type-of-the-root-unknown '[node name="Boss" type="CharacterBody2"]' 'levels/boss.tscn:7: the node "Boss" is a CharacterBody2'
slip property-unknown-of-an-old-type "$ROOT"'[node name="S" type="Sprite" parent="."]
txture = ExtResource("2")' 'a Sprite2D has no property "txture"'
slip type-a-script-class "$ROOT"'[node name="S" type="Actor" parent="."]' 'It is the class of a script'
slip type-a-resource "$ROOT"'[node name="S" type="RectangleShape2D" parent="."]' 'Godot has no such type of node'
slip no-type "$ROOT"'[node name="S" parent="."]' 'levels/boss.tscn:8: the node "S" has no type and no instance'
slip no-such-node-in-the-instance "$ROOT"'[node name="W" parent="." instance=ExtResource("1")]
[node name="Shap" parent="W/Area"]' 'levels/boss.tscn:9: the node "W/Area/Shap" has no type and no instance'
slip node-twice "$ROOT"'[node name="S" type="Node2D" parent="."]
[node name="S" type="Node2D" parent="."]' 'levels/boss.tscn:9: the node "S" is there already (line 8)'
slip comment-hash "$ROOT"'script = ExtResource("3")
# fast
speed = 60.0' 'levels/boss.tscn:9: "# fast" is no comment'
slip comment-slashes "$ROOT"'script = ExtResource("3")
// fast
speed = 60.0' 'levels/boss.tscn:9: "// fast" is no comment'
slip comment-after-a-value "$ROOT"'position = Vector2(1, 2) # left
rotation = 1.0' 'levels/boss.tscn:8: "# left" is no comment'
slip comment-glued-to-a-number "$ROOT"'rotation = 1.5#fast
position = Vector2(3, 4)' 'levels/boss.tscn:8: "#fast" is no comment'
slip comment-glued-to-a-bracket "$ROOT"'script = ExtResource("3")
position = Vector2(3, 4)//fast
speed = 60.0' 'levels/boss.tscn:9: "//fast" is no comment'
slip no-equals-sign "$ROOT"'position: Vector2(1, 2)
rotation = 1.0' 'levels/boss.tscn:8: "position: Vector2(1, 2)" is no property'
slip script-a-path "$ROOT"'script = "res://actors/walker.gd"' 'levels/boss.tscn:7: the node "Boss": its script is "res://actors/walker.gd"'
slip script-a-picture "$ROOT"'script = ExtResource("2")' 'its script is a CompressedTexture2D'
slip script-for-another-type '[node name="Boss" type="Control"]
script = ExtResource("3")' 'its script extends Node2D, and the node is a Control'
slip property-unknown "$ROOT"'postion = Vector2(1, 2)' 'a Node2D has no property "postion"'
slip property-a-path "$ROOT"'[node name="S" type="Sprite2D" parent="."]
texture = "res://ui/panel.svg"' 'the node "S": texture is "res://ui/panel.svg"'
slip property-another-resource "$ROOT"'[node name="S" type="Sprite2D" parent="."]
texture = ExtResource("1")' 'the node "S": texture is a PackedScene (walker.tscn)'
slip property-a-number "$ROOT"'scale = 2' 'scale is 2 (a int), and must be a Vector2'
slip property-of-a-script "$ROOT"'script = ExtResource("3")
speed = "fast"' 'speed is "fast" (a String), and must be a float'
slip property-in-the-instance "$ROOT"'[node name="W" parent="." instance=ExtResource("1")]
position = 5' 'the node "W": position is 5'
slip property-of-a-sub-resource '[sub_resource type="CircleShape2D" id="4"]
radus = 4.0

'"$ROOT" 'levels/boss.tscn:8: a CircleShape2D has no property "radus"'
slip signal-unknown "$ROOT"'[node name="B" type="Button" parent="."]
[connection signal="clicked" from="B" to="." method="queue_free"]' 'levels/boss.tscn:9: the connection of "clicked": the node "B" has no such signal'
slip method-unknown "$ROOT"'script = ExtResource("3")
[node name="B" type="Button" parent="."]
[connection signal="pressed" from="B" to="." method="_on_b_pressed"]' 'levels/boss.tscn:10: the connection of "pressed" calls _on_b_pressed(), which the node "." does not have'
slip method-unknown-in-the-instance "$ROOT"'[node name="W" parent="." instance=ExtResource("1")]
[connection signal="hurt" from="W" to="W" method="_on_hurt"]' 'calls _on_hurt(), which the node "W" does not have'
slip script-inside-does-not-compile '[sub_resource type="GDScript" id="4"]
script/source = "extends Node2D
func x(:
"

'"$ROOT"'script = SubResource("4")' 'levels/boss.tscn: Godot cannot load all of it'

picture_of_words() { echo 'a picture will be here' > ui/fake.png; boss "${ROOT}texture = null"; change levels/boss.tscn 's#panel.svg#fake.png#'; }
picture_a_text() { echo 'notes' > ui/notes.txt; boss "$ROOT"; change levels/boss.tscn 's#panel.svg#notes.txt#'; }
holds_itself() { boss "$ROOT"'[node name="W" parent="." instance=ExtResource("1")]'; change levels/boss.tscn 's#uid="uid://bwalkerscene1" path="res://actors/walker.tscn"#path="res://levels/boss.tscn"#'; }
hold_each_other() { holds_itself; sed 's#levels/boss#levels/lair#' levels/boss.tscn > levels/lair.tscn; mv levels/boss.tscn x; sed 's#levels/boss#levels/lair#' x > levels/boss.tscn; sed 's#levels/lair#levels/boss#' levels/lair.tscn > x; mv x levels/lair.tscn; }
broken picture-of-words picture_of_words 'levels/boss.tscn: Godot cannot load all of it'
broken picture-a-text picture_a_text 'levels/boss.tscn: Godot cannot load all of it'
broken scene-holds-itself holds_itself 'levels/boss.tscn: Godot cannot load all of it'
broken scenes-hold-each-other hold_each_other 'Godot cannot load all of it'
# Godot says nothing at all about this one, in any order.
scenes_preload_each_other() {
  mkdir -p duel; printf 'extends Node2D\nconst B := preload("res://duel/b.tscn")\n' > duel/a.gd; printf 'extends Node2D\nconst A := preload("res://duel/a.tscn")\n' > duel/b.gd
  scene duel/a.tscn duel/a.gd; scene duel/b.tscn duel/b.gd
}
# The pattern of two levels with a door to each other.
scenes_export_each_other() {
  mkdir -p duel; printf 'extends Node2D\n@export var next: PackedScene\n' > duel/door.gd
  scene duel/a.tscn duel/door.gd '[ext_resource type="PackedScene" path="res://duel/b.tscn" id="2"]' 'next = ExtResource("2")'
  scene duel/b.tscn duel/door.gd '[ext_resource type="PackedScene" path="res://duel/a.tscn" id="2"]' 'next = ExtResource("2")'
}
preload_gone() { script_folder_first; rm z_scenes/bullet.tscn; }
preload_damaged() { script_folder_first; head -c 120 z_scenes/bullet.tscn > x; mv x z_scenes/bullet.tscn; }
preload_lost_its_picture() { script_folder_first; echo words > ui/fake.png; scene z_scenes/bullet.tscn a_scripts/bullet.gd '[ext_resource type="Texture2D" path="res://ui/fake.png" id="2"]'; }
# A resource that names the scene whose script preloads it.
needs_its_gun() { gun arms arms; printf 'extends Node2D\n%s\n' "$1" > arms/shot.gd; }
resource_and_scene() { needs_its_gun 'const GUN := preload("res://arms/gun.tres")'; }
resource_and_scene_held() { resource_and_scene; change levels/level.tscn 's#^\[ext_resource type="Theme".*#&\n[ext_resource type="Resource" path="res://arms/gun.tres" id="9"]#; s#^\[node name="Level".*#&\nmetadata/gun = ExtResource("9")#'; }
resource_in_a_list() { resource_and_scene_held; needs_its_gun 'const GUNS := [{"first": preload("res://arms/gun.tres")}]'; }
# One of Godot's own types is emptied too.
tiles_and_scene() {
  mkdir -p arms; printf 'extends Node2D\nconst TILES := preload("res://arms/tiles.tres")\n' > arms/tile.gd; scene arms/tile.tscn arms/tile.gd
  printf '[gd_resource type="TileSet" format=3]\n\n[ext_resource type="PackedScene" path="res://arms/tile.tscn" id="1"]\n\n[sub_resource type="TileSetScenesCollectionSource" id="2"]\nscenes/1/scene = ExtResource("1")\n\n[resource]\nsources/0 = SubResource("2")\n' > arms/tiles.tres
}
# One other order that never ends. It takes a minute.
order_hangs() {
  ext_gone_in_silence; printf 'extends Node2D\nstatic var x := wait()\nstatic func wait() -> int:\n\twhile OS.get_cmdline_user_args().has("order"):\n\t\tpass\n\treturn 1\n' > duel/hang.gd
  change project.godot 's#^run/main_scene.*##'
}
ext_gone_in_silence() { mkdir -p duel; echo words > ui/fake.png; scene duel/a.tscn duel/hang.gd '[ext_resource type="Texture2D" path="res://ui/fake.png" id="2"]'; }
# Loaded by Godot before the check can listen, and kept.
autoload_keeps_a_scene() { autoload_lost_its_picture; change project.godot '/^Hud=/d'; echo 'const HUD := preload("res://hud.tscn")' >> score.gd; }
autoload_lost_its_picture() { echo words > ui/fake.png; scene hud.tscn actors/flyer.gd '[ext_resource type="Texture2D" path="res://ui/fake.png" id="2"]'; change project.godot 's#^Score=.*#&\nHud="*res://hud.tscn"#'; }
main_scene_lost_its_picture() { echo words > ui/fake.png; change levels/level.tscn 's#^\[ext_resource type="Theme".*#&\n[ext_resource type="Texture2D" path="res://ui/fake.png" id="9"]#'; }
broken scenes-preload-each-other scenes_preload_each_other 'is empty: that scene needs this script to load, in a circle'
broken scenes-export-each-other scenes_export_each_other 'duel/a.tscn: Godot cannot load all of it'
broken preload-gone preload_gone 'a_scripts/player.gd: the script does not compile'
broken preload-damaged preload_damaged 'z_scenes/bullet.tscn: '
broken preload-lost-its-picture preload_lost_its_picture 'z_scenes/bullet.tscn: Godot cannot load all of it'
broken autoload-lost-its-picture autoload_lost_its_picture 'hud.tscn: Godot cannot load all of it'
broken autoload-keeps-a-scene autoload_keeps_a_scene 'hud.tscn: Godot cannot load all of it'
broken resource-and-scene resource_and_scene 'arms/shot.'
broken resource-and-scene-held resource_and_scene_held 'arms/shot.gd: what is preloaded as GUN is empty'
broken resource-in-a-list resource_in_a_list 'arms/shot.gd: what is preloaded as GUNS is empty'
broken tiles-and-scene tiles_and_scene 'arms/tile.'
broken order-hangs order_hangs 'duel/a.tscn: Godot cannot load all of it'
broken main-scene-lost-its-picture main_scene_lost_its_picture 'levels/level.tscn: Godot cannot load all of it'
broken addon-autoloaded-broken addon_autoloaded_broken 'addons/log/log.gd: the script does not compile'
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
