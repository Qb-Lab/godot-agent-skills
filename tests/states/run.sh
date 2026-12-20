#!/usr/bin/env bash
# Tests tools/anticrunch_states.gd and the beauty and ui modes of tools/anticrunch_capture.gd
# (skills/game-director/scripts) with a real Godot, on copies of the fixture game beside this
# file (project/): as it is, and changed in one way each. Each case says the exit code it wants
# and, for the states check, exactly which findings (expected/<case>.txt, one id a line). Godot
# draws in a window of its own for each run: it cannot draw with --headless.
#
#   GODOT_BIN=/path/to/godot tests/states/run.sh [case ...]
#
# Cases are named as below; without any, all run. Exit 0 when everything came out as it should.
# The fixture's own saved files (user://, app_userdata/StFixture) are used and put back.
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS="$HERE/../../skills/game-director/scripts"
GODOT="${GODOT_BIN:-}"
[ -n "$GODOT" ] || GODOT="$(command -v godot || command -v godot4 || true)"
[ -n "$GODOT" ] || { echo "Godot was not found. Set GODOT_BIN to its full path." >&2; exit 127; }
PY="$HERE/../../hooks/py.sh"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/states-check.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT
P="$WORK/project"

only=("$@")
ran=0; wrong=0

wanted() {
  [ "${#only[@]}" -eq 0 ] && return 0
  local one; for one in "${only[@]}"; do [ "$one" = "$1" ] && return 0; done
  return 1
}

copy() { # a fresh copy of the fixture with Anticrunch's tools in it, imported
  rm -rf "${P:?}"; mkdir -p "$P"
  tar -C "$HERE/project" --exclude=./.godot -cf - . | tar -C "$P" -xf -
  mkdir -p "$P/tools"; cp "$TOOLS"/anticrunch_*.gd "$P/tools/"
}

import() { "$GODOT" --headless --path "$P" --import >/dev/null 2>&1; }

user_dir() { # the fixture's user:// as this machine has it
  "$GODOT" --headless --path "$P" --script res://tools/userdir.gd 2>/dev/null | sed -n 's/^USERDIR //p' | tr -d '\r'
}

ids() { # the ids of a report, sorted, one a line
  "$PY" -c 'import json,sys; [print(f["id"]) for f in sorted(json.load(open(sys.argv[1]))["findings"], key=lambda f: f["id"])]' "$1" | tr -d '\r'
}

ok() { ran=$((ran + 1)); echo "ok    $1"; }
bad() { ran=$((ran + 1)); wrong=$((wrong + 1)); echo "WRONG $1: $2"; [ -n "${3:-}" ] && printf '%s\n' "$3" | grep -E '^STATES|^CAPTURE|^INSTALL|^BUSES' | head -20 | sed 's/^/      /'; }

states() { # name, the exit code wanted; the findings wanted are expected/<name>.txt
  local name="$1" want="$2" out code got expect
  import
  out="$("$GODOT" --headless --path "$P" --script res://tools/anticrunch_states.gd 2>&1)"; code=$?
  if [ "$code" -ne "$want" ]; then bad "$name" "exit $code, wanted $want" "$out"; return; fi
  if [ "$want" -eq 2 ]; then ok "$name"; return; fi
  got="$(ids "$P/.anticrunch/work/final/states.json")"
  expect="$(grep -v '^#' "$HERE/expected/$name.txt" | sed '/^$/d' | sort)"
  if [ "$got" != "$expect" ]; then
    bad "$name" "the findings differ" "$(diff <(printf '%s\n' "$expect") <(printf '%s\n' "$got") | sed 's/^/STATES diff /')"
    return
  fi
  ok "$name"
  parity "$name" "$got"
}

