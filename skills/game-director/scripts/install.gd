extends SceneTree
## Copies Anticrunch's scripts that sit beside this file into the game project:
## res://tools/anticrunch_scenecheck.gd and res://tools/anticrunch_playcheck.gd, which
## check every work item, res://tools/anticrunch_capture.gd, which photographs it, res://tools/anticrunch_art.gd, which turns a
## generated picture into what the game draws, res://tools/anticrunch_export.gd,
## which packs and checks the exported game, and the checks of a Polished MVP:
## res://tools/anticrunch_states.gd, which plays the game through its screens and judges
## them, and res://tools/anticrunch_placeholders.gd, which lists the stand-ins left. Run
## it from the project folder, by this file's full path:
##
##   "$GODOT_BIN" --headless --path . --script "<folder of the SKILL.md>/scripts/install.gd"
##
## It overwrites the copies, which are never edited, and touches nothing else.

const FILES := ["anticrunch_scenecheck.gd", "anticrunch_playcheck.gd", "anticrunch_capture.gd", "anticrunch_art.gd", "anticrunch_export.gd",
		"anticrunch_states.gd", "anticrunch_placeholders.gd"]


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
		print("INSTALL anticrunch tools: %d scripts -> tools" % FILES.size())
	quit(1 if failed > 0 else 0)
