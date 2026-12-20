#!/usr/bin/env bash
# Tests tools/anticrunch_placeholders.gd (skills/game-director/scripts) with a real Godot, on copies
# of the fixture beside this file (project/): with its stand-ins, it must find each of them and no
# more, let the allowed one stand and say what it saw of each asset (expected.json); finished by
# finish.py, as art items would, it must find nothing; an allow list or an asset list it cannot
# read stops it.
#
#   GODOT_BIN=/path/to/godot tests/placeholders/run.sh [case ...]
set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TOOLS="$HERE/../../skills/game-director/scripts"
GODOT="${GODOT_BIN:-}"
[ -n "$GODOT" ] || GODOT="$(command -v godot || command -v godot4 || true)"
[ -n "$GODOT" ] || { echo "Godot was not found. Set GODOT_BIN to its full path." >&2; exit 127; }
PY="$HERE/../../hooks/py.sh"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/placeholders.XXXXXX")" || exit 1
trap 'rm -rf "${WORK:?}"' EXIT
P="$WORK/project"
only=("$@")
ran=0; wrong=0

wanted() {
  [ "${#only[@]}" -eq 0 ] && return 0
  local one; for one in "${only[@]}"; do [ "$one" = "$1" ] && return 0; done
  return 1
}

copy() {
  rm -rf "${P:?}"; mkdir -p "$P"
  tar -C "$HERE/project" --exclude=./.godot -cf - . | tar -C "$P" -xf -
  mkdir -p "$P/tools"; cp "$TOOLS"/anticrunch_*.gd "$P/tools/"
}

audit() { # name, the exit code wanted, then a check of the report (a function), or nothing
  local name="$1" want="$2" out code
  "$GODOT" --headless --path "$P" --import >/dev/null 2>&1
  out="$("$GODOT" --headless --fixed-fps 60 --path "$P" --script res://tools/anticrunch_placeholders.gd 2>&1)"; code=$?
  ran=$((ran + 1))
  if [ "$code" -ne "$want" ]; then
    wrong=$((wrong + 1)); echo "WRONG $name: exit $code, wanted $want"
    printf '%s\n' "$out" | grep -E '^(PLACEHOLDER|ASSET|ALLOWED)' | head -20 | sed 's/^/      /'
    return
  fi
  if [ -n "${3:-}" ] && ! "$3"; then wrong=$((wrong + 1)); echo "WRONG $name: the report is not as expected"; return; fi
  echo "ok    $name"
}

as_expected() { # the report is expected.json, finding by finding
  "$PY" - "$P/.anticrunch/work/audit/placeholders.json" "$HERE/expected.json" <<'PY'
import json, sys
got, want = (json.load(open(path, encoding="utf-8")) for path in sys.argv[1:])
if got != want:
    for key in ("findings", "allowed", "assets"):
        if got.get(key) != want.get(key):
            print("      %s: got %s" % (key, json.dumps(got.get(key))))
    sys.exit(1)
PY
}

clean() { # nothing found, the allowed key not found any more, every asset in the game
  "$PY" - "$P/.anticrunch/work/audit/placeholders.json" <<'PY'
import json, sys
report = json.load(open(sys.argv[1], encoding="utf-8"))
assets = {one["id"]: one for one in report.get("assets", [])}
fine = (report["findings"] == [] and [one["id"] for one in report["allowed"]] == ["level:Level/Key"]
        and assets["player"] == {"id": "player", "importStatus": "imported", "placeholder": False}
        and assets["enemy"] == {"id": "enemy", "importStatus": "imported", "placeholder": False})
if not fine:
    print("      %s" % json.dumps(report))
sys.exit(0 if fine else 1)
PY
}

made_gem_found() { grep -q '"made:level:Level/Gem"' "$P/.anticrunch/work/audit/placeholders.json"; }
pickup_placed() { grep -q '"level:Level/Pickup"' "$P/.anticrunch/work/audit/placeholders.json" && ! grep -q '"actors/pickup:' "$P/.anticrunch/work/audit/placeholders.json"; }
gem_found() { grep -q '"level:Level/Gem"' "$P/.anticrunch/work/audit/placeholders.json"; }
player_saves_kept() { grep -q 'volume=0.3' "$U/settings.cfg" && [ ! -e "$U.states-aside" ]; }
key_found() { # the key among the findings, and nothing allowed
  "$PY" -c 'import json,sys; r=json.load(open(sys.argv[1])); sys.exit(0 if "level:Level/Key" in [f["id"] for f in r["findings"]] and r["allowed"] == [] else 1)' "$P/.anticrunch/work/audit/placeholders.json"
}