# The rules are those of Unreal's judge, written again in GDScript (a Godot user may have no
# Python). Where unreal-agent-skills is checked out beside this repo, the same two runs are judged
# by its states.py too, and both must find the same, but for what each engine has of its own:
# Godot's Theme, draw_string, audio bus and play-through rules, and the scans of each engine's own
# source for keys read by name; Unreal's Enhanced Input and UMG.
STATES_PY="$HERE/../../../unreal-agent-skills/skills/unreal-verify/scripts/states.py"
OWN='^(input-enhanced|input-actions|input-raw-.*|hud-.*|ui-draw-.*|.*-theme|.*-override|settings-volume-bus|playthrough-.*)$'
# Runs states.py cannot judge, on purpose: their play-through did not pass (states.py exits 2 then,
# the GDScript judge says so as `playthrough-<size>` and judges what was reached).
JUDGED_APART=" stuck-playthrough "
parity() { # name, the ids the GDScript judge found
  [ -f "$STATES_PY" ] || return 0
  local Q="$WORK/parity" theirs ours code
  rm -rf "$Q"; mkdir -p "$Q/.anticrunch/work/final"
  cp -r "$P/.anticrunch/work/final/states" "$Q/.anticrunch/work/final/"
  [ -d "$P/docs" ] && cp -r "$P/docs" "$Q/"
  [ -d "$P/.anticrunch/contract" ] && cp -r "$P/.anticrunch/contract" "$Q/.anticrunch/"
  "$PY" "$STATES_PY" "$Q" >/dev/null 2>&1; code=$?
  case "$JUDGED_APART" in
    *" $1 "*)
      if [ "$code" -eq 2 ] && [ ! -f "$Q/.anticrunch/work/final/states.json" ] && printf '%s\n' "$2" | grep -q '^playthrough-'; then
        ok "$1, which states.py cannot judge (exit 2), as meant"
      else bad "$1, as states.py judges it" "meant to be exit 2 there and a play-through finding here; states.py exited $code"; fi
      return ;;
  esac
  if { [ "$code" -ne 0 ] && [ "$code" -ne 10 ]; } || [ ! -f "$Q/.anticrunch/work/final/states.json" ]; then
    bad "$1, as states.py judges it" "states.py exited $code$([ -f "$Q/.anticrunch/work/final/states.json" ] || echo ' and wrote no report')"
    return
  fi
  theirs="$(ids "$Q/.anticrunch/work/final/states.json" | grep -Ev "$OWN")"
  ours="$(printf '%s\n' "$2" | grep -Ev "$OWN")"
  if [ "$theirs" = "$ours" ]; then ok "$1, as states.py judges it"; else
    bad "$1, as states.py judges it" "the two judges differ" "$(diff <(printf '%s\n' "$ours") <(printf '%s\n' "$theirs") | sed 's/^/STATES diff /')"
  fi
}

variant() { mkdir -p "$P/variants"; echo on > "$P/variants/$1.txt"; }

# ---- the states check ---------------------------------------------------------------------------

if wanted full; then copy; states full 0; fi
if wanted no-pause; then copy; variant no-pause; states no-pause 10; fi
if wanted low-contrast; then copy; variant low-contrast; states low-contrast 10; fi
if wanted no-save; then copy; variant no-save; states no-save 10; fi
if wanted silent-volume; then copy; variant silent-volume; states silent-volume 10; fi
if wanted no-gamepad; then copy; variant no-gamepad; states no-gamepad 10; fi

if wanted no-theme; then # no Theme anywhere: Godot's default styles every screen
  copy; sed -i '/^theme\/custom=/d' "$P/project.godot"; states no-theme 10
fi

if wanted override; then # one text coloured by hand
  copy
  "$PY" - "$P/main.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace('text = "Press Escape to go back to the game"', 'theme_override_colors/font_color = Color(1, 0.9, 0.6, 1)\ntext = "Press Escape to go back to the game"')
open(path, "w", newline="\n").write(text)
PY
  states override 10
fi

if wanted labelsettings; then # the hint styled by a LabelSettings of size 7: by hand, and too small
  copy
  "$PY" - "$P/main.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace("load_steps=5", "load_steps=6", 1)
