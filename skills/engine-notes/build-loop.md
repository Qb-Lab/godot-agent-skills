# build-loop, in Godot

Every increment ends with the **`godot-verify`** skill: the project imports, every script
parses, the scenes load, and the tests pass. Load it and run what it says; its output is read
honestly, a warning that names your file included.

```bash
godot --headless --path . --import && godot --headless --path . --quit
```

In an Anticrunch work item the item's own check is the play-check the plan step copied into
the project (`res://tools/anticrunch_playcheck.gd`): `godot-verify` first, then that.
