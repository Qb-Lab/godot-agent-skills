extends SceneTree
## Takes the pictures a reviewer judges a work item by: it runs a scene in a
## window with scripted input and saves three pictures of it, spread over the
## run, into .anticrunch/work/<item id>/shots/. Copied into the game project as
## tools/anticrunch_capture.gd by the game-director skill; Anticrunch runs it after an
## item's check has passed.
##
##   "$GODOT_BIN" --path . --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- <item id>
##
## With `frames` after the id it records play for a playtest instead: twelve
## frames, evenly spread, into .anticrunch/work/<id>/frames/frame-NN.png, and
## frames.txt beside them, one line per frame with its time and the action
## held, so that the game's feel can be judged from them. The actions it holds
## by default then leave out those that stop play (pause, menu, quit, back,
## cancel, escape).
##
##   "$GODOT_BIN" --path . --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- playtest-1 frames
##
## What it runs is the project's main scene, unless the item's builder wrote
## .anticrunch/work/<item id>/capture.json to say otherwise:
##
##   { "scene": "res://levels/level_2.tscn", "seconds": 8, "press": ["move_right", "jump"] }
##
## `scene` is the scene to show, `seconds` how long to run it (2 to 30, 6 when
## left out), `press` the actions to hold in turn (the game's own actions, in
## order, when left out). It needs a window: with --headless Godot draws
## nothing, and this script says so and exits with 1. A picture of one flat
## colour is a scene that did not draw: it is not saved, and a run that saves
## no picture exits with 1.

const SHOTS := 3
const FRAMES := 12
const WARM_UP_SECONDS := 0.8
const STEP_SECONDS := 0.5

var _dir := ""
var _frames := false
var _shots := SHOTS
var _log: PackedStringArray = []
var _scene: Node = null
var _seconds := 6.0
var _played := 0.0
var _press: Array[StringName] = []
var _held: StringName = &""
var _step := -1
var _taken := 0
var _saved := 0
var _done := false


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		return _fail("started with --headless, which draws nothing. Run it without.")
	var args := OS.get_cmdline_user_args()
	var item: String = args[0] if args.size() > 0 else OS.get_environment("ANTICRUNCH_ITEM")
	if item == "" or not item.is_valid_filename() or item.begins_with("."):
		return _fail("name the item: ... --script res://tools/anticrunch_capture.gd -- <item id>")
	var work := "res://.anticrunch/work/%s" % item
	_frames = args.size() > 1 and args[1] == "frames"
	_shots = FRAMES if _frames else SHOTS
	_dir = ProjectSettings.globalize_path(work + ("/frames" if _frames else "/shots"))
	var wanted := _wanted(ProjectSettings.globalize_path(work + "/capture.json"))
	var path := str(wanted.get("scene", ProjectSettings.get_setting("application/run/main_scene", "")))
	if path == "":
		return _fail("the project has no main scene, and capture.json names none")
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed == null:
		return _fail("%s does not load" % path)
	_seconds = clampf(float(wanted.get("seconds", 6.0)), 2.0, 30.0)
	for action in wanted.get("press", []):
		if InputMap.has_action(str(action)):
			_press.append(StringName(str(action)))
	if _press.is_empty():
		for action in InputMap.get_actions():
			if not str(action).begins_with("ui_") and not (_frames and _leaves_play(str(action))):
				_press.append(action)
		_press.sort()
	# Pictures of an earlier round are not this round's.
	DirAccess.make_dir_recursive_absolute(_dir)
	for file in DirAccess.get_files_at(_dir):
		if file.ends_with(".png") or file == "frames.txt":
			DirAccess.remove_absolute(_dir.path_join(file))
	_scene = packed.instantiate()
	root.add_child(_scene)
	current_scene = _scene
	print("CAPTURE %s: %s for %.0f s" % [item, path, _seconds])


## True for an action that takes the player out of play (a pause or a menu): a
## playtest's frames are of the game being played, so it is not held unless
## capture.json names it.
func _leaves_play(action: String) -> bool:
	for word in ["pause", "menu", "quit", "back", "cancel", "escape"]:
		if word in action.to_lower():
			return true
	return false


func _wanted(file: String) -> Dictionary:
	if not FileAccess.file_exists(file):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	if parsed is Dictionary:
		return parsed
	printerr("CAPTURE: %s is not a JSON object; the main scene is shown instead" % file)
	return {}


func _process(delta: float) -> bool:
	if _done:
		return true
	if _scene == null:
		return false
	_played += delta
	_hold(int(_played / STEP_SECONDS))
	# The pictures are spread over the run: the first once the scene has settled, the last at its end.
	var due := WARM_UP_SECONDS + (_seconds - WARM_UP_SECONDS) * float(_taken) / float(_shots - 1)
	if _taken < _shots and _played >= due:
		_taken += 1
		_shoot(_taken)
	if _taken < _shots:
		return false
	_hold(-2)
	if _saved == 0:
		return _fail("no picture was saved: the scene drew nothing but one flat colour")
	if _frames:
		var out := FileAccess.open(_dir.path_join("frames.txt"), FileAccess.WRITE)
		if out:
			out.store_string("\n".join(_log) + "\n")
	print("CAPTURE: %d of %d pictures saved" % [_saved, _shots])
	_done = true
	quit(0)
	return true


## Holds one action at a time, the next every half second; Enter first, to get past a title screen.
func _hold(step: int) -> void:
	if step == _step:
		return
	_step = step
	if _held != &"":
		_send(_held, false)
	_held = &""
	if step < 0:
		return
	_held = &"ui_accept" if step == 0 or _press.is_empty() else _press[(step - 1) % _press.size()]
	_send(_held, true)


func _send(action: StringName, pressed: bool) -> void:
	if not InputMap.has_action(action):
		return
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _shoot(number: int) -> void:
	var texture := root.get_texture()
	var image := texture.get_image() if texture else null
	if image == null or image.is_empty():
		printerr("CAPTURE: picture %d: the window gave no picture (no display, or no graphics driver)" % number)
		return
	# A picture of one flat colour is a scene that did not draw.
	var low := 1.0
	var high := 0.0
	for y in range(0, image.get_height(), 16):
		for x in range(0, image.get_width(), 16):
			var v := image.get_pixel(x, y).get_luminance()
			low = minf(low, v)
			high = maxf(high, v)
	if high - low < 0.05:
		printerr("CAPTURE: picture %d is one flat colour, so nothing was drawn. Not saved." % number)
		return
	var file := _dir.path_join(("frame-%02d.png" if _frames else "shot-%d.png") % number)
	var saved := image.save_png(file)
	if saved != OK:
		printerr("CAPTURE: %s could not be written (%s)" % [file, error_string(saved)])
		return
	_saved += 1
	var held := str(_held) if _held != &"" else "nothing"
	_log.append("%s  %.2f s  holding %s" % [file.get_file(), _played, held])
	print("CAPTURE: %d x %d at %.1f s -> %s" % [image.get_width(), image.get_height(), _played, file])


func _fail(why: String) -> bool:
	_done = true
	printerr("CAPTURE FAILED: %s" % why)
	quit(1)
	return true
