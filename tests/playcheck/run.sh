#!/usr/bin/env bash
# Tests tools/anticrunch_playcheck.gd and the plain capture of tools/anticrunch_capture.gd
# (skills/game-director/scripts) with a real Godot, on a menu that changes the scene on Enter:
# both used to wait for ever for the menu that was freed (polished-mvp phase 14b). The play-check
# must pass such a game whether the menu reads its input in _process or in _unhandled_input, and
# still fail a game whose scene is freed with nothing in its place; each within a minute.
#
#   GODOT_BIN=/path/to/godot tests/playcheck/run.sh [case ...]
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS="$HERE/../../skills/game-director/scripts"
GODOT="${GODOT_BIN:-}"
[ -n "$GODOT" ] || GODOT="$(command -v godot || command -v godot4 || true)"
[ -n "$GODOT" ] || { echo "Godot was not found. Set GODOT_BIN to its full path." >&2; exit 127; }

WORK="$(mktemp -d "${TMPDIR:-/tmp}/playcheck.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT
P="$WORK/project"
only=("$@")
ran=0; wrong=0

wanted() {
  [ "${#only[@]}" -eq 0 ] && return 0
  local one; for one in "${only[@]}"; do [ "$one" = "$1" ] && return 0; done
  return 1
}

game() { # the menu's script body: how it reacts to Enter
  rm -rf "${P:?}"; mkdir -p "$P/tools"; cp "$TOOLS"/anticrunch_*.gd "$P/tools/"
  printf 'config_version=5\n\n[application]\n\nconfig/name="Menu"\nrun/main_scene="res://menu.tscn"\n' > "$P/project.godot"
  printf '[gd_scene load_steps=2 format=3]\n\n[ext_resource type="Script" path="res://menu.gd" id="1"]\n\n[node name="Menu" type="Control"]\nscript = ExtResource("1")\n' > "$P/menu.tscn"
  printf '[gd_scene format=3]\n\n[node name="Game" type="Node2D"]\n\n[node name="Player" type="Polygon2D" parent="." groups=["player"]]\ncolor = Color(1, 0.5, 0.2, 1)\npolygon = PackedVector2Array(600, 300, 680, 300, 680, 400, 600, 400)\n' > "$P/game.tscn"
  printf 'extends Control\n\n%s\n' "$1" > "$P/menu.gd"
  "$GODOT" --headless --path "$P" --import >/dev/null 2>&1
}

check() { # name, the exit code wanted, words that must be in the output, then the command after godot
  local name="$1" want="$2" words="$3" out code; shift 3
  out="$(timeout 60 "$GODOT" "$@" 2>&1)"; code=$?
  ran=$((ran + 1))
  if [ "$code" -eq "$want" ] && printf '%s' "$out" | grep -qF -- "$words"; then echo "ok    $name"
  else wrong=$((wrong + 1)); echo "WRONG $name: exit $code (124 is the minute running out), wanted $want with: $words"
    printf '%s\n' "$out" | grep -E 'PLAYCHECK|CAPTURE' | head -5 | sed 's/^/      /'; fi
}

PLAY=(--headless --fixed-fps 60 --path "$WORK/project" --script res://tools/anticrunch_playcheck.gd)
POLL='func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_accept"):
		get_tree().change_scene_to_file("res://game.tscn")'
INPUT='func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept"):
		get_tree().change_scene_to_file("res://game.tscn")'
FREED='func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_accept"):
		get_tree().current_scene.queue_free()'

if wanted menu-poll; then game "$POLL"; check menu-poll 0 "PLAYCHECK passed" "${PLAY[@]}"; fi
if wanted menu-input; then game "$INPUT"; check menu-input 0 "PLAYCHECK passed" "${PLAY[@]}"; fi
if wanted scene-freed; then game "$FREED"; check scene-freed 1 "the scene was gone after" "${PLAY[@]}"; fi
if wanted capture-menu; then # the capture photographs the game the menu opened
  game "$POLL"
  check capture-menu 0 "CAPTURE: 3 of 3 pictures saved" --path "$WORK/project" --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- menu
fi

echo "$ran cases, $wrong wrong"
[ "$wrong" -eq 0 ]
