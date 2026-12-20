extends SceneTree
## Packs and checks the Windows program Godot exported into build/windows/.
## Copied into the game project as tools/anticrunch_export.gd by the game-director
## skill; the game-export skill runs it, and Anticrunch runs it as the done-check of
## the export step.
##
##   "$GODOT_BIN" --headless --path . --script res://tools/anticrunch_export.gd -- pack
##   "$GODOT_BIN" --headless --path . --script res://tools/anticrunch_export.gd
##
## `pack` writes build/<name>-windows.zip with everything in build/windows/:
## the file a friend is sent. Without an argument it checks, and changes
## nothing: there is one program in build/windows/, it is not older than the
## game it was exported from, it starts by itself (no Godot, no project folder),
## runs ten seconds of game time without a script error and ends with exit code
## 0, and the zip holds that same program.

const DIR := "res://build/windows"
## Ten seconds of game time at --fixed-fps 60.
const FRAMES := 600
const REAL_LIMIT_SECONDS := 90.0
## What a game is made of. A file of these newer than the program means the program is stale.
const GAME_FILES := ["gd", "tscn", "scn", "tres", "res", "gdshader", "png", "jpg", "svg", "ogg", "wav", "mp3", "ttf", "otf", "json", "godot"]
## Folders that are not the game.
const NOT_GAME := ["build", "docs", "tools"]


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var program := _program()
	if program == "":
		return
	var zip := "res://build/%s-windows.zip" % program.get_basename()
	if args.size() > 0 and args[0] == "pack":
		return _pack(zip)
	if args.size() > 0:
		return _fail("unknown argument '%s': use 'pack', or none to check" % args[0])
	_check(program, zip)


## The name of the one program in build/windows/, or "" after saying what is wrong.
func _program() -> String:
	var found: PackedStringArray = []
	for file in DirAccess.get_files_at(DIR):
		if file.get_extension().to_lower() == "exe" and not file.to_lower().ends_with(".console.exe"):
			found.append(file)
	if found.size() == 1:
		return found[0]
	if found.is_empty():
		_fail("no program in build/windows/: export the game there first")
	else:
		_fail("%d programs in build/windows/ (%s): there must be one" % [found.size(), ", ".join(found)])
	return ""


func _pack(zip: String) -> void:
	var packer := ZIPPacker.new()
	if packer.open(ProjectSettings.globalize_path(zip)) != OK:
		return _fail("%s could not be written" % zip)
	var count := 0
	for file in DirAccess.get_files_at(DIR):
		var from := FileAccess.open(DIR.path_join(file), FileAccess.READ)
		if from == null or packer.start_file(file) != OK:
			packer.close()
			return _fail("%s could not be packed" % file)
		while from.get_position() < from.get_length():
			packer.write_file(from.get_buffer(4 * 1024 * 1024))
		packer.close_file()
		count += 1
	packer.close()
	print("EXPORT packed: %d file(s) -> %s" % [count, zip.trim_prefix("res://")])
	quit(0)


func _check(program: String, zip: String) -> void:
	var path := DIR.path_join(program)
	var built := FileAccess.get_modified_time(path)
	var newer := _newer_than(built, "res://")
	if newer != "":
		return _fail("%s is older than %s: export the game again" % [program, newer.trim_prefix("res://")])

	var log := ProjectSettings.globalize_path("res://build/export-check.log")
	DirAccess.remove_absolute(log)
	var pid := OS.create_process(ProjectSettings.globalize_path(path), ["--headless", "--fixed-fps", "60", "--quit-after", str(FRAMES), "--log-file", log])
	if pid <= 0:
		return _fail("%s does not start" % program)
	var started := Time.get_ticks_msec()
	while OS.is_process_running(pid):
		if (Time.get_ticks_msec() - started) / 1000.0 > REAL_LIMIT_SECONDS:
			OS.kill(pid)
			return _fail("%s was still running after %d real seconds: the game hangs" % [program, int(REAL_LIMIT_SECONDS)])
		OS.delay_msec(100)
	var code := OS.get_process_exit_code(pid)
	var lines := FileAccess.get_file_as_string(log).split("\n", false)
	var errors: PackedStringArray = []
	for line in lines:
		if line.begins_with("SCRIPT ERROR") or (line.begins_with("ERROR:") and _is_missing(line)):
			errors.append(line.strip_edges())
	DirAccess.remove_absolute(log)
	if code != 0 or errors.size() > 0:
		# A release build that crashes says little: what it last printed is all there is.
		_fail("%s ended with exit code %d and %d error(s)" % [program, code, errors.size()], errors if errors.size() > 0 else lines.slice(-8))
		return

	if not FileAccess.file_exists(zip):
		return _fail("%s is missing: run this script with 'pack'" % zip.trim_prefix("res://"))
	if FileAccess.get_modified_time(zip) < built:
		return _fail("%s is older than the program: pack again" % zip.trim_prefix("res://"))
	var reader := ZIPReader.new()
	if reader.open(ProjectSettings.globalize_path(zip)) != OK or not reader.get_files().has(program):
		return _fail("%s does not hold %s: pack again" % [zip.trim_prefix("res://"), program])
	reader.close()
	print("EXPORT passed: %s starts by itself and ran %d frames with no script error; %s holds it" % [program, FRAMES, zip.trim_prefix("res://")])
	quit(0)


## True for an engine error that says a file of the game is not in the program.
func _is_missing(line: String) -> bool:
	for sign in ["Failed loading resource", "Failed to load", "Cannot open file", "No loader found", "Couldn't load project data"]:
		if line.contains(sign):
			return true
	return false


## The first game file under `dir` changed after `time`, or "".
func _newer_than(time: int, dir: String) -> String:
	for file in DirAccess.get_files_at(dir):
		if GAME_FILES.has(file.get_extension().to_lower()) and FileAccess.get_modified_time(dir.path_join(file)) > time:
			return dir.path_join(file)
	for sub in DirAccess.get_directories_at(dir):
		if sub.begins_with(".") or (dir == "res://" and NOT_GAME.has(sub)):
			continue
		var found := _newer_than(time, dir.path_join(sub))
		if found != "":
			return found
	return ""


func _fail(why: String, lines: PackedStringArray = []) -> void:
	printerr("EXPORT FAILED: %s" % why)
	for line in lines.slice(0, 20):
		printerr("  " + line)
	quit(1)