text = text.replace('[node name="Main"', '[sub_resource type="LabelSettings" id="small"]\nfont_size = 7\nfont_color = Color(0.85, 0.88, 0.92, 1)\n\n[node name="Main"', 1)
text = text.replace('text = "Press Escape to go back to the game"', 'label_settings = SubResource("small")\ntext = "Press Escape to go back to the game"')
open(path, "w", newline="\n").write(text)
PY
  states labelsettings 10
fi

if wanted richtext-bbcode; then # the hint a RichTextLabel sized with BBCode: by hand, and measured at its real size
  copy
  "$PY" - "$P/main.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
old = '[node name="Hint" type="Label" parent="Screens/PauseScreen/Center/Panel/Rows"]\nlayout_mode = 2\ntheme_type_variation = &"Hint"\ntext = "Press Escape to go back to the game"\nhorizontal_alignment = 1\n'
assert old in text
text = text.replace(old, '[node name="Hint" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\nlayout_mode = 2\nbbcode_enabled = true\nfit_content = true\ntext = "[center][font_size=7]Press Escape to go back to the game[/font_size][/center]"\n')
open(path, "w", newline="\n").write(text)
PY
  sed -i 's/^\t\t\$Screens\/PauseScreen\/Center\/Panel\/Rows\/Hint.theme_type_variation = &"DimHint"/\t\tpass/' "$P/main.gd"
  states richtext-bbcode 10
fi

hint_as() { # the pause hint's node replaced by the given lines of .tscn
  "$PY" - "$P/main.tscn" "$1" <<'PY'
import sys
path, lines = sys.argv[1], sys.argv[2].replace("\\n", "\n")
text = open(path).read()
old = '[node name="Hint" type="Label" parent="Screens/PauseScreen/Center/Panel/Rows"]\nlayout_mode = 2\ntheme_type_variation = &"Hint"\ntext = "Press Escape to go back to the game"\nhorizontal_alignment = 1\n'
assert old in text
text = text.replace(old, lines)
open(path, "w", newline="\n").write(text)
PY
}

if wanted richtext-code-size; then # a RichTextLabel sized in code (push_font_size 7) in a box taller than its text
  copy
  hint_as '[node name="Hint" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(380, 40)\nlayout_mode = 2\nfit_content = true\n'
  printf '\nfunc _enter_tree() -> void:\n\tvar hint := get_node("Screens/PauseScreen/Center/Panel/Rows/Hint") as RichTextLabel\n\thint.push_font_size(7)\n\thint.add_text("Press Escape to go back to the game")\n\thint.pop()\n' >> "$P/main.gd"
  states richtext-code-size 10
fi

if wanted bbcode-tall; then # [font_size=7] on a second line in a tall box: the BBCode size rule alone finds it
  copy
  hint_as '[node name="Hint" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(380, 90)\nlayout_mode = 2\nbbcode_enabled = true\ntext = "[center]Press Escape to go back\n[font_size=7]to the game[/font_size][/center]"\n'
  states bbcode-tall 10
fi

if wanted append-bbcode; then # BBCode added from code: [font_size=7] on the second line, by append_text
  copy
  hint_as '[node name="Hint" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(380, 40)\nlayout_mode = 2\nbbcode_enabled = true\nfit_content = true\n'
  printf '\nfunc _enter_tree() -> void:\n\tvar hint := get_node("Screens/PauseScreen/Center/Panel/Rows/Hint") as RichTextLabel\n\thint.append_text("[center]Press Escape to go back\\n[font_size=7]to the game[/font_size][/center]")\n' >> "$P/main.gd"
  states append-bbcode 10
fi

