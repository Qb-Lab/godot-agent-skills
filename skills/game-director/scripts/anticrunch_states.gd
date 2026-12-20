extends SceneTree
## Anticrunch's states check of a Godot game: its screens in their order, what each shows, the
## keys it maps and whether its settings are kept. Copied into the game project as
## tools/anticrunch_states.gd by the game-director skill; Anticrunch runs it as a final check of
## the build (polished-mvp phase 14b), and tools/anticrunch_capture.gd uses its watch for the
## screens of a beauty or ui capture.
##
##   "$GODOT_BIN" --headless --path . --script res://tools/anticrunch_states.gd
##       Plays the game twice in a window of its own, at 1920 x 1080 and started again at
##       1280 x 720, with the game's saved files (user://) put aside for both and put back after.
##       Then it judges the two runs and writes .anticrunch/work/final/states.json, in the form of
##       an audit's report. Exits with 0 when it found nothing, 10 when it found something, 2 when
##       the runs cannot be judged.
##   "$GODOT_BIN" --path . --resolution 1920x1080 --script res://tools/anticrunch_states.gd -- run <folder>
##       One run: plays the game with its play-through and writes <folder>/flow.json and
##       <folder>/screens/<state>.png. It needs a window: with --headless Godot draws nothing.
##   "$GODOT_BIN" --headless --path . --script res://tools/anticrunch_states.gd -- measure <folder> [...]
##       Measures the screens of one run each: writes measure.json beside its flow.json, with each
##       text's contrast, size and place, for the ui reviewer. Exits with 0, or 2.
##
## How a run knows the states. A screen is a Control that is shown and whose node name or
## class_name ends in TitleScreen, PauseScreen, SettingsScreen, FailScreen or WinScreen (settings
## first when two are up); the HUD is one that ends in Hud. Play is no screen up, the game not
## paused, and a node in the group "player". A state counts after three frames; it is photographed
## and read the frame it counts, and again when it comes back if it was gone the frame after.
##
## What drives the game is its play-through, res://playthrough.gd, which the game's own items
## write and extend (the godot-ui skill): a script whose step(run) is called every frame with
## the run below, which taps the game's actions by their keys and moves on by stages, as Unreal's
## play-check does. A game without one is pressed blindly for thirty seconds, and told so.
##
## What is held, and the finding of each (its subject is what one item fixes). These are the rules
## of unreal-agent-skills' states.py, the judge of Unreal's states check, written again here
## because a Godot user may have no Python (the reason of polished-mvp phase 14a); the ids, the
## numbers and the words are the same, and tests/states/run.sh holds the two to it:
##   - every state a run counted: photographed and read the frame it counted, still shown the
##     frame after, its picture written; the same states in both runs;
##   - the states the contract asks for (the newest revision kept in .anticrunch/contract/, else
##     docs/design/CONTRACT.json, `states`; all seven without one), each shown, in the order of a
##     game: the title first; play after it, with a HUD made of Controls; a pause screen during
##     play, with the game paused behind it; the settings opened from the pause screen or the title
##     and left back to it; a lose screen after play; play again after it (retry); a win screen
##     after play, after the retry when there is one;
##   - each screen and the HUD over play, at both sizes: photographed; every text inside the
##     picture, at least 18 pixels high at 1080 (12 at 720), drawn against what is behind it at a
##     contrast of at least 4.5 to 1, and not over another text (the measures of the game-ui-ux
##     skill of awesome-gamedev-agent-skills, Apache-2.0, MODIFIED: see NOTICE);
##   - Godot's own: each screen and the HUD styled by a Theme of the project, on it, a parent or
##     the project (gui/theme/custom), and no text of theirs coloured, sized or given a font by
##     hand (theme_override_*); no text drawn with draw_string in the game's scripts (adapted from
##     the godot-ui-control skill of the same project, MODIFIED: see NOTICE);
##   - the keys (adapted from input-systems, the same way): the game's own input actions; every
##     action a keyboard or mouse key and a gamepad button; no key on two actions; the pause screen
##     opened by a key an action maps; no key read by its name in the game's scripts;
##   - the settings (save-systems, the same way): a volume slider (a Slider whose name has Volume
##     in it); changed in the first run; moving an audio bus's volume with it (godot-audio, the
##     same way); and shown again, as the first run left them, when the game is started again.

const GAME_STATES := ["title", "play", "pause", "settings", "fail", "retry", "win"]
const SCREENS := ["title", "pause", "settings", "fail", "win"]
## The ends of a screen's name, in the order one is taken when two are up: settings first.
const ENDINGS := [["settingsscreen", "settings"], ["pausescreen", "pause"], ["failscreen", "fail"],
		["winscreen", "win"], ["titlescreen", "title"]]
const RUNS := [["1080", 1920, 1080], ["720", 1280, 720]]
const PLAYTHROUGH := "res://playthrough.gd"
const FINAL := "res://.anticrunch/work/final"

## The least contrast of a text against what is behind it (WCAG 2 and Xbox Accessibility Guideline
## 102), the least height of its letters at 1080 (Xbox Accessibility Guideline 101, for a PC
## game), and how much two texts may overlap: a quarter of the smaller.
const MIN_CONTRAST := 4.5
const MIN_PX_1080 := 18.0
const MOST_OVERLAP := 0.25
## A slider or a box is the same when it moved by less than this.
const SAME_VALUE := 0.01
## A pixel is the text's own when it is within this of the text's colour, and what is behind it
## when it is farther than that from it.
const TEXT_NEAR := 60.0
const BACK_FAR := 80.0
const FINDINGS := 10
const FAILED := 2

## Frames a state must be shown before it counts.
const COUNT_FRAMES := 3
## Game seconds a run may take, and real seconds after which a run is stopped.
const RUN_SECONDS := 120.0
const REAL_LIMIT_SECONDS := 240.0
## Without a play-through: Enter for a moment, then the game's own actions, for this long.
const BLIND_SECONDS := 30.0
const STEP_SECONDS := 0.4

const RAW_KEYS := "\\b(is_key_pressed|is_physical_key_pressed|is_key_label_pressed)\\s*\\(|\\b(physical_keycode|keycode|key_label)\\s*(?:==|!=)|\\bmatch\\s+[\\w.]*?\\b(physical_keycode|keycode|key_label)\\s*:"
## What styles a RichTextLabel's text by hand in code, as theme_override_* does on a node: a push_*
## call, or BBCode with a size, a colour, a font or an outline added with append_text or parse_bbcode.
const PUSHED_STYLE := "\\b(push_font_size|push_color|push_font|push_outline_size|push_outline_color)\\s*\\("
const APPENDED_STYLE := "\\b(append_text|parse_bbcode)\\s*\\([^\\n]*\\[(font_size|color|font|outline_size|outline_color)\\b"
const CANVAS_TEXT := "\\b(draw_string|draw_string_outline|draw_multiline_string|draw_multiline_string_outline|draw_char|draw_char_outline)\\s*\\("


# ---- the watch: what a run saw ------------------------------------------------------------------


