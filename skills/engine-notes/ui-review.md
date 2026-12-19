# ui-review, in Godot

**The pictures.** A `ui` item's capture
(`"$GODOT_BIN" --path . --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- <item> ui`)
plays the game twice with its own play-through (`res://playthrough.gd`) and photographs each screen
the first time it is shown, the HUD over play too: at 1920 x 1080 into
`.anticrunch/work/<item>/ui-1080/screens/<state>.png`, and at 1280 x 720 into `ui-720/screens/`. The
states are `title`, `play` (the HUD), `pause`, `settings`, `fail` and `win`. A screen the play-through
does not reach has no picture: say so, and send back an item that made it without extending the
play-through.

**What was measured.** Beside each set:

- `flow.json`: the states in the order they came, and for each screen its Control, the Theme that
  styles it (`theme`: a path in the project, or empty for Godot's default), every text (`name`,
  `text`, the colour it is drawn in, its `size` in points, pixels x 3/4, its `box` in the window's
  pixels, and `overrides`: what of it is styled by hand), the sliders, boxes and choices of the
  settings screen and every audio bus's volume.
- `measure.json`: for each text its `contrast` against what is behind it in the picture, its height
  in pixels (`px`) and the least it may be (`least px`), and under `problems` what is wrong: a contrast
  under 4.5 to 1, a text too small, off the screen, over another, or not found in its colour. These
  are measured; take them as they are, and look at the picture for what they cannot say.

**The code.** The screens are Control scenes styled by the project's Theme (`godot-ui`). Text drawn
with `draw_string`, `draw_char` or `draw_multiline_string` in a `_draw`, a HUD that is not Controls
under a CanvasLayer, a screen that takes none of the project's Theme, or a text with a
`theme_override_*` colour, size or font is a `rework`, whatever the pictures look like: it cannot be
restyled with the rest, and the states check fails it.

**Run nothing.** The pictures and the measures were taken for you just before the review; taking
them again would change what you are judging. Read the files, and no file tool on the project.