if wanted mixed-push; then # push_font_size(7) on the second of two lines: its own line is measured
  copy
  hint_as '[node name="Hint" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(380, 40)\nlayout_mode = 2\nfit_content = true\n'
  printf '\nfunc _enter_tree() -> void:\n\tvar hint := get_node("Screens/PauseScreen/Center/Panel/Rows/Hint") as RichTextLabel\n\thint.add_text("Press Escape to go back\\n")\n\thint.push_font_size(7)\n\thint.add_text("to the game")\n\thint.pop()\n' >> "$P/main.gd"
  states mixed-push 10
fi

if wanted wrapped-fit; then # no false alarm: a RichTextLabel with fit_content wrapped over several lines
  copy
  hint_as '[node name="Hint" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(300, 0)\nlayout_mode = 2\nfit_content = true\ntext = "Press Escape to go back to the game where you left it. The round waits for you and nothing moves while this screen is open, so take your time."\n'
  states wrapped-fit 0
fi

if wanted wrapped-texts; then # no false alarm: a wrapped Label of two lines and a RichTextLabel without fit_content
  copy
  hint_as '[node name="Hint" type="Label" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(300, 0)\nlayout_mode = 2\ntheme_type_variation = &"Hint"\ntext = "Press Escape to go back to the game where you left it"\nhorizontal_alignment = 1\nautowrap_mode = 3\n\n[node name="Note" type="RichTextLabel" parent="Screens/PauseScreen/Center/Panel/Rows"]\ncustom_minimum_size = Vector2(380, 90)\nlayout_mode = 2\ntext = "The round waits for you. Nothing moves while this is open."\n'
  states wrapped-texts 0
fi

if wanted focus-override; then # the chosen button's focus colour set on the node
  copy
  "$PY" - "$P/main.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace('[node name="PlayButton" type="Button" parent="Screens/TitleScreen/Center/Panel/Rows"]\n', '[node name="PlayButton" type="Button" parent="Screens/TitleScreen/Center/Panel/Rows"]\ntheme_override_colors/font_focus_color = Color(1, 1, 0.2, 1)\n')
open(path, "w", newline="\n").write(text)
PY
  states focus-override 10
fi

if wanted resize-late; then # the game sets its window to 1000 x 600 0.3 s in: not judged as 1920 x 1080
  copy; variant resize-late; import
  out="$("$GODOT" --headless --path "$P" --script res://tools/anticrunch_states.gd 2>&1)"; code=$?
  if [ "$code" -eq 2 ] && printf '%s' "$out" | grep -q 'was drawn at'; then ok resize-late; else bad resize-late "exit $code" "$out"; fi
fi

if wanted match-keycode; then # a key read by its name in a match
  copy
  printf '\nfunc _input(event: InputEvent) -> void:\n\tif event is InputEventKey:\n\t\tmatch event.keycode:\n\t\t\tKEY_E:\n\t\t\t\tpass\n' >> "$P/main.gd"
  states match-keycode 10
fi

if wanted drawn-hud; then # the HUD drawn with draw_string on a Node2D, no Control named Hud
  copy
  "$PY" - "$P/main.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace('[node name="Hud" type="Control" parent="Hud"]', '[node name="Overlay" type="Control" parent="Hud"]')
text = text.replace('parent="Hud/Hud', 'parent="Hud/Overlay')
text = text.replace('[node name="Hero" type="Sprite2D" parent="World"', '[node name="Score" type="Node2D" parent="World"]\nscript = ExtResource("5")\n\n[node name="Hero" type="Sprite2D" parent="World"')
text = text.replace('[ext_resource type="Texture2D" path="res://art/hill.svg" id="4"]', '[ext_resource type="Texture2D" path="res://art/hill.svg" id="4"]\n[ext_resource type="Script" path="res://drawn_score.gd" id="5"]')
text = text.replace("load_steps=5", "load_steps=6")
open(path, "w", newline="\n").write(text)
PY
  sed -i 's#\$Hud/Hud#$Hud/Overlay#g' "$P/main.gd"
  printf 'extends Node2D\n\nfunc _draw() -> void:\n\tdraw_string(ThemeDB.fallback_font, Vector2(40, 60), "Collected 0 / 3")\n' > "$P/drawn_score.gd"
  states drawn-hud 10