## Watches the game each frame: which state is up, its picture and what it shows, the settings as
## they were opened and left, and the keys the game maps. capture.gd uses it too.
class Watch extends RefCounted:
	var tree: SceneTree
	## Where pictures go: <folder>/screens/<state>.png. Empty: no pictures, nothing read.
	var folder := ""
	var flow: Array = []
	var screens := {}
	var settings: Array = []
	var input := {}
	var hud := ""
	## The state counted last, the one being counted, and the frames it has been up.
	var shown := ""
	var _seen := ""
	var _frames := 0
	var _check_held := ""
	## The key the play-through pressed last, by its name ("Escape"), for the key that opened the
	## pause screen.
	var last_key := ""
	## The size every picture must have (none asked: Vector2i.ZERO), and the first other size a
	## picture had: a game that changes its window after the first frame is not judged as this size.
	var wanted := Vector2i.ZERO
	var drawn := Vector2i.ZERO

	func _init(on: SceneTree, into: String) -> void:
		tree = on
		folder = into

	## Call once a frame, before the game's input for the frame is sent.
	func frame() -> void:
		var state := current()
		if _check_held != "":
			if state != _check_held and screens.has(_check_held):
				screens[_check_held]["held"] = false
			_check_held = ""
		if state == _seen:
			_frames += 1
		else:
			_seen = state
			_frames = 1
		if state == "settings" and shown == "settings" and not settings.is_empty():
			settings[-1]["exit"] = values(screen_node("settings"))
		if state != "" and _frames == COUNT_FRAMES and state != shown:
			_count(state)

	func _count(state: String) -> void:
		shown = state
		var node := screen_node(state)
		var entry := {"state": state, "paused": tree.paused, "hud": hud_node() != null, "key": last_key}
		flow.append(entry)
		if state == "play":
			var on := hud_node()
			if on != null and hud == "":
				hud = str(on.name)
			if input.is_empty():
				input = {"play": keys()}
		if state == "settings":
			var now := values(node)
			settings.append({"entry": now, "exit": now})
		var known: Dictionary = screens.get(state, {})
		if folder != "" and (known.is_empty() or known.get("held", true) == false):
			var read := describe(state, node if state != "play" else hud_node())
			# Play with no HUD is still photographed; hud-control says what is missing.
			read["held"] = true
			read["picture"] = picture(state)
			screens[state] = read
			_check_held = state

	## The state shown now: a screen, play, or "" for nothing countable.
	func current() -> String:
		var found := ""
		var rank := ENDINGS.size()
		for node in tree.root.find_children("*", "Control", true, false):
			var control := node as Control
			if not control.is_visible_in_tree():
				continue
			var name := ended(control)
			for index in ENDINGS.size():
				if name.ends_with(ENDINGS[index][0]) and index < rank:
					rank = index
					found = ENDINGS[index][1]
		if found != "":
			return found
		if tree.paused:
			return ""
		return "play" if tree.get_first_node_in_group("player") != null else ""

	func screen_node(state: String) -> Control:
		for node in tree.root.find_children("*", "Control", true, false):
			var control := node as Control
			if control.is_visible_in_tree():
				for ending in ENDINGS:
					if ending[1] == state and ended(control).ends_with(ending[0]):
						return control
		return null

	func hud_node() -> Control:
		for node in tree.root.find_children("*", "Control", true, false):
			var control := node as Control
			if control.is_visible_in_tree() and ended(control).ends_with("hud"):
				return control
		return null

	## The node's name, or its class_name when it has one that says more, in small letters
	## without underscores: "Pause_Screen" and "PauseScreen" end alike.
	static func ended(control: Control) -> String:
		var name := str(control.name)
		var script := control.get_script() as Script
		if script != null and script.get_global_name() != &"":
			var global := str(script.get_global_name())
			for ending in ENDINGS:
				if global.to_lower().replace("_", "").ends_with(ending[0]):
					name = global
			if global.to_lower().replace("_", "").ends_with("hud"):
				name = global
		return name.to_lower().replace("_", "")

	func picture(state: String) -> bool:
		var texture := tree.root.get_texture()
		var image := texture.get_image() if texture else null
		if image == null or image.is_empty():
			printerr("STATES: no picture of %s: the window gave none (no display, or --headless)" % state)
			return false
		if wanted != Vector2i.ZERO and image.get_size() != wanted and drawn == Vector2i.ZERO:
			drawn = image.get_size()
			printerr("STATES: the picture of %s is %d x %d, not %d x %d" % [state, drawn.x, drawn.y, wanted.x, wanted.y])
		DirAccess.make_dir_recursive_absolute(folder.path_join("screens"))
		var file := folder.path_join("screens").path_join(state + ".png")
		if image.save_png(file) != OK:
			printerr("STATES: %s could not be written" % file)
			return false
		return true

	## What a screen shows: its texts with colour, size and box in the window's pixels, its Theme,
	## and how much one of its pixels is on the screen.
	func describe(state: String, node: Control) -> Dictionary:
		if node == null:
			return {}
		var to_window := tree.root.get_final_transform()
		var texts: Array = []
		var scale := 1.0
		for control in [node] + node.find_children("*", "Control", true, false):
			var c := control as Control
			if not c.is_visible_in_tree():
				continue
			var text := text_of(c)
			if text.strip_edges() == "":
				continue
			var xform := to_window * c.get_global_transform_with_canvas()
			var rect := xform * Rect2(Vector2.ZERO, c.size)
			scale = absf(xform.get_scale().y)
			var color := c.get_theme_color(colour_name(c))
			var tint := Color.WHITE
			var up: Node = c
			while up is CanvasItem:
				tint *= (up as CanvasItem).modulate
				up = up.get_parent()
			color = color * tint * c.self_modulate
			var px := float(c.get_theme_font_size("normal_font_size" if c is RichTextLabel else "font_size"))
			var overrides := hand_styled(c)
			# A LabelSettings draws the text in its own size, colour and font, whatever the Theme says.
			if c is Label and (c as Label).label_settings != null:
				var settings := (c as Label).label_settings
				px = float(settings.font_size)
				color = settings.font_color * tint * c.self_modulate
			# BBCode draws in the sizes its tags give: the smallest is what is measured.
			if c is RichTextLabel and (c as RichTextLabel).bbcode_enabled:
				for found in RegEx.create_from_string("\\[font_size=(\\d+)").search_all((c as RichTextLabel).text):
					px = minf(px, float(found.get_string(1)))
			# Whatever styles it, a text drawn in a box shorter than its size is no taller than the box.
			if scale > 0.0 and rect.size.y > 0.0:
				px = minf(px, rect.size.y / scale)
			# A RichTextLabel's smallest line is what is measured, however tall its box, and whatever
			# styled it (BBCode in its text or added from code, push_font_size): each line's height in
			# the layout, wrapped lines each their own.
			if c is RichTextLabel and (c as RichTextLabel).get_content_height() > 0:
				px = minf(px, smallest_line(c as RichTextLabel))
			texts.append({
				"name": str(c.name), "text": text.substr(0, 200),
				"color": [roundi(color.r * 255), roundi(color.g * 255), roundi(color.b * 255)],
				# In points, as Unreal's Slate gives them (pixels x 3/4), so that one rule reads both.
				"size": px * 0.75,
				"box": [snappedf(rect.position.x, 0.1), snappedf(rect.position.y, 0.1), snappedf(rect.size.x, 0.1), snappedf(rect.size.y, 0.1)],
				"overrides": overrides,
			})
		return {"held": true, "scale": scale, "theme": theme_of(node), "texts": texts, "of": str(node.name)}

	## The height of a RichTextLabel's lowest line, from its layout: the distance from each line's
	## top to the next one's, the last one's to the end of the content.
	static func smallest_line(rich: RichTextLabel) -> float:
		var lines := rich.get_line_count()
		var content := float(rich.get_content_height())
		if lines <= 1:
			return content
		var least := content
		for line in lines:
			var top := rich.get_line_offset(line)
			var below := rich.get_line_offset(line + 1) if line + 1 < lines else content
			if below > top:
				least = minf(least, below - top)
		return least

	## What of a text control is styled by hand, not by the Theme: every theme_override_* it has,
	## and a LabelSettings.
	static func hand_styled(c: Control) -> Array:
		var found: Array = []
		for property in c.get_property_list():
			var name := str(property["name"])
			if not name.begins_with("theme_override_"):
				continue
			var parts := name.trim_prefix("theme_override_").split("/")
			if parts.size() != 2:
				continue
			var item := StringName(parts[1])
			var set := false
			match parts[0]:
				"colors": set = c.has_theme_color_override(item)
				"constants": set = c.has_theme_constant_override(item)
				"font_sizes": set = c.has_theme_font_size_override(item)
				"fonts": set = c.has_theme_font_override(item)
				"icons": set = c.has_theme_icon_override(item)
				"styles": set = c.has_theme_stylebox_override(item)
			if set and not parts[1] in found:
				found.append(parts[1])
		if c is Label and (c as Label).label_settings != null:
			found.append("label_settings")
		if c is RichTextLabel and (c as RichTextLabel).bbcode_enabled:
			for tag in RegEx.create_from_string("\\[(font_size|color|font|outline_size|outline_color)\\b").search_all((c as RichTextLabel).text):
				var name := "bbcode %s" % tag.get_string(1)
				if not name in found:
					found.append(name)
		return found

	## The colour a control draws its text in now: a button's follows its state, as Godot draws it.
	static func colour_name(c: Control) -> String:
		if c is RichTextLabel:
			return "default_color"
		if c is BaseButton:
			var button := c as BaseButton
			if button.disabled:
				return "font_disabled_color"
			if button.button_pressed and button.toggle_mode:
				return "font_pressed_color"
			if c.has_focus():
				return "font_focus_color"
			if button.is_hovered():
				return "font_hover_color"
		return "font_color"

	static func text_of(c: Control) -> String:
		if c is RichTextLabel:
			return (c as RichTextLabel).get_parsed_text()
		if c is Label or c is Button or c is LineEdit:
			return str(c.get("text"))
		return ""

	## The Theme that styles a control: its own, a parent's, or the project's. "" for Godot's default.
	static func theme_of(node: Control) -> String:
		var up: Node = node
		while up != null:
			if up is Control and (up as Control).theme != null:
				var path := (up as Control).theme.resource_path
				return path if path != "" else "made in code by %s" % up.name
			if up is Window and (up as Window).theme != null:
				return (up as Window).theme.resource_path
			up = up.get_parent()
		return str(ProjectSettings.get_setting("gui/theme/custom", ""))

	## The settings a screen shows: its sliders, boxes and choices, and every audio bus's volume.
	static func values(node: Control) -> Dictionary:
		var found: Array = []
		if node != null:
			for control in node.find_children("*", "Control", true, false):
				var c := control as Control
				if not c.is_visible_in_tree():
					continue
				if c is Slider or c is SpinBox:
					found.append({"name": str(c.name), "kind": "slider", "value": snappedf((c as Range).value, 0.0001)})
				elif c is OptionButton:
					found.append({"name": str(c.name), "kind": "choice", "value": (c as OptionButton).selected})
				elif c is BaseButton and (c as BaseButton).toggle_mode:
					found.append({"name": str(c.name), "kind": "box", "value": (c as BaseButton).button_pressed})
		var buses := {}
		for bus in AudioServer.bus_count:
			var linear := 0.0 if AudioServer.is_bus_mute(bus) else AudioServer.get_bus_volume_linear(bus)
			buses[AudioServer.get_bus_name(bus)] = snappedf(linear, 0.0001)
		return {"values": found, "buses": buses}

	## The game's own input actions with their keys, as the game maps them.
	static func keys() -> Dictionary:
		var mappings: Array = []
		var actions := InputMap.get_actions()
		actions.sort()
		for action in actions:
			if str(action).begins_with("ui_"):
				continue
			for event in InputMap.action_get_events(action):
				var key := key_name(event)
				if key != "":
					mappings.append({"action": str(action), "key": key,
							"gamepad": event is InputEventJoypadButton or event is InputEventJoypadMotion})
		return {"actions": not mappings.is_empty(), "mappings": mappings}

	static func key_name(event: InputEvent) -> String:
		if event is InputEventKey:
			var key := event as InputEventKey
			var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
			return OS.get_keycode_string(code) if code != KEY_NONE else ""
		if event is InputEventMouseButton:
			return "Mouse %d" % (event as InputEventMouseButton).button_index
		if event is InputEventJoypadButton:
			return "Joypad Button %d" % (event as InputEventJoypadButton).button_index
		if event is InputEventJoypadMotion:
			var motion := event as InputEventJoypadMotion
			return "Joypad Axis %d%s" % [motion.axis, "+" if motion.axis_value >= 0 else "-"]
		return ""

	func to_json() -> Dictionary:
		return {"version": 1, "flow": flow, "screens": screens, "settings": settings, "input": input, "hud": hud}


