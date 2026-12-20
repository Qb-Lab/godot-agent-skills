---
name: godot-ui
description: Build a Godot 4 game's screens and HUD as Control nodes styled by one Theme, never text drawn with draw_string - the title, pause, settings, lose and win screens and the HUD over play, their keys as input actions with a gamepad button each, the settings saved and loaded, the volume on an audio bus, and the play-through (res://playthrough.gd) that walks the states the states check holds the game to. Use when building an item of the `ui` kind in an Anticrunch pipeline, when a Godot game gets or changes a screen, a menu, a HUD, a pause or settings, when the states check or a ui review fails, and before drawing anything on screen in a Godot game.
category: engineering
---

# Godot UI

Every screen and the HUD of these games is made of **Control nodes** (Label, Button, Slider,
containers), in scenes, **styled by one Theme** of the project. Nobody is at the editor to style a
node by hand, and a screen styled node by node cannot be restyled at once or held to the style
sheet.

**Never draw text with `draw_string`** (or `draw_char`, `draw_multiline_string`) in a `_draw`. Drawn
text has no layout, does not scale with the window, cannot be read by the states check, and fails it
(`ui-draw-<script>`) and the ui review. A HUD made of anything but Controls under a CanvasLayer fails
it too (`hud-control`).

*Adapted from the skill `godot-ui-control` of awesome-gamedev-agent-skills (Apache-2.0), with the
rules of `game-ui-ux`, `input-systems`, `save-systems` and `godot-audio` of the same project, and
MODIFIED: see the pack's NOTICE.*

**Run on Godot 4.7.2.** The fixture of the states check (`tests/states/project/`) is made of exactly
this: five screens and a HUD styled by `res://ui/theme.tres`, played by its play-through at 1920 x
1080 and 1280 x 720, photographed and passed by `tools/anticrunch_states.gd`, and failed by it
without its pause screen, with a hint of too little contrast, with settings that are not saved, with
a volume slider no bus follows, with no gamepad buttons, with no Theme, with a text coloured by hand,
with its HUD drawn with `draw_string`, and with a key read by its name.

## The names the check knows

The check reads which screen is up by the **end of a shown Control's name**, or of its script's
`class_name`. Name them so, one each, or the states check finds the state missing:

| State | The name ends in | Example |
| --- | --- | --- |
| title | `TitleScreen` | `TitleScreen`, `class_name MoonTitleScreen` |
| pause | `PauseScreen` | `PauseScreen` |
| settings | `SettingsScreen` | `SettingsScreen` |
| fail (lose, game over) | `FailScreen` | `FailScreen` |
| win | `WinScreen` | `WinScreen` |
| the HUD over play | `Hud` | `Hud` |

"Play" is the game running with no screen shown, not paused, and a node in the group `player`.
"Retry" is play again after the lose screen. Show one screen at a time and hide the others
(`visible = false`): a hidden screen is no screen. When two are up, the settings count.

## A screen

One scene per screen, or all of them under one CanvasLayer of the main scene, each a full-rect
Control whose children are containers:

```ini
[node name="Screens" type="CanvasLayer" parent="."]
process_mode = 3
layer = 5

[node name="PauseScreen" type="Control" parent="Screens"]
visible = false
layout_mode = 3
anchors_preset = 15
anchor_right = 1.0
anchor_bottom = 1.0
grow_horizontal = 2
grow_vertical = 2
```

Inside it: a `ColorRect` dimming what is behind (`mouse_filter = 2`), a `CenterContainer`, a
`PanelContainer` (its panel from the Theme), a `VBoxContainer` with a heading `Label`, a hint and
the `Button`s. Make the scene with a script that builds the nodes and saves it with `ResourceSaver`,
or with a careful text edit checked by the scene check (`godot-scene-surgery`); never by guessing
`.tscn` lines.

- **Anchor top-level panels; let containers place their children** (`size_flags_*`), never a
  position in pixels: a position is right at one size only. `window/stretch/mode="canvas_items"`
  with `window/stretch/aspect="expand"` in `project.godot` scales the whole interface with the
  window, from the base size the first item set.
- **The HUD** is a Control named `Hud`, full rect, `mouse_filter = 2`, under a CanvasLayer, so the
  camera does not move it. Over the level, put its text on a panel: the scene behind it changes.
- **Pausing**: the pause screen sets `get_tree().paused = true`; its CanvasLayer (or whatever
  takes the keys of the screens) has `process_mode = 3` (always), and the level keeps the default,
  so that nothing of the game moves behind it.
- **Focus**: when a screen opens, its first button takes focus (`grab_focus.call_deferred()`); on
  the settings, the volume slider. Every button keeps `focus_mode = FOCUS_ALL`. Then Enter, the
  arrows and the gamepad's D-pad pass every screen without a mouse.

