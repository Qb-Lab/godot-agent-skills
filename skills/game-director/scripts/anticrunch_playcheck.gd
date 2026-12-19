extends SceneTree
## Plays the game for twenty seconds with scripted input and fails when it does
## not hold up: no main scene, a scene that does not load, a scene that is gone
## before the time is up, or any script or shader error on the way. Copied into
## the game project as tools/anticrunch_playcheck.gd by the game-director skill; Anticrunch
## runs it as the done-check of every code and level item.
##
##   "$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_playcheck.gd
##   "$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_playcheck.gd -- res://levels/level_2.tscn
##
## With --headless and --fixed-fps the twenty seconds are game time and pass in
## a second or two. It draws nothing there: that the game can be seen is what
## tools/anticrunch_capture.gd proves. It needs Godot 4.5 or newer (the Logger class).

const PLAY_SECONDS := 20.0
## Real seconds after which a game that makes no progress in game time is given up on.
const REAL_LIMIT_SECONDS := 120.0
const STEP_SECONDS := 0.4
## Frames a scene change may leave the tree with no current scene before it counts as gone.
## Godot 4.7 takes the old scene out at once when the change comes from input, and puts the new
## one in on a later frame.
const CHANGE_FRAMES := 10


## Counts what Godot reports while the game runs. A warning is not an error.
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


var _errors := Errors.new()
var _started_ok := false
var _gone := 0
var _played := 0.0
var _started := 0
var _step := -1
var _actions: Array[StringName] = []
var _held: Array[StringName] = []
var _done := false


func _initialize() -> void:
	OS.add_logger(_errors)
	var args := OS.get_cmdline_user_args()
	var path: String = args[0] if args.size() > 0 else str(ProjectSettings.get_setting("application/run/main_scene", ""))
	if path == "":
		return _fail("the project has no main scene (application/run/main_scene in project.godot)")
	var packed := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if packed == null:
		return _fail("%s does not load" % path)
	var scene := packed.instantiate()
	if scene == null:
		return _fail("%s could not be instantiated" % path)
	root.add_child(scene)
	current_scene = scene
	_started_ok = true
	# The game's own actions, in a fixed order, so that two runs press the same things.
	for action in InputMap.get_actions():
		if not str(action).begins_with("ui_"):
			_actions.append(action)
	_actions.sort()
	_started = Time.get_ticks_msec()
	print("PLAYCHECK %s: %d actions of its own, %d s" % [path, _actions.size(), int(PLAY_SECONDS)])


func _process(delta: float) -> bool:
	if _done:
		return true
	# Whether it started is kept apart from the first scene: a menu that changes the scene frees
	# that one, and a check that waited for it would wait for ever (polished-mvp phase 14b).
	if not _started_ok:
		return false
	_played += delta
	_press(int(_played / STEP_SECONDS))
	if current_scene == null or not is_instance_valid(current_scene):
		_gone += 1
		if _gone > CHANGE_FRAMES:
			return _fail("the scene was gone after %.1f s and nothing took its place" % _played)
	else:
		_gone = 0
	if _errors.found.size() > 0:
		return _fail("%d error(s) while it ran" % _errors.found.size())
	if _played >= PLAY_SECONDS:
		_release()
		print("PLAYCHECK passed: %.0f s played, no script error" % _played)
		_done = true
		quit(0)
		return true
	if (Time.get_ticks_msec() - _started) / 1000.0 > REAL_LIMIT_SECONDS:
		return _fail("only %.1f s of game time passed in %d real seconds: the game hangs" % [_played, int(REAL_LIMIT_SECONDS)])
	return false


## Scripted input: Enter first, to get past a title screen, then the game's own
## actions one after the other, each held with the one before it for a moment.
func _press(step: int) -> void:
	if step == _step:
		return
	_step = step
	_release()
	var now: Array[StringName] = []
	if step < 2 or _actions.is_empty():
		now.append(&"ui_accept")
	else:
		now.append(_actions[(step - 2) % _actions.size()])
		if step % 3 == 0:
			now.append(_actions[(step - 1) % _actions.size()])
	for action in now:
		_send(action, true)
	_held = now


func _release() -> void:
	for action in _held:
		_send(action, false)
	_held = []


func _send(action: StringName, pressed: bool) -> void:
	if not InputMap.has_action(action):
		return
	var event := InputEventAction.new()
	event.action = action
	event.pressed = pressed
	Input.parse_input_event(event)


func _fail(why: String) -> bool:
	_done = true
	printerr("PLAYCHECK FAILED: %s" % why)
	for line in _errors.found:
		printerr("  " + line)
	quit(1)
	return true
