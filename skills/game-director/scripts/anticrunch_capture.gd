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
##
## With `beauty` it takes the pictures of a final look check (polished-mvp phase 14b): the game
## is played from its main scene by its play-through (res://playthrough.gd, see
## tools/anticrunch_states.gd), and in each level it reaches, as soon as play is up there, the game
## is held still and photographed without its HUD from three to five views, into
## .anticrunch/work/<id>/beauty/<level>-<n>.png, then once with it, hud/<level>.png. The views:
## nodes the level puts in the group "anticrunch_beauty" (a Camera2D with its zoom, or any Node2D),
## the player's own view, then views around the player, far ones first. A view of one colour, or
## one almost the same as a view kept, is left out (beauty/refused/), unless it is needed to make
## up three; beauty/views.txt says which camera made each picture. At most twelve views: a level
## with no room left for three is not photographed at all, and the output says so. Every screen
## the play-through shows is photographed too, into screens/<state>.png, as the states check does.
## A level is the file of the scene that is current.
##
##   "$GODOT_BIN" --path . --resolution 1920x1080 --fixed-fps 60 --script res://tools/anticrunch_capture.gd -- final-build-1-look beauty
##
## With `ui` it photographs the screens for a ui item's reviewer: the game played twice by its
## play-through, at 1920 x 1080 and at 1280 x 720, each in a Godot of its own, into
## .anticrunch/work/<id>/ui-1080/ and ui-720/ (flow.json, screens/<state>.png), each measured
## (measure.json: every text's contrast, size and place). The game's saved files are put aside for
## the two runs and put back after. It exits with 1 when a run showed no screen.
##
##   "$GODOT_BIN" --path . --resolution 1280x720 --script res://tools/anticrunch_capture.gd -- <item id> ui

const States = preload("res://tools/anticrunch_states.gd")

const SHOTS := 3
const FRAMES := 12
const WARM_UP_SECONDS := 0.8
const STEP_SECONDS := 0.5

var _dir := ""
var _frames := false
var _shots := SHOTS
var _log: PackedStringArray = []
var _started_ok := false
var _beauty: Beauty = null
var _aside := false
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
	var mode: String = args[1] if args.size() > 1 else ""
	if mode == "ui":
		return _ui(ProjectSettings.globalize_path(work))
	if mode == "beauty":
		_beauty = Beauty.new(self, ProjectSettings.globalize_path(work))
		# The play-through plays with a new player's saved files, never the player's own.
		var aside: Variant = States.put_aside()
		if aside != null:
			_beauty = null
			return _fail(aside.why)
		_aside = true
		var why := _beauty.start()
		if why != "":
			return _fail(why)
		print("CAPTURE %s: beauty pictures, %s" % [item, "blind: no play-through" if _beauty.playing.blind else "by res://playthrough.gd"])
		return
	_frames = mode == "frames"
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
	var scene := packed.instantiate()
	root.add_child(scene)
	current_scene = scene
	_started_ok = true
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
	if _beauty != null:
		var ended := _beauty.frame(delta)
		if ended == "":
			return false
		if ended == "ok":
			_done = true
			_put_back()
			quit(0)
			return true
		return _fail(ended)
	# Not the first scene, which a menu that changes the scene frees: a capture that waited for
	# it would wait for ever (polished-mvp phase 14b).
	if not _started_ok:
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
	_put_back()
	printerr("CAPTURE FAILED: %s" % why)
	quit(1)
	return true


func _put_back() -> void:
	if _aside:
		_aside = false
		States.put_back()


# ---- ui: the screens at two sizes, measured -----------------------------------------------------


func _ui(work: String) -> void:
	var aside: Variant = States.put_aside()
	if aside != null:
		_fail(aside.why)
		return
	var problem := ""
	for one in States.RUNS:
		var folder := work.path_join("ui-%s" % one[0])
		States._remove_tree(folder)
		var ran := States.spawn_run(folder, one[1], one[2])
		if ran == "":
			ran = States.drawn_at(folder, one[1], one[2])
		if ran == "":
			ran = States.write_measure(folder)
		if ran == "" and (not DirAccess.dir_exists_absolute(folder.path_join("screens")) or DirAccess.get_files_at(folder.path_join("screens")).is_empty()):
			ran = "the game showed no screen at %d x %d" % [one[1], one[2]]
		if ran != "" and problem == "":
			problem = ran
	States.put_back()
	if problem != "":
		_fail(problem)
		return
	print("CAPTURE: the screens at both sizes, measured, in %s" % work)
	_done = true
	quit(0)


# ---- beauty: the game held still and photographed, level by level -------------------------------


