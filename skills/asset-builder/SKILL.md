---
name: asset-builder
description: Execute approved art and asset work for a Godot game — blockouts, concept explorations, models, textures, materials, shaders, VFX, animation, UI art, modular kits — from the project's Art Bible, production plan, and asset registry, choosing the right method (Godot primitives, a @tool or headless script, procedural geometry, a shader, particles, Blender, image generation, a CC0/purchased asset, or a written spec for a human artist) and leaving the result game-ready with its state recorded. Use when the user says "build it", "build phase N", "build the blockout", "make the water shader", "make three concepts for the player", "make a broken version of the chair", "try a darker variant", "make a cheaper version", or asks for any asset, placeholder, or visual to be produced. Reads project state before acting; never builds an asset with no spec or one that contradicts the Art Bible without saying so first.
category: production
---

# Asset Builder

`art-direction` decides; this skill builds. It turns an approved spec into files in the
project, in the right order (blockout before beauty), by the right method (a shader, not a
texture; a kit, not thirty walls), and leaves the registry telling the truth about what now
exists. It is `build-loop` for assets: one asset or one increment at a time, verified, recorded.

Two rules sit above every other:

1. **State first, prompt second.** The user's instruction is combined with the project's
   persistent context — it does not replace it. "Make the chair darker" happens inside the
   Art Bible's palette rule, not instead of it, unless the user explicitly changes the bible.
2. **A file existing is not an asset existing.** `chair.glb` on disk is a *source output*;
   the asset is the imported, wrapped, collided, scripted, replicated scene the game uses.
   Report which one you produced.

## Before anything

Read, every session, in this order — the registry is the memory, not the conversation:

```bash
SKILL_DIR="$(cd "$(dirname "<path of this SKILL.md>")" && pwd)"
R="$SKILL_DIR/scripts/registry.sh"
bash "$R" status
```

Then `docs/design/ART-BIBLE.md`, `docs/design/PRODUCTION.md` (current phase, reusable systems,
production strategy table), and `registry.py show <ID>` for each asset in scope — plus its
`spec_file` and the `DD-` entries it cites in `DECISIONS.md`. If `registry.py` is missing,
`references/asset-registry.md` documents the plain-JSON format; if the Art
Bible is missing, stop: there is no direction to build to, and `art-direction` is the skill
that creates one.

## Resolve what "it" is

- **"Build it"** → the asset(s) just specced in this session; failing that, the entries with
  `review approved` at their current stage in the lowest incomplete phase; failing that, ask
  — with the candidates listed from `registry.py status`, recommended one first.
- **"Build phase N"** → `list --phase N`, ordered by dependencies: kits, master materials,
  shared rigs, and components before the pieces that use them (`deps ID`). Stop at every
  human checkpoint the plan names; do not build past an unapproved hero concept.
- **"Build X except Y"**, **"all dining-room props"** → filter the list, say what you excluded.
- **A custom instruction on an existing asset** ("broken version", "longer arms, same front
  silhouette", "cheaper version") → a variant or a superseding entry (below), never a silent
  overwrite of the approved one.
- **An asset with no entry** → if it is small and obviously implied by the plan (a fourth
  chair variant), add the entry yourself with a spec that inherits the family's; anything
  larger goes back to `art-direction` for a spec. Never build from a one-line prompt what
  needs a decision.

## Check for conflicts before building

Compare the request against the Art Bible section it touches and the `DD-` entries the asset
cites. When they conflict, do not follow the request silently:

```markdown
This conflicts with **DD-004** — all mansion furniture uses exaggerated proportions
(readability in 4-player chaos). A realistic chair would read as a different game's asset.

**A. Keep DD-004; build the chair exaggerated (recommended)** — consistent with the six props
already validated; the "realistic" feel you want is achievable through wear and material.
**B. Build it as an explicit exception** — recorded as a variant with the reason; risks a
visible odd-one-out in the dining room.
**C. Change DD-004 globally** — reopens the six validated props (`registry.py list --kit KIT_MANSION_MODULAR`).

Recommendation: A.
```

One question, then follow the answer. An override becomes a `DD-` entry (via
`design-record`) and a note on the asset — so the next session does not "fix" it back.

## Choose the production method

Do not treat every request as image generation. `references/production-methods.md` has the
table; the calls that come up most:

| The request is really… | Produce |
|---|---|
| validating scale, reach, collision, camera, flow | a **blockout** from Godot primitives, by script |
| exploring how something could look | 2–3 **concepts** (generated images or written boards), not one |
| water, fire, fog, wobble, dissolve, damage, outlines, wind | a **shader** (+ particles), not a texture or mesh |
| explosions, impacts, sparks, dust, blood, magic | **VFX** (GPUParticles + light + decal), not geometry |
| thirty similar architectural pieces | a **modular kit** + trim sheet, then instances |
| twelve furniture pieces in one material | **one master material**, meshes reuse it |
| a reaction, a death, breathing, look-at | **procedural or physics animation** in code, or a shader |
| a generic barrel, crate, rock, tree | a **CC0/purchased base** (record the licence) + the master material |
| a hero face, a signature creature's final look | a **spec for a human artist**, if the plan budgets one |
| a 2D game's sprites, tiles, characters, backgrounds | **generated pictures**, cut to the game by `tools/anticrunch_art.gd` — `references/generated-2d.md` |
| a 3D game's character, creature or prop with an approved concept | a **generated 3D model** (`generate_model`), as a starting point — *Generated 3D models* below |
| a character that walks, runs, is hit | `character-motion` (the shared repo) chooses: a sprite sheet, a rigged model, or a CC0 pack (`get_asset_pack`); Godot's side is `engine-notes/character-motion.md` |

When the better method differs from what the user asked for, say so once with the cost
difference, then build what they choose.

## Generated 3D models

When the session has Anticrunch's `generate_model` tool, a character, creature or prop of a
3D game can start from a generated model instead of a blockout's primitives or a purchased
base. Ask for one when the subject has an **approved concept** on its line of
`art/concept/INDEX.md` and the plan wants a real mesh of it, not to explore a look (that is
pictures, which cost far less).

- **Give `subject`**, the name on its index line. Anticrunch takes the concept as the front
  view and, when the line names a turnaround sheet that has been cut into views
  (`concept-turnaround`, "Cut it": `<name>-views/front.png`, `left.png`, `back.png`), the
  other views too: a model made from the turnaround is far closer to the concept. Make and
  cut the turnaround first for any subject that will be seen from behind.
- **`path`** is a `.glb` under the project's models folder (`assets/models/<name>.glb`, or
  where the project keeps them). The record beside it (`.gen.json`) names the views it was
  made from and how Godot's import of it went: an import that printed errors means the file
  is not used in a scene as it is.
