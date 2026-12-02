---
name: godot-world
description: Build a small outdoor world in a Godot 4 project by script — a terrain with collision shaped by noise, foliage scattered over it (trees, rocks, bushes, grass, or the project's own models), water, and lighting from a named preset (noon, dusk, overcast, night) — saved as a scene under world/ with a screenshot a person can approve. Use when the user asks for terrain, hills, a landscape, an island, a forest, scattered trees or rocks, an outdoor level, a sky, a sun, fog, or a time of day; when a prototype needs ground to stand on that is not a flat plane; and when a world looks wrong, is the wrong size, has floating trees, or has no collision.
category: production
---

# Godot World

Godot has no terrain system. There is no landscape tool, no foliage painter and no terrain
node: ground is a mesh you make, and trees are instances you place. This skill makes both with
a script, so a world is a short file in the project that builds the same scene every time,
and never something dragged together by hand in an editor nobody has open.

What it makes is **blockout** scenery: flat colours, simple shapes, hills from noise. It is
ground to play on and something to look at while the game is being found, not final art.

## What a world is

```
world/
  WORLD.md                 the list of worlds: name, seed, size, what is in it, state
  scripts/
    world.gd               the helper, copied from this skill - never edited
    screenshot.gd          takes the pictures, copied
    check_world.gd         proves the scenes load, copied
    meadow.gd              one script per world - this is the file you write
  meadow.tscn              the scene the game loads
  meadow.terrain.res       its ground, collision and foliage, kept beside it
  meadow.collision.res
  meadow.pine1.tres  meadow.pine1.mesh.res
  screenshots/
    .gdignore              keeps Godot from importing the pictures
    meadow.png             what a person looks at to approve it
```

Everything under `world/` except the screenshots belongs in git. A world is changed by
changing its script and building again, never by editing the `.tscn` or the `.res` files.

## Before you start

- Godot's path is in `$GODOT_BIN`. If `"$GODOT_BIN" --version` fails, stop and tell the user to
  set Godot's path in Anticrunch's Settings, under Tools. Always write `"$GODOT_BIN"` in double quotes.
- The folder must hold a `project.godot`. If it does not, this is not a Godot project yet.
- Read `world/WORLD.md` if it is there. It says which worlds exist and what state they are in.
- Every command below is a plain `"$GODOT_BIN" ...` line, run from the project folder. Write
  the world's script and `WORLD.md` with your file tools, not through the shell.

## Steps

### 1. Copy the scripts into the project

They sit beside this file, in `scripts/`. One command copies them, and makes
`world/screenshots/.gdignore`:

```bash
"$GODOT_BIN" --headless --path . --script "<folder of this SKILL.md>/scripts/install.gd"
```

It prints `INSTALL godot-world: 3 scripts -> world/scripts`. Run it again whenever this skill
may be newer than the copies; it overwrites only those three files.

### 2. Write the world's script

One file, `world/scripts/<name>.gd`. The name is lower case with dashes, and becomes the file
names. Keep this exact shape: the two functions at the bottom make Godot exit with 1 when the
script stops on an error, instead of sitting there forever.

```gdscript
extends SceneTree
const World := preload("res://world/scripts/world.gd")

var result := 1


func _initialize() -> void:
	var w := World.new("meadow", 42)   # name, seed
	w.terrain({size = 128.0, height = 16.0, flat_radius = 14.0, flat_height = 2.0, sand_below = 1.2})
	w.water(0.9)
	w.foliage("pine", {count = 260, min_height = 2.0, clear_radius = 16.0})
	w.foliage("rock", {count = 60, max_slope = 45.0, clear_radius = 10.0})
	w.foliage("bush", {count = 120, min_height = 1.5, clear_radius = 12.0})
	w.lighting("noon")
	result = w.save()


func _process(_delta: float) -> bool:
	quit(result)
	return true
```

Units are metres, Y is up, and the world is centred on the origin. The order matters:
`terrain` first, since everything else stands on it.

**`w.terrain({...})`** - the ground and its collision.

| Option | Default | What it does |
|---|---|---|
| `size` | 128 | Metres along X and along Z. |
| `cell` | 1 | Metres between two height samples. `size / cell` may be at most 512. |
| `height` | 12 | The highest the noise lifts the ground, in metres. |
| `frequency` | 0.012 | Lower gives broader hills, higher gives more of them. |
| `octaves` | 4 | Layers of detail in the noise. |
| `sharpness` | 1.6 | Above 1 flattens the valleys and keeps the peaks. |
| `flat_radius` | 0 | Metres around the origin kept level: the play area. |
| `flat_height` | 1 | How high that level area is. |
| `flat_blend` | 12 | Metres over which it meets the hills. |
| `rim` | 0 | Metres the border is raised by, to close the world in. |
| `sand_below` | off | Ground under this height is sand. Use it with water. |
| `snow_above` | off | Ground over this height is snow. |
| `grass` `rock` `sand` `snow` | | The four colours. Steep ground is rock. |

**`w.foliage(what, {...})`** - many copies of one mesh, as one `MultiMeshInstance3D`. `what` is
`"pine"`, `"tree"`, `"bush"`, `"rock"` or `"grass"`, or the path of a model in the project:
`"res://art/models/crate.glb"`. A model must have been imported first (step 3), must have its
origin on the ground, and only its first mesh is used.

| Option | Default | What it does |
|---|---|---|
| `count` | 200 | How many to place. Fewer are placed when there is no room. |
| `min_height` `max_height` | none | Only on ground between these heights. |
| `max_slope` | 30 | Degrees. Steeper ground stays bare. |
| `clear_radius` | 0 | Metres around the origin left empty. |
| `scale` | `Vector2(0.8, 1.3)` | The smallest and largest size. |
| `sink` | 0.05 | Metres pushed into the ground, so nothing floats on a slope. |
| `shadows` | true | Turn off for grass and other small things. |

Foliage has **no collision**. The player walks through a tree. Where the game needs a solid
tree or rock, place a real scene there with its own body.

**`w.water(level)`** - a flat, see-through sheet across the terrain at that height. No
collision and no swimming: it is something to look at.

**`w.lighting(preset, {...})`** - a `DirectionalLight3D` named `Sun` with shadows, and a
`WorldEnvironment` with a sky, ambient light from that sky, fog and filmic tone mapping.
Presets: `noon`, `dusk`, `overcast`, `night`. Single values can be replaced:
`w.lighting("dusk", {fog_density = 0.01, sun_energy = 0.8})`. The values are `sun_angle`
(a `Vector2` of pitch and yaw in degrees), `sun_color`, `sun_energy`, `sky_top`, `sky_horizon`,
`ground`, `ambient`, `fog_color`, `fog_density`.

**`w.camera(from, looking_at)`** - where the screenshot is taken from. Leave it out and the
camera sits above a corner, looking at the middle. The camera is named `ShotCamera` and is
never the current one: the game brings its own.

`w.height_at(x, z)` and `w.slope_at(x, z)` give the ground at a point, for placing anything else.

A mistyped option, a preset that does not exist or a model that is not there is an error: the
build prints `WORLD ERROR` lines, writes no scene and exits with 1.

### 3. Build

When the world uses models of the project, or the project was never opened, import first:

```bash
"$GODOT_BIN" --headless --path . --import
```

Then build. It takes under a second:

```bash
"$GODOT_BIN" --headless --path . --script res://world/scripts/meadow.gd
```

One line starting with `WORLD` means it was saved:

```
WORLD meadow: 128 x 128 m, ground 0.8 to 12.6 m, 32768 triangles, water at 0.9 m, pine 260, rock 60, bush 120, light noon, seed 42 -> world/meadow.tscn
```

No `WORLD` line means no world, whatever else was printed. A `NOTE` line is not an error: it
says, for one, that there was room for fewer plants than asked.

### 4. Prove it loads

A fresh process loads every world and reports what is in it. It exits with 0 only when each
one has ground, collision and a camera:

```bash
"$GODOT_BIN" --headless --path . --script res://world/scripts/check_world.gd
```

```
CHECK meadow: terrain 128 x 128 m, 0.8 to 12.6 m high, collision 32768 triangles, foliage 440, sun, sky
check_world: 1 of 1 good
```

### 5. Take the picture and look at it

This one runs **without** `--headless`, because a headless Godot draws nothing. A window opens
for about two seconds:

```bash
"$GODOT_BIN" --path . --resolution 1280x720 --script res://world/scripts/screenshot.gd
"$GODOT_BIN" --path . --resolution 1280x720 --script res://world/scripts/screenshot.gd -- meadow
```

With no name it takes every world. It prints one `SHOT` line per picture, and exits with 1
rather than save a picture that is one flat colour.

**Then read the image file** and say what you see, honestly: is the ground there, is it lit,
are the plants standing on it, does the picture show the world or mostly a hillside in front of
the camera. A camera that looks into a slope is the usual fault: move it with `w.camera`,
build, and take the picture again. Do not report a world you have not looked at.

### 6. Write it down

Keep `world/WORLD.md` as the list a fresh session starts from:

```markdown
# Worlds

| World | Seed | Size | What is in it | Light | State |
|---|---|---|---|---|---|
| meadow | 42 | 128 m | hills to 12.6 m, level 14 m play area, pond, 260 pines, 60 rocks, 120 bushes | noon | built, picture taken, not yet approved |
```

State is one of: built, picture taken, approved, to redo (and why).

## Using a world in the game

- Instance `res://world/meadow.tscn` in the level scene. Do not copy nodes out of it: the next
  build replaces the file.
- The ground is a `StaticBody3D` named `Terrain` on collision layer 1. A `CharacterBody3D`
  walks on it as it is.
- The level area at the origin is where the player starts: spawn at `flat_height` plus a metre.
- Remove nothing from the world scene to "fix" lighting in the game. If the game has its own
  sun and environment, leave `w.lighting` out of the script and build again, since two
  `WorldEnvironment` nodes fight.

## In an Anticrunch pipeline

The screenshot is what a picture gate shows:

```yaml
tools: [godot]

steps:
  - id: world
    name: Build the world
    skill: godot-world
    done: { command: godot --headless --path . --script res://world/scripts/check_world.gd }
    gate:
      question: Is this the world the prototype should play in?
      options: [Yes, { label: Revise, then: redo }]
      shows: ['world/screenshots/*.png']
```

## Limits

- **The picture needs a screen.** The screenshot runs with a window, so it needs a display and
  a working graphics driver. On a machine without one (a bare server, some remote sessions) it
  exits with 1 and says so. Build and check still work there; say plainly that no picture
  could be taken, and do not make one up.
- **Not a terrain system.** One mesh, at most 512 by 512 cells, no levels of detail, no
  streaming, no holes, no caves or overhangs: a height per point is all it knows.
- **No painting.** Colour comes from height and slope, per vertex. No textures, no splat maps.
- **Foliage is scenery.** No collision, no wind, no levels of detail. A few thousand instances
  are fine; a hundred thousand are not.
- **Hills come from noise.** You choose the seed and the numbers, not where a hill stands. For
  a hand-shaped level, block it out with boxes instead and use this for what is beyond it.
- **Nothing here is baked.** No lightmaps, no occlusion, no navigation mesh.
- A script that stops on its own error (a typo in a method name) exits with 1 but may leave
  that world's `.res` files without a `.tscn`. Fix the script and build again; they are replaced.

## Why the foliage files are text

With `--headless`, Godot keeps no instance positions: a `MultiMesh` saved the usual way from a
headless build comes back with every copy at the origin. So the helper writes each foliage
layer's `.tres` itself, with the positions in it. If you ever build a `MultiMesh` in a headless
script of your own, this will bite you too: `ResourceSaver.save` reports OK and the trees are gone.

## Checked with

Godot 4.7.2 on Windows 11 (Forward+, an NVIDIA card): install, build, check and screenshot,
with the built-in shapes and with a `.glb` model, in all four presets, and a ray cast in a
fresh process landing on the saved ground. Build 0.3 s, check 0.3 s, picture 2 to 5 s. Not run
on macOS or Linux, in the Compatibility renderer, or on a Godot older than 4.7: the helper
keeps to calls that Godot 4.0 already had as far as its author knows, which is by reading,
not by running. Not yet used by an agent session in a real task.
