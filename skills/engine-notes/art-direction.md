# art-direction, in Godot

## The registry

The asset registry's tool is this pack's, beside `asset-builder`:

```bash
R="$SKILL_DIR/../asset-builder/scripts/registry.sh"
bash "$R" status
```

`registry.sh` runs `registry.py` with the Python the machine has. Its format, lifecycle and
gates are in `$SKILL_DIR/../asset-builder/references/asset-registry.md`. It finds the project
by walking up to `project.godot` and keeps `docs/design/asset-registry.json`. A file the game
uses is recorded with `--kind godot`; a `.tscn` so recorded becomes the entry's scene.

In an Anticrunch look step there is no registry (`art-direction` says so itself).

## Facts to look up, not ask

The engine version is `config/features` in `project.godot`; whether the project is 2D or 3D
shows in its scenes' root nodes; the renderer is `rendering/renderer/rendering_method`.

## Engine suitability, per direction

Name the rendering path a direction needs in Godot and what it costs: `StandardMaterial3D`
with painted albedo is cheap; a cel outline needs a post pass or an inverted-hull material;
PSX wobble is one vertex shader; painterly PBR means large textures; 2D lights and normal
maps cost on the Compatibility renderer. For a 2D game made of generated pictures, the five
directions must each be buildable as sprites, tiles and parallax layers.

## Where things go

Game-ready assets under `res://assets/<category>/`, scene wrappers beside their meshes,
materials in `res://assets/materials/`, shaders in `res://assets/shaders/`, palette values in
`res://art/palette.tres` or a swatch image. Source art in `art/source/<category>/` with a
`.gdignore`, so that `.blend`, `.psd` and `.kra` files are not imported.

Blockouts are Godot primitives placed by a `@tool` or headless script, never a hand-written
`.tscn`. Shaders are Godot's shading language; particles `GPUParticles2D/3D`; UI a `Theme`
with 9-slice textures.

## Godot's words for the glossary

- **Import settings / `.import` file** — per-asset configuration Godot generates on import
  (compression, mipmaps, filter, scale, collision generation). Set in the editor or the import
  dock, never hand-written; re-run `--import` headless after changing.
- **Scene wrapper** — a `.tscn` that turns a raw imported mesh into a game object: body,
  collision, script, materials, signals.
- **glTF import hints** — Godot reads node-name suffixes: `-col`, `-convcol`, `-colonly`,
  `-rigid`, `-navmesh`, `-noimp`. Collision is authored by naming.
- **IK** — `SkeletonIK3D`, or from 4.3 the `SkeletonModifier3D` solvers: check the version.
- **Blend tree** — `AnimationTree`. **Sprite sheet** — `AtlasTexture` and `SpriteFrames`.
- **`.gdignore`** — an empty file that makes Godot skip a folder.