# ---- the run: what the play-through is given -------------------------------------------------


## What res://playthrough.gd's step(run) is given each frame. Tap the game's actions, read the
## state, and move on by stages; end with finish() or fail().
class Run extends RefCounted:
	var tree: SceneTree
	var watch: Watch
	## The stage the play-through is at, and the frames since it began; frames since the start.
	var stage := 0
	var stage_frame := 0
	var frame := 0
	var verdict := ""
	var _taps := {}

	func _init(on: SceneTree, watching: Watch) -> void:
		tree = on
		watch = watching

	## Presses an action by its first keyboard or mouse key, as a player would, and lets go two
	## frames later. An action with no such key is sent as the action itself.
	func tap(action: String) -> void:
		watch.last_key = _send(action, true)
		_taps[action] = 2

	func hold(action: String) -> void:
		watch.last_key = _send(action, true)

	func release(action: String) -> void:
		_send(action, false)

	## The state counted now: title, play, pause, settings, fail, win, or "" before the first.
	func state() -> String:
		return watch.shown

	## The control of a screen that is up, or null.
	func screen(state_name: String) -> Control:
		return watch.screen_node(state_name)

	## The first node of that name anywhere in the game, or null.
	func find(node_name: String) -> Node:
		return tree.root.find_child(node_name, true, false)

	func next(why: String) -> void:
		print("STATES stage %d done after %d frames: %s" % [stage, stage_frame, why])
		stage += 1
		stage_frame = 0

	func finish(why: String) -> void:
		if verdict == "":
			verdict = "ok: " + why

	func fail(why: String) -> void:
		if verdict == "":
			verdict = "failed: " + why

	func _advance() -> void:
		for action in _taps.keys():
			_taps[action] -= 1
			if _taps[action] <= 0:
				_taps.erase(action)
				_send(action, false)

	## Sends the action's first keyboard or mouse key; returns its name, or "" when the action has
	## none and was sent as itself.
	func _send(action: String, pressed: bool) -> String:
		if not InputMap.has_action(action):
			push_warning("STATES: the play-through pressed %s, which is no action of the game" % action)
			return ""
		for event in InputMap.action_get_events(action):
			if event is InputEventKey or event is InputEventMouseButton:
				var copy := event.duplicate() as InputEvent
				if copy is InputEventKey:
					(copy as InputEventKey).pressed = pressed
				else:
					(copy as InputEventMouseButton).pressed = pressed
				Input.parse_input_event(copy)
				return Watch.key_name(event)
		var sent := InputEventAction.new()
		sent.action = action
		sent.pressed = pressed
		Input.parse_input_event(sent)
		return ""


## Counts the script errors of a run. A warning is not an error.
class Errors extends Logger:
	var found: PackedStringArray = []
	var _lock := Mutex.new()

	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type != ERROR_TYPE_SCRIPT and error_type != ERROR_TYPE_SHADER:
			return
		_lock.lock()
		if found.size() < 20:
			found.append("%s:%d in %s: %s" % [file, line, function, rationale if rationale != "" else code])
		_lock.unlock()