fi

if wanted raw-keys; then # a key read by its name
  copy
  printf '\nfunc _physics_process(_delta: float) -> void:\n\tif Input.is_key_pressed(KEY_E):\n\t\tpass\n' >> "$P/main.gd"
  states raw-keys 10
fi

if wanted no-playthrough; then # pressed blindly
  copy; rm "$P/playthrough.gd"; states no-playthrough 10
fi

if wanted stuck-playthrough; then # a play-through that waits for a screen the game never shows
  copy; sed -i 's/if run.state() == "win":/if run.state() == "nowhere":/' "$P/playthrough.gd"; states stuck-playthrough 10
fi

if wanted contract; then # the contract asks for no pause screen, and none is there
  copy; variant no-pause; mkdir -p "$P/docs/design"
  printf '{ "states": ["title", "play", "settings", "fail", "retry", "win"] }\n' > "$P/docs/design/CONTRACT.json"
  states contract 0
fi

if wanted contract-kept; then # the newest revision Anticrunch kept wins over the working copy
  copy; variant no-pause; mkdir -p "$P/docs/design" "$P/.anticrunch/contract"
  printf '{ "states": ["title", "play", "settings", "fail", "retry", "win"] }\n' > "$P/docs/design/CONTRACT.json"
  printf '{ "states": ["title", "play", "pause"] }\n' > "$P/.anticrunch/contract/rev-1.json"
  printf '{ "states": ["title", "play", "pause", "win"] }\n' > "$P/.anticrunch/contract/rev-2.json"
  states contract-kept 10
fi

if wanted contract-unreadable; then
  copy; mkdir -p "$P/docs/design"; printf '{ "states": "all" }\n' > "$P/docs/design/CONTRACT.json"
  states contract-unreadable 2
fi

if wanted saves-kept; then # the player's own settings are put aside and back; a crashed check's put back first
  copy
  printf 'extends SceneTree\nfunc _initialize() -> void:\n\tprint("USERDIR " + OS.get_user_data_dir())\n\tquit()\n' > "$P/tools/userdir.gd"
  import
  U="$(user_dir)"
  if [ -z "$U" ]; then bad saves-kept "the fixture's user folder could not be told"; else
    rm -rf "$U.states-aside" "$U.states-crashed"; mkdir -p "$U"
    printf '[audio]\n\nvolume=0.3\n' > "$U/settings.cfg"
    "$GODOT" --headless --path "$P" --script res://tools/anticrunch_states.gd >/dev/null 2>&1
    first="$("$PY" -c 'import json,sys; print(json.load(open(sys.argv[1]))["settings"][0]["entry"]["values"][0]["value"])' "$P/.anticrunch/work/final/states/1080/flow.json")"
    if ! grep -q 'volume=0.3' "$U/settings.cfg"; then bad saves-kept "the player's settings.cfg was changed"
    elif [ "$first" != "1.0" ]; then bad saves-kept "the first run started from the player's settings ($first), not a new player's"
    else
      # A check that crashed left the player's file aside, and its runs' file in the folder.
      mkdir -p "$U.states-aside"; mv "$U/settings.cfg" "$U.states-aside/settings.cfg"
      printf '[audio]\n\nvolume=0.9\n' > "$U/settings.cfg"
      "$GODOT" --headless --path "$P" --script res://tools/anticrunch_states.gd >/dev/null 2>&1
      if grep -q 'volume=0.3' "$U/settings.cfg" 2>/dev/null && grep -q 'volume=0.9' "$U.states-crashed/settings.cfg" 2>/dev/null \
        && [ ! -e "$U.states-aside" ]; then ok saves-kept
      else bad saves-kept "a crashed check's leftovers were not put back, or its runs' file was lost"; fi
    fi
    rm -rf "$U.states-crashed"; rm -f "$U/settings.cfg"
  fi
