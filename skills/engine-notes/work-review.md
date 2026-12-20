# work-review, in Godot

**Files.** Scenes are `.tscn`, scripts `.gd`, resources `.tres`, the project's settings and
input actions `project.godot`. Read a `.tscn` as text (`godot-scene-surgery` describes the
format); a rule is often a signal connection at the end of that file, not a line of script.

**Where the work is.** Godot's `game-mvp` keeps an item's folder under `.anticrunch/work/<item id>/`
(the pictures in `shots/`, the verdict in `review.json`). The brief gives the paths; use those.

**Running the game.** These write nothing that matters and are the only commands allowed:

```bash
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_playcheck.gd
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_playcheck.gd -- res://levels/level_2.tscn
```

The first plays the main scene for twenty seconds of game time with scripted input and fails
on a script error. The second plays one scene: use it for a scene the item made that the main
scene never reaches.

Never run `godot --import` or open the editor as a reviewer: both rewrite files.

**A sound item.** A short sound is a mono WAV under `audio/sfx/`, music an Ogg Vorbis under
`audio/music/`. That every sound loads, and that a loop loops:

```bash
"$GODOT_BIN" --headless --path . --script res://audio/scripts/check_audio.gd
```

It prints one line per sound, with `loops` or `plays once`.

**In the notes**, name a Godot thing by what a builder searches for: the node's path in the
scene (`Main/Player`), the script and its line, the action's name in `project.godot`.