## Plays the game from its main scene with its play-through, watched; used by a run of this script
## and by capture.gd. Call frame() each frame until it returns true.
class Playing extends RefCounted:
	var tree: SceneTree
	var watch: Watch
	var run: Run
	var through: Object = null
	var blind := false
	var errors := Errors.new()
	var played := 0.0
	var _actions: Array[StringName] = []
	var _step := -1
	var _held: StringName = &""
	var started := 0

	func _init(on: SceneTree, into: String) -> void:
		tree = on
		watch = Watch.new(on, into)
		run = Run.new(on, watch)

	## Starts the main scene and the play-through. Returns why it cannot, or "".
	func start() -> String:
		OS.add_logger(errors)
		var path := str(ProjectSettings.get_setting("application/run/main_scene", ""))
		if path == "":
			return "the project has no main scene (application/run/main_scene in project.godot)"
		var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
		if packed == null:
			return "%s does not load" % path
		if ResourceLoader.exists(PLAYTHROUGH):
			var script := load(PLAYTHROUGH) as GDScript
			if script == null or not script.can_instantiate():
				return "%s does not compile" % PLAYTHROUGH
			through = script.new()
			if not through.has_method("step"):
				return "%s has no step(run)" % PLAYTHROUGH
		else:
			blind = true
			for action in InputMap.get_actions():
				if not str(action).begins_with("ui_") and not _leaves_play(str(action)):
					_actions.append(action)
			_actions.sort()
		var scene := packed.instantiate()
		tree.root.add_child(scene)
		tree.current_scene = scene
		started = Time.get_ticks_msec()
		return ""

	## One frame: watch, then press. True once the run is over (run.verdict says how).
	func frame(delta: float) -> bool:
		played += delta
		run.frame += 1
		run.stage_frame += 1
		watch.frame()
		if errors.found.size() > 0:
			run.fail("%d script error(s): %s" % [errors.found.size(), errors.found[0]])
		elif blind:
			_blind()
		else:
			through.call("step", run)
		run._advance()
		if run.verdict == "" and played >= RUN_SECONDS:
			run.fail("the play-through had not ended after %d s of play, at stage %d" % [int(RUN_SECONDS), run.stage])
		if run.verdict == "" and (Time.get_ticks_msec() - started) / 1000.0 > REAL_LIMIT_SECONDS:
			run.fail("only %.0f s of play passed in %d real seconds: the game hangs" % [played, int(REAL_LIMIT_SECONDS)])
		return run.verdict != ""

	func _blind() -> void:
		var step := int(played / STEP_SECONDS)
		if played >= BLIND_SECONDS:
			if _held != &"":
				run.release(_held)
			run.finish("no play-through: Enter, then the game's actions in turn, for %d s" % int(BLIND_SECONDS))
			return
		if step == _step:
			return
		_step = step
		if _held != &"":
			run.release(_held)
		_held = &"ui_accept" if step < 2 or _actions.is_empty() else _actions[(step - 2) % _actions.size()]
		run.hold(_held)

	static func _leaves_play(action: String) -> bool:
		for word in ["pause", "menu", "quit", "back", "cancel", "escape"]:
			if word in action.to_lower():
				return true
		return false


# ---- the modes ---------------------------------------------------------------------------------

var _playing: Playing = null
var _out := ""
var _size := Vector2i.ZERO
var _done := false


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() >= 2 and args[0] == "run":
		var wanted := Vector2i(int(args[2]), int(args[3])) if args.size() >= 4 else Vector2i.ZERO
		return _start_run(args[1], wanted)
	if args.size() >= 2 and args[0] == "measure":
		var folders := args.slice(1)
		return _end(measure(folders))
	if args.size() == 2 and args[0] == "judge":
		return _end(judge_only(args[1]))
	if args.size() > 0:
		print("STATES: anticrunch_states.gd, or -- run <folder>, -- measure <folder> [...], or -- judge <project folder>")
		return _end(FAILED)
	_end(check())


func _start_run(folder: String, wanted: Vector2i) -> void:
	if DisplayServer.get_name() == "headless":
		printerr("STATES FAILED: a run was started with --headless, which draws nothing")
		return _end(FAILED)
	_out = folder
	DirAccess.make_dir_recursive_absolute(folder.path_join("screens"))
	for file in DirAccess.get_files_at(folder.path_join("screens")):
		DirAccess.remove_absolute(folder.path_join("screens").path_join(file))
	DirAccess.remove_absolute(folder.path_join("flow.json"))
	_playing = Playing.new(self, folder)
	_playing.watch.wanted = wanted
	var why := _playing.start()
	if why != "":
		_playing.run.fail(why)
		_write_run()
		return _end(1)
	print("STATES run into %s, %s" % [folder, "blind: no play-through" if _playing.blind else "with %s" % PLAYTHROUGH])


func _process(delta: float) -> bool:
	if _done:
		return true
	if _playing == null:
		return false
	if _size == Vector2i.ZERO:
		# The picture's own size: the texture's says more on a screen scaled for high DPI.
		var texture := root.get_texture()
		var image := texture.get_image() if texture else null
		_size = image.get_size() if image else Vector2i(-1, -1)
	if _playing.frame(delta):
		_write_run()
		print("STATES run ended: %s" % _playing.run.verdict)
		return _end(0)
	return false


func _write_run() -> void:
	var body := _playing.watch.to_json()
	# A picture at another size than the run's: the run is said to be drawn at that size, which the
	# judge and the ui capture refuse (exit 2, "drawn at").
	var size := _playing.watch.drawn if _playing.watch.drawn != Vector2i.ZERO else _size
	body["size"] = [size.x, size.y]
	body["verdict"] = _playing.run.verdict
	body["playthrough"] = not _playing.blind
	var out := FileAccess.open(_out.path_join("flow.json"), FileAccess.WRITE)
	if out == null:
		printerr("STATES: %s could not be written" % _out.path_join("flow.json"))
		return
	out.store_string(JSON.stringify(body, "  ") + "\n")
	out.close()


func _end(code: int) -> bool:
	_done = true
	quit(code)
	return true


# ---- the check: two runs, then the judge --------------------------------------------------------


class Unjudged extends RefCounted:
	var why := ""

	func _init(reason: String) -> void:
		why = reason


## Judges the two runs already in <project>/.anticrunch/work/final/states/ without playing anything:
## the judge alone, for its tests (tests/states/judge.sh).
func judge_only(project: String) -> int:
	var wanted: Variant = required_states(project)
	if wanted is Unjudged:
		print("STATES: the states could not be judged: %s" % wanted.why)
		return FAILED
	return judge(project, wanted)


func check() -> int:
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var wanted: Variant = required_states(project)
	if wanted is Unjudged:
		print("STATES: the states could not be judged: %s" % wanted.why)
		return FAILED
	var aside: Variant = put_aside()
	if aside is Unjudged:
		print("STATES: the states could not be judged: %s" % aside.why)
		return FAILED
	var ran := ""
	for one in RUNS:
		var folder := ProjectSettings.globalize_path(FINAL).path_join("states").path_join(one[0])
		ran = spawn_run(folder, one[1], one[2])
		if ran != "":
			break
	put_back()
	if ran != "":
		print("STATES: the states could not be judged: %s" % ran)
		return FAILED
	return judge(project, wanted)


## Plays one run in a Godot of its own, in a window of that size. Returns why it failed, or "".
static func spawn_run(folder: String, width: int, height: int) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var args := ["--path", ProjectSettings.globalize_path("res://"), "--resolution", "%dx%d" % [width, height],
			"--fixed-fps", "60", "--script", "res://tools/anticrunch_states.gd", "--", "run", folder, str(width), str(height)]
	var pid := OS.create_process(OS.get_executable_path(), args)
	if pid <= 0:
		return "Godot could not be started again for the run at %d x %d" % [width, height]
	var since := Time.get_ticks_msec()
	while OS.is_process_running(pid):
		if (Time.get_ticks_msec() - since) / 1000.0 > REAL_LIMIT_SECONDS + 30.0:
			OS.kill(pid)
			return "the run at %d x %d did not end within %d s and was stopped" % [width, height, int(REAL_LIMIT_SECONDS + 30.0)]
		OS.delay_msec(200)
	if not FileAccess.file_exists(folder.path_join("flow.json")):
		return "the run at %d x %d wrote no flow.json: it could not start (see its output above)" % [width, height]
	return ""


## Why a run's pictures cannot be judged as width x height, or "": the size its flow.json says.
static func drawn_at(folder: String, width: int, height: int) -> String:
	var flow: Variant = read_run(folder)
	if flow is Unjudged:
		return flow.why
	var size: Array = flow.get("size", [])
	if size.size() != 2 or int(size[0]) != width or int(size[1]) != height:
		return "the run at %d x %d was drawn at %s" % [width, height, size]
	return ""


## The game's saved files (user://) go aside for the runs, so that both start as a new player's
## would and the player's own are never changed. Leftovers of a check that crashed are put back
## first, and what that check's runs left is kept beside them, not deleted. Godot's own logs
## (user://logs) stay, as every running Godot keeps its log there open.
static func put_aside() -> Variant:
	var user := OS.get_user_data_dir()
	var aside := user + ".states-aside"
	if DirAccess.dir_exists_absolute(aside):
		var crashed := user + ".states-crashed"
		_remove_tree(crashed)
		var kept := _move_all(user, crashed)
		if kept != "":
			return Unjudged.new("an earlier check left the game's saved files in %s, and %s is in the way" % [aside, kept])
		var back := _move_all(aside, user)
		if back != "":
			return Unjudged.new("an earlier check left the game's saved files in %s, and %s could not be put back" % [aside, back])
		DirAccess.remove_absolute(aside)
		print("STATES: put back the saved files an earlier check had put aside; what its runs left is in %s" % crashed)
	var moved := _move_all(user, aside)
	if moved != "":
		_move_all(aside, user)
		DirAccess.remove_absolute(aside)
		return Unjudged.new("the game's saved file %s could not be put aside" % moved)
	return null