fi

if wanted headless-run; then # a run started with --headless draws nothing and says so
  copy; import
  out="$("$GODOT" --headless --path "$P" --script res://tools/anticrunch_states.gd -- run "$P/r" 2>&1)"; code=$?
  if [ "$code" -eq 2 ] && printf '%s' "$out" | grep -q 'draws nothing'; then ok headless-run; else bad headless-run "exit $code" "$out"; fi
fi

# ---- the captures -------------------------------------------------------------------------------

if wanted beauty; then # three to five views without the HUD, one with it, and the screens
  copy; import
  out="$("$GODOT" --path "$P" --resolution 1920x1080 --fixed-fps 60 --script res://tools/anticrunch_capture.gd -- final-build-1-look beauty 2>&1)"; code=$?
  D="$P/.anticrunch/work/final-build-1-look"
  views=$(ls "$D/beauty/"main-*.png 2>/dev/null | wc -l)
  screens=$(ls "$D/screens/"*.png 2>/dev/null | wc -l)
  sizes="$("$PY" - "$D" <<'PY'
import struct, sys, glob
bad = []
for f in glob.glob(sys.argv[1] + "/beauty/*.png") + glob.glob(sys.argv[1] + "/hud/*.png"):
    w, h = struct.unpack(">II", open(f, "rb").read()[16:24])
    if (w, h) != (1920, 1080):
        bad.append("%s %dx%d" % (f, w, h))
print(" ".join(bad))
PY
)"
  if [ "$code" -eq 0 ] && [ "$views" -ge 3 ] && [ "$views" -le 5 ] && [ -f "$D/hud/main.png" ] && [ "$screens" -eq 6 ] \
    && [ -f "$D/beauty/views.txt" ] && [ -z "$sizes" ]; then ok beauty
  else bad beauty "exit $code, $views views, $screens screens, sizes: ${sizes:-right}" "$out"; fi
fi

if wanted beauty-none; then # a game that never reaches play has no beauty pictures
  copy; import
  sed -i 's/ groups=\["player"\]//' "$P/main.tscn"
  out="$("$GODOT" --path "$P" --resolution 1920x1080 --fixed-fps 60 --script res://tools/anticrunch_capture.gd -- final-build-1-look beauty 2>&1)"; code=$?
  if [ "$code" -eq 1 ] && printf '%s' "$out" | grep -q 'no level was photographed'; then ok beauty-none; else bad beauty-none "exit $code" "$out"; fi
fi

if wanted beauty-saves; then # the beauty capture plays with a new player's saved files, never the player's own
  copy
  printf 'extends SceneTree\nfunc _initialize() -> void:\n\tprint("USERDIR " + OS.get_user_data_dir())\n\tquit()\n' > "$P/tools/userdir.gd"
  import; U="$(user_dir)"
  rm -rf "$U.states-aside" "$U.states-crashed"; mkdir -p "$U"; printf '[audio]\n\nvolume=0.3\n' > "$U/settings.cfg"
  "$GODOT" --path "$P" --resolution 1920x1080 --fixed-fps 60 --script res://tools/anticrunch_capture.gd -- final-build-1-look beauty >/dev/null 2>&1; code=$?
  if [ "$code" -eq 0 ] && grep -q 'volume=0.3' "$U/settings.cfg" && [ ! -e "$U.states-aside" ]; then ok beauty-saves
  else bad beauty-saves "exit $code; the player's settings.cfg: $(tr '\n' ' ' < "$U/settings.cfg")"; fi
  rm -f "$U/settings.cfg"
fi

if wanted beauty-resize-late; then # a game that changes its window is not photographed at another size
  copy; variant resize-late; import
  out="$("$GODOT" --path "$P" --resolution 1920x1080 --fixed-fps 60 --script res://tools/anticrunch_capture.gd -- final-build-1-look beauty 2>&1)"; code=$?
  if [ "$code" -eq 1 ] && printf '%s' "$out" | grep -q 'drawn at'; then ok beauty-resize-late; else bad beauty-resize-late "exit $code" "$out"; fi