## Style: one Theme

The style is the Look Spec's: its `ui` entries and the style sheet `LOOK-UI-style` (fonts, sizes,
colours with what each sits on, spacing, panels, focus), which `game-ui-design` of game-agent-skills
writes and `engine-notes/game-ui-design.md` maps onto Godot. It becomes **one Theme**,
`res://ui/theme.tres`, set for the whole project in `project.godot`:

```ini
[gui]

theme/custom="res://ui/theme.tres"
```

- **Every font, size, colour and panel is in the Theme**: `default_font_size`, `Label/colors/font_color`,
  `Button/styles/normal`, `PanelContainer/styles/panel`. A text that differs (a title, a hint) takes a
  **type variation** of the Theme (`Title/base_type = &"Label"`, `Title/font_sizes/font_size = 56`, and
  `theme_type_variation = &"Title"` on the Label), never a `theme_override_*` on the node (any of them:
  a focus colour, an outline, a spacing) and never a `LabelSettings`, which draws in its own size,
  colour and font: the states check fails a text styled by hand (`<state>-<name>-override`, measured
  at the size and colour it is really drawn in), and a screen that takes none of the project's Theme
  (`<state>-theme`).
- **Text is at least 18 pixels high at 1920 x 1080**, and has a contrast of at least 4.5 to 1 against
  what is behind it; the check measures both in the pictures, at 1080 and at 720.
- **A button's focus colour** (`font_focus_color`) is what the check measures on the chosen button:
  hold it to the same contrast. The chosen line is marked by its frame or a sign and its colour, never
  the colour alone.
- **Keep 48 pixels from every edge** at 1080 for what the player must read.

## Keys: input actions, each with a gamepad button

Every key of every screen and of play is an input action in `project.godot`'s `[input]`, mapped to a
keyboard or mouse key **and** a gamepad button: `move_left` on A and the D-pad's left, `jump` on Space
and the bottom face button, `pause` on Escape and Start. The screens use Godot's own `ui_accept`,
`ui_cancel` and `ui_up/down/left/right`, which have both already.

```gdscript
func _unhandled_input(event: InputEvent) -> void:
	if settings.visible and event.is_action_pressed("ui_cancel"):
		close_settings()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("pause"):
		toggle_pause()
		get_viewport().set_input_as_handled()
```

### The input-binding audit

*Adapted from the skill `input-systems` of awesome-gamedev-agent-skills (Apache-2.0), and MODIFIED:
see the pack's NOTICE.* The states check lists the game's own actions (not the `ui_` ones) with their
keys, and finds:

- an action with no keyboard or mouse key, or with no gamepad button;
- a key on two of the game's actions: one key does one thing at a time;
- a pause screen opened by a key none of the game's actions maps, or by none (pause with `pause`,
  not with `ui_cancel` alone);
- no actions of the game's own at all;
- a key read by its name in the game's scripts (`Input.is_key_pressed`, `event.keycode == KEY_E`): a
  key read by its name cannot be changed or played with a gamepad. `res://tools/`, `res://addons/` and
  the play-through are not the game's and are not read.

Name actions by what they do (`jump`, `pause`), never by their key.

## Settings that are kept, and heard

*Adapted from the skills `save-systems` and `godot-audio` of awesome-gamedev-agent-skills
(Apache-2.0), and MODIFIED: see the pack's NOTICE.* The settings screen sets the volume at least,
with a Slider (`HSlider`) whose name has `Volume` in it, from 0 to 1. Moving it sets an audio bus,
and saves; the game loads it when it starts:

```gdscript
const SETTINGS := "user://settings.cfg"

func _ready() -> void:
	var saved := ConfigFile.new()
	if saved.load(SETTINGS) == OK:
		volume_slider.set_value_no_signal(float(saved.get_value("audio", "volume", 1.0)))
	apply_volume(volume_slider.value)
	volume_slider.value_changed.connect(_on_volume_changed)

func _on_volume_changed(value: float) -> void:
	apply_volume(value)
	var saved := ConfigFile.new()
	saved.load(SETTINGS)              # keep the other settings
	saved.set_value("audio", "volume", value)
	saved.save(SETTINGS)

func apply_volume(value: float) -> void:
	var bus := AudioServer.get_bus_index(&"Master")
	AudioServer.set_bus_mute(bus, value <= 0.0)    # linear_to_db(0) is -inf: mute instead
	if value > 0.0:
		AudioServer.set_bus_volume_linear(bus, value)
```

