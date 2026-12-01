extends SceneTree
## Takes one picture of each world: world/screenshots/<name>.png, from the
## world's ShotCamera. Copied into the game project by the godot-world skill.
##
##   "$GODOT_BIN" --path . --resolution 1280x720 --script res://world/scripts/screenshot.gd
##   "$GODOT_BIN" --path . --resolution 1280x720 --script res://world/scripts/screenshot.gd -- meadow
##
## It needs a window: with --headless Godot draws nothing, and this script says
## so and exits with 1 instead of saving an empty picture.

const WARM_UP_FRAMES := 20

var _names: PackedStringArray = []
var _at := -1
var _frames := 0
var _world: Node = null
var _failed := 0
var _saved := 0


func _initialize() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("SHOT ERROR: started with --headless, which draws nothing. Run it without.")
		quit(1)
		return
	_names = OS.get_cmdline_user_args()
	if _names.is_empty():
		for file in DirAccess.get_files_at("res://world"):
			if file.ends_with(".tscn"):
				_names.append(file.get_basename())
	if _names.is_empty():
		printerr("SHOT ERROR: there is no world/*.tscn to take a picture of.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute("res://world/screenshots")
	# Keeps Godot from importing the pictures as textures of the game.
	var ignore := ProjectSettings.globalize_path("res://world/screenshots/.gdignore")
	if not FileAccess.file_exists(ignore):
		FileAccess.open(ignore, FileAccess.WRITE)
	_next()


func _process(_delta: float) -> bool:
	if _world == null:
		return false
	_frames += 1
	if _frames < WARM_UP_FRAMES:
		return false
	_shoot()
	return _next()


## Loads the next world. True when there is none left, which ends the run.
func _next() -> bool:
	if _world:
		root.remove_child(_world)
		_world.free()
		_world = null
	_at += 1
	_frames = 0
	if _at >= _names.size():
		print("screenshot: %d of %d saved" % [_saved, _names.size()])
		quit(1 if _failed > 0 else 0)
		return true
	var name := _names[_at]
	var path := "res://world/%s.tscn" % name
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		return _skip("%s does not load" % path)
	_world = scene.instantiate()
	root.add_child(_world)
	var shot := _world.get_node_or_null("ShotCamera") as Camera3D
	if shot == null:
		return _skip("%s has no ShotCamera" % path)
	shot.make_current()
	return false


func _skip(why: String) -> bool:
	printerr("SHOT ERROR %s: %s" % [_names[_at], why])
	_failed += 1
	return _next()


func _shoot() -> void:
	var name := _names[_at]
	var texture := root.get_texture()
	var image := texture.get_image() if texture else null
	if image == null or image.is_empty():
		printerr("SHOT ERROR %s: the window gave no picture (no display, or no graphics driver)" % name)
		_failed += 1
		return
	# A picture of one flat colour is a world that did not draw.
	var low := 1.0
	var high := 0.0
	for y in range(0, image.get_height(), 16):
		for x in range(0, image.get_width(), 16):
			var v := image.get_pixel(x, y).get_luminance()
			low = minf(low, v)
			high = maxf(high, v)
	if high - low < 0.05:
		printerr("SHOT ERROR %s: the picture is one flat colour, so nothing was drawn. Not saved." % name)
		_failed += 1
		return
	var file := "world/screenshots/%s.png" % name
	var saved := image.save_png(ProjectSettings.globalize_path("res://" + file))
	if saved != OK:
		printerr("SHOT ERROR %s: %s could not be written (%s)" % [name, file, error_string(saved)])
		_failed += 1
		return
	_saved += 1
	print("SHOT %s: %d x %d -> %s" % [name, image.get_width(), image.get_height(), file])
