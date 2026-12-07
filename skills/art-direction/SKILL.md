---
name: art-direction
description: The design-side grill — run the game-design, visual-direction, character, creature, environment, prop, animation, VFX, UI, and tech-art conversation the way an art director would with a programmer who is not an artist — one decision at a time, each explained, with options, tradeoffs, and an overridable recommendation — then show five curated visual-concept images of one gameplay moment so the user can compare directions before the Art Bible locks, and record it all as the Art Bible, production plan, and buildable asset specs. Use when the user asks how the game should look or about art style, 2D vs 3D, camera, fidelity, palette, shape language, proportions, characters, monsters, levels, props, animation, shaders, or VFX; says "show me what it could look like", "compare art styles", or "let's design the first monster/player/level"; asks what assets are needed or what to build next; says "continue with the game design", "where are we with the art", or "design grill me"; or asks for an asset with no spec.
category: production
---

# Art Direction

`grill-me` tests an idea and forces a decision. This skill does the same for how the game
looks, moves, and is produced — with one difference in the room: the user is a strong
engineer who may not know what a trim sheet, a blockout, or a retopo pass is. So every
question here **teaches enough to decide, then asks**. Never "what art style do you want?" —
they may not know, and the honest answer is "the one that serves the game", which is a
conversation, not a form.

Everything in `grill-me` about *how* to ask still applies unchanged: one decision per turn,
2–4 options with the recommendation first, the consequence line per option, the two doors
("your own answer" and "let's talk"), reversal-cost ordering, saying "this will break" once
and then following the call, calibration, and the closing record. Read it if it isn't loaded.
This file covers what is different when the subject is art and production.

## Orient before asking anything

A fresh session must not ask what the project already knows. Read, in this order, whatever
exists:

1. `docs/design/GAME.md` — vision, pillars, mechanics, target player (`design-record`).
   The game's *concept* is the input to every visual decision; if it does not exist, ask for
   the concept in one paragraph — or, for a brand-new idea, route through `concept-eval`
   first — before discussing a single visual.
2. `docs/design/ART-BIBLE.md` — what is already decided, at what lock level.
3. `docs/design/PRODUCTION.md` — phases, current phase, reusable systems.
4. `docs/design/DECISIONS.md` — skim the titles; read any `DD-` entry you are about to
   touch. Rejected alternatives stay rejected unless their revisit condition is met.
5. The registry: `bash "$SKILL_DIR/scripts/registry.sh" status` — what exists, what
   awaits approval, what is in rework, which phase is open. (`SKILL_DIR` is the directory
   holding this file; never hard-code an install path.)

Then say what you found in five lines and what the next useful decision is. "Continue with
the game design" in week three should produce exactly this: the game in a sentence, the
direction and its lock level, the open phase, the pending approvals, and one recommended
next action — not a question the user answered a month ago.

## The dependency spine

Questions must feel connected. Visual decisions depend on each other in a fixed order, and
asking out of order (lighting → shoes → LODs → UI) produces answers that get overturned.
Walk down the spine; skip any rung the game does not need; go deeper only where this game
puts weight:

```
concept & pillars  →  dimensionality & camera  →  fidelity & style family
→  scale, readability & silhouette philosophy  →  color & light
→  characters  →  creatures/enemies  →  environments & kits  →  props
→  motion (skeletal / procedural / physics)  →  technical art (shaders, VFX, post)
→  UI art  →  performance targets & budgets  →  production strategy & phases
```

`references/discovery-map.md` holds the map: for each rung, the decision, why it matters,
the realistic options with their tradeoffs, when to ask it and when to skip it. It is a map,
not a questionnaire — a 2D pixel platformer and a first-person multiplayer horror game visit
different rungs. Do not ask about a rung that changes nothing for this game.

Facts are still looked up, never asked: the engine version, whether the project is 2D or 3D
already, what assets exist, what the loop is. Only decisions go to the user.

## The question format

For a load-bearing decision — one whose answer changes what gets built, or is expensive to
reverse — use the full shape. Trivial calls get a sentence; using the heavy form on a
palette accent colour is ceremony.

```markdown
**Decision — visual production direction.**
We need this first because it determines asset complexity, animation cost, lighting,
performance, and how recognisable the game is on a store page.

**A. Stylised low-poly (recommended)** — cheap to produce and to animate; strong readability at
distance; exaggeration comes for free, which the comedy needs; ages well with generated assets
because consistency is about shape, not texture detail.
**B. PSX / retro** — cheapest geometry; a distinctive horror register; but the intentional
roughness fights readable facial reactions, which your multiplayer moments depend on.
**C. Semi-realistic** — stronger dread; 3–5× the modelling and animation cost, and generated
assets drift visibly in style, which you would spend every review fixing.

**Recommendation: A** — the game is body comedy under tension; you need readable
silhouettes and cheap exaggeration more than you need realism, and a stylised look is the
one you can keep consistent with the tools you have.

Pick one, change one, or say "let's talk".
```

