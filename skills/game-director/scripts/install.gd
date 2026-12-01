extends SceneTree
## Copies Kiln's two checking scripts that sit beside this file into the game
## project: res://tools/kiln_playcheck.gd and res://tools/kiln_capture.gd. Run
## it from the project folder, by this file's full path:
##
##   "$GODOT_BIN" --headless --path . --script "<folder of the SKILL.md>/scripts/install.gd"
##
## It overwrites the two copies, which are never edited, and touches nothing else.

const FILES := ["kiln_playcheck.gd", "kiln_capture.gd"]


func _init() -> void:
	var from := (get_script() as Script).resource_path.get_base_dir()
	var failed := 0
	DirAccess.make_dir_recursive_absolute("res://tools")
	for file in FILES:
		var text := FileAccess.get_file_as_string(from.path_join(file))
		var out := FileAccess.open("res://tools/" + file, FileAccess.WRITE) if text != "" else null
		if out == null:
			printerr("INSTALL ERROR: %s could not be copied from %s" % [file, from])
			failed += 1
			continue
		out.store_string(text)
		out.close()
	if failed == 0:
		print("INSTALL kiln tools: %d scripts -> tools" % FILES.size())
	quit(1 if failed > 0 else 0)