static func put_back() -> void:
	var user := OS.get_user_data_dir()
	var aside := user + ".states-aside"
	if DirAccess.dir_exists_absolute(user):
		for dir in DirAccess.get_directories_at(user):
			if dir != "logs":
				_remove_tree(user.path_join(dir))
		for file in DirAccess.get_files_at(user):
			DirAccess.remove_absolute(user.path_join(file))
	var left := _move_all(aside, user)
	if left != "":
		printerr("STATES: the game's saved files are still in %s (%s): move them back to %s" % [aside, left, user])
	else:
		DirAccess.remove_absolute(aside)


## Moves everything in one folder but logs/ into another. Returns the first entry that could not
## be moved, or "".
static func _move_all(from: String, into: String) -> String:
	if not DirAccess.dir_exists_absolute(from):
		return ""
	DirAccess.make_dir_recursive_absolute(into)
	for name in Array(DirAccess.get_directories_at(from)) + Array(DirAccess.get_files_at(from)):
		if name == "logs":
			continue
		if DirAccess.rename_absolute(from.path_join(name), into.path_join(name)) != OK:
			return from.path_join(name)
	return ""


static func _remove_tree(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for dir in DirAccess.get_directories_at(path):
		_remove_tree(path.path_join(dir))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)


## The contract the check holds the game to, as a path in the project: the newest revision
## Anticrunch kept, else docs/design/CONTRACT.json, else "".
static func contract_file(project: String) -> String:
	var kept := project.path_join(".anticrunch/contract")
	var best := -1
	if DirAccess.dir_exists_absolute(kept):
		var pattern := RegEx.create_from_string("^rev-(\\d+)\\.json$")
		for name in DirAccess.get_files_at(kept):
			var found := pattern.search(name)
			if found:
				best = maxi(best, int(found.get_string(1)))
	if best >= 0:
		return ".anticrunch/contract/rev-%d.json" % best
	if FileAccess.file_exists(project.path_join("docs/design/CONTRACT.json")):
		return "docs/design/CONTRACT.json"
	return ""


## The states the contract asks for, in the order of a game, and why; all seven without a contract.
static func required_states(project: String) -> Variant:
	var relative := contract_file(project)
	if relative == "":
		return [GAME_STATES.duplicate(), "no contract: every state is asked for"]
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(project.path_join(relative)))
	var states: Variant = parsed.get("states") if parsed is Dictionary else null
	if not states is Array:
		return Unjudged.new("cannot read the states of %s: it has no list `states`" % relative)
	for state in states:
		if not state in GAME_STATES:
			return Unjudged.new("cannot read the states of %s: `states` is not a list of %s" % [relative, ", ".join(GAME_STATES)])
	var wanted: Array = []
	for state in GAME_STATES:
		if state in states:
			wanted.append(state)
	return [wanted, "the states of %s" % relative]


# ---- the judge ---------------------------------------------------------------------------------


class Report extends RefCounted:
	var findings: Array = []
	var ids := {}

	func add(id: String, where: String, what: String, why: String, subject: String) -> void:
		if ids.has(id):
			return
		ids[id] = true
		findings.append({"id": id, "where": where, "what": what, "why": why, "subject": subject})


static func subject_of(state: String) -> String:
	return "HUD" if state == "play" else "STATE-%s" % state


static func read_run(folder: String) -> Variant:
	var path := folder.path_join("flow.json")
	if not FileAccess.file_exists(path):
		return Unjudged.new("the run wrote no %s" % path)
	var flow: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not flow is Dictionary or flow.get("version") != 1.0 or not flow.get("flow") is Array:
		return Unjudged.new("%s is not a states flow" % path)
	return flow


func judge(project: String, wanted_why: Array) -> int:
	var wanted: Array = wanted_why[0]
	var final := project.path_join(".anticrunch/work/final")
	var report := Report.new()
	var runs: Array = []
	for one in RUNS:
		var folder := final.path_join("states").path_join(one[0])
		var flow: Variant = read_run(folder)
		if flow is Unjudged:
			print("STATES: the states could not be judged: %s" % flow.why)
			return FAILED
		var size: Array = flow.get("size", [])
		if size.size() != 2 or int(size[0]) != one[1] or int(size[1]) != one[2]:
			print("STATES: the states could not be judged: the run at %d x %d was drawn at %s" % [one[1], one[2], size])
			return FAILED
		runs.append([one[0], one[1], one[2], folder, flow])
	var first: Dictionary = runs[0][4]
	var second: Dictionary = runs[1][4]
	var sources := game_sources(project)
	judge_playthrough(report, runs)
	var seen := judge_flow(report, first, wanted)
	judge_sizes(report, first, second)
	judge_keys(report, first, seen, sources)
	judge_settings(report, first, second, wanted)
	judge_canvas(report, sources)
	judge_theme(report, first)
	for run in runs:
		var label := "%d x %d" % [run[1], run[2]]
		for finding in evidence_findings(run[4], run[3], label, run[2]):
			report.add(finding[0], finding[1], finding[2], finding[3], finding[4])
		var measured := text_findings(run[4], run[3], label, run[2])
		for finding in measured[0]:
			report.add(finding[0], finding[1], finding[2], finding[3], finding[4])
	var body := {"version": 1, "findings": report.findings, "allowed": []}
	var out := FileAccess.open(final.path_join("states.json"), FileAccess.WRITE)
	if out == null:
		print("STATES: the states could not be judged: %s could not be written" % final.path_join("states.json"))
		return FAILED
	out.store_string(JSON.stringify(body, "  ") + "\n")
	out.close()
	var order: PackedStringArray = []
	for entry in seen:
		order.append(entry["state"])
	print("STATES: asked for %s (%s); seen %s" % [", ".join(wanted), wanted_why[1], " > ".join(order) if order.size() > 0 else "nothing"])
	for finding in report.findings:
		print("STATES: %s: %s, in %s" % [finding["subject"], finding["what"], finding["where"]])
	print("STATES: %d findings. The report is .anticrunch/work/final/states.json" % report.findings.size())
	return FINDINGS if report.findings.size() > 0 else 0


## A run whose play-through did not end well, or that had none, is said: what it reached is still
## judged, and the item that answers it writes or mends res://playthrough.gd.
static func judge_playthrough(report: Report, runs: Array) -> void:
	for run in runs:
		var flow: Dictionary = run[4]
		var verdict := str(flow.get("verdict", ""))
		if not flow.get("playthrough", false):
			report.add("playthrough-missing", PLAYTHROUGH, "the game has no play-through, so the check pressed Enter and its actions blindly",
					"the game's play-through goes title, play, pause, settings, fail, retry and win (godot-ui)", "play-through")
		elif not verdict.begins_with("ok"):
			report.add("playthrough-%s" % run[0], "the run at %d x %d" % [run[1], run[2]], "the play-through did not pass: %s" % verdict.substr(0, 300),
					"the play-through ends with run.finish() once it has been through every state the game has", "play-through")