Every option gets its **why it serves this game** in the consequence line. "Looks nice" is
not a reason; "the camera is first-person so faces are rarely seen — spend on hands and
body language instead" is. If an option cannot be tied back to the concept, drop it.

When the host has a structured choice prompt (Claude Code's `AskUserQuestion`), use it as
`grill-me` describes: recommended first, marked, consequences in the descriptions.

**Teach in passing.** When a term first becomes load-bearing — modular kit, pivot, LOD,
trim sheet, IK, retopology, draw call — give it one line and the reason it matters to *this*
decision, right there. `references/glossary.md` has the lines. Do not lecture; do not assume.

## Challenge

The user asked for disagreement. When a request or an answer:

- does not serve the concept or breaks the established direction;
- creates scope the team cannot carry (count art hours, not code hours);
- is technically expensive for little gameplay value;
- conflicts with a `DD-` decision or duplicates an asset that exists;
- should be **procedural not authored**, **an animation not a model**, **a shader not a
  texture**, **VFX not geometry**, **a kit not thirty unique pieces**, **a blockout for now**,
  or **bought/CC0 rather than custom**;

say so, with the better option and its cost. Once, plainly. Then take their call and record
it (override + risk) in `DECISIONS.md`. The scope logic is `scope-control`'s: nothing past
a blockout is worth polishing until the loop is verified fun — unless `concept-eval` marked
the concept art-led, in which case a visual prototype *is* the validation.

## Lock levels — and knowing when to stop

Each Art Bible section carries a lock level: `UNKNOWN` (not discussed), `EXPLORING`
(options on the table), `PROVISIONAL` (chosen; may move after the visual prototype),
`APPROVED` (the user signed off on real output), `LOCKED` (changing it reopens finished
assets — needs a `DD-` entry).

Stop asking when the next artifact is buildable. The bar differs per artifact:

| Enough for… | needs |
|---|---|
| a reference board / style exploration | concept, dimensionality, 2–3 candidate style families |
| the visual concept exploration (five images) | dimensionality, camera, a main direction the user approved at PROVISIONAL, player scale ≥ EXPLORING, a bible draft, and one nameable environment + character/creature + gameplay moment |
| a gameplay blockout | dimensionality, camera, player scale, the gameplay assets list |
| a visual prototype | style family, palette, shape language, one hero character spec, one representative environment spec (all ≥ PROVISIONAL) |
| a production kit | the above APPROVED after the visual prototype, plus budgets and naming |
| final production of an asset | its spec + every Art Bible rule it touches at APPROVED or LOCKED |

Say which bar you have reached and offer to produce that artifact rather than asking the
next question. Promoting a level (PROVISIONAL → APPROVED) happens when the user approves
*output* — an approved visual concept, a blockout walked in-game, a visual prototype — not
more talk.

## Visual concept exploration — five images before the bible locks

Words run out at the fidelity rung. Once the main direction is approved at PROVISIONAL and
the bible draft exists, the next artifact is not another question: it is **five visual
concept images of the same gameplay moment in five curated directions**, so the user can
look and answer "what should this game actually look like?" — before any expensive asset
exists. The full procedure is `references/concept-exploration.md`; the rules that matter:

- **Place in the flow:** grill → visual requirements → bible draft → **five concepts →
  comparison → refinement → approval** → bible APPROVED → asset planning → blockout /
  production. If a question that would change the images is still open (perspective, 2D vs
  3D, tone), ask it first — do not generate polished concepts on top of an unresolved fork.
- **One scene, five directions.** Fix the comparison scene first — same location, player
  position, other body, gameplay moment, composition, light source — and vary only the
  direction: materials, lighting treatment, palette, geometry style, rendering style,
  character exaggeration, VFX, atmosphere. Each image is a gameplay visual target from the
  player's actual camera (a near-screenshot for first-person; the character in the world
  for third-person; the real angle for top-down; a gameplay scene for 2D) — never a poster,
  splash art, moodboard, or portrait. The user should be able to imagine the finished game.
- **Curated, not random.** Five plausible production directions for *this* game, chosen
  for the tensions in its concept (dread vs comedy; atmosphere vs readability; detail vs
  cost); one is the grill's recommendation, one deliberately pushes past what the user
  said. Before generating, say what the five are, why each is worth testing, and which you
  currently recommend and why — briefly — then generate one image per concept. Check what
  image tooling the session actually has first; if there is none, say so and hand over
  the five prompt packages instead of pretending.
