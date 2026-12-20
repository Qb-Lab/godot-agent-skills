# Generated 2D art — the methods that were tried and held

One screen of a 2D game was made this way in December 2026 and a person said it looked like a
game (Anticrunch's `docs/plans/anticrunch-v3-look-proof.md`): thirteen pictures from OpenAI GPT Image, one
call each, none made twice. What follows is what worked there, by kind of asset. Every prompt
below is one that was used; change the subject, keep the wording about layout.

Two things are true of every generated picture and decide everything else:

1. **It is never on the grid it was asked for.** Rows drift, a frame pokes into its neighbour,
   a "seamless" edge has a seam. So no picture goes into the game as it came back, except a
   single sprite after trimming. `tools/anticrunch_art.gd` does the cutting, by where the pixels are.
2. **Each picture is fine and the set drifts.** What holds a set together is one style line in
   every prompt, and approved pictures passed as references.

## The tool

In an Anticrunch step or work item that generates, the session has
`mcp__anticrunch__generate_image`. Anticrunch calls the service and writes the file; the
session never has a key.

| Field | What it takes |
|---|---|
| `prompt` | The style line, then the asset. At most 4,000 characters. |
| `path` | Where the PNG goes, inside the project, forward slashes, ending `.png`. |
| `size` | `square` (1024 x 1024, the default), `wide` (1536 x 1024), `tall` (1024 x 1536). |
| `transparent` | `true` for anything that is not a full background: real alpha comes back. |
| `quality` | `medium` (the default, and what phase 1 used), `low` for a first look, `high` rarely. |
| `references` | Up to 4 pictures (`.png`, `.jpg`, `.webp`) the service is shown: pictures of the project, or a picture the user attached to the chat, by the path you were given (Anticrunch keeps a copy in `art/concept/` first and says where). |
| `subject` | A subject of `art/concept/INDEX.md`: its concept is added to the references. Give it for every picture of a subject that has a concept. |

Each call also writes `<path without .png>.gen.json` beside the picture: the prompt, the
service, the model and the cost. That file is the record of how the picture was made; do not
write the prompt down a second time. The answer gives the cost and how much of the run's
budget is used, in calls and in dollars. **When it says the budget is used up, stop
generating:** finish the item with what there is, keep the placeholder for what is missing,
and say so in the handoff. A path in `.git` or `.anticrunch` is refused.

**When the session has no such tool** (a plain task, another host, Codex): check what the
session does have, as `production-methods.md` says. With nothing, write the prompts as a
package (`art/source/<asset>/PROMPTS.md`: style line, prompt, size, transparency, where each
result goes and which `anticrunch_art.gd` command follows), keep the placeholder in the game, leave
the registry entry at `PLANNED`, and say that a person or a later run has to make the pictures.
Never draw a stand-in and call it the asset.

## The style line

Write it once, from the approved direction in `docs/design/ART-BIBLE.md`, and put it first in
**every** prompt, word for word. The bible keeps it under *Visual direction* as "Style line";
if it is not there, write it there before generating anything. It has five parts: style and
medium, outline, palette, shapes, camera and light. Then what is forbidden. The one that held
thirteen pictures together:

> Hand-painted storybook 2D game art. Soft gouache brush texture, clean dark-plum outlines of
> even weight. Dusk palette: deep teal and plum shadows, warm amber and coral lights, moss
> green; no pure black, no pure white. Round, chunky shapes. Flat side view with no
> perspective, one warm light from the upper left. No text, no letters, no watermark, no
> border, no photorealism, no pixel art, no 3D render.

A character that appears in more than one picture gets a **character line** the same way,
reused word for word: "a small fox child with a big round head, large ears and a cream muzzle,
wearing a teal hooded cloak with a tiny amber lantern at the belt, short legs, a bushy tail
with a cream tip, seen in profile facing right".

For a transparent picture, end the prompt with "Transparent background." as well as setting
`transparent: true`.

## References

Every picture of a character, creature or prop that has a line in `art/concept/INDEX.md` is
made with `subject` set to its name: its approved concept is then always one of the references,
without naming it, and its line gets the new file under "Made from it". That is the concept
lock (`art-direction`): what keeps a subject looking like itself from the first sprite to the
last. With `subject`, at most three other references.

Pass approved pictures of the same game in `references` so that a set agrees: the approved
concept picture for the first assets; after that the nearest approved neighbours (the player
when making an enemy, the tile atlas when making a prop that stands on it). Up to four; the
closest in kind first. Approved means the item that made it passed its review, or the user
chose it. Never pass a picture that was sent back.

Phase 1 did not need references: the style line alone held, and only the colour of one cloak
drifted. So references are the guard for a longer run, not a proven cure. When a set still
drifts with them, generate the set **in one picture** (a sheet of four props, cut apart with
`parts`) rather than in four calls, and say in the handoff that you did.

## By kind of asset

Raw pictures go to `art/source/<asset>/` (with one empty `art/source/.gdignore`, so Godot
imports none of them); what the game draws goes under `assets/`. Run the tool from the project
folder:

```bash
"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_art.gd -- <mode> <paths> [key=value ...]
```

If `tools/anticrunch_art.gd` is not in the project, the plan step has not run here: copy it with
`"$GODOT_BIN" --headless --path . --script "<folder of this SKILL.md>/../game-director/scripts/install.gd"`.
After writing pictures under `assets/`, run `"$GODOT_BIN" --headless --path . --import` before
anything loads them.

### A single sprite: an enemy, a pickup, a prop

The best results, usable as they are after trimming. `square`, `transparent: true`.

> A thorn beetle enemy: a round plum-coloured beetle with pointed coral spikes on its back,
> small angry amber eyes and six stubby legs, in profile facing left. A single sprite, centred,
> whole body in frame.

> One tall glowing mushroom with a coral cap and amber spots, a single game prop, centred,
> whole in frame, standing upright.

```bash
... anticrunch_art.gd -- trim art/source/enemy/enemy.png assets/enemies/beetle.png height=80
```

`height` is the height the game draws it at, in pixels: decide it from the tile size and the
player's height, not from how the picture looks. Draw it with the sprite's bottom on the
ground (`centered = false`, `offset = Vector2(-width / 2, -height)`).

### A tile atlas

Generated as one picture, a 4 by 4 grid, and **sliced by content**: the four columns come back
on the grid, the rows do not. Tiles built by a script from generated textures were tried and
read as wallpaper; do not do that.

> Tileset atlas for a side-view platformer: mossy forest ground. A strict 4 by 4 grid of equal
> square tiles, each tile filling its cell from edge to edge, no grid lines drawn, no gaps
> between tiles. Row 1, the ground's surface, moss and short grass on top and earth below:
> left end cap, middle, middle variant, right end cap; the two middle tiles continue into each
> other seamlessly left to right. Row 2, earth below the surface: left edge, fill, fill
> variant, right edge; the fill tiles continue seamlessly in every direction. Row 3, a thin
> floating platform of old wood with moss on top, at the top of its cells: left end, middle,
> middle, right end. Row 4, four decorations, each standing on the bottom edge of its cell: a
> glowing mushroom, a mossy rock, a clump of flowers, a small blank wooden signpost. Empty
> wherever there is no ground.

`square`, `transparent: true`. Then look at the picture, and run `atlas` once without `bands`:
it prints the bands of rows it found. What came back for the prompt above was three bands, not
four rows: the surface and the earth below it as one block, the platform, the decorations. Say
what each band is, from the top:

```bash
... anticrunch_art.gd -- atlas art/source/tiles/atlas.png assets/tiles/ground.png bands=2,top,bottom tile=64
```

A number is that many rows of tiles filling the band; `top` is one row hanging from the top of
its cell (a platform); `bottom` is one row standing on the bottom of its cell (decorations). It
writes the atlas at `tile` pixels a tile and `ground.json` beside it, whose `surface` says for
each row how many pixels down the walkable surface is (-1 for decorations): put the collision
there, not at the tile's top, or feet float.

Build the `TileSet` by script from the atlas (`TileSetAtlasSource`, `texture_region_size` of
`tile`), never by hand in a `.tscn`. When a band count does not fit any reading of the picture
(one painted block that is not made of tiles), generate again: an atlas that does not tile is
not repaired by slicing.

### A character: the cutout is the default

Generated as **parts on one picture**, split, and moved by code. A new action is then a few
lines of pose, with no new generation that has to match the old ones. It is stiffer than a
drawn animation and limbs do not bend: that is the price.

> Cutout animation parts sheet for {character line}. Five separate body parts laid out far
> apart with clear empty space between them, none touching or overlapping. Top left: the head
> with its hood and ears, in profile facing right. Top right: the torso in its cloak, with no
> head, no arms, no legs and no tail. Bottom left: one arm hanging straight down. Bottom
> middle: one leg with its foot, straight down. Bottom right: the bushy tail, extending to the
> left. Each part is complete with its own outline and is painted where another part would
> cover it. All five drawn to the same scale, as if taken off one character.

```bash
... anticrunch_art.gd -- parts art/source/player/parts.png assets/player/parts names=head,torso,arm,leg,tail rows=2,3 scale=0.4
```

`names` are the parts in reading order, `rows` how many lie in each row. Choose `scale` so that
`0.85 x leg + 0.78 x torso + head` (their heights) is the height the game draws the character
at. Fewer drawings than names means two parts touch: generate again, do not paint them apart.

Then copy `scripts/cutout_character.gd` from beside this skill into the game, set its
`parts_dir`, and call `show_state("idle" | "run" | "jump", vertical_speed, delta)` from the
character's own script every frame. The pivots and the three poses in it are the ones that
read as one character in phase 1; a character with other proportions needs its joins moved,
which is what the numbers at the top of `_ready` are. The motion is code on purpose: it is a
few lines a reviewer can read, and no scene file has to be written for it.

### A character's walk in eight frames

The walk that was proven on a real call (full-game phase 10): eight frames in a grid of four
by two, made from the concept with `subject`, `wide`, `high`, `transparent`. The prompt is in
the shared `character-motion` skill. Cut it with:

```bash
... anticrunch_art.gd -- sheet art/source/player/walk.png assets/player/walk.png cols=4 rows=2 air=0 height=140
```

and play the eight regions as a `SpriteFrames` animation at 10 to 12 frames a second
(`walk.json`'s `cell` and `baseline`, as below; the regions run left to right, top row first).
The proven sheet measured heights within 16.8 px and baselines within 13.1 px as drawn: more
than an idle sheet, because the down and up poses differ. It held the character; whether it
reads as smooth is judged playing, not in the strip.

### A character as a sprite sheet: only for idle, run and jump

Allowed where a character needs those three actions and nothing more, because every further
action is a new generation that must match. It looks richer than the cutout.

> Sprite sheet of {character line}. A strict 4 by 4 grid of equal square cells, 16 frames. The
> character is the same size and stands on the same baseline in every cell, fully inside its
> cell with empty space around it, nothing crossing from one cell into another, no grid lines
> drawn. Row 1: idle, 4 frames of gentle breathing. Rows 2 and 3: one 8 frame run cycle, read
> left to right and top to bottom. Row 4: a jump in 4 frames: crouch, rising, peak, falling.

```bash
... anticrunch_art.gd -- sheet art/source/player/sheet.png assets/player/sheet.png height=140 air=4
```

It cuts each cell's own drawing out, drops what pokes in from a neighbour, and stands every
frame on one line; the last `air` frames keep the height they were drawn at. `sheet.json` has
`cell` and `baseline` for the `SpriteFrames` (regions of `cell` pixels; the sprite's offset is
`(-cell / 2, -baseline)`), and what it measured as drawn. Look at the result: an ear that
crossed its cell's edge is cut off there, and idle frames that are the same picture four times
are a sheet to generate again or a reason to use the cutout.

### Backgrounds

One picture per parallax layer, `wide`. The far layer opaque, the nearer ones `transparent:
true` and mostly empty. Asked to repeat sideways, none did, so each is followed by its mirror
image, which joins at both ends:

> Background layer for a side-scrolling game, the farthest: a dusk sky over distant misty
> mountains and the silhouettes of giant mushrooms. Very low contrast and hazy. No ground in
> front, no characters.

> Background layer for a side-scrolling game, the nearest: a few dark tree trunks, ferns and
> hanging vines in deeper plum and teal, sparse, standing along the lower half of the picture
> so that most of it stays empty. No characters.

```bash
... anticrunch_art.gd -- mirror art/source/bg/far.png assets/bg/far.png height=720
```

`height` is the window's height. The result is twice as wide as the picture: that width is the
layer's repeat (`Parallax2D.repeat_size.x`). The mirror shows where one large thing meets
itself at the join, so ask for nothing large near the left and right edges.

### Interface, text and fonts

Not tried in phase 1, so nothing here is proven. Generated pictures cannot be trusted with
letters: build panels and buttons from a Godot `Theme` (`StyleBoxFlat` in the bible's colours),
use a real font file, and generate only icons, as single sprites.

## Before the item is handed in

- Every picture in the game came through `anticrunch_art.gd` or is a trimmed single sprite, at the
  size the game draws it. Nothing is scaled in the scene to make it fit.
- The placeholder the item names is gone from the scene, and its collision is where it was:
  art changes what is drawn, not how the game plays.
- For the reviewer, put the new asset beside its approved neighbours at game size:

  ```bash
  ... anticrunch_art.gd -- board .anticrunch/work/<item id>/board.png assets/enemies/beetle.png assets/player/parts/head.png assets/tiles/ground.png
  ```

  The new asset first. In an Anticrunch art item the reviewer is shown that file with the pictures of
  the running game.
- The game still runs: `godot-verify`, and the item's own check.
