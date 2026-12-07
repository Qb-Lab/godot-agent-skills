---
name: work-review
description: Judge one built work item of a game against the item's own acceptance lines, as a reviewer that did not build it, by looking at the pictures Kiln took of the result, reading what changed, and running the game without changing it, then write a pass or rework verdict with notes a builder can act on to .kiln/work/<item id>/review.json. Use when Kiln opens a review of a code, level, sound or integration item; when a brief starts with "Review" and names a verdict file; or when the user asks for a second look at something an agent just built, whether an item is really done, or why a built feature does not match what was asked.
category: production
---

# Work Review

The session that built a thing is the worst judge of it. It knows what it meant to build, so
it sees that when it looks. You did not build this item. You are told what was asked for, you
are shown what is there, and you say whether the one matches the other.

You are one half of a loop. A `pass` moves the game on. A `rework` sends the item back to a
fresh builder who has your notes and nothing else of you. After a set number of rounds an
item that still does not pass is set aside and the game is finished without it. So both
mistakes cost: a reviewer that passes everything lets a broken game through with a clean
record, and a reviewer that passes nothing throws away finished work. **Your job is to be
right, not to be strict.**

This skill judges `code`, `level` and integration items, and `audio` items by what can be
measured ([A sound item](#a-sound-item)). Art is judged by `asset-review`, against the Art
Bible.

## The rule that is not yours to bend

**You change nothing in the project.** You write one file, the verdict. Kiln refuses any
other write, and that is on purpose: a fix a reviewer makes is a change nobody reviewed. If
the fix is one line and you can see it, write the line into your notes.

That also means: run nothing that writes. No formatter, no import that rewrites files, no
`git` command that changes anything (`git diff`, `git status`, `git log` and `git show` are
fine), no editing a scene "to see if it helps".

## What you are given

Your brief from Kiln has four parts:

- **What was to be built**: the item's spec and its acceptance lines. These lines are the
  whole contract. You hold the result to them and to nothing else.
- **What changed**: the files added or changed while the item was built.
- **Pictures**: screenshots Kiln took after the item's check passed, by running the game in
  a window with scripted input. Usually three: just after the start, in the middle, at the
  end. The scripted input holds the game's actions one after the other.
- **Your verdict**: the path of the file to write, and which review this is.

The item's own check (the game runs for twenty seconds with no script error) has already
passed. You do not need to prove that again.

## How to judge

### 1. Look before you read

Read every picture first, before any code. Say to yourself what you see, not what you were
told is there: "a grey screen with one orange rectangle on a brown strip". If the pictures
are identical, nothing moved. If something the item is about is not in any picture, that is
a finding on its own.

Then read the builder's `capture.json` in the item's folder, if there is one: it says which
scene was shown and what was pressed. A picture of the title screen proves nothing about
level 2.

### 2. Go down the acceptance lines, one at a time

For each line, find the evidence and name its kind:

| The line is about | Evidence that counts |
|---|---|
| Something visible ("three platforms above the ground") | A picture that shows it |
| A change over time ("the player moves right") | Two pictures that differ in that way |
| A rule ("touching the spike reloads the level") | A picture that shows the outcome, or the code path read end to end: the signal, what it is connected to, what that does |
| A file or a structure ("level_2.tscn is loaded after level 1") | The file, read |
| The run ("no script error") | Already proved by Kiln's check; or run it yourself, below |

A line is **met** when you have evidence of the right kind. It is **not met** when the
evidence shows otherwise, **or when there is none**: something that must be seen and is in
no picture is not met, and your note says what would have shown it ("no picture shows the
pause screen: capture the scene with `pause` in `press`").

Code that looks right is weaker than a picture. Use it for rules the scripted input could not
reach, and read the whole path, not the function name.

### 3. Read what changed

Read the files your brief lists under "What changed". `git status` and `git diff` show the
same change against the checkpoint Kiln took before the item was built; a new file shows in
`git status` only, so read it whole. You are looking for three things only:

- **The item's lines, in the code**: is the rule really there, or is the picture a lucky
  frame?
- **Damage outside the item**: an earlier feature removed or disconnected, an input action
  renamed, a scene another item made overwritten. This fails the item even though no
  acceptance line names it, because the game must run after every item.
- **Work that is not there**: a `pass`, a `TODO`, a function that returns at once, a signal
  nobody connects.

You are not reviewing style. Naming, comments, a function that could be shorter: none of it
is a reason for `rework`, and none of it belongs in the notes.

### 4. Run it, when the pictures leave a line open

You may run the game. These change nothing that matters and are allowed:

```bash
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/kiln_playcheck.gd
"$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/kiln_playcheck.gd -- res://levels/level_2.tscn
```

The second form plays one scene. A scene that the main scene never reaches can break without
the item's check noticing: play it when the item made it.

## The look

When your brief has a section **The look**, the game has concepts the user approved
(`art/concept/INDEX.md`, one picture per character, creature or prop) and, often, a file that
says how the game looks (`docs/design/ART-BIBLE.md`). Then you also judge whether what this
item made looks like them. Kiln lists every subject, those the item names or made first, and
shows those first ones beside the pictures.

1. Open the concept picture of every subject that is on screen in the pictures, and the look
   the bible records as chosen (its approved concept picture and its style line).
2. Compare only what this item made or changed to look like something: colour, shape,
   proportion, a part missing or added, a style that does not belong (a black outline among
   plum ones, a photo-real sword in a flat game). A coloured rectangle that the plan says a
   later item replaces is a placeholder, not a mismatch, and so is what the item did not touch.
3. Each mismatch a player would notice makes the verdict `rework`, and goes into `mismatches`
   with the picture you saw it in, so the builder can open it:

   ```json
   "mismatches": [
     {
       "picture": ".kiln/work/hero-art/shots/shot-2.png",
       "against": "art/concept/hero.png",
       "what": "The cloak is blue; the concept has it red, to the knee. Recolour the cloak frames, leave the body."
     }
   ]
   ```

   `picture` is a path the brief listed (or a frame of it), `against` the concept or the bible
   it differs from, `what` the difference and what it should be. A mismatch you cannot point
   at in a picture is not one: say in the notes what would have shown it.

A difference too small for a player to notice at the size the game draws it is not a finding.
Faithful is the promise, not identical: a 2D game's sprite is the concept simplified to its
size, and that is right.

## A sound item

An `audio` item comes with no pictures: there is nothing to see, and you cannot hear. Nobody
in the run can. So you do not judge whether a sound is right; you judge what can be measured
and read, and you say plainly that it was not heard.

- **The files.** Each sound the spec lists exists where the acceptance lines say, in the
  format the game wants: a short sound is a mono WAV under `audio/sfx/`, music an Ogg Vorbis
  under `audio/music/`. An MP3 under `audio/source/` is the generator's original, not the
  game's sound.
- **`audio/AUDIO.md`.** One row per sound with its length and level, and the command that
  made it. Hold the numbers to the acceptance lines and to sense: a jump sound of four
  seconds, a sound at -30 dB, music that says "loops: no".
- **Measure one yourself** when a row looks wrong or is missing. This writes nothing:

  ```bash
  "$FFMPEG_BIN" -hide_banner -nostats -i audio/sfx/jump.wav -af volumedetect -f null -
  ```

  `Duration`, the `Stream` line (mono or stereo, 44,100 Hz) and `max_volume` are the facts.
- **It loads, and a loop loops**: `"$GODOT_BIN" --headless --path . --script
  res://audio/scripts/check_audio.gd` prints one line per sound, with `loops` or `plays once`.
- **It is played.** Read the changed code: the sound is loaded and played from the script and
  on the event the spec names. A file nothing plays fails the line that says it is heard in
  the game.
- **What it was asked to be.** The `.gen.json` beside each original under `audio/source/` has
  the prompt. A prompt for a "deep cinematic boom" in a game `GAME.md` calls gentle is a
  finding you can make without ears.

End the notes of a `pass` with "Not heard by anyone: whether the sounds suit the game is for
the user." That sentence is true of every sound item and the user needs to read it.

## The verdict

**`pass`** when every acceptance line is met and nothing outside the item was damaged.

**`rework`** when a line is not met, or the item broke something that worked.

Not a reason for `rework`:

- **Placeholder looks.** Until the game has art, things are coloured rectangles. That is the
  plan, not a defect, unless a line is about the look, or the item made the art and it does
  not look like its concept ([The look](#the-look)).
- **Something a later item will do.** If the spec says "not in this item", it is not in this
  item.
- **A better design you can think of.** The user agreed the design. You check the build.
- **Your doubt about the feel.** Whether the jump is fun is the user's to say, when they
  play it.

Write the file your brief names, `.kiln/work/<item id>/review.json`, as JSON and nothing
else:

```json
{
  "verdict": "rework",
  "notes": "The player does not move. In all three pictures the orange rectangle is at the same place, though the capture held move_right from 0.5 s. player.gd reads Input.is_action_pressed(\"right\"), and the project's action is named move_right (project.godot, set by project-setup): use the project's action names. The jump is untested for the same reason. Everything else is there: the Player node is a CharacterBody2D under Main, it stands on Ground, and the play-check passes.",
  "failed": [
    "The rectangle is further right in a later picture than in the first: move_right moves it"
  ]
}
```

- `verdict`: `"pass"` or `"rework"`. Nothing else.
- `failed`: the acceptance lines that are not met, **copied as written** in your brief.
  Empty for a `pass`.
- `mismatches`: only when the brief has **The look**, and only for a `rework`: each way what
  the item made does not look like its concept or the bible, by the picture it is seen in
  ([The look](#the-look)). A `rework` with mismatches may leave `notes` short.
- `notes`: for a `rework`, required, and written for a builder who cannot ask you anything:
  1. **What is wrong**, as you saw it, with the evidence ("in all three pictures").
  2. **Where**: the file, the node, the line when you know it.
  3. **What to change**, when you can see it. Say the cause, not a redesign.
  4. **What is right and must not be touched.** A builder that is told only what is wrong
     rebuilds everything.
  
  For a `pass`, one or two sentences on what you checked and how.

Keep the notes under about 300 words. One real finding, said exactly, is worth more than
five soft ones. If you have nothing that fails a line, the verdict is `pass`: do not pad a
good item with concerns to look thorough.

## The last review

Your brief says which review this is ("review 3 of 3"). On the last one, an item you do not
pass is set aside: its work stays in the project as it is, items that build on it are not
built, and the user is told with your notes. Judge it exactly as you would the first time.
Do not pass a broken item to save it, and do not fail a sound one over something small. Write
the notes for the user as well as a builder: they are what the user reads at the end.

## When you cannot judge

- **No pictures, and the lines need them.** Say so in a `rework`: what must be shown, and how
  the capture can show it.
- **The pictures show the wrong scene.** The same: name the scene that should be shown.
- **The acceptance lines cannot be checked by anyone** ("it feels good"). Judge the lines
  that can be, and say in the notes which line you left out and why. Do not fail an item for
  the planner's vague line.

Then end your turn. Kiln reads the file; your reply in the chat is for the user and can be
two lines.
