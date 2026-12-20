---
name: game-director
description: Plan the whole first version of a 2D Godot game as a list of work items, each small enough for one session to build and one reviewer to judge, in build order, with the core loop first on placeholder shapes, and write it to .anticrunch/work/items.json for Anticrunch to build one item at a time. Use when an Anticrunch pipeline's plan step starts, or its samples-plan step (a few items that show the approved look in the running game first); when GAME.md has an agreed MVP scope and the build is next; when the user asked for a change to the built game, at the build gate or in the composer, and the plan step runs again to add items for it; or when the user asks to break the game down into buildable tasks, plan the build, or says what should be built first.
category: production
---

# Game Director

Nobody builds a game in one sitting, and an agent does not either. A session that is told
"build the game" builds the part it thought of first, runs out of room, and leaves the rest
unsaid. This skill is the one session that sees the whole game and builds none of it: it cuts
the agreed MVP into **work items**, each one a thing a fresh session can build in one go and a
second fresh session can judge by looking.

The plan is a file, `.anticrunch/work/items.json`. Anticrunch reads it, turns each item into a step of
its own, and for each one: opens a builder session that knows only the state files and the
item's own words, runs the item's check, takes pictures, and hands the item to a reviewer
that did not build it. So everything a builder and a reviewer need is in the item. They
cannot ask you, and they do not see the other items.

This skill plans. It writes no game code, no scene and no asset.

## Before you plan

Read, in this order:

1. **`docs/design/GAME.md`**: "The game, as agreed" and "Current MVP scope". The lists "In"
   and "Cut, and why" are the contract. Plan everything under "In" and nothing under "Cut".