static func judge_flow(report: Report, flow: Dictionary, wanted: Array) -> Array:
	var seen: Array = []
	for entry in flow.get("flow", []):
		if entry is Dictionary and str(entry.get("state", "")) != "":
			seen.append(entry)
	var states: Array = []
	for entry in seen:
		states.append(str(entry["state"]))
	var where := "the states flow at 1920 x 1080"
	var order := " > ".join(PackedStringArray(states)) if states.size() > 0 else "nothing"
	var after := func(state: String, start: int) -> int:
		for index in range(start, states.size()):
			if states[index] == state:
				return index
		return -1
	var missing := func(state: String, what: String) -> void:
		report.add("state-%s" % state, where, what, "the contract asks for it; the game went %s" % order, subject_of(state))
	if "title" in wanted:
		if not "title" in states:
			missing.call("title", "no title screen was shown")
		elif states[0] != "title":
			report.add("state-title-first", where, "the title screen was not the first thing shown",
					"a game opens on its title; it went %s" % order, "STATE-title")
	var start: int = states.find("title") if ("title" in states and "title" in wanted) else 0
	var first_play: int = after.call("play", start)
	if "play" in wanted and first_play < 0:
		missing.call("play", "the game was never played after the title")
	if first_play >= 0:
		for entry in seen:
			if entry["state"] == "play" and not entry.get("hud", false):
				report.add("hud-control", where, "play showed no HUD: no Control whose name ends in Hud was shown",
						"text and pictures over play are Control nodes under a CanvasLayer (godot-ui), never drawn with draw_string", "HUD")
				break
	if "pause" in wanted:
		var pause: int = after.call("pause", first_play) if first_play >= 0 else -1
		if pause < 0:
			missing.call("pause", "no pause screen was shown during play")
		elif not seen[pause].get("paused", false):
			report.add("state-pause-paused", where, "the game ran on behind the pause screen",
					"a pause screen stops the game: nothing moves, no clock runs", "STATE-pause")
	if "settings" in wanted:
		var visits: Array = []
		for index in states.size():
			if states[index] == "settings":
				visits.append(index)
		if visits.is_empty():
			missing.call("settings", "no settings screen was shown")
		else:
			var index: int = visits[0]
			var came: String = states[index - 1] if index > 0 else "nothing"
			var went: String = states[index + 1] if index + 1 < states.size() else "the end"
			if not came in ["pause", "title"]:
				report.add("state-settings-from", where, "the settings screen was opened from %s" % came,
						"it is opened from the pause screen or the title", "STATE-settings")
			elif went != came:
				report.add("state-settings-back", where, "leaving the settings screen went to %s, not back to the %s screen" % [went, came],
						"Back on a screen goes back to the one it came from", "STATE-settings")
	var fail := -1
	if "fail" in wanted:
		fail = after.call("fail", first_play) if first_play >= 0 else -1
		if fail < 0:
			missing.call("fail", "no lose screen was shown after play")
	var again := -1
	if "retry" in wanted:
		var lost: int = fail if fail >= 0 else states.find("fail")
		again = after.call("play", lost + 1) if lost >= 0 else -1
		if again < 0:
			missing.call("retry", "the game was not played again after the lose screen")
	if "win" in wanted:
		var since: int = again if again >= 0 else first_play
		if since < 0 or after.call("win", since) < 0:
			missing.call("win", "no win screen was shown after play%s" % (" again after the lose screen" if again >= 0 else ""))
	return seen


## The input-binding audit, adapted from awesome-gamedev-agent-skills (input-systems), Apache-2.0,
## MODIFIED: see NOTICE. The game's own actions, as InputMap has them.
static func judge_keys(report: Report, flow: Dictionary, seen: Array, sources: Dictionary) -> void:
	var subject := "input bindings"
	var moments: Dictionary = flow.get("input", {}) if flow.get("input") is Dictionary else {}
	var play: Variant = moments.get("play")
	var played := false
	for entry in seen:
		if entry["state"] == "play":
			played = true
	if played and not play is Dictionary:
		report.add("input-unread", "the keys mapped in play", "the game was played and its keys were never read",
				"the check reads the keys the frame play counts; a run without them cannot be audited", subject)
	if play is Dictionary and (not play.get("actions", false) or (play.get("mappings", []) as Array).is_empty()):
		report.add("input-actions", "the keys mapped in play", "the game maps no keys to input actions of its own",
				"every action is an input action in project.godot with its keys, so that a key can be listed and changed", subject)
	for moment in moments:
		var keys: Variant = moments[moment]
		if not keys is Dictionary:
			continue
		var actions := {}
		for one in keys.get("mappings", []):
			if not actions.has(one.get("action", "")):
				actions[one.get("action", "")] = []
			actions[one.get("action", "")].append(one)
		var where := "the keys mapped in play"
		var names := actions.keys()
		names.sort()
		for action in names:
			var lines: Array = actions[action]
			if not lines.any(func(line): return not line.get("gamepad", false)):
				report.add("input-%s-keyboard" % action, where, "the action %s has no keyboard or mouse key" % action,
						"every action has a keyboard or mouse key and a gamepad key", subject)
			if not lines.any(func(line): return line.get("gamepad", false)):
				report.add("input-%s-gamepad" % action, where, "the action %s has no gamepad key" % action,
						"every action has a keyboard or mouse key and a gamepad key", subject)
		var owners := {}
		for action in names:
			for line in actions[action]:
				var key := str(line.get("key", ""))
				if not owners.has(key):
					owners[key] = []
				if not action in owners[key]:
					owners[key].append(action)
		var keys_sorted := owners.keys()
		keys_sorted.sort()
		for key in keys_sorted:
			var who: Array = owners[key]
			if who.size() > 1:
				who.sort()
				report.add("input-%s-%s-shared" % [moment, key], where, "the key %s is on %s at once" % [key, " and ".join(PackedStringArray(who))],
						"one key does one thing at a time; two actions on it fire together", subject)
	var pause: Variant = null
	for entry in seen:
		if entry["state"] == "pause":
			pause = entry
			break
	if pause != null and play is Dictionary and not (play.get("mappings", []) as Array).is_empty():
		var mapped: Array = (play.get("mappings", []) as Array).map(func(line): return line.get("key"))
		var key := str(pause.get("key", ""))
		if key == "":
			report.add("input-pause-key", "the pause screen", "the pause screen opened with no key pressed before it",
					"the player opens the pause screen with a key", subject)
		elif not key in mapped:
			report.add("input-pause-key", "the pause screen", "the pause screen was opened by %s, which no action maps in play" % key,
					"the pause key is an input action of the game's own (pause), so that it can be listed and changed", subject)
	var raw := RegEx.create_from_string(RAW_KEYS)
	var paths := sources.keys()
	paths.sort()
	for path in paths:
		var found: PackedStringArray = []
		for match in raw.search_all(sources[path]):
			var word := ""
			for group in [1, 2, 3]:
				if word == "":
					word = match.get_string(group)
			if not word in found:
				found.append(word)
		if found.size() > 0:
			found.sort()
			report.add("input-raw-%s" % path, path, "reads keys directly with %s" % ", ".join(found),
					"a key read by its name cannot be changed or played with a gamepad: read an input action", subject)


## Settings kept (adapted from awesome-gamedev-agent-skills, save-systems and godot-audio,
## Apache-2.0, MODIFIED: see NOTICE): what the first run left the settings screen at, it shows
## when started again; and its volume slider moves an audio bus.
static func judge_settings(report: Report, first: Dictionary, second: Dictionary, wanted: Array) -> void:
	if not "settings" in wanted:
		return
	var subject := "STATE-settings"
	var visits: Array = (first.get("settings", []) as Array).filter(func(visit): return visit is Dictionary)
	if visits.is_empty():
		return
	var entry := values_of(visits[0].get("entry"))
	var left := values_of(visits[-1].get("exit"))
	var volume := ""
	for name in left:
		if left[name][0] == "slider" and "volume" in str(name).to_lower():
			volume = name
	if volume == "":
		report.add("settings-volume", "the settings screen", "it has no volume slider (a Slider whose name has Volume in it)",
				"the settings screen sets the volume at least", subject)
	if same_values(left, entry):
		report.add("settings-changed", "the settings screen, first run", "the play-through changed nothing on it",
				"the play-through moves a slider, so that keeping it can be checked", subject)
		return
	if volume != "" and entry.has(volume) and not same(entry[volume][1], left[volume][1]):
		var before: Dictionary = visits[0].get("entry", {}).get("buses", {})
		var after: Dictionary = visits[-1].get("exit", {}).get("buses", {})
		var moved := false
		for bus in after:
			if not before.has(bus) or not same(before[bus], after[bus]):
				moved = true
		if not moved:
			report.add("settings-volume-bus", "the settings screen, first run",
					"%s moved from %s to %s, and no audio bus's volume changed" % [volume, entry[volume][1], left[volume][1]],
					"the volume slider sets a bus's volume (AudioServer.set_bus_volume_linear), so that the player hears it", subject)
	var again: Array = (second.get("settings", []) as Array).filter(func(visit): return visit is Dictionary)
	if again.is_empty():
		report.add("settings-unseen-again", "the settings screen, started again",
				"the game started again never showed the settings screen, so whether the settings are kept cannot be told",
				"the play-through opens the settings in every run", subject)
		return
	var shown := values_of(again[0].get("entry"))
	var changed: Array = []
	for name in left:
		if not shown.has(name) or not same(left[name][1], shown[name][1]):
			changed.append(name)
	changed.sort()
	if changed.size() > 0:
		var was: PackedStringArray = []
		var now: PackedStringArray = []
		for name in changed:
			was.append("%s at %s" % [name, left[name][1]])
			now.append("%s at %s" % [name, shown[name][1]] if shown.has(name) else "no %s" % name)
		report.add("settings-kept", "the settings screen, started again",
				"the first run left %s, and started again the game showed %s" % [", ".join(was), ", ".join(now)],
				"settings are saved when they are changed and loaded when the game starts", subject)


