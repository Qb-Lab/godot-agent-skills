# godot-agent-skills

A control layer for AI agents working in Godot 4.x, plus the few skills no other pack covers.

The skills are portable `SKILL.md` — they work with Claude Code, Codex, Cursor, OpenCode and
~70 other agents via the [`skills` CLI](https://github.com/vercel-labs/skills). The hooks are
Claude Code specific.

## Why

Generated GDScript fails in three predictable ways:

1. **Godot 3 API leaks in.** Most GDScript online is Godot 3, so `yield`, `.instance()`, and
   `export var` come out fluently and break immediately.
2. **Scene files get corrupted.** `.tscn` looks like editable INI. It is full of
   cross-references that must stay consistent.
3. **Nothing gets verified.** Code is written, declared working, and never run.

Other packs cover Godot's API surface well and in more depth than anything here would.
None of them covers these three. So this pack does these three, enforces them with hooks,
and delegates the rest.

## The control layer

Rules written in a `SKILL.md` only apply if that skill triggers — and with several packs
installed, ~140 skill descriptions compete for the same slot. Hooks do not compete. They run.

| Hook | Event | Effect |
|---|---|---|
| `godot-context.sh` | `UserPromptSubmit` | Injects the standing rules and the project's real engine version into every prompt. Full rules once per session, one line after that. Silent outside a Godot project. |
| `guard-scene-files.py` | `PreToolUse` | Denies structural `.tscn`/`.tres` edits — `uid://`, `load_steps`, `ext_resource`/`sub_resource` ids, node blocks — with the reason attached. Scalar property edits and `[connection]` lines pass through. |
| `require-verify.sh` | `Stop` | Blocks ending the turn while `.gd`/`.tscn`/`.tres` changed and nothing was verified. Nudges once per turn, never loops. |
| `verify-baseline.sh` | `SessionStart` | Marks the verification baseline for the session. |

The rules themselves are one file, `skills/using-godot-skills/standing-rules.md`. Anticrunch
gives it to the agents that run no hooks (Codex, and its own on the server), and holds every
work item to it with a check: `skills/game-director/scripts/anticrunch_scenecheck.gd`, tested
by `tests/scene-check/run.sh` with a real Godot.

The `PreToolUse` and `Stop` hooks are the pack's two founding rules turned from prose into
enforcement. Both degrade quietly: no Godot project, no engine binary, or malformed input and
they exit silently rather than blocking work.

## Skills

**Sixteen of the skills named below are not in this repo any more.** They name no engine, and
Unreal and Unity games are designed, planned and reviewed the same way, so they live once, in
[`game-agent-skills`](https://github.com/Overcapacity-Studios/game-agent-skills): `market-scan`,
`concept-eval`, `scope-control`, `loop-and-economy`, `write-plan`, `build-loop`,
`playtest-review`, `design-record`, `session-handoff`, `grill-me`, `game-interview`,
`art-direction`, `concept-turnaround`, `asset-review`, `game-feel-review` and `work-review`.
Install that repo beside this one: the hooks, the router and the pipelines here name those
skills, and Anticrunch's pipelines take them with `requires: [game-agent-skills]`. What each
of them needs to know about Godot stays here, in the skill `engine-notes`, one file per
skill, and so does the asset registry's tool (`asset-builder/scripts/registry.py`).


### Engineering — what nothing else covers

| Skill | Purpose |
|---|---|
| `godot-scene-surgery` | Safe `.tscn`/`.tres` editing, uid and `load_steps` rules, merge-conflict handling |
| `godot4-api-guard` | Godot 3 → 4 translation tables, plus drift inside Godot 4's own minor versions |
| `godot-verify` | The verify-before-claiming rule; headless import, parse checks, GdUnit4/GUT, honest exit-code reading, and headless checks whose exit code means something |
| `godot-ui` | A game's screens and HUD as Control nodes styled by one Theme, never `draw_string`; input actions with a gamepad button each; settings kept in `user://` and heard on an audio bus; the play-through (`res://playthrough.gd`) that Anticrunch's states check, beauty pictures and ui capture play the game by |
| `codex-review` | Bounded Codex review loop over the staged changeset, tuned for Godot bug classes; engine-verified fixes |

### Productivity — workflow, engine-agnostic

| Skill | Purpose |
|---|---|
| `write-plan` | Phased, reviewable plan before non-trivial work — one phase per agent session |
| `grill-me` | Stress-test a design, then decide it — pickable options with a recommendation |
| `build-loop` | One change per verification cycle, so failures stay attributable |
| `session-handoff` | Compact state snapshot for resuming later |
| `scope-control` | The producer who says no — MVP triage, prototype-first, the complete MVP, the infrastructure trap |
| `design-record` | Durable vision, pillars, and decision log, so rejected ideas stay rejected |

### Design — game design judgment

| Skill | Purpose |
|---|---|
| `game-interview` | A described game to a buildable design (2D or 3D is not its call: in this repo `engine-notes/game-interview.md` says 2D only): asks only what the description left open, one question at a time with a recommended answer, then writes `GAME.md` |
| `game-feel-review` | Input buffering, coyote time, hitstop, camera, response curves |
| `loop-and-economy` | Core loop, sources/sinks, progression pacing, dominant strategies |
| `streamability` | Clip potential, unscripted stories, and whether multiplayer earns its cost |
| `playtest-review` | Feedback → ranked findings; the judge kept separate from the builder |

### Strategy — market-facing judgment

| Skill | Purpose |
|---|---|
| `market-scan` | Current-market research protocol — Steam, Twitch, reviews, saturation; never from recall |
| `concept-eval` | Scored concept gate returning BUILD / PROTOTYPE / MODIFY / RESEARCH MORE / KILL |
| `steam-store-page` | The store page in funnel order — capsule to copy to tags — with every claim tiered OFFICIAL / BEST PRACTICE / EXPERIMENT and the official half re-read from Steamworks |
| `steam-store-review` | Compliance matrix, scored conversion review at the sizes players see, then exactly one weakness and one highest-leverage fix |

Skills compose — every skill whose trigger matches loads, not just one. The standing combo:
an economy or progression design still being decided loads `loop-and-economy` for the domain
critique **and** `grill-me` to force it to a decision, ideally before `write-plan` records the
outcome. No special syntax needed — "grill my upgrade economy: …" triggers both.

The strategy and design skills also chain into a greenlight pipeline for new game ideas —
`market-scan → concept-eval → scope-control → design → prototype → playtest-review`, with
`design-record` keeping every verdict on file. The router documents the full pipeline. Roles
you might expect and won't find — level design, enemy/AI design, narrative — are deliberately
absent: they are premature before a validated prototype, and the technical halves are covered
by the larger packs this one delegates to. Art direction and the Steam store page *are*
present (below), but built the same way: blockouts are the prototype, nothing is polished
before the loop is verified fun, a store page waits for footage a stranger would watch, and
taste stays a human call.

### Production — art direction and asset production

| Skill | Purpose |
|---|---|
| `art-direction` | The design-side `grill-me`: one decision at a time, taught before asked, options with tradeoffs and a recommendation — then five curated visual-concept images of one gameplay moment to compare and refine before the Art Bible locks — producing the Art Bible, the production plan, and buildable asset specs |
| `asset-builder` | Executes approved asset work by the right method — blockout before beauty, shader not texture, kit not thirty walls — and leaves it game-ready in Godot with its state recorded. For a 2D game's own art it has pictures made with Anticrunch's `generate_image` and cuts them to the game by the methods that were tried and held (`references/generated-2d.md`): single sprites, a tile atlas sliced by content, a cutout character moved by code, mirrored backgrounds |
| `concept-turnaround` | Front, side and back views of one approved character, creature or prop in one picture, made from its concept with Anticrunch's `generate_image` (`subject`), checked against it, cut into single views, and recorded on its line of `art/concept/INDEX.md`, the index of approved concepts every later picture of the subject is made from |
| `godot-world` | A small outdoor world by script: noise terrain with collision, scattered foliage, water, and lighting presets, saved as a scene with a screenshot for approval. Blockout scenery, not a terrain system; the screenshot needs a display |
| `game-director` | The whole first version of a 2D game as work items, each small enough for one session to build and one reviewer to judge, core loop first on placeholder shapes; written to `.anticrunch/work/items.json` for Anticrunch to build one at a time. Art and sound items come after the core loop, each naming the placeholder it replaces. It also plans the samples (a character, a place, the HUD and the title, shown in the running game before the rest). In change mode it plans what the user asked to have changed as new items, records what changes the design, and asks when a request is unclear or contradicts a decision. Carries Anticrunch's scene check, play-check and capture scripts, the states check and the placeholder audit a Polished MVP is held to, and `anticrunch_art.gd`, which turns a generated picture into what the game draws |
| `work-review` | The judge of a built code or level item: looks at the pictures Anticrunch took, reads what changed, runs the game without changing it, and writes a pass or rework verdict with notes a builder can act on |
| `game-export` | The finished game as a Windows program a friend can run without Godot: one export preset, the program in `build/windows/`, one zip beside it, and a check that starts the exported program by itself and fails on a crash, a script error or a file that was left out. Needs Godot's export templates installed; never downloads them |
| `asset-review` | The separated judge: inspects the real files and scenes against concept, Art Bible, spec, budgets, and Godot practice; the only thing that marks an asset VALIDATED |
| `steam-store-assets` | Capsule, logo, trailer, screenshots and store GIFs — produced as candidates, judged on the thumbnail ladder rather than at full size, captured deterministically in Godot |

State lives in the game project, not in the conversation: `docs/design/ART-BIBLE.md`,
`PRODUCTION.md`, and `asset-registry.json` beside `design-record`'s `GAME.md` and
`DECISIONS.md`. `asset-builder/scripts/registry.py status` tells a fresh session what exists,
what is approved, what was rejected, and what is next — so "continue with the game design"
three weeks later starts from the record, not from questions already answered. The pipeline,
lifecycle, and nine worked examples are in [docs/ART-PIPELINE.md](docs/ART-PIPELINE.md).

### The store pipeline

The three Steam skills run the same direction → production → judge loop as the art pipeline,
and share its registry. Two rules carry them:

- **Every claim is tiered.** `OFFICIAL` (documented by Valve, and you read the doc today),
  `BEST PRACTICE` (a conversion recommendation from people who sell games), `EXPERIMENT`
  (plausible here, unproven, worth testing). A third-party recommendation is never presented as
  a Valve requirement — a team that believes "at least 7 screenshots" is a rule burns a day on
  a number Valve never asked for, and never learns what the border it shipped was worth.
- **Official requirements are read, not recalled** — `market-scan`'s rule applied to Steam's
  own documentation. `steam-store-page/references/steam-requirements.md` carries the date it
  was last read (2026-10-19) rather than claiming to be current, and anything not re-read is
  reported as `NEEDS VERIFICATION` instead of `PASS`.

State lives in `docs/design/STORE.md` — the verbatim text of every field with a lock level —
plus store entries in the same `asset-registry.json`, so a rejected capsule stays rejected
with the user's reason attached. `steam-store-assets/scripts/capsule-check.py` checks an
image against every official slot and builds the thumbnail ladder (listing size, ~184px wide,
greyscale, squint) with whatever downscaler is on PATH, because a capsule approved at full
resolution has not been tested at the size that decides.

### Router

`using-godot-skills` — precedence rules and the delegation map for composing with other packs.

`engine-notes` — the Godot side of the shared skills: what `write-plan`, `build-loop`,
`work-review`, `game-feel-review`, `asset-review`, `art-direction`, `concept-turnaround`,
`game-interview`, `game-ui-design` and `ui-review` (and art-agent-skills' `sound-design`) need to
know about Godot, one file each. A shared skill says when to read it.

## Composing with other packs

This pack is built to sit **on top of** the larger Godot packs, not to replace them:

| Concern | Owner |
|---|---|
| GDScript idiom, nodes, physics, UI, shaders, audio, tilemaps, 3D, multiplayer | [GodotPrompter](https://github.com/jame581/GodotPrompter) (55 skills), [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills) (68) |
| Performance, export, CI, distribution | either of the above |
| Running tests — GdUnit4, PlayGodot, E2E | [Randroids-Dojo/Godot-Claude-Skills](https://github.com/Randroids-Dojo/Godot-Claude-Skills) |
| Scene-file surgery, Godot 3→4 guard, verification discipline, workflow, design, art direction & asset production state | this pack |

**Known name collisions** if you install more than one pack into a flat skills directory:
this pack previously shipped `gdscript-patterns` (collides with GodotPrompter) and
`godot-export` (collides with awesome-gamedev). Both were removed for exactly that reason.

**Version skew is real.** awesome-gamedev pins Godot 4.7; GodotPrompter targets 4.3+. The
`UserPromptSubmit` hook reads `config/features` from your `project.godot` and states the actual
version every prompt, so advice pinned to another version gets treated as unverified.

## Install

```bash
# Pick from a list
npx skills add Qb-Lab/godot-agent-skills

# A specific skill, globally, for Claude Code
npx skills add Qb-Lab/godot-agent-skills --skill <name> -g -a claude-code

# Everything
npx skills add Qb-Lab/godot-agent-skills --all
```

Project installs go to `./.claude/skills/` (or your agent's equivalent); `-g` installs to your
home directory instead. `--list` shows the names without installing, and `npx skills update`
pulls the latest versions.

Useful subsets:

```bash
# The Godot guardrails only
npx skills add Qb-Lab/godot-agent-skills \
  -s godot-scene-surgery -s godot4-api-guard -s godot-verify

# The workflow discipline, the studio layer and the judges — engine-agnostic, in the shared repo
npx skills add Overcapacity-Studios/game-agent-skills

# The art pipeline — production here, direction and review in the shared repo; engine-notes
# tells the shared two where this pack's registry tool is
npx skills add Qb-Lab/godot-agent-skills -s asset-builder -s engine-notes
npx skills add Overcapacity-Studios/game-agent-skills \
  -s art-direction -s asset-review -s design-record

# The store pipeline — page, assets, review (the registry tool lives in asset-builder)
npx skills add Qb-Lab/godot-agent-skills \
  -s steam-store-page -s steam-store-assets -s steam-store-review -s asset-builder
npx skills add Overcapacity-Studios/game-agent-skills -s market-scan
```

`using-godot-skills` references the other skills by name, so install it last or edit its tables
to match what you took.

### The control layer

The `skills` CLI installs skills, not hooks. The hooks are what make the rules stick when other
packs are installed, so install them too:

```bash
git clone https://github.com/Qb-Lab/godot-agent-skills.git
cd path/to/your-game
/path/to/godot-agent-skills/scripts/install-hooks.sh    # -> ./.claude/settings.json
```

Idempotent, and it merges alongside hooks other packs registered on the same event — it will
not clobber GodotPrompter's `SessionStart` entry. Claude Code only; `bash` and Python 3 (found as `python3`, `python` or `py -3`: see `hooks/py.sh`)
required. Read `hooks/` first: two of them can block your work.

Or take both halves as a Claude Code plugin, which picks up skills and `hooks/hooks.json`
together:

```bash
claude plugin marketplace add Qb-Lab/godot-agent-skills
claude plugin install godot@godot-agent-skills
```

### Check it worked

Open a Godot project and send any prompt. The response should be working from an injected block
naming your engine version; `/hooks` lists what is registered. For the skills, ask something
that should trigger one:

> "I'm getting `Invalid call. Nonexistent function 'instance'` in my Godot project"

`godot4-api-guard` should load.

See [docs/INSTALLATION.md](docs/INSTALLATION.md) for the offline `scripts/install.sh` path,
per-agent directories, and exactly what each hook can do to your session.

## A note on categories

Skills live flat at `skills/<skill-name>/SKILL.md`, which is the layout every agent's discovery
expects — nesting them under category folders puts them one level too deep for some, including
Claude Code's plugin loader. The grouping survives as a `category:` field in each skill's
frontmatter, and as the headings in the table above.

## Status

Early. The hooks are tested against synthetic payloads; the skills are not yet eval-tested
against a real project. Version-specific claims are accurate to Godot 4.3 as far as they have
been checked. Verify against your engine version before relying on any specific API detail.

## Security

Read every `SKILL.md`, hook, and script before installing this or any other skill pack — this
one included, and with more care than usual, because it registers hooks that see every prompt
and can block tool calls. Agent skills are executable instructions with repository-level trust;
treat them as third-party code. Snyk's ToxicSkills research found prompt injection in a
substantial fraction of published skills across the ecosystem.

## License

MIT. `skills/game-director/scripts/anticrunch_scenecheck.gd`, `skills/godot-ui`, parts of
`anticrunch_states.gd`, `godot-verify` and `engine-notes` are adapted from files under the Apache
License 2.0, each marked MODIFIED: see [NOTICE](NOTICE) and [LICENSES/Apache-2.0.txt](LICENSES/Apache-2.0.txt).