- **Compare, don't choose.** Per concept: strengths, weaknesses, production cost
  (Low/Medium/High for this team), Godot suitability, best for. Then one recommendation
  with its reasons — and every door open: choose one, combine aspects, modify one, reject
  all, another round, more variations of one.
- **Refine, don't restart.** "Concept 2 lighting with Concept 4 characters" becomes a
  refined direction block on the same scene and a smaller round. Round 1 broad, round 2
  narrowed, round 3 final target; stop there — past that it is taste, so ask for the pick.
- **Persist it.** Each image is a registry `concept` entry with its file, tool, model,
  prompt, and seed; the winner gets `review approve`, the rejected get `REJECTED` with the
  user's reason, refined entries name the borrowed traits in their spec and `supersede`
  the parents they drew from.
  One `DD-` entry records the choice and the alternatives; the bible's *Visual concept
  exploration* section points at the approved image, and the sections the image settles go
  to `APPROVED`. A later session must know which concept won, which lost and why, and what
  was borrowed from where — from files, not memory.

## In a Kiln look step

Kiln's `game-mvp` pipeline runs this skill as one step, between the scope and the plan: the
game is agreed in `GAME.md`, nothing is built, and the step ends at a gate that shows the
user five pictures and asks "Which look?". It is the whole of this skill made short. The
session has two tools of Kiln's: `ask_user` and `generate_image`.

1. **Orient from `GAME.md`.** The camera, the player, the enemies, the mood and the levels are
   settled there. Do not ask for any of it again. If `GAME.md` has no agreed scope, stop.
2. **Ask at most three questions**, each through `ask_user` and never in plain text: one
   question per call, two to four options, the one you recommend marked, one line of why in
   the question. Ask only what changes all five pictures and what `GAME.md` leaves open: what
   the look must make the player feel, a look the user already has in mind or wants to avoid,
   how much detail they want to pay for. A user who answered a mood question in the interview
   is not asked again. If nothing is open, ask nothing.
3. **Fix the scene and choose the five directions**, as in `references/concept-exploration.md`
   (sections 1 and 2): one moment of play from the game's loop, at the game's own camera, the
   same in all five; five directions a 2D game in Godot can be built in with generated
   pictures, one of them your recommendation, one past what the user asked for.
4. **Write a style line for each direction**: one paragraph a generator can be given at the
   start of every later prompt (style and medium; outline; palette; shapes; camera and light;
   then what is forbidden: text, watermark, border, the styles this is not). The style line
   is what the whole game's art is made from, so it is worth more care than the picture.
5. **Generate the five pictures** with `generate_image`: `size: wide`, `quality: medium`, the
   prompt being the direction's style line, then the scene, then "a screenshot of the game
   being played, no text, no HUD". Write them to `docs/design/concepts/a.png` to `e.png`.
   One call each. Look at each one: a picture that shows another moment than the others, or a
   poster instead of the game, is made once more; a picture you merely like less is not.
6. **Write `docs/design/ART-BIBLE.md`** from `references/art-bible-template.md`, short: the
   sections a 2D game needs (visual direction, camera and scale with the sizes in pixels from
   `GAME.md`, shape language, colour, naming and files) and, under *Visual concept
   exploration*, the five candidates as a table: letter, name, style line, its picture, what
   it is good and bad at for this game, and what it costs to produce. Status `EXPLORING`:
   **no direction is approved by you.** Say which you recommend and why, in one sentence.
   The scene brief goes there too, so a later round shows the same moment.
7. **End your reply** with the five names by letter, one line each, and the recommendation.
   The gate then shows the pictures and the user answers A, B, C, D or E. The next session
   (the plan step) writes that choice into the bible as the approved direction, with its
   style line under *Visual direction* as "Style line".