static func values_of(described: Variant) -> Dictionary:
	var found := {}
	if described is Dictionary:
		for one in described.get("values", []):
			if one is Dictionary:
				found[str(one.get("name", ""))] = [str(one.get("kind", "")), one.get("value")]
	return found


static func same_values(one: Dictionary, other: Dictionary) -> bool:
	if one.size() != other.size():
		return false
	for name in one:
		if not other.has(name) or one[name][0] != other[name][0] or not same(one[name][1], other[name][1]):
			return false
	return true


static func same(one: Variant, other: Variant) -> bool:
	if (one is float or one is int) and (other is float or other is int):
		return absf(float(one) - float(other)) < SAME_VALUE
	return one == other


## No text drawn on a canvas: text on screen is a Label, so that it has a layout, scales and takes
## the Theme (godot-ui-control, adapted).
static func judge_canvas(report: Report, sources: Dictionary) -> void:
	var drawn := RegEx.create_from_string(CANVAS_TEXT)
	var paths := sources.keys()
	paths.sort()
	for path in paths:
		var found: PackedStringArray = []
		for match in drawn.search_all(sources[path]):
			if not match.get_string(1) in found:
				found.append(match.get_string(1))
		if found.size() > 0:
			found.sort()
			report.add("ui-draw-%s" % path, path, "draws text with %s" % ", ".join(found),
					"text on screen is a Label or a Button styled by the Theme (godot-ui): drawn text has no layout, no scaling and no style", "HUD")
	var pushed := RegEx.create_from_string(PUSHED_STYLE)
	var appended := RegEx.create_from_string(APPENDED_STYLE)
	for path in paths:
		var styles: PackedStringArray = []
		for match in pushed.search_all(sources[path]):
			if not match.get_string(1) in styles:
				styles.append(match.get_string(1))
		for match in appended.search_all(sources[path]):
			var said := "%s with [%s]" % [match.get_string(1), match.get_string(2)]
			if not said in styles:
				styles.append(said)
		if styles.size() > 0:
			styles.sort()
			report.add("push-%s-override" % path, path, "styles text by hand with %s" % ", ".join(styles),
					"a text takes its colour, size and font from the Theme; one that differs is a type variation of it (theme_type_variation)", "HUD")


## Each screen and the HUD are styled by a Theme of the project, and none of their texts by hand.
static func judge_theme(report: Report, flow: Dictionary) -> void:
	var screens: Dictionary = flow.get("screens", {}) if flow.get("screens") is Dictionary else {}
	var states := screens.keys()
	states.sort()
	for state in states:
		var described: Variant = screens[state]
		if not described is Dictionary or str(described.get("of", "")) == "":
			continue
		var where := "the HUD over play" if state == "play" else "the %s screen" % state
		var theme := str(described.get("theme", ""))
		if theme == "" or theme.begins_with("made in code"):
			report.add("%s-theme" % state, where, "it is styled by %s" % ("Godot's default theme: no Theme on it, its parents or the project" if theme == "" else "a Theme %s" % theme),
					"every screen and the HUD take their fonts, sizes and colours from the project's Theme (gui/theme/custom, or theme on the top Control), as the style sheet LOOK-UI-style says", subject_of(state))
		for one in described.get("texts", []):
			var overrides: Array = one.get("overrides", []) if one is Dictionary else []
			if overrides.size() > 0:
				report.add("%s-%s-override" % [state, one.get("name", "text")], where,
						"the text \"%s\" is styled by hand (%s)" % [str(one.get("text", "")).substr(0, 40), ", ".join(PackedStringArray(overrides))],
						"a text takes its colour, size and font from the Theme; one that differs is a type variation of it (theme_type_variation)", subject_of(state))


## The game's own scripts, with comments taken out: res://tools, res://addons, the play-through and
## what Godot ignores left out. {relative path: text}
static func game_sources(project: String) -> Dictionary:
	var found := {}
	_sources_in(project, "", found)
	return found


static func _sources_in(project: String, relative: String, found: Dictionary) -> void:
	var at := project.path_join(relative) if relative != "" else project
	if FileAccess.file_exists(at.path_join(".gdignore")):
		return
	for file in DirAccess.get_files_at(at):
		var path := relative.path_join(file) if relative != "" else file
		if file.get_extension() == "gd" and path != "playthrough.gd":
			var lines: PackedStringArray = []
			for line in FileAccess.get_file_as_string(at.path_join(file)).split("\n"):
				var hash := line.find("#")
				lines.append(line.substr(0, hash) if hash >= 0 else line)
			found[path] = "\n".join(lines)
	for dir in DirAccess.get_directories_at(at):
		if dir.begins_with(".") or (relative == "" and dir in ["tools", "addons"]):
			continue
		_sources_in(project, relative.path_join(dir) if relative != "" else dir, found)


static func text_findings(flow: Dictionary, folder: String, label: String, height: int) -> Array:
	var found: Array = []
	var measured := {}
	var size: Array = flow.get("size", [0, 0])
	var width := float(size[0]) if size.size() > 0 else 0.0
	var tall := float(size[1]) if size.size() > 1 else 0.0
	var least := MIN_PX_1080 * height / 1080.0
	var screens: Dictionary = flow.get("screens", {}) if flow.get("screens") is Dictionary else {}
	var states := screens.keys()
	states.sort()
	for state in states:
		var described: Variant = screens[state]
		var subject := subject_of(state)
		var where := "%s at %s" % ["the HUD over play" if state == "play" else "the %s screen" % state, label]
		var rows: Array = []
		measured[state] = rows
		if not described is Dictionary or str(described.get("of", "")) == "":
			# Play with no HUD: hud-control says so, once.
			if state != "play":
				found.append(["%s-%d-widget" % [state, height], where, "nothing of it could be read: no screen was shown",
						"the check reads the screen's Control", subject])
			continue
		var picture: Image = null
		if described.get("held", true):
			var path := folder.path_join("screens").path_join(state + ".png")
			if FileAccess.file_exists(path):
				picture = Image.load_from_file(path)
		var scale := float(described.get("scale", 1.0))
		var texts: Array = (described.get("texts", []) as Array).filter(func(one): return one is Dictionary)
		for one in texts:
			var name := str(one.get("name", "text"))
			var box: Array = []
			for part in one.get("box", [0, 0, 0, 0]):
				box.append(float(part))
			var px := float(one.get("size", 0)) * 4.0 / 3.0 * scale
			var row := {"name": name, "text": one.get("text", ""), "box": box, "px": snappedf(px, 0.1), "least px": snappedf(least, 0.1)}
			rows.append(row)
			var quote := "\"%s\"" % str(one.get("text", "")).substr(0, 40)
			if box[0] < -2 or box[1] < -2 or box[0] + box[2] > width + 2 or box[1] + box[3] > tall + 2:
				row["clipped"] = true
				found.append(["%s-%d-%s-clipped" % [state, height, name], where, "the text %s runs off the screen" % quote,
						"every text is inside the picture at 1280 x 720 and 1920 x 1080: anchor it to the edge it belongs to", subject])
			if px < least:
				found.append(["%s-%d-%s-small" % [state, height, name], where,
						"the text %s is %.0f pixels high, under %.0f" % [quote, px, least],
						"text is at least 18 pixels high at 1920 x 1080 and scales with the screen", subject])
			if picture != null:
				var colour: Array = one.get("color", [255, 255, 255])
				var seen := measure_text(picture, box, colour)
				if seen.is_empty():
					found.append(["%s-%d-%s-unseen" % [state, height, name], where,
							"the text %s was not found in the picture in its colour, so its contrast cannot be told" % quote,
							"a text is drawn as it is given: not faded out, covered or tinted away", subject])
				else:
					var ratio := contrast(seen[0], seen[1])
					row["contrast"] = snappedf(ratio, 0.01)
					row["drawn"] = seen[0]
					row["behind"] = seen[1]
					if ratio < MIN_CONTRAST:
						found.append(["%s-%d-%s-contrast" % [state, height, name], where,
								"the text %s is %s on %s, a contrast of %.1f to 1" % [quote, hexed(seen[0]), hexed(seen[1]), ratio],
								"text has a contrast of at least 4.5 to 1 against what is behind it", subject])
		for index in texts.size():
			for other_index in range(index + 1, texts.size()):
				var one: Dictionary = texts[index]
				var other: Dictionary = texts[other_index]
				if overlap(one.get("box", []), other.get("box", [])) > MOST_OVERLAP:
					found.append(["%s-%d-%s-%s-overlap" % [state, height, one.get("name"), other.get("name")], where,
							"the texts \"%s\" and \"%s\" lie over each other" % [str(one.get("text", "")).substr(0, 30), str(other.get("text", "")).substr(0, 30)],
							"texts are laid out in boxes and rows that keep them apart at every size", subject])
	return [found, measured]


