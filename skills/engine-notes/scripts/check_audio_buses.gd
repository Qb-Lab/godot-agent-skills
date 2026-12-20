# Headless check that every audio bus a Godot 4 game names is in the bus layout the engine loads
# (audio/buses/default_bus_layout). A player whose bus is not there plays on Master without an
# error, and AudioServer.get_bus_index() returns -1, so a wrong name goes unnoticed until someone
# listens. Adapted from check_audio_buses.gd of the skill godot-audio of
# awesome-gamedev-agent-skills (Apache-2.0), and MODIFIED: see the pack's NOTICE.
#
#   "$GODOT_BIN" --headless --path . --script "<engine-notes folder>/scripts/check_audio_buses.gd"
#
# Exits with 0 when every name is known and 1 when one is not (each named with its file and line).
# It reads .tscn, .tres and .gd text for `bus = "Name"`, `bus = &"Name"`, `get_bus_index("Name")` and
# `get_bus_index(&"Name")`; names made at run time are not seen. res://tools, res://addons and what
# Godot ignores are left out.
extends SceneTree

const PATTERN := "(?:\\bbus\\s*=\\s*&?|get_bus_index\\(\\s*&?)\"([^\"]+)\""


func _initialize() -> void:
	var known := {}
	for bus in AudioServer.bus_count:
		known[AudioServer.get_bus_name(bus)] = true
	var regex := RegEx.create_from_string(PATTERN)
	var unknown := 0
	for path in project_files("res://", true):
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for number in lines.size():
			for found in regex.search_all(lines[number]):
				var bus := found.get_string(1)
				if not known.has(bus):
					unknown += 1
					printerr("BUSES %s:%d: the bus \"%s\" is not in the layout" % [path, number + 1, bus])
	print("BUSES in the layout: %s; unknown names: %d" % [", ".join(known.keys()), unknown])
	quit(1 if unknown > 0 else 0)


func project_files(dir: String, top: bool) -> PackedStringArray:
	var out := PackedStringArray()
	if FileAccess.file_exists(dir.path_join(".gdignore")):
		return out
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() in ["tscn", "tres", "gd"]:
			out.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if sub.begins_with(".") or (top and sub in ["tools", "addons"]):
			continue
		out.append_array(project_files(dir.path_join(sub), false))
	return out