2. **`docs/design/DECISIONS.md`**, if it is there, for decisions the plan must respect.
3. **`docs/design/ART-BIBLE.md`**, if it is there: the look the game will get. Without it the
   whole plan is on placeholder shapes, which is fine. With it, see
   [Record the look](#record-the-look-first) before anything else.
4. **The kinds.** Your brief names the kinds of item this pipeline builds (`kinds:` under
   "Inputs"). An item of any other kind fails the whole file. Plan only work those kinds can
   do: when there is no `art` or `audio` kind, plan no art and no sound, and say so in your
   reply. This pack's `game-mvp` has `code`, `level`, `ui`, `art` and `audio`: every screen and
   the HUD is a `ui` item (Control nodes styled by the project's Theme, the skill `godot-ui`),
   never a `code` item.
5. **Your brief's `mode`.** When it says to plan the samples, go to
   [Planning the samples](#planning-the-samples) once you have read this far.
6. **The samples.** When `.anticrunch/work/samples/items.json` is there and your brief says they
   are built, they are part of the game already: plan the rest of it and count what they made
   (their `look` and `reqs`), never plan them again, and use none of their ids.
7. **`.anticrunch/work/items.json`**, if it is there. Then this is not the first plan: go to
   [Planning a change](#planning-a-change).

If `GAME.md` has no agreed scope, stop and say so. Do not invent one.

The first plan asks the user nothing, also when your brief says you can ask: the interview
and the scope gate have settled the game. Asking is for a change.

## Record the look first

When the look step ran before you, the user was shown five concept pictures and asked "Which
look?". Their answer, a letter, is in your context among the answers not yet recorded, and
the bible still says `EXPLORING`: the session that made the pictures ended before the user
chose. You are the first session after the choice, so you write it down, before you plan:

- In `docs/design/ART-BIBLE.md`, under *Visual concept exploration*: the approved candidate
  by letter and name, its picture (`docs/design/concepts/<letter>.png`), the date, and that
  the others were not chosen. Under *Visual direction*: that candidate's style line, copied
  from the table word for word, as "**Style line:** …". Set both sections to `APPROVED`.
- One entry in `docs/design/DECISIONS.md` with `design-record`: the look chosen, the four
  alternatives, and that the user chose it from pictures.
- The **Look Spec**, `docs/design/LOOK.json`: the approved look as entries, one for each character,
  creature, prop and place the player sees, and for the palette, the light and the screens they
  share. Its form and what gets an entry are in `art-direction` of game-agent-skills
  (`references/look-spec.md`). Every entry needs an item that makes it, every later session is given
  the file, and only you may change it. The pictures an entry points at must be there: at the first
  plan that is the chosen candidate's, and `art/concept/` where a subject has one.

Change nothing else in the bible. If the bible is `EXPLORING` and there is no answer to
"Which look?" in your context, say so in your reply and plan the art items anyway, naming the
direction the bible recommends as not yet approved. If there is no bible, there is no look to
record and no art to plan.

## Step 1: put Anticrunch's scripts into the project

Anticrunch checks every item by looking for broken files and then running the game, and takes the
reviewer's pictures by running it in a window. These are scripts that sit beside this file, in
`scripts/`, with one more that turns a generated picture into what the game draws and one that
checks the exported game. One command copies them into the project's `tools/` folder:

```bash
"$GODOT_BIN" --headless --path . --script "<folder of this SKILL.md>/scripts/install.gd"
```

It prints `INSTALL anticrunch tools: 7 scripts -> tools`. In a pipeline with samples, the samples'
plan installs them and the build's plan does not need to. If the folder has no `project.godot` yet,
write a minimal one with your file tools first (`config_version=5`, an `[application]`
section with `config/name`); the first item gives the project its main scene.

- `tools/anticrunch_scenecheck.gd` imports the project and fails on a broken scene, resource or
  script anywhere in it, also one the main scene never reaches: a resource that is gone, an id
  or uid that fits nothing, a file cut short, a script that does not compile. It is the first
  half of every item's check.
- `tools/anticrunch_playcheck.gd` plays the main scene for twenty seconds with scripted input and
  fails on a scene that does not load or on any script error. It is the second half, so
  **every item must leave the game running**, the first one included.
- `tools/anticrunch_capture.gd` runs a scene in a window, presses the game's input actions in
  turn, and saves three pictures to `.anticrunch/work/<item id>/shots/`. It shows the main scene
  unless the item's builder writes `.anticrunch/work/<item id>/capture.json` (see the top of the
  script for its three keys).
- `tools/anticrunch_art.gd` is for the builders of `art` items: it trims a sprite, slices a tile
  atlas by where its rows are, cuts a sprite sheet or a parts picture apart, and mirrors a
  background. You do not run it.
- `tools/anticrunch_export.gd` is for the export step, after the build: it packs the exported
  Windows program into a zip and starts it once by itself. You do not run it, and you plan
  no item for the export: it is a step of its own (`game-export`).
- `tools/anticrunch_states.gd` is the build's final states check: it plays the game twice through
  its screens by the game's play-through (`res://playthrough.gd`), at 1920 x 1080 and 1280 x 720,
  and holds it to the screens the contract lists, their order, their text, the keys and the
  settings (`godot-ui`). The capture uses it too for the screens and the beauty pictures.
- `tools/anticrunch_placeholders.gd` is the build's audit: it lists every stand-in still in the
  game (see [Placeholders](#placeholders-replaced-or-allowed-by-you)).

These are Anticrunch's, not the game's: no item may change them, and Anticrunch sends back one
that does.

## Step 2: cut the game into items

### The size of an item

One item is what one session builds and proves in one go: one system, one screen, one level,
one enemy. "The player runs and jumps" is an item. "Combat" is three. "Add a variable" is
none. The test: can you write three to six acceptance lines that a person could check from
three screenshots and a twenty-second run? If you need fifteen lines, it is several items. If
you can only write "it works", you do not know what the item is yet.

A complete small 2D game is usually **15 to 40 items**. Anticrunch takes at most 80.

### The order

Items are built in file order, one at a time. Order them so that the game runs after every
single one, and so that the expensive mistakes are found first.

**Milestone 1, `core-loop`: the game is playable on coloured shapes.** Nothing else is
planned before this, and nothing in it waits for art.

1. **The first item sets the project up**: the main scene, the window size and its stretch
   (`canvas_items`, `expand`), the Theme `res://ui/theme.tres` set for the project
   (`gui/theme/custom`, from the style sheet `LOOK-UI-style` when the Look Spec has one), and every
   input action the game will ever use, by name, **each with a keyboard key and a gamepad button**
   (`move_left`, `move_right`, `jump`, `shoot`, `pause`; no key on two actions). Name the actions in
   its spec and reuse those exact names in every later item: builders, the play-check, the capture
   and the play-through all press actions by name. It also writes the play-through,
   `res://playthrough.gd` (`godot-ui`, "The play-through walks the states"), which every later item
   that changes what a player does extends.
2. The player and how it moves.
3. The main verb beyond movement, if there is one.
4. One of what opposes the player: one enemy, one hazard.
5. How a level is won. How it is lost. What happens then (restart, next level).
6. **An integration item** that plays the loop from start to win and from start to lose, and
   fixes what does not join up.

Every stand-in of the core loop (a flat shape, a `ColorRect` or `Polygon2D` in the world) goes
into the group `placeholder`, so that the audit finds it by name; say so in each such spec.

**Milestone 2, `levels`: all of the game.** Each level is an item of its own. So is each
further enemy or hazard, and the progression between levels. **Each screen is a `ui` item**
(`godot-ui`): the title, the pause screen (the game stops behind it), the settings (the volume at
least, on an audio bus, saved when it changes and loaded when the game starts), the lose screen
with its retry, the win screen, and the HUD; each named as the check knows them (`TitleScreen`,
`PauseScreen`, `SettingsScreen`, `FailScreen`, `WinScreen`, `Hud`), each held to the Look Spec's
`ui` entries and its style sheet (`LOOK-UI-style`), each naming its screen in `reqs`
(`STATE-pause`), and each extending the play-through through it. Plan the screens the contract
lists in `states`, and no other. Putting a thing into the levels it appears in is its own item
when the thing and the levels are built apart.

**Milestone 3, `finish`:** what makes it a whole: the full run from the title screen through
every level to the end screen as one integration item, then the game's own rough edges
(a restart that keeps state, a pause that leaks input). The play-through then walks **the states
flow** in the order of a game: title, play, pause, settings and back, a round lost, tried again,
a round won. The build's final check (`tools/anticrunch_states.gd`) holds the game to it, to the
style's contrast and sizes at 1280 x 720 and 1920 x 1080, to the keys, and to the settings being
kept; then the game is photographed level by level and judged against the whole Look Spec and
every must-have.

Art and sound come after milestone 1, when the pipeline has kinds for them: each such item
names the placeholder it replaces. Never plan them into the core loop. See
[Art and sound items](#art-and-sound-items).

### What an item says

```json
{
  "id": "player-move",
  "title": "The player runs and jumps",
  "kind": "code",
  "milestone": "core-loop",
  "after": ["project-setup"],
  "reqs": ["R-001"],
  "spec": "Add the player to res://scenes/main.tscn as a CharacterBody2D named Player with a script res://player/player.gd. It moves left and right with the actions move_left and move_right at 220 px/s and jumps with jump, about three tiles high (a tile is 32 px), with gravity pulling it back to the Ground node that project-setup made. Draw it as a 28 x 44 px rectangle, colour #e8693a: placeholder art, a later item replaces it. Not in this item: enemies, a camera that follows, any animation.",
  "accept": [
    "A rectangle in #e8693a stands on the ground in the first picture",
    "The rectangle is further right in a later picture than in the first: move_right moves it",
    "The play-check passes: the main scene runs for 20 s with no script error",
    "Releasing every action leaves the player standing still on the ground"
  ]
}
```

| Field | Rule (Anticrunch refuses the whole file on any breach) |
|---|---|
| `id` | Lower-case letters, digits and dashes. Unique. It names the item's folder, so keep it short. |
| `title` | What exists when the item is done. At most 120 characters. |
| `kind` | One of the kinds your brief lists. |
| `spec` | What to build, in plain words. At most 4,000 characters. |
| `accept` | At least one line, each at most 500 characters. |
| `after` | Optional. Ids of **earlier** items this one builds on. |
| `milestone` | Optional short name. |
| `reqs` | The ids of the contract the item makes true: requirements (`R-001`) and screens (`STATE-title`). Left out when it makes none. |
| `look` | The ids of the Look Spec it makes (`LOOK-CHAR-hero`). Left out when it makes none. |
| `assets` | On every `art` and `audio` item: the files it is to have made, each `{ "id", "kind", "path" }`, or `[]`. |

**The spec** is everything the builder knows about this item beyond the state files. Say what
to build, in which scene and under which node and file names, with which input actions, with
which numbers where the feel depends on them (speeds, sizes, counts), what the placeholder
looks like (a shape, a size, one colour per role, the same colour for the same role in every
item), and what is **not** in this item. If the result is not seen in the main scene, say
which scene shows it, so that the builder writes `capture.json` for it.

**The acceptance lines** are what the reviewer holds the result to, and all it holds it to.
Each line must be checkable from a picture, from the run, or from the files:

- Good: "Three platforms are visible above the ground", "The score label reads 0 at the
  start", "Touching the spike reloads the level: the player is back at the start position in
  a later picture", "`res://levels/level_2.tscn` exists and is the scene loaded after level 1
  is won".
- Useless: "The jump feels good", "The code is clean", "It works". A reviewer can only guess
  at these, and a guess either passes everything or nothing.

**`after`** is for a real dependency: this item cannot be built without that one. Anticrunch sets
an item aside when a reviewer does not pass it in its rounds, and every item that names it in
`after` goes with it. So do not chain everything to everything: an item that only comes later
in the order needs no `after`.

### What an item makes

Your brief has a section **"What each item makes"**, with the contract's must-haves and the form
of the Look Spec. Anticrunch holds the plan to both, and sends it back once with everything that is
missing:

- **`reqs`**: every must-have requirement and every screen of `docs/design/CONTRACT.json` is named by
  at least one item. The item that names one is the item whose acceptance lines prove it: take the
  requirement's own `accept` lines into them. An item that only clears the way (a project setup, an
  integration) names none.
- **`look`**: every entry of `docs/design/LOOK.json` is named by at least one item, the one that puts
  the finished thing on the screen. The item that makes a placeholder does not make the look.
- **`assets`**: each file an art or sound item is to have made, before it is made. `id` is lower-case
  letters, digits and dashes and says what the thing is, as the placeholder it replaces is called
  (`reactor-core`); `kind` is `image`, `sound`, `music`, `pack` (a
  folder of a free pack) or `other`; `path` is where the
  generator writes the file. Anticrunch lists them in `.anticrunch/assets.json`, and the build report
  says which were made, what each cost and which never were. Never write that file yourself. An
  asset that is made again keeps its id and its path.

Never bend what was agreed to fit the plan: an id is not given to an item that does not make it,
and no entry is taken out of the Look Spec.

### Art and sound items

Plan these only when your brief lists the kinds `art` and `audio`, and art only when the
bible has a direction. They are a milestone of their own, **`look-and-sound`**, placed after
`core-loop` and before `finish`, so that the last integration item plays the game as the user
will see and hear it. Levels may come before or after it; art items that replace a
placeholder used in every level need the levels to exist only if they change a level's
layout, which they must not.

An `art` item's builder generates pictures with a tool that costs money for each one, cuts
them to the game's sizes, and puts them into the game in place of a placeholder. An `audio`
item's builder does the same for sounds. Each such item:

- **makes one thing or one family**: the player; one enemy; the ground tileset with its
  platform and decorations; the three background layers; the pickups; the game's sound
  effects; the music. A complete small game is 5 to 10 art items and 2 or 3 audio items, not
  one per sprite.
- **names what it makes**: its entries of the Look Spec in `look`, and in `assets` each file it is to
  have made (`{ "id": "player", "kind": "image", "path": "art/player.png" }`).
- **names the placeholder it replaces**, by node and scene, with the size it is drawn at:
  "replaces the 28 x 44 px rectangle #e8693a of the Player node in res://scenes/main.tscn; the
  character stands 44 px tall on a 32 px tile". The size is the game's, from the earlier
  item, never the picture's.
- **says what the thing is in the game's own terms**, from `GAME.md`: who the character is,
  what the enemy does, which states it has to show (idle, run, jump; nothing the code does
  not have). Do not write a prompt and do not describe a style: the builder takes the style
  line from the bible, and a second description of the look in an item is a second look.
- **says which method**, when it matters: a character is a cutout of generated parts unless
  it needs only idle, run and jump, where a sprite sheet is allowed; tiles are one generated
  atlas; a background is one picture per parallax layer.
- **changes nothing about how the game plays**: "the collision shapes and speeds are as they
  were" is an acceptance line of every art item.
- **has `after`** naming the item that made the placeholder, and for art the item of the
  first approved asset of the same family when there is one (the enemy after the player),
  so that the builder has a neighbour to match.

Order the art so that what sets the look comes first: the player, then the ground it stands
on, then what stands beside them, then the backgrounds, then interface pieces. The reviewer
of each later item compares it to the ones before.

Acceptance lines for art are about what a picture of the running game shows: "The player is
no longer a rectangle: a character with a head, a body and legs stands on the ground", "Its
feet touch the top of the ground tiles in every picture", "The legs are in a different pose
in the second picture than in the first", "The ground shows no line where one tile meets the
next", "The enemy is clearly not part of the background: it can be found at a glance". Not
"it looks good", and not "it matches the bible": the art reviewer holds every asset to the
bible without being told.

An `audio` item's spec lists each sound by what happens in the game (the jump, a hit, a
pickup, winning a level) and where it is played from (which script, on which event), and for
music the mood, the tempo in beats a minute and the length of the loop in bars, from
`GAME.md`. Nobody in the run can hear, so its acceptance lines are what can be measured and
read: "`audio/sfx/jump.wav` exists, is mono and shorter than 0.6 s", "`audio/AUDIO.md` has a
row for each of the four sounds", "`player.gd` plays the jump sound where the jump starts",
"The music file loops (its import says so) and its join was checked for a click".

## Step 3: write the file and check it

Write `.anticrunch/work/items.json` with your file tools, as `{ "items": [ ... ] }`, the items in
build order. Then check it with the rules Anticrunch will apply:

```bash
"$GODOT_BIN" --headless --path . --script "<folder of this SKILL.md>/scripts/check_items.gd" -- .anticrunch/work/items.json code,level
```

The last argument is the kinds from your brief, with commas. It prints every problem at once,
or `ITEMS ok: 23 items`. Fix what it reports and run it again. A file Anticrunch cannot use fails
the build step before anything is built.

Then read the list once more as its reviewer would:

- Does every must-have of `CONTRACT.json` have an item whose acceptance lines prove it, and every
  entry of `LOOK.json` one that puts it on the screen?
- Does every line under "In" in `GAME.md` have an item? Is anything planned that is under
  "Cut"? Take it out.
- Could the game be played after the last item of `core-loop`? If not, the milestone is wrong.
- Is there an integration item at the end of each milestone?
- Would a builder who reads only one item know which files to touch?

## Placeholders: replaced, or allowed by you

Once every item has ended, Anticrunch runs `tools/anticrunch_placeholders.gd`, which lists every
stand-in still in the game: in every saved scene, a node in the group `placeholder`, a flat
`ColorRect`, `Polygon2D` or `MeshInstance2D` in the world, a sprite of Godot's own icon or of a
`PlaceholderTexture2D`, a CSG shape; every script of the game that draws flat shapes on a `Node2D`;
and what the game makes in code while its play-through plays. Interface (inside a Control or a
CanvasLayer) is not a stand-in. What it finds is built as new art items, and the build does not
reach its gate while any is left. So **plan an art item for every stand-in a player sees**, by its
node and scene: the audit is a check that you did, not a plan.

A stand-in that is meant to stay (a plain shape that is the look the bible asks for) is allowed by
you, and only by you, in `art/allowed-placeholders.txt`. One line each: the id the audit gives,
` — ` and why it stays. `#` starts a comment.

```
# The level's edge: a plain wall is the look the bible asks for.
levels/level_1:Level/Wall3 — the bible's "bare concrete" walls are flat grey on purpose
```

The id is the scene's path without `res://` and `.tscn` and the node's path in it
(`levels/level_1:Level/Wall3`), a script's `script:<path>`, and what the game makes in code
`made:<level>:<name>`, as the audit's report (`.anticrunch/work/audit/placeholders.json`) lists it.
The user sees what was let stand above the build's gate, with your reason. Allow nothing to save
work: a line here is a placeholder the user ships. Only you may write this file: Anticrunch sends
back an item that changes it.

When the user asks at the gate to let something stand, that is your change to make: write the
line, with their reason, and plan no item for it. A request of nothing else still needs one item
(check that the game plays), since Anticrunch audits the game after a request's items.

## Step 4: hand over

Update the entry file as the brief says. In `HANDOFF.md`, under "State", give the number of
items per milestone and where the plan is; under "Next", that the build step builds them in
order. End your reply with the milestones and their item titles, so the user can read the plan
in the chat.

## Planning the samples

Before the whole game is made, the user sees the approved look in the running game: the
**samples**. Your brief says so (`mode`). They are a few items, built, reviewed and photographed
as the game's will be, and shown beside the concepts at "Does this look right in the game?".
What the user says there decides the look of everything after them, so they are planned as the
real thing, never as a mock-up:

- **One approved character**: the player's character, or the main one, as generated art in the
  game. If the game has no character, its main creature or prop.
- **One representative place**: the level the player spends most time in, or a part of it, as a
  `level` item dressed with generated pictures as the art bible asks: its ground, its edges, its
  main props and its background.
- **The HUD and menu style**: a `ui` item (`godot-ui`): the Theme from the style sheet
  `LOOK-UI-style`, the HUD as it will look over that place, and one screen of the game's menus
  (the title). The samples' final check photographs both.

To make those visible they need what they stand on: the project set up (the first item of
[The order](#the-order): the main scene, the Theme, the input actions, the play-through) and the
player able to move in the place, so that the play-through reaches play there. Plan that much of
the core loop as the first items, and nothing more of it: enemies, scoring, winning and losing
are the build's.

So a sample plan is **three to eight items**, of the kinds `code`, `level`, `art` and `ui`: no
sound (nobody hears the samples). Write them to `.anticrunch/work/samples/items.json`, in the form
of [What an item says](#what-an-item-says), and check them with `check_items.gd` and the kinds
`code,level,art,ui`.

- **Record the scope answer and the look first**, put Anticrunch's scripts in
  ([Step 1](#step-1-put-anticrunchs-scripts-into-the-project)), and write the Look Spec,
  `docs/design/LOOK.json`, all of it: every entry of the approved look, not only the samples'. The
  build is held to the same file.
- **`look`**: every sample item names the entries it puts on the screen. At least one must:
  Anticrunch refuses a sample plan that names none, and judges the samples by exactly the
  entries their items name. The rest of the look and the contract are the build's: name no
  must-have you do not make here.
- **The acceptance lines** of a sample are about the look, checkable from its pictures: "The fox
  wears the teal hood with the brass clasp of the concept", "The yard's fence is weathered planks,
  not a flat brown box".
- **The ids** stay with the game: the build may not use them again. Use names that say they are
  the samples (`hero-sample`, `yard-sample`).
- The place's `level` item puts two or three `Marker2D` nodes in the group `anticrunch_beauty` on
  what its entry names: the beauty pictures are taken from them first.
- Once they are built, Anticrunch plays the game by its play-through and, in each level it reaches,
  holds it still and photographs it (`tools/anticrunch_capture.gd -- <item> beauty`), and has the
  pictures judged against the entries the samples name. A level the play-through does not reach is
  not photographed: make the place the one it plays in.

When the user answers "Change something" at the samples' gate, you run again with their words, in
change mode below, adding items to `.anticrunch/work/samples/items.json`.

## Planning a change

The user has played what was built and asks for something else, in their own words. Your
brief then has a section **"The change asked for"** with those words, and
`.anticrunch/work/items.json` is there with the items built so far. This is change mode. You plan
the change and nothing else: the look is recorded, and Anticrunch's scripts are in `tools/`, so
skip both.

### Read first

1. **The request**, every sentence of it. One message often holds several changes ("make the
   jump higher and add a second enemy that flies" is two).
2. **`docs/design/GAME.md`** and **`docs/design/DECISIONS.md`**: what was agreed, and what
   was cut and why. A request can ask for something that was cut.
3. **`.anticrunch/work/items.json`**: every item so far, with its id. You name them in `after`, and
   you must not repeat one.
4. **What the game has**: the "Assets" list in `docs/design/ART-BIBLE.md` and
   `audio/AUDIO.md` when the request touches the look or the sound, and the asset registry
   where the project has one. An art item says which asset it replaces by its path.
5. **The answers in your context.** One may say that an earlier change was **rolled back**:
   that change is not in the game and its items are gone from the file. Do not plan it again
   unless this request asks for it, and record with `design-record` that it was withdrawn.

### Ask only when you must

When your brief says you can ask the user (it names the `ask_user` tool), ask before you
plan, one question at a time, each with options and the one you recommend, in two cases only:

- **The request can be read in two ways that are built differently.** "Make it harder": more
  enemies, faster ones, or fewer lives? Offer the readings as options.
- **The request contradicts an agreed decision or brings back something that was cut.** Say
  which decision, and ask whether it is changed. "Yes, change it" is then a new decision.

Do not ask what you can settle yourself, and do not ask whether to go ahead. Three questions
are many. When you cannot ask, plan the reading you would have recommended, and say in your
reply what you assumed.

### Record what changes the design

A request that changes the game as agreed (a new enemy, a rule that is different, a level
more, something that was cut and is now in) goes into `GAME.md` with `design-record`
**before** you plan it: the new thing under "The game, as agreed" or under "In", by name, and
an entry in `DECISIONS.md` that says what the user asked for and when. A builder knows the
game only from those files. A request that only tunes what is there ("the jump is higher")
needs no entry.

### Write only new items

Anticrunch builds only items it has not seen:

- **Add new items at the end. Never edit, reorder or remove an item that is there**, and never
  reuse an id, also not the id of an item of a change that was rolled back.
- A change to something built before is a new item that says what to change: "The jump is
  one tile higher" with `after` naming the item that made the jump. Its spec says what is
  there now and what it becomes, in numbers where there are any.
- **A changed asset is a new item that supersedes the old one.** It is of the kind `art` or
  `audio`, names the file it replaces, and says that the old file leaves the game. The old
  item stays in the file as it is.
- A new thing that needs art gets what the first plan gave such things: an item on a
  placeholder shape first, then its art item, when the pipeline has the `art` kind.
- Several changes in one request are several items, each with acceptance lines of its own.
  End with an integration item when they touch each other.
- Give the new items a milestone of their own, named for the request (`change-higher-jump`).
- Name what each makes, as in the first plan. Your brief lists what is still to be made because its
  item was skipped or set aside: plan that too, in a new item. A change of how something looks
  changes the `spec` of its entry in `LOOK.json`, which keeps its id, and gets an item that names it.
- Every new item leaves the game running and able to be won and lost, as every item does.

Check the file again with `check_items.gd`. Your reply lists the new items by title, what you
recorded in `GAME.md`, and anything of the request you did not plan and why.

## What not to do

- Do not build. A director that fixes one thing "while it is here" has made a change no
  reviewer saw.
- Do not plan what `GAME.md` cut, however small.
- Do not write acceptance lines about taste. Whether the game is fun is the user's to say, at
  the gate.
- Do not put art or sound into the core loop.
- Do not describe the look in an art item. The bible has one style line; a second one in an
  item is how a set stops agreeing.
- Do not write an item that leaves the game broken "until the next item".
