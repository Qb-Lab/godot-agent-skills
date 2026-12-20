# character-motion, in Godot

**This pack's pipelines build 2D games** (`game-interview.md`): a character moves as a sprite
sheet or as the cutout. A rigged 3D model is for a 3D game made in the chat.

**A sprite sheet.** `asset-builder`'s art tool cuts it, `tools/anticrunch_art.gd` (copied into the
project by the plan step of `game-mvp`; without one, copy it from
`$SKILL_DIR/../game-director/scripts/anticrunch_art.gd`). The eight-frame walk:

```bash
"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_art.gd -- sheet art/source/<name>/walk.png assets/<name>/walk.png cols=4 rows=2 air=0 height=140
```

`art/source/` has a `.gdignore`, so the picture as it came is not imported. `walk.json` beside
the result has `cell` and `baseline`: each frame is a region of `cell` pixels, read left to
right and top row first, and the sprite's offset is `(-cell / 2, -baseline)`. Build the
`SpriteFrames` by script, 10 to 12 frames a second, looping (`references/generated-2d.md` of
`asset-builder`, "A character's walk in eight frames"). A run, a jump or an idle is a sheet of
its own, cut the same way into the same `SpriteFrames`.

**A rigged model.** Godot imports `fox.glb`, `fox.walk.glb` and `fox.run.glb` each as a scene.
Copy `$SKILL_DIR/../asset-builder/scripts/rigged_character.gd` into the game, then:

```gdscript
var fox := preload("res://models/fox.glb").instantiate()
add_child(fox)
var player := RiggedCharacter.add_clips(fox, "res://models/fox.glb")
player.play("clips/walk")  # or "clips/run"; blend by speed in the character's script
```

It takes each clip out of its scene, checks that every bone it moves is the model's (a clip
from another skeleton returns null with the bones named), loops it, and adds it as the library
`clips`. Proven on Godot 4.7.2 with a real rigged model and both clips, and against a clip
with a bone renamed. The model is made at the `height` asked for, standing on its origin; the
skinned mesh's bounds are not the node's (`MeshInstance3D.get_aabb()` of a skinned mesh is
tiny), so frame a camera on the height, not on the AABB.

**A pack.** `get_asset_pack` with `folder` under `assets/packs/` (the default). Godot imports
what it can (`.glb`, `.gltf`, `.png`, `.ogg`, `.wav`; `.fbx` through its FBX importer); delete
what the game does not use so the import stays short. A Kenney character pack's clips are on
its own skeleton: play them with its own model, not with a generated one. Tiles go through
`anticrunch_art.gd atlas` only when they are one picture; a pack's tiles are usually one file each,
put into a `TileSetAtlasSource` by script.
