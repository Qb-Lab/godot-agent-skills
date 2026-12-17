# concept-turnaround, in Godot

**Cutting the sheet.** The art tool of `asset-builder`, `tools/anticrunch_art.gd`, which the plan
step of `game-mvp` copies into the project, cuts by where the pixels are:

```bash
"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_art.gd -- parts art/concept/<name>-turnaround.png art/concept/<name>-views names=front,left,back rows=3 scale=1
```

It writes `front.png`, `left.png` and `back.png` into `art/concept/<name>-views/`. When the
project has no `tools/anticrunch_art.gd` (no plan step has run), copy it from
`$SKILL_DIR/../game-director/scripts/anticrunch_art.gd` with the file tools.

**Out of the import.** Godot must not import concept pictures: `art/concept/` has a
`.gdignore` (create the empty file if it is not there).
