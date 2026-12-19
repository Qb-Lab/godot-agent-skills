# game-ui-design, in Godot

*Adapted from the skills `game-ui-ux` and `godot-ui-control` of awesome-gamedev-agent-skills
(Apache-2.0), and MODIFIED: see the pack's NOTICE.*

**What the style sheet becomes.** Every screen and the HUD is made of Control nodes styled by one
Theme, `res://ui/theme.tres`, set for the project (`gui/theme/custom`) (`godot-ui`): never text drawn
with `draw_string`, and no node styled by hand. Write the style sheet so that a builder can type it
into the Theme:

- **Font**: Godot's own (its default font), unless the game has a font file of its own an item adds;
  this pack makes no font, so name the default and carry the look with sizes, colours and panels.
- **Sizes** in pixels at the project's base size (1280 x 720 is usual), as the Theme's `font_size`
  takes them; the window scales them (`canvas_items`), so a size of 24 at 1280 x 720 is 36 pixels
  high at 1920 x 1080. The least for anything read in play is 12 at 720 (18 at 1080); the check fails
  less. A size that differs is a type variation (`Title`, `Hint`), never a node's own.
- **Colours** as sRGB hex, each with what it sits on: `#F2E8D5 on the panel #1E2A38 (12.0 : 1)`.
  `Color("#F2E8D5")` takes them as written. Give the buttons' focus colour too: it is what the chosen
  button is drawn in.
- **Panels**: a `StyleBoxFlat` (`bg_color`, corners, content margins) for `PanelContainer/styles/panel`
  and the buttons' states; a picture panel is a `StyleBoxTexture` of a picture an art item made.
- **Spacing**: one grid step (8 pixels is usual) and its multiples for margins and the containers'
  `separation`; the margin from the edges, 32 pixels at 1280 x 720 at least.
- **Where things sit**: by anchors and containers, never by pixels: "the HUD's time top left, the
  lives top right, the prompt bottom middle".
- **The chosen line of a menu**: its frame or a sign (`> Resume`) and its colour, never the colour
  alone.
- **Keys**: every screen is passed with keys (Enter confirms, Escape goes back, the arrows choose),
  each also on a gamepad button. Say them in the sheet: the play-through and the states check use
  them.

**The screens the check knows** are Controls whose names (or `class_name`) end in `TitleScreen`,
`PauseScreen`, `SettingsScreen`, `FailScreen`, `WinScreen`, and `Hud` for the HUD over play. Keep the
entries of the Look Spec in those words, so that each entry names the screen an item builds.

**The mock at the look gate.** Each concept the look step has made shows the HUD over the moment of
play in that direction's style: there is no separate picture of a menu. The menus follow the sheet;
the title screen is built and photographed with the samples, before the rest of the game, and shown
at "Does this look right in the game?".