- `user://` is the game's own folder for the player: never write settings into `res://`.
- A file that cannot be read starts from the defaults, never a crash; a later version that adds a
  setting reads an older file and fills in the default (`get_value`'s third argument).
- The slider shows the loaded value when the screen opens.
- A bus named in code or a scene must be in the bus layout (`engine-notes/sound-design.md` has its
  check); a name that is not falls back to Master without a word.

The states check plays the game twice. The first time it starts with none of the game's saved files
(it puts `user://` aside, and back afterwards), and the play-through changes the volume; the second
time the settings screen must show what the first left (`settings-kept`), and moving the slider must
have moved a bus's volume (`settings-volume-bus`): nobody can listen, but the bus can be read.

## The play-through walks the states

The states check, the beauty pictures of the final look check and a `ui` item's capture all play the
game by **its play-through**, `res://playthrough.gd`. The first item writes it, and every item that
adds a screen or changes what reaches one extends it. It is a script whose `step(run)` is called
every frame, after the check has looked at the screen:

```gdscript
extends RefCounted
## The game's play-through: title, play, pause, settings and back, a round lost, tried again, won.

func step(run) -> void:
	if run.stage_frame > 600:
		run.fail("stage %d did not end in 600 frames, at %s" % [run.stage, run.state()])
		return
	match run.stage:
		0:  # The title: Enter on Play.
			if run.stage_frame == 20: run.tap("ui_accept")
			if run.state() == "play": run.next("Play started the round")
		1:  # Escape pauses.
			if run.stage_frame == 20: run.tap("pause")
			if run.state() == "pause": run.next("Escape paused")
		2:  # Down to Settings, Enter.
			if run.stage_frame == 10: run.tap("ui_down")
			if run.stage_frame == 20: run.tap("ui_accept")
			if run.state() == "settings": run.next("the settings opened")
		3:  # The volume down twice, then back.
			if run.stage_frame in [10, 20]: run.tap("ui_left")
			if run.stage_frame == 40: run.tap("ui_cancel")
			if run.stage_frame > 40 and run.state() == "pause": run.next("back on the pause screen")
		4:  # Escape again resumes.
			if run.stage_frame == 20: run.tap("pause")
			if run.state() == "play": run.next("the round goes on")
		5:  # Lost: nobody presses anything, or the play-through walks into the hazard.
			if run.state() == "fail": run.next("the round was lost")
		6:  # Enter tries again.
			if run.stage_frame == 20: run.tap("ui_accept")
			if run.state() == "play": run.next("a new round")
		7:  # Won.
			# ... the game's own actions, tapped or held, until the round is won
			if run.state() == "win": run.finish("title, play, pause, settings, fail, retry and win")
```

What `run` gives: `tap(action)` presses an action by its first keyboard or mouse key, as a player
would, and lets go two frames later; `hold(action)` and `release(action)`; `state()`, the state the
check counted last (`title`, `play`, `pause`, `settings`, `fail`, `win`, or `""`); `screen(state)`,
the Control of a screen that is up; `find(name)`, a node by its name; `stage`, `stage_frame` and
`frame`; `next(why)`, `finish(why)` and `fail(why)`. Press keys; do not call the game's functions:
the play-through proves that a player can get there.

- Each screen stays up at least half a second: the check counts a state after three frames and
  photographs it then; a screen gone by the next frame is a finding.
- A screen the contract left out (the newest revision Anticrunch kept in `.anticrunch/contract/`, else
  `docs/design/CONTRACT.json`, `states`) is not asked for: leave its stage out.
- A game without a play-through is pressed blindly (Enter, then its actions) for thirty seconds, and
  the check says so (`playthrough-missing`); one that does not `finish` fails as `playthrough-1080`.
- For the beauty pictures, a level puts two or three Marker2D or Camera2D nodes on what its look entry
  names, in the group `anticrunch_beauty`; the player's view and views around the player come after.

## Prove it

1. The item's two checks: the scene check, then the play-check.
2. `"$GODOT_BIN" --path . --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- <item> ui`:
   the screens at 1920 x 1080 and 1280 x 720, in `.anticrunch/work/<item>/ui-1080/screens/` and
   `ui-720/screens/`, with `measure.json` beside each: every text's contrast, height and place, and
   what is wrong with them. Look at the pictures.
3. `"$GODOT_BIN" --headless --path . --script res://tools/anticrunch_states.gd`: the whole check, as the
   final check runs it. It opens a window of its own twice; its report is
   `.anticrunch/work/final/states.json`.

## Do not

- Do not draw text with `draw_string`, and do not make the HUD of anything but Controls.
- Do not style a text by hand (`theme_override_*`, `LabelSettings`, BBCode `[font_size]` or `[color]`, `push_font_size` and the like in code): add to the Theme or a type variation of it.
- Do not read keys by their names; do not use the mouse pointer to pass a screen.
- Do not leave the game running behind the pause screen.
- Do not name a node to pass the check: the reviewer and the final look check judge the pictures.
- Do not change `res://tools/`: Anticrunch's checks are copied there and protected.
