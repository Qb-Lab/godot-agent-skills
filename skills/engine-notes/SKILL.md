---
name: engine-notes
description: The Godot side of the shared game skills (the game-agent-skills repo) — what write-plan, build-loop, work-review, game-feel-review, asset-review, art-direction, concept-turnaround, game-interview, game-ui-design and ui-review (and art-agent-skills' sound-design) need to know about Godot, one file per skill. Use when one of those skills says to load engine-notes and read a file named after it, in a Godot project; when a shared skill asks for the engine's check command, its file types, its registry tool or its scene dump; never by itself.
category: engineering
---

# Engine notes: Godot

The design, planning and review skills this pack used to hold live in the shared repo
`game-agent-skills`, because Unreal and Unity games are designed, planned and reviewed the same
way. They name no engine. What each of them needs of **Godot** is here, one file per skill,
beside this file:

| The shared skill | Read | What it gives |
|---|---|---|
| `write-plan` | `write-plan.md` | what a plan names concretely in Godot, the green check, the constraints line |
| `build-loop` | `build-loop.md` | the verify skill and its command |
| `work-review` | `work-review.md` | the commands a reviewer may run, the sound check |
| `game-feel-review` | `game-feel-review.md` | how the playtest's frames were taken, the run command |
| `asset-review` | `asset-review.md` | the registry tool, the scene dump, the load check, Godot's integration rules |
| `art-direction` | `art-direction.md` | the registry tool and its reference, Godot's rendering paths, Godot's words for the glossary |
| `concept-turnaround` | `concept-turnaround.md` | the tool that cuts a sheet, keeping concepts out of the import |
| `game-interview` | `game-interview.md` | what this pack's pipelines build: 2D games only |
| `game-ui-design` | `game-ui-design.md` | what the style sheet becomes: one Theme, its sizes, colours and panels |
| `ui-review` | `ui-review.md` | where a `ui` item's pictures and measures are, and what in the code is a rework |
| `sound-design` (art-agent-skills) | `sound-design.md` | buses, volume in decibels, loops, and `scripts/check_audio_buses.gd` |
| `character-motion` | `character-motion.md` | cutting a walk sheet into `SpriteFrames`, a rigged model's clips, where packs go |

Read the one file the skill at work names, and go back to that skill. A shared skill with no
file here needs nothing of the engine.

`SKILL_DIR` below is the folder this file is in. Resolve it from the path you loaded this file
from; never hard-code an install path. The other skills of this pack are its siblings
(`$SKILL_DIR/../asset-builder`, `$SKILL_DIR/../godot-verify`).

The rules that hold in every Godot session of this pack (verify before done, no structural
hand edits of `.tscn` and `.tres`, Godot 4 API only) are `using-godot-skills`'; they apply to
work a shared skill directs as to any other.