## The beauty pictures of a final look check. frame() returns "" while it goes on, "ok" at its
## end, or why it failed.
class Beauty extends RefCounted:
	const MOST := 12
	const PER_LEVEL := 5
	const LEAST := 3
	## Views around the player, as parts of the screen, far ones first.
	const AROUND := [Vector2(-0.6, 0), Vector2(0.6, 0), Vector2(0, -0.45), Vector2(0, 0.45),
			Vector2(-0.45, -0.35), Vector2(0.45, -0.35), Vector2(-0.45, 0.35), Vector2(0.45, 0.35)]
	## Frames a moved view is given to be drawn before its picture.
	const SETTLE := 3

	const WANTED := Vector2i(1920, 1080)
	var tree: SceneTree
	var work := ""
	## What was drawn at another size than WANTED, if anything: the capture fails with it.
	var drawn_at := ""
	var playing: States.Playing
	var taken := 0
	var levels: Array[String] = []
	var _seen: Array[String] = []
	var log: PackedStringArray = []
	## The level being photographed: its views to try, what was kept, and where it is at.
	var _level := ""
	var _views: Array = []
	var _kept: Array = []
	var _refused: Array = []
	var _wait := 0
	var _camera: Camera2D = null
	var _before: Camera2D = null
	var _hidden: Array[CanvasLayer] = []
	var _was_paused := false
	var _room := 0

	func _init(on: SceneTree, folder: String) -> void:
		tree = on
		work = folder

	func start() -> String:
		for sub in ["beauty", "beauty/refused", "hud", "screens"]:
			var dir := work.path_join(sub)
			DirAccess.make_dir_recursive_absolute(dir)
			for file in DirAccess.get_files_at(dir):
				if file.ends_with(".png") or file == "views.txt":
					DirAccess.remove_absolute(dir.path_join(file))
		playing = States.Playing.new(tree, work)
		playing.watch.wanted = WANTED
		return playing.start()

	func frame(delta: float) -> String:
		if _level != "":
			_shoot_step()
			return ""
		if playing.frame(delta):
			return _end()
		if playing.watch.shown == "play" and tree.current_scene != null:
			var level := tree.current_scene.scene_file_path.get_file().get_basename()
			if level == "":
				level = str(tree.current_scene.name)
			if not level in _seen:
				_seen.append(level)
				_begin(level)
		return ""

	func _end() -> String:
		if drawn_at == "" and playing.watch.drawn != Vector2i.ZERO:
			drawn_at = "a screen was drawn at %d x %d, not %d x %d" % [playing.watch.drawn.x, playing.watch.drawn.y, WANTED.x, WANTED.y]
		if drawn_at != "":
			return drawn_at
		var out := FileAccess.open(work.path_join("beauty/views.txt"), FileAccess.WRITE)
		if out:
			out.store_string("\n".join(log) + "\n")
		if not playing.run.verdict.begins_with("ok"):
			print("CAPTURE: the play-through did not pass (%s); the pictures are of what it reached" % playing.run.verdict)
		if levels.is_empty():
			return "no level was photographed: the play-through never reached play (a node in the group \"player\" with no screen up)"
		print("CAPTURE: %d views of %d levels" % [taken, levels.size()])
		return "ok"

	## A level reached: its views are listed, the game held still and the HUD put away.
	func _begin(level: String) -> void:
		_room = mini(PER_LEVEL, MOST - taken)
		if _room < LEAST:
			print("CAPTURE: %s is not photographed, neither its views nor its HUD: there is no room left for three views" % level)
			return
		levels.append(level)
		_level = level
		_was_paused = tree.paused
		tree.paused = true
		_before = tree.root.get_viewport().get_camera_2d()
		var centre := _view_centre()
		var zoom := _before.zoom if _before != null else Vector2.ONE
		var screen := tree.root.get_visible_rect().size / zoom
		_views = [["the player's view", centre, zoom]]
		for node in tree.get_nodes_in_group("anticrunch_beauty"):
			if node is Node2D:
				var at_zoom: Vector2 = (node as Camera2D).zoom if node is Camera2D else zoom
				_views.append(["%s, placed" % node.name, (node as Node2D).global_position, at_zoom])
		var player := tree.get_first_node_in_group("player") as Node2D
		var around := player.global_position if player != null else centre
		for part in AROUND:
			_views.append(["around the player, %+.2f %+.2f of the screen" % [part.x, part.y], around + part * screen, zoom])
		_kept = []
		_refused = []
		_camera = Camera2D.new()
		_camera.process_mode = Node.PROCESS_MODE_ALWAYS
		_camera.position_smoothing_enabled = false
		# The level's own limits hold the views too: none is of what lies past its edge.
		if _before != null:
			_camera.limit_left = _before.limit_left
			_camera.limit_top = _before.limit_top
			_camera.limit_right = _before.limit_right
			_camera.limit_bottom = _before.limit_bottom
		tree.current_scene.add_child(_camera)
		_hidden = []
		for node in tree.root.find_children("*", "CanvasLayer", true, false):
			var layer := node as CanvasLayer
			if layer.visible and layer.layer >= 1 and not layer is ParallaxBackground:
				layer.visible = false
				_hidden.append(layer)
		_wait = SETTLE
		_place(0)

	## Where the view is now: the camera's centre, or the middle of the screen without one.
	func _view_centre() -> Vector2:
		if _before != null:
			return _before.get_screen_center_position()
		return tree.root.get_canvas_transform().affine_inverse() * (tree.root.get_visible_rect().size / 2.0)

	func _place(index: int) -> void:
		var view: Array = _views[index]
		_camera.global_position = view[1]
		_camera.zoom = view[2]
		_camera.make_current()

	func _shoot_step() -> void:
		_wait -= 1
		if _wait > 0:
			return
		var index := _kept.size() + _refused.size()
		if index < _views.size() and _kept.size() < _room:
			var view: Array = _views[index]
			var image := tree.root.get_texture().get_image()
			var why := _refuse(image)
			(_refused if why != "" else _kept).append([view[0], image, why])
			index += 1
			if index < _views.size() and _kept.size() < _room:
				_place(index)
				_wait = SETTLE
				return
		# Made up to three with the refused that have most in them; then the HUD picture.
		if _kept.size() < LEAST:
			_refused.sort_custom(func(a, b): return _busy(a[1]) > _busy(b[1]))
			while _kept.size() < LEAST and not _refused.is_empty():
				var one: Array = _refused.pop_front()
				log.append("%s: kept for want of better (%s)" % [one[0], one[2]])
				_kept.append(one)
		if _hidden.size() > 0:
			for layer in _hidden:
				layer.visible = true
			_hidden = []
			_place(0)
			_wait = SETTLE
			return
		_save_level(tree.root.get_texture().get_image())

	func _save_level(hud: Image) -> void:
		# Every picture at the size asked for: a game that changes its window is not photographed
		# at another size and judged as this one.
		for one in _kept + [["the HUD picture", hud]]:
			var size: Vector2i = (one[1] as Image).get_size() if one[1] != null else Vector2i.ZERO
			if size != WANTED:
				drawn_at = "%s of %s was drawn at %d x %d, not %d x %d" % [one[0], _level, size.x, size.y, WANTED.x, WANTED.y]
		for index in _kept.size():
			var file := "%s-%d.png" % [_level, index + 1]
			_kept[index][1].save_png(work.path_join("beauty").path_join(file))
			log.append("%s: %s" % [file, _kept[index][0]])
			taken += 1
		for index in _refused.size():
			var file := "%s-%d.png" % [_level, index + 1]
			_refused[index][1].save_png(work.path_join("beauty/refused").path_join(file))
			log.append("refused/%s: %s, %s" % [file, _refused[index][0], _refused[index][2]])
		hud.save_png(work.path_join("hud").path_join(_level + ".png"))
		print("CAPTURE: %s: %d views and the HUD" % [_level, _kept.size()])
		_camera.queue_free()
		if _before != null and is_instance_valid(_before):
			_before.make_current()
		tree.paused = _was_paused
		_level = ""

	## Why a picture is left out: all one colour, or almost the same as one kept. "" to keep it.
	func _refuse(image: Image) -> String:
		if image == null or image.is_empty():
			return "the window gave no picture"
		if _busy(image) < 2:
			return "all one colour"
		var small := _thumb(image)
		for one in _kept:
			if _apart(small, _thumb(one[1])) < 3.0:
				return "almost the same as %s" % one[0]
		return ""

	## Of a hundred points spread over the picture, how many differ from the commonest colour by
	## more than 16 in a channel.
	static func _busy(image: Image) -> int:
		var points: Array = []
		var counts := {}
		for y in 10:
			for x in 10:
				var c := image.get_pixel(int((x + 0.5) * image.get_width() / 10.0), int((y + 0.5) * image.get_height() / 10.0))
				var point := [roundi(c.r * 255), roundi(c.g * 255), roundi(c.b * 255)]
				points.append(point)
				counts[point] = counts.get(point, 0) + 1
		var common: Array = points[0]
		for point in counts:
			if counts[point] > counts[common]:
				common = point
		var apart := 0
		for point in points:
			if absi(point[0] - common[0]) > 16 or absi(point[1] - common[1]) > 16 or absi(point[2] - common[2]) > 16:
				apart += 1
		return apart

	static func _thumb(image: Image) -> Image:
		var small := image.duplicate() as Image
		small.resize(64, 36, Image.INTERPOLATE_BILINEAR)
		return small

	## The mean difference of two thumbnails, 0 to 255.
	static func _apart(one: Image, other: Image) -> float:
		var total := 0.0
		for y in 36:
			for x in 64:
				var a := one.get_pixel(x, y)
				var b := other.get_pixel(x, y)
				total += (absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)) / 3.0
		return total * 255.0 / (64 * 36)
