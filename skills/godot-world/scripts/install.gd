extends SceneTree
## Copies the godot-world scripts that sit beside this file into the game
## project: res://world/scripts/. Run it from the project folder, by this
## file's full path:
##
##   "$GODOT_BIN" --headless --path . --script "<folder of the SKILL.md>/scripts/install.gd"
##
## It overwrites the three copies, which are never edited, and touches nothing else.

const FILES := ["world.gd", "screenshot.gd", "check_world.gd"]


func _init() -> void:
	var from := (get_script() as Script).resource_path.get_base_dir()
	var failed := 0
	DirAccess.make_dir_recursive_absolute("res://world/scripts")
	DirAccess.make_dir_recursive_absolute("res://world/screenshots")
	for file in FILES:
		var text := FileAccess.get_file_as_string(from.path_join(file))
		var out := FileAccess.open("res://world/scripts/" + file, FileAccess.WRITE) if text != "" else null
		if out == null:
			printerr("INSTALL ERROR: %s could not be copied from %s" % [file, from])
			failed += 1
			continue
		out.store_string(text)
		out.close()
	# Keeps Godot from importing the screenshots as textures of the game.
	var ignore := "res://world/screenshots/.gdignore"
	if not FileAccess.file_exists(ignore):
		FileAccess.open(ignore, FileAccess.WRITE)
	if failed == 0:
		print("INSTALL godot-world: %d scripts -> world/scripts" % FILES.size())
	quit(1 if failed > 0 else 0)
