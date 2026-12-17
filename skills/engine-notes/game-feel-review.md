# game-feel-review, in Godot

**How the frames were taken.** `tools/anticrunch_capture.gd` in its `frames` mode ran the main scene
in a window at 1280 by 720: Enter first, then each action of the project's input map held in
turn for half a second (pause and menu actions left out). About twelve frames, evenly spread,
are in `.anticrunch/work/playtest-<n>/frames/frame-NN.png`, with `frames.txt` beside them: one line
per frame with its time and the action held.

**To see that the game runs** (it writes nothing):

```bash
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_playcheck.gd
```

**Where the rules are.** The player's script (`.gd`) for buffering, coyote time and the
response values; `is_on_floor()` at the instant of the press, with no stored press time and no
timer since leaving the floor, is the usual finding. The camera is a `Camera2D` or `Camera3D`
node: its smoothing, drag margins and limits are properties in the `.tscn`, not code.

**Tunable values** belong in a `.tres` resource or as `@export` properties, so they can be
changed without touching the script: say so in a finding that asks for new values.
