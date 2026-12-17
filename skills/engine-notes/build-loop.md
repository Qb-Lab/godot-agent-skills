# build-loop, in Godot

Every increment ends with the **`godot-verify`** skill: the project imports, every script
parses, the scenes load, and the tests pass. Load it and run what it says; its output is read
honestly, a warning that names your file included.

```bash
godot --headless --path . --import && godot --headless --path . --quit
```

In an Anticrunch work item the item's own check is two scripts the plan step copied into the
project, run in this order: the scene check, which finds a broken scene, resource or script
anywhere in the project, and the play-check, which plays the game. `godot-verify` first, then
both:

```bash
"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_scenecheck.gd
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_playcheck.gd
```

What the scene check finds is fixed through Godot, not by typing ids or uids into the file
(`godot-scene-surgery`). A project planned before there was a scene check has only the
play-check.
