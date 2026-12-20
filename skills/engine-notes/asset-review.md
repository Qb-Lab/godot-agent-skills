# asset-review, in Godot

## The registry

```bash
R="$SKILL_DIR/../asset-builder/scripts/registry.sh"
bash "$R" status && bash "$R" list --needs-review
bash "$R" show <ID>
```

Its reference is `$SKILL_DIR/../asset-builder/references/asset-registry.md`. In an Anticrunch
review you read it and never write it (`asset-review` says why).

## The engine's tools

- **The load check** every integration review runs; `godot-verify` reads its output honestly:

  ```bash
  godot --headless --path . --import && godot --headless --path . --quit
  ```

  Clean means no `SCRIPT ERROR`, `Parse Error` or `Failed to load` in the output. `--import`
  writes Godot's cache: in an Anticrunch review, where nothing may be written, leave it out and
  say the review is file-level.
- **The scene dump**:

  ```bash
  godot --headless --path . -s "$SKILL_DIR/scripts/inspect_scene.gd" ++ res://path/to.tscn
  ```

  A scene's tree with node types, scripts, collision shapes and sizes, body masses, mesh
  surface counts and material types, particle counts, animation lists, synchronizers, and the
  mesh AABB. Not yet run against an engine in this repo: if your version rejects the
  invocation, copy the script into `res://tools/` and run it from there, and report what it
  printed.
- **Reading a scene.** A `.tscn`, `.tres` or `.gdshader` is text; `godot-scene-surgery`
  describes the format. You read, you never edit.

`inspect-gltf.py`'s import hints are Godot's node-name suffixes: `-col` (trimesh), `-convcol`
(convex), `-colonly`, `-rigid`, `-navmesh`, `-noimp`, `-occ`, `-vehicle`, `-wheel`. A
`-col` under a `RigidBody3D` is the classic blocking finding: moving bodies need `-convcol`
or a primitive.

## Godot integration (any INTEGRATED asset)

- Root node type matches the gameplay (`StaticBody3D`, `RigidBody3D`, `CharacterBody3D`,
  `Area3D`, their 2D kin, or a plain `Node3D` for decoration): the wrong body type is blocking
- Scene structure per the wrapper convention; no orphan `.tscn` with invented uids; no
  structural hand edits in the diff (`godot-scene-surgery`)
- The load check above is clean
- Registry: files recorded (source, output, godot), `godot.scene` set, dependencies listed
- Source art not imported (`.gdignore` present in its folder)
- A test scene exists and has the asset next to the scale reference

## A generated 2D asset

It is cut to its size by `tools/anticrunch_art.gd` (for tiles, the `ground.json` it writes beside
the atlas has each row's `surface`). So a `scale` on the asset's node other than 1 is a finding, and so is a sprite
whose `offset` is not at its feet. An item's pictures are in `.anticrunch/work/<item id>/shots/` and
its board is `.anticrunch/work/<item id>/board.png`; the brief gives the paths.