- **A humanoid character that moves gets `rig: true`** (and `height`, in metres): the model
  comes rigged, with `<name>.walk.glb` and `<name>.run.glb` beside it.
  `scripts/rigged_character.gd` puts the two clips on the model's AnimationPlayer
  (`engine-notes/character-motion.md` says how).
- **It is a starting point**: without `rig`, no skeleton and no animation; a guessed back, often too many
  triangles and a scale of its own. Before it is game-ready: scale it to the game's units,
  check its size against the camera, give it collision (a generated shape, or a simple
  `-col` mesh), map or replace its materials by the bible, and walk the checklist of
  `references/godot-integration.md` for its type. Say this to the user when you show it.
- One model a subject: every call costs far more than a picture and takes minutes. Ask
  again only for a fault you can name (a missing limb, the wrong design), with
  `texture: "standard"` when the answer said it was too big.

## Blockout first

For any entry flagged `blockout: true` — and for anything you are unsure of — the first
build is a blockout: primitives at real scale, collision, physics where the gameplay needs
it, a scale reference in the scene, colour-coded by function. Validate with the user in the
game (reach, camera, doors, throw arcs, nav bake, multiplayer authority) before anything
gets a real mesh. `references/blockout.md` covers how, and the checklist to walk. The
registry gate refuses `PRODUCTION` until the blockout is approved; do not `--force` it
because the geometry "seems fine".

## Produce

- **Scenes are generated, never hand-written.** The control layer denies structural `.tscn`
  edits; build scenes from a `@tool`/`EditorScript` or a headless `SceneTree` script that
  constructs nodes and saves with `PackedScene.pack()` + `ResourceSaver.save()`. Then run
  `godot --headless --path . --import` and load-check. `godot-scene-surgery` applies.
- **Source vs game-ready.** Source (`.blend`, `.kra`, `.psd`, generation inputs) goes in
  `art/source/…` with a `.gdignore`; game-ready outputs (`.glb`, `.png`, `.gdshader`, `.tres`,
  `.tscn`) under `res://assets/<category>/` — or wherever the project already keeps them.
  Follow the bible's *Naming & files* section; a fresh project gets the default proposed there.
- **Game-ready means the checklist for its type passed** — import settings, materials mapped
  to the master material, collision (glTF `-col`/`-convcol` suffixes or a generated shape),
  the right body type, scene wrapper with the interaction component, replication where the
  spec says, a test scene. `references/godot-integration.md` per type. Only add what the
  gameplay actually requires — a decorative vase needs no physics body.
- **Reproducibility.** Every generated concept or texture records its tool, model, prompt,
  negative prompt, seed, and reference input on the file entry (`registry.py file … --tool
  … --prompt … --seed …`). A picture made with Anticrunch's `generate_image` has all of that in the
  `.gen.json` beside it: keep that file with the raw picture and name it in the entry. Every CC0/purchased asset records source and licence in a note.