## Every state the run counted has its picture and what was read of it.
static func evidence_findings(flow: Dictionary, folder: String, label: String, height: int) -> Array:
	var found: Array = []
	var screens: Dictionary = flow.get("screens", {}) if flow.get("screens") is Dictionary else {}
	var counted: Array = []
	for entry in flow.get("flow", []):
		var state := str(entry.get("state", "")) if entry is Dictionary else ""
		if state != "" and not state in counted:
			counted.append(state)
	for state in counted:
		var where := "%s at %s" % ["the HUD over play" if state == "play" else "the %s screen" % state, label]
		var described: Variant = screens.get(state)
		var why := "a screen stays up until the player answers it; the check photographs it the frame it counts, three frames in"
		var what := ""
		if not described is Dictionary:
			what = "it was counted and never photographed or read"
		elif described.get("held", true) == false:
			what = "it was gone the frame after its picture was taken: shown too briefly to be seen"
		elif not FileAccess.file_exists(folder.path_join("screens").path_join(state + ".png")):
			what = "its picture was not written"
		else:
			continue
		found.append(["%s-%d-picture" % [state, height], where, what, why, subject_of(state)])
	return found


static func judge_sizes(report: Report, first: Dictionary, second: Dictionary) -> void:
	var counted := func(flow: Dictionary) -> Array:
		var states: Array = []
		for entry in flow.get("flow", []):
			if entry is Dictionary and str(entry.get("state", "")) != "" and not entry["state"] in states:
				states.append(entry["state"])
		return states
	var big: Array = counted.call(first)
	var small: Array = counted.call(second)
	var both: Array = []
	for state in big + small:
		if (state in big) != (state in small) and not state in both:
			both.append(state)
	both.sort()
	for state in both:
		var shown := "1920 x 1080" if state in big else "1280 x 720"
		var missed := "1280 x 720" if state in big else "1920 x 1080"
		report.add("state-%s-sizes" % state, "the states flow at both sizes", "it was shown at %s and not at %s" % [shown, missed],
				"the game is checked at both sizes, and goes through the same screens at each", subject_of(state))


# ---- pictures ----------------------------------------------------------------------------------


static func luminance(colour: Array) -> float:
	var total := 0.0
	var weights := [0.2126, 0.7152, 0.0722]
	for part in 3:
		var value := float(colour[part]) / 255.0
		value = value / 12.92 if value <= 0.03928 else pow((value + 0.055) / 1.055, 2.4)
		total += weights[part] * value
	return total


static func contrast(one: Array, other: Array) -> float:
	var a := luminance(one)
	var b := luminance(other)
	return (maxf(a, b) + 0.05) / (minf(a, b) + 0.05)


static func distance(one: Array, other: Array) -> float:
	var total := 0.0
	for part in 3:
		total += pow(float(one[part]) - float(other[part]), 2)
	return sqrt(total)


## The colour the text is drawn in and the colour behind it, read from the picture inside its box:
## the pixel nearest the colour the game gave the text, and the middle of those far from it. [] when
## the text's colour cannot be found. A large box is sampled, not read pixel by pixel.
static func measure_text(picture: Image, box: Array, colour: Array) -> Array:
	var x0 := maxi(0, int(box[0]))
	var y0 := maxi(0, int(box[1]))
	var x1 := mini(picture.get_width(), int(box[0] + box[2]))
	var y1 := mini(picture.get_height(), int(box[1] + box[3]))
	var area := maxi(0, x1 - x0) * maxi(0, y1 - y0)
	if area == 0:
		return []
	var step := maxi(1, int(sqrt(area / 60000.0)))
	var seen: Array = []
	for y in range(y0, y1, step):
		for x in range(x0, x1, step):
			var pixel := picture.get_pixel(x, y)
			seen.append([roundi(pixel.r * 255), roundi(pixel.g * 255), roundi(pixel.b * 255)])
	var drawn: Array = seen[0]
	for pixel in seen:
		if distance(pixel, colour) < distance(drawn, colour):
			drawn = pixel
	if distance(drawn, colour) > TEXT_NEAR:
		return []
	var behind := seen.filter(func(pixel): return distance(pixel, drawn) > BACK_FAR)
	if behind.is_empty():
		var near := seen.duplicate()
		near.sort_custom(func(a, b): return distance(a, drawn) > distance(b, drawn))
		behind = near.slice(0, maxi(1, near.size() / 4))
	var middle: Array = []
	for part in 3:
		var channel: Array = behind.map(func(pixel): return pixel[part])
		channel.sort()
		middle.append(channel[channel.size() / 2])
	return [drawn, middle]


static func hexed(colour: Array) -> String:
	return "#%02x%02x%02x" % [int(colour[0]), int(colour[1]), int(colour[2])]


static func overlap(one: Array, other: Array) -> float:
	if one.size() < 4 or other.size() < 4:
		return 0.0
	var x := maxf(0.0, minf(one[0] + one[2], other[0] + other[2]) - maxf(one[0], other[0]))
	var y := maxf(0.0, minf(one[1] + one[3], other[1] + other[3]) - maxf(one[1], other[1]))
	var smaller := minf(one[2] * one[3], other[2] * other[3])
	return x * y / smaller if smaller > 0 else 0.0


func measure(folders: Array) -> int:
	for folder in folders:
		var why := write_measure(folder)
		if why != "":
			print("STATES: the screens could not be measured: %s" % why)
			return FAILED
	return 0


## Writes measure.json of one run's folder. Returns why it could not, or "".
static func write_measure(folder: String) -> String:
	var flow: Variant = read_run(folder)
	if flow is Unjudged:
		return flow.why
	var size: Array = flow.get("size", [0, 0])
	var height := int(size[1]) if size.size() > 1 and int(size[1]) > 0 else 1080
	var measured := text_findings(flow, folder, "%s x %s" % [size[0], size[1]], height)
	var problems: Array = []
	for one in measured[0]:
		problems.append({"id": one[0], "where": one[1], "what": one[2], "why": one[3], "subject": one[4]})
	var body := {"size": size, "screens": measured[1], "problems": problems}
	var out := FileAccess.open(folder.path_join("measure.json"), FileAccess.WRITE)
	if out == null:
		return "%s could not be written" % folder.path_join("measure.json")
	out.store_string(JSON.stringify(body, "  ") + "\n")
	out.close()
	print("STATES: measured %d screens at %s x %s, %d problems: %s" % [measured[1].size(), size[0], size[1], problems.size(), folder.path_join("measure.json")])
	return ""