if wanted stand-ins; then copy; audit stand-ins 10 as_expected; fi
if wanted finished; then copy; "$PY" "$HERE/finish.py" "$P"; audit finished 0 clean; fi
if wanted no-allow-list; then # without the allow list, the key is a finding too
  copy; rm "$P/art/allowed-placeholders.txt"
  audit no-allow-list 10 key_found
fi
if wanted allow-bad-line; then copy; echo "level:Level/Coin because" >> "$P/art/allowed-placeholders.txt"; audit allow-bad-line 2; fi
if wanted assets-unreadable; then copy; echo "{ not json" > "$P/.anticrunch/assets.json"; audit assets-unreadable 2; fi

if wanted colorrect-root; then # a scene whose root is a ColorRect, put in the world: a stand-in
  copy
  printf '[gd_scene format=3]\n\n[node name="Gem" type="ColorRect"]\noffset_right = 16.0\noffset_bottom = 16.0\ncolor = Color(0.2, 0.9, 0.6, 1)\n' > "$P/actors/gem.tscn"
  "$PY" - "$P/level.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace("load_steps=8", "load_steps=9", 1)
text = text.replace('[sub_resource type="PlaceholderTexture2D"', '[ext_resource type="PackedScene" path="res://actors/gem.tscn" id="10"]\n\n[sub_resource type="PlaceholderTexture2D"', 1)
text += '\n[node name="Gem" parent="." instance=ExtResource("10")]\noffset_left = 500.0\noffset_top = 300.0\n'
open(path, "w", newline="\n").write(text)
PY
  audit colorrect-root 10 gem_found
fi

if wanted spawned-gem; then # the same scene made by the game's code while it plays: a stand-in too
  copy
  printf '[gd_scene format=3]\n\n[node name="Gem" type="ColorRect"]\noffset_right = 16.0\noffset_bottom = 16.0\ncolor = Color(0.2, 0.9, 0.6, 1)\n' > "$P/actors/gem.tscn"
  printf '\nfunc _enter_tree() -> void:\n\tvar gem: Node = load("res://actors/gem.tscn").instantiate()\n\tget_parent().add_child.call_deferred(gem)\n' >> "$P/actors/spawner.gd"
  audit spawned-gem 10 made_gem_found
fi

if wanted nested-instance; then # a scene whose root is an instance of the gem, put in the world: found where it is put
  copy
  printf '[gd_scene format=3]\n\n[node name="Gem" type="ColorRect"]\noffset_right = 16.0\noffset_bottom = 16.0\ncolor = Color(0.2, 0.9, 0.6, 1)\n' > "$P/actors/gem.tscn"
  printf '[gd_scene load_steps=2 format=3]\n\n[ext_resource type="PackedScene" path="res://actors/gem.tscn" id="1"]\n\n[node name="Pickup" instance=ExtResource("1")]\n' > "$P/actors/pickup.tscn"
  "$PY" - "$P/level.tscn" <<'PY'
import sys
path = sys.argv[1]
text = open(path).read()
text = text.replace("load_steps=8", "load_steps=9", 1)
text = text.replace('[sub_resource type="PlaceholderTexture2D"', '[ext_resource type="PackedScene" path="res://actors/pickup.tscn" id="10"]\n\n[sub_resource type="PlaceholderTexture2D"', 1)
text += '\n[node name="Pickup" parent="." instance=ExtResource("10")]\noffset_left = 500.0\noffset_top = 300.0\n'
open(path, "w", newline="\n").write(text)
PY
  audit nested-instance 10 pickup_placed
fi

if wanted audit-saves; then # the audit plays with a new player's saved files, never the player's own
  copy
  printf '\nfunc _enter_tree() -> void:\n\tvar saved := ConfigFile.new()\n\tsaved.set_value("audio", "volume", 0.1)\n\tsaved.save("user://settings.cfg")\n' >> "$P/actors/spawner.gd"
  printf 'extends SceneTree\nfunc _initialize() -> void:\n\tprint("USERDIR " + OS.get_user_data_dir())\n\tquit()\n' > "$P/tools/userdir.gd"
  "$GODOT" --headless --path "$P" --import >/dev/null 2>&1
  U="$("$GODOT" --headless --path "$P" --script res://tools/userdir.gd 2>/dev/null | sed -n 's/^USERDIR //p' | tr -d '\r')"
  rm -rf "$U.states-aside"; mkdir -p "$U"; printf '[audio]\n\nvolume=0.3\n' > "$U/settings.cfg"
  audit audit-saves 10 player_saves_kept
  rm -f "$U/settings.cfg"
fi

echo "$ran cases, $wrong wrong"
[ "$wrong" -eq 0 ]
