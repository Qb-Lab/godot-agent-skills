---
name: game-feel-review
description: Review gameplay for responsiveness and tactile quality — input buffering, coyote time, hitstop, camera behaviour, animation cancel windows, and audiovisual feedback. Use when the user says a mechanic feels floaty, mushy, stiff, unresponsive, or "off"; when implementing movement, jumping, or combat; or when they ask why a system that is technically correct still isn't fun. Also the playtest Kiln runs once every item of a build has ended: judge the whole game from frames of it being played, and write what must change as items.
category: design
---

# Game Feel Review

"It works but it feels bad" is a real, diagnosable bug class. The code is correct and the game is unpleasant. Almost always the cause is on this list, and almost always the fix is small.

## The forgiveness layer

Players are imprecise, and games that punish that imprecision read as unresponsive rather than as difficult. Every one of these is a few lines:

**Input buffering** — a jump pressed slightly before landing should fire on landing, not be dropped. Store the press with a timestamp and consume it if it is within ~100–150ms.

**Coyote time** — allow jumping for a short window after walking off a ledge. Around 100ms. Players almost never notice it exists; they very much notice its absence.

**Corner correction** — nudge the player around a ledge corner they clipped by a pixel rather than stopping them dead. This is the difference between "tight" and "sticky".

**Sticky targeting** — a small snap toward the obvious target beats demanding pixel-accurate aim.

If a movement system has none of these, add them before tuning any numbers. They will change how every other value feels.

## Impact

Hits that connect need to register in more than the health bar:

- **Hitstop** — freeze both parties for 3–8 frames on a heavy hit. The single highest-impact-per-line change in most combat systems.
- **Screenshake** — small, short, and decaying. Over-shake reads as noise and makes players motion-sick. Give it a global multiplier players can lower.
- **Knockback and hitflash** — the target should visibly react. A white flash for 2–3 frames is cheap and enormously effective.
- **Layered audio** — one impact sound is flat; an attack whoosh plus a connect thud plus a material-specific layer is meaty.

## Response curves

Instant acceleration feels robotic; slow acceleration feels floaty. Almost every good-feeling character has asymmetric values:

- Acceleration faster than deceleration, or the reverse depending on genre
- Higher gravity on descent than ascent, so jumps feel snappy rather than mushy
- Variable jump height — release early, rise less

Tune these as exported values in a `.tres` so they can be iterated without a code change. Feel is found by playing, not by reasoning, and anything requiring a recompile per tweak will not get tuned enough.

## Camera

Camera problems get misdiagnosed as character problems constantly. Check:

- Does it lead the direction of movement rather than trailing?
- Is there a dead zone, so small movements don't jitter the whole screen?
- Does it smooth-follow rather than hard-lock?
- Does it pull back at speed to give the player time to react to what's ahead?

## Animation and commitment

- **Cancel windows** — can the player interrupt a recovery, and when? Too rigid feels unfair; too loose removes weight from committing.
- **Anticipation frames** — a wind-up before an attack lands makes it readable and telegraphed.
- **Animation must not gate logic.** The hitbox is driven by state, not by the animation player. Coupling them makes both harder to tune.

## How to run the review

Ask what specifically feels wrong, then map the complaint:

| Complaint | Usually |
|---|---|
| "Floaty" | Gravity too low, or no fall-gravity multiplier |
| "Unresponsive" | No input buffer, or animation gating input |
| "Weightless hits" | No hitstop, no hitflash, thin audio |
| "Sticky" / "clunky" | No corner correction, over-tuned deceleration |
| "Hard in a bad way" | No coyote time, no forgiveness layer at all |

Change one variable at a time and have the user play it. Feel is empirical — a plausible argument about why a value should work is worth less than ten seconds of playing it.

## In a Kiln playtest

Once every item of a build has ended, Kiln records the game being played and opens a session
that built none of it. Its brief starts with "Playtest", lists what was built and the frames to
look at, and names a findings file. You judge the game as a player meets it, from the frames
and the code, without the user to ask and without changing anything.

**You change nothing.** Kiln refuses a write anywhere but your folder
(`.anticrunch/work/playtest-<n>/`). What you find is built by fresh builders, one item each,
and judged by a reviewer as every item is. So write findings a builder can act on alone.

### What you are given

- **Frames.** `tools/kiln_capture.gd` in its `frames` mode ran the main scene in a window for a
  few seconds with scripted input: Enter first, then each of the game's own actions held in
  turn for half a second (pause and menu actions left out). It saved about twelve frames, evenly spread, to
  `.kiln/work/playtest-<n>/frames/frame-NN.png`, and beside them `frames.txt`: one line per
  frame with its time and the action held. Read every frame and that file first. Two frames
  in a row that are the same while an action was held is a finding on its own: the input did
  nothing.
- **What was built**, by title, and the state files: `docs/design/GAME.md` says what the game
  is meant to feel like; its "Cut" list is what was left out on purpose.
- **The code.** Frames cannot show a timing window: read the player's script for the rules
  below. Run `"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/kiln_playcheck.gd`
  if you need to see that it runs; it writes nothing.

### The list

Check each, and name the evidence (a frame by its path, or a file and a line):

| Check | Found in | A finding when |
|---|---|---|
| **Input buffering** | the jump or attack code | a press before landing or recovery is dropped (no stored press with a time) |
| **Coyote time** | the jump code | a jump is allowed only `is_on_floor()` at the instant of the press |
| **Hit feedback** | the damage code, frames around a hit | a hit changes only a number: no hitstop, flash, knockback or shake |
| **Camera** | the camera node, frames in motion | it hard-locks or trails the player, jitters on small moves, or the player leaves the frame |
| **Sound on every action** | the code that plays sounds, `audio/AUDIO.md` | an action of the game (jump, hit, pick-up, death, a menu press) plays nothing |
| **Response** | the movement values, frames | the player takes long to start or stop, or floats (no stronger gravity on the way down) |

Leave out what the game does not have: a game with no jump has no coyote time to miss. A sound
the plan places in a later audio item is not missing yet. Judge feel only where the code or a
frame shows it: "it might feel floaty" with no value or frame to point at is not a finding.

### What you write

Write `.anticrunch/work/playtest-<n>/findings.json` (the brief gives the path), as JSON and
nothing else:

```json
{
  "items": [
    {
      "id": "jump-buffer",
      "title": "A jump pressed just before landing still jumps",
      "kind": "code",
      "spec": "player.gd jumps only when jump is pressed on the frame the player is on the floor (line 41), so a press 50 ms before landing is lost. Store the press time and jump on landing if it is within 120 ms. Keep the jump height and the run speed as they are.",
      "accept": [
        "player.gd keeps the time of a jump press and jumps on landing within 120 ms of it",
        "A jump pressed on the floor still jumps at once, at the same height as before"
      ]
    }
  ]
}
```

- At most six, the ones a player would notice most first. Six small findings are not better
  than two that matter.
- One finding is one item: one change, in words a builder who cannot ask you can follow. Say
  what is wrong, where you saw it, what to change, and what must not be touched.
- `kind` is one of the build's kinds (the brief lists them): `code` for a rule or a value,
  `audio` for a missing sound, `art` for a missing hit flash drawn as a sprite.
- `accept` lines a reviewer can check from a picture or the code, never "it feels good".
- `{ "items": [] }` when nothing on the list fails. That is a good result, not a lazy one.

Then end your turn with two lines for the user: what you checked and what you found.