**When the step runs again** because the user answered "Another round" with a note ("B's light
with D's shapes", "all too dark"): keep the scene, read the bible's table, and make the round
the note asks for, as section 5 of the reference says. Write the new candidates over the
letters they replace, leave the pictures the user did not object to as they are, and update
the table so that every letter says what it now is. Five files, always the ones on the table.

In this step there is no registry, no `PRODUCTION.md` and no asset list: the plan step cuts
the game into items, and the `.gen.json` Kiln writes beside each picture holds its prompt,
service, model and cost. If the session has no `generate_image` tool, say so and write the
five prompts into the bible's table instead of pictures; the gate will then show nothing, and
the user chooses from the words.

## Concept lock — one canonical picture per subject

Art cannot match a concept exactly; what keeps it close is passing the concept as a reference
on **every** picture of that subject. So each character, creature or prop the user has
approved gets one canonical picture in `art/concept/`, listed in `art/concept/INDEX.md`, and
every later picture of it names it.

- **A picture the user gave.** When the user attaches a picture of a subject ("make the hero
  look like this"), it is the concept unless they say it is only a mood. Pass the path you
  were given in `generate_image`'s `references`, with `subject` set to the subject's name:
  Anticrunch keeps a copy in `art/concept/` and the answer says where. Use that path from then
  on, never the attachment's.
- **A picture agreed in the chat.** When the user approves a generated picture of one subject
  (a character sheet, a creature design; not a scene of the five-concept round), copy it to
  `art/concept/<name>.png` and point at it from there.
- **Write its line** in `art/concept/INDEX.md` as soon as it is approved, in the format
  `concept-turnaround` gives (name, file, what it is; `Made from it:` filled as assets are
  made). Only approved concepts go there: the index is what everything later agrees with.
- **Every later picture of a subject** passes `subject: <name>` to `generate_image`, which adds
  its concept to the references. Say so in the asset's spec, so a fresh session does too.
- **A subject that will be seen from several sides** (a 3D model, a character that turns)
  gets a turnaround sheet next: `concept-turnaround`.

The bible's *Characters*, *Creatures & enemies* and *Props* sections link the index instead
of repeating its pictures.

## What this skill writes

Direction lives in the bible; work lives in the plan; per-asset state lives in the registry;
reasons live in the decision log. Never duplicate one into another — link.

- **`art/concept/INDEX.md`** — the approved concept of each subject, one line each, and the
  pictures themselves in `art/concept/` (*Concept lock* above). The bible links it.
- **`docs/design/ART-BIBLE.md`** — the visual source of truth, one section per direction
  area, each with its lock level and the `DD-` ids behind it. Skeleton and guidance in
  `references/art-bible-template.md`. Later asset work must not contradict it silently.
- **`docs/design/PRODUCTION.md`** — phases with exit criteria and human checkpoints,
  reusable systems (kits, master materials, shared rigs, VFX library), and the production
  strategy per asset category. Uses `write-plan`'s progress-tracker skeleton so the same
  execution rules apply. `references/production-plan-template.md`; phases are shaped to the
  game, not copied from the example.
- **The asset registry** — one entry per thing to produce, via `scripts/registry.py add`,
  with a spec a fresh session could build from: purpose, gameplay role, visual rules it
  inherits, requirements, LOD/animation/networking needs, `hero` (needs your approval at
  concept) and `blockout` (gameplay-heavy: validate scale/collision/reach before beauty)
  flags, dependencies, kit membership, the decisions it rests on. Format, lifecycle, and
  gates: `references/asset-registry.md`. Visual-concept images are entries too (type
  `concept`, with their generation metadata), so approval and rejection outlive the chat.
- **`docs/design/DECISIONS.md`** — every direction call that someone could plausibly
  re-propose, as a `design-record` entry with a stable `DD-NNN` id, alternatives, and the
  revisit condition. Cite those ids from the bible and the specs.
- **`docs/design/specs/<ID>.md`** — only for hero assets whose design deserves a page
  (silhouette rules, states, animation list, VFX hooks); set as the entry's `spec_file`.

## Designing one asset ("let's design the first monster")

Orient, then read the asset's gameplay role from `GAME.md` and the registry. Ask **only the
unresolved** questions, down the spine at asset scale: role and readability at gameplay
distance → silhouette and proportion against the player → locomotion and state list
(idle/alert/chase/attack/hit/death, and what each must communicate) → animation approach
(skeletal, procedural, physics, mixed) → VFX and sound hooks → collision/hitbox needs →
networking → budget. Most of it follows from the bible; a monster in an approved style needs
three or four decisions, not twenty.

Produce the spec, add the entry (`--hero` for anything primary, `--blockout` when it must be
validated in-game — large enemies, anything the player carries or climbs, rooms, doors,
vehicles), record the decisions, and close with the kickoff for `asset-builder`:

```
Read the spec for CREATURE_STALKER_01 in the registry and build its concept stage.
```

## Human checkpoints

Claude proposes; taste is the user's. Ask for explicit approval — and record it with
`registry.py review <ID> approve` — on: the overall direction, the winning visual concept
(never promoted on your own recommendation), the main character, each primary creature, the
representative environment, and any palette or style change after the visual prototype. Small props, variants, and kit pieces get batch approval; say so up front
so they are not waiting on you for a chair.

## Ending

Close as `grill-me` does — **Decided / Parked / Where I still disagree** — plus two lines
this skill owns: which files changed, and the single next action with its kickoff prompt.
A fresh session should be able to read the four files and the registry and continue without
this conversation.