- **Variants and replacements.** A variant ("broken chair") is a new entry that
  `depends_on` the original and is listed in its `variants`. A replacement ("v2 with
  shorter legs") is `supersede OLD NEW`: the old entry stays, marked, with its files; the
  new one is authoritative. Never overwrite an approved asset's files in place.
- **When a tool is unavailable** — no Blender, no image generation, no engine binary — do
  the parts you can (the spec, the shader code, the scene script, the prompt package), mark
  the entry's status honestly (a written spec is still `PLANNED`; a prompt package without
  an image is not `CONCEPT`), and say exactly what a human or another tool must do. Never
  imply an asset exists because its description does.
- **Reusability.** Before building an isolated asset, check `PRODUCTION.md → Reusable
  systems` and `registry.py list --type kit|material|shader`. Build the system when the
  plan names it and this asset is its first real use; do not invent a system without one.

## In an Anticrunch art item

When the brief is a work item of an Anticrunch run ("What to build", acceptance lines, "Build this
item and nothing else"), four things differ from the above:

- **The item is the spec.** Its words and acceptance lines say what to make and which
  placeholder it replaces. The direction is the approved one in `docs/design/ART-BIBLE.md`,
  with its style line. If the bible has no approved direction, stop and say so: there is
  nothing to build to.
- **Pictures are made with `mcp__anticrunch__generate_image`** and cut to the game with
  `tools/anticrunch_art.gd`, by the method for the asset's kind in `references/generated-2d.md`.
  Read it first. The run has a budget in calls and dollars, and every answer says how much
  is used: make a picture again only when it fails a rule you can name (the wrong number of
  parts, an atlas that is not made of tiles), never to see whether it comes out nicer. When
  the budget is used up, finish with what there is and keep the placeholder for the rest.
- **The asset goes into the game in the same item.** Replace the placeholder the item names,
  at the size and in the place it had, with its collision unchanged, and leave the game
  running: the item's check plays it, and the reviewer judges the asset in the pictures of
  the running game, at the size the game draws it.
- **Leave the reviewer a board**: the new asset beside its approved neighbours, at game size,
  as `.anticrunch/work/<item id>/board.png` (the `board` mode of `anticrunch_art.gd`; the new asset
  first). `asset-review` compares them there.

**The registry is used when the project has one** (`docs/design/asset-registry.json`). An Anticrunch
run that went from the look step straight to the plan has none: then do not make one. The
item, the `.gen.json` beside each picture, and a line per asset under "Assets" in
`docs/design/ART-BIBLE.md` (what it is, its file, its size in the game, the item that made
it) are the record, and the next art item reads that list to find its neighbours.

## Record, verify, report

After each asset or increment:

```bash
bash "$R" file ID <path> --kind source|output|godot [--tool … --prompt … --seed …]
bash "$R" set  ID CONCEPT|BLOCKOUT|PRODUCTION|INTEGRATED --note "what was done"
bash "$R" review ID request --note "what to look at"        # at a human checkpoint
bash "$R" validate
```

**In an Anticrunch work item that was sent back**, the brief ends with "Sent back by the reviewer"
and the reviewer's notes. Change what the notes name and leave alone what they say is right.
In a project with a registry, the reviewer could not write it, so record its verdict
first, from `.anticrunch/work/<item id>/review.json`: `bash "$R" verdict ID fail --note "<its notes>"`.
After a `pass` nothing sends the item back, and the next art item's builder records it the same
way (`verdict ID pass`) for any asset whose verdict file says `pass` and whose entry does not.

Never set `VALIDATED` — that is `asset-review`'s verdict, from a session that did not build
the thing. If Godot files changed, run `godot-verify` before reporting; the Stop hook will
insist anyway. Then update the phase table in `PRODUCTION.md` and report in this shape:

```markdown
**Produced:** ENV_PROP_DINING_CHAIR_01 → INTEGRATED — glb + wrapper scene + convex collision,
CMP_GRABBABLE wired; headless import/load clean.
**Needs your review:** CHAR_PLAYER_01 concept sheet (3 proportion studies, B recommended) —
`registry.py review CHAR_PLAYER_01 approve` when chosen.
**Could not do here:** no Blender on PATH — the kit's glb export is specced in
`art/source/kit/EXPORT.md`; entry stays PRODUCTION.
**Next:** review the chair (`asset-review`), then the remaining phase-1 props.
```

## Where this sits

`art-direction` (spec, `PLANNED`) → **asset-builder** (CONCEPT / BLOCKOUT / PRODUCTION /
INTEGRATED, `review request` at checkpoints) → the user approves → `asset-review` (VALIDATED
or REWORK) → `design-record` for anything decided on the way → `session-handoff` as usual.
