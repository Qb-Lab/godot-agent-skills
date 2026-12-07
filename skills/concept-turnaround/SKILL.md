---
name: concept-turnaround
description: Make a turnaround sheet — front, side and back views of one character, creature or prop in a neutral pose and flat light — from its approved concept picture, and record it on the subject's line of art/concept/INDEX.md. Use when a subject's concept is approved and it will be modelled in 3D, animated from several angles, or drawn facing more than one way; when the user asks for "a turnaround", "model sheet", "front side and back", or "views of the character"; or before asking for a 3D model of a subject.
category: production
---

# Concept turnaround

A concept picture shows a subject once, from one angle. Everything made of it later (a sprite
facing the other way, a 3D model, an animation) has to guess what the picture does not show,
and every guess drifts. A **turnaround sheet** settles those guesses once: the same subject,
front, side and back, in a neutral pose and flat light, made **from the approved concept** so
it is the same design. A 3D model made from three views agrees with the concept far better
than one made from the concept alone.

## Before you start

- **The concept is approved.** It is on a line of `art/concept/INDEX.md` (see *The concept
  index* below), and the user chose it or approved it. Never make a turnaround of a picture
  the user has not approved: a sheet of the wrong design is worse than none, because
  everything after it agrees with it.
- **The subject needs it.** A 2D game seen only from the side needs no back view. Make one
  for a subject that will be a 3D model, that turns to face the camera, or whose back is seen.
- **The session can generate.** It has Anticrunch's `generate_image` tool. Without it, say so
  and write the prompt below into `art/concept/<name>-turnaround.PROMPT.md` for a later run.

## Make the sheet

One picture, three views side by side: the views agree with each other because they are made
together, which three separate pictures do not.

Call `generate_image` with:

| Field | Value |
|---|---|
| `subject` | the subject's name on its index line: its concept is passed as the reference |
| `path` | `art/concept/<name>-turnaround.png` |
| `size` | `wide` |
| `transparent` | `true` |
| `quality` | `high`: this picture is copied by everything made later |
| `prompt` | the prompt below, then the subject's description, then the game's style line |

The prompt, word for word (two-audiences phase 2 measures it on fal; keep it until its
write-up says otherwise):

> A turnaround sheet of exactly this subject, the same design, proportions, colours and details
> as the reference picture. Three views side by side in one row, left to right: the front view
> facing the viewer; the side view, turned so the subject faces the right edge of the picture
> and its left side faces the viewer; the back view. Neutral pose, flat even light,
> orthographic, every view the same height and on the same baseline, wide empty gaps between
> the views, no labels, no text, transparent background.

Then `The subject:` and the description from its index line (or the character line of
`docs/design/ART-BIBLE.md`), then the style line the bible keeps under *Visual direction*.

## Look at it

Open the picture and compare it with the concept, view by view. Make it once more when:

- a view is missing, there are more than three, or two touch (the gaps are what lets it be cut);
- the design changed: another colour, a part added or lost, other proportions;
- the pose is not neutral (an action pose hides the silhouette), or a view is cut off.

A sheet that is merely less pretty than the concept is kept: it is a reference, not art. Two
tries; if the second also fails, keep the better one, say what is wrong with it in the reply,
and do not record it as the turnaround.

## Cut it, when single views are needed

A 3D model service takes the sheet's views one by one. Cut them by where the pixels are, with
the art tool of `asset-builder` (`tools/kiln_art.gd`, copied into the project by the plan step):

```bash
"$GODOT_BIN" --headless --path . --script res://tools/kiln_art.gd -- parts art/concept/<name>-turnaround.png art/concept/<name>-views names=front,left,back rows=3 scale=1
```

Fewer than three drawings found means two views touch: make the sheet again rather than
cutting it by hand. Godot must not import these pictures: `art/concept/` has a `.gdignore`
(create the empty file if it is not there).

## Record it

On the subject's line of `art/concept/INDEX.md`, add `Turnaround: ` and the sheet's path in
backticks, before "Made from it". Anticrunch reads it from there when a 3D model of the
subject is asked for (`generate_model` with `subject`): it looks for the views cut beside the
sheet, `art/concept/<name>-views/front.png`, `left.png` and `back.png`, so cut them with the
names above. A sheet that is not cut gives a model made from the concept alone.

## The concept index

`art/concept/INDEX.md` lists every subject that has an approved concept, one line each, so
that every picture made of a subject later is given its concept as a reference (Anticrunch's
`generate_image` takes `subject` and adds it). The format is read by Anticrunch, so keep it:

```markdown
# Concepts

- **Fox knight**: `art/concept/fox-knight.png`. The player: a small fox in a teal cloak. Turnaround: `art/concept/fox-knight-turnaround.png`. Made from it: `assets/player/parts/head.png`, `assets/player/parts/torso.png`
- **Thorn beetle**: `art/concept/thorn-beetle.png`. The first enemy. Made from it: `assets/enemies/beetle.png`
```

A list item; the name, then `:`; the concept's path in backticks; what it is; optionally
`Turnaround:` and its path; then `Made from it:` and the paths of what was made with it.
`art-direction` writes a line when a concept is approved; whoever makes an asset of a subject
adds the asset under "Made from it".