fi

if wanted ui-resize-late; then
  copy; variant resize-late; import
  out="$("$GODOT" --path "$P" --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- screens ui 2>&1)"; code=$?
  if [ "$code" -eq 1 ] && printf '%s' "$out" | grep -q 'was drawn at'; then ok ui-resize-late; else bad ui-resize-late "exit $code" "$out"; fi
fi

if wanted ui; then # the screens at both sizes, measured
  copy; import
  out="$("$GODOT" --path "$P" --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- screens ui 2>&1)"; code=$?
  D="$P/.anticrunch/work/screens"
  big=$(ls "$D/ui-1080/screens/"*.png 2>/dev/null | wc -l); small=$(ls "$D/ui-720/screens/"*.png 2>/dev/null | wc -l)
  problems="$("$PY" -c 'import json,sys; print(sum(len(json.load(open(f))["problems"]) for f in sys.argv[1:]))' "$D/ui-1080/measure.json" "$D/ui-720/measure.json" 2>/dev/null)"
  if [ "$code" -eq 0 ] && [ "$big" -eq 6 ] && [ "$small" -eq 6 ] && [ "$problems" = "0" ]; then ok ui
  else bad ui "exit $code, $big and $small screens, ${problems:-no} problems measured" "$out"; fi
fi

if wanted ui-measure-low; then # the measure names a text of too little contrast
  copy; variant low-contrast; import
  "$GODOT" --path "$P" --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- screens ui >/dev/null 2>&1
  if grep -q 'pause-720-Hint-contrast' "$P/.anticrunch/work/screens/ui-720/measure.json" 2>/dev/null; then ok ui-measure-low
  else bad ui-measure-low "measure.json of 720 does not name the hint's contrast"; fi
fi

# ---- the tools around it ------------------------------------------------------------------------

if wanted install; then # the plan's install puts every check into tools/, the states check and the audit too
  rm -rf "${P:?}"; mkdir -p "$P"; printf 'config_version=5\n\n[application]\n\nconfig/name="Empty"\n' > "$P/project.godot"
  out="$("$GODOT" --headless --path "$P" --script "$TOOLS/install.gd" 2>&1)"; code=$?
  if [ "$code" -eq 0 ] && printf '%s' "$out" | grep -q 'INSTALL anticrunch tools: 7 scripts' \
    && [ -f "$P/tools/anticrunch_states.gd" ] && [ -f "$P/tools/anticrunch_placeholders.gd" ]; then ok install
  else bad install "exit $code" "$out"; fi
fi

BUSES="$HERE/../../skills/engine-notes/scripts/check_audio_buses.gd"
if wanted buses; then # every bus the game names is in the layout
  copy; import
  printf '\nfunc _music() -> void:\n\tvar bus := AudioServer.get_bus_index(&"Master")\n' >> "$P/main.gd"
  out="$("$GODOT" --headless --path "$P" --script "$BUSES" 2>&1)"; code=$?
  if [ "$code" -eq 0 ] && printf '%s' "$out" | grep -q 'unknown names: 0'; then ok buses; else bad buses "exit $code" "$out"; fi
fi
if wanted buses-unknown; then # a bus the layout does not have, with its file and line
  copy; import
  printf '\nfunc _music() -> void:\n\tvar bus := AudioServer.get_bus_index("Music")\n' >> "$P/main.gd"
  out="$("$GODOT" --headless --path "$P" --script "$BUSES" 2>&1)"; code=$?
  if [ "$code" -eq 1 ] && printf '%s' "$out" | grep -q 'main.gd:[0-9]*: the bus "Music" is not in the layout'; then ok buses-unknown
  else bad buses-unknown "exit $code" "$out"; fi
fi

echo "$ran cases, $wrong wrong"
[ "$wrong" -eq 0 ]
