extends SceneTree
## Checks that no scene, resource or script of the project is broken, whoever
## changed it and with whatever: it imports the project, reads every .tscn and
## .tres as text, and has Godot load every one of them and every script. Copied
## into the game project as tools/anticrunch_scenecheck.gd by the game-director
## skill; Anticrunch runs it before the play-check, as part of every item's
## done-check.
##
##   "$GODOT_BIN" --headless --path . --script res://tools/anticrunch_scenecheck.gd
##
## Why all three: Godot 4.7's --import exits with 0 and says nothing about an
## ext_resource that is gone, an id used twice or declared nowhere, a uid of no
## file, or a script whose parent is gone; on a first import it prints errors
## about a healthy project. So its exit code counts and its words do not. And a
## scene that lost a resource still loads, so what loads is read as well.
##
## Fails on, in a .tscn or .tres: a resource file that is not there; an id
## declared twice or not at all; a uid that is another file's, or not the uid of
## the file it stands beside; a uid two files have; a file cut short; a node
## whose parent, or a connection whose end, is not in the scene. In the
## project: an autoload that is not there, and a .gd file that does not compile,
## so also one whose parent is gone. Not looked at: what Godot itself does not
## scan (names that start with a dot, folders with a .gdignore or a project of
## their own), the files of addons/, and script templates.
##
## Exit 0 and "SCENECHECK passed", or 1 and one line for each problem. It needs
## Godot 4.5 or newer (the Logger class).
##
## The text check is adapted from check_godot_project.py of
## gamedev-skills/awesome-gamedev-agent-skills
## (skills/godot/godot-nodes-scenes/scripts/check_godot_project.py at commit
## 38c4a0267b7fc7e454a53186992ba30d209f04ac), Copyright 2026 Abhishek Barali and
## the awesome-gamedev-agent-skills contributors, licensed under the Apache
## License, Version 2.0 (http://www.apache.org/licenses/LICENSE-2.0). MODIFIED:
## rewritten in GDScript, cut down to the checks above, a wrong uid made an
## error, and the import and the loading added. See the NOTICE of
## godot-agent-skills.

const SELF := "res://tools/anticrunch_scenecheck.gd"
const PASSED := "SCENECHECK passed"
const MAX_SHOWN := 30
## What to do about a wrong uid: a file Godot saves headless gets the right ones, or none.
const SAVE_AGAIN := "Have Godot save the file again (a script with ResourceSaver.save(load(path), path)); do not type a uid"


## Keeps what Godot reports while one file is loaded. A warning is not an error.
class Errors extends Logger:
	var found: PackedStringArray = []
	var _lock := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, error_type: int, _script_backtraces: Array) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		_lock.lock()
		var said := rationale if rationale != "" else code
		found.append("%s:%d: %s" % [file, line, said] if error_type == ERROR_TYPE_SCRIPT else said)
		_lock.unlock()

	func take() -> PackedStringArray:
		_lock.lock()
		var taken := found
		found = []
		_lock.unlock()
		return taken


## One [tag key=value ...] line of a scene or resource file.
class Section:
	var tag := ""
	var attrs := {}
	var line := 0
	var at := 0


var _errors := Errors.new()
var _problems: PackedStringArray = []
## Every file of the project, as the keys: path -> true.
var _files := {}
## What lies in each folder asked about: { files, folders }.
var _folders := {}
## What each text file holds: { sections: Array[Section], refs: Array, cut: String }.
var _parsed := {}
var _uid_of := {}
var _file_of := {}
## Files whose uid is made anew on every computer: the project keeps it out of git.
var _own_uid := {}
var _trees := {}
var _tokens := RegEx.create_from_string("\"|\\n|[\\[\\](){}]|\\b(?:ExtResource|SubResource)\\b")
var _name_only := RegEx.create_from_string("^[A-Za-z_][\\w/.]*$")
var _ref := RegEx.create_from_string("(ExtResource|SubResource)\\s*\\(\\s*(?:\"((?:[^\"\\\\]|\\\\.)*)\"|(\\d+))\\s*\\)")


func _initialize() -> void:
	if OS.get_cmdline_user_args().has("check"):
		_check()
	else:
		_import_then_check()


## Godot reads its list of class names and uids when it starts, so the check runs
## in a Godot started after the import.
func _import_then_check() -> void:
	var here := ProjectSettings.globalize_path("res://")
	var said: Array = []
	var code := OS.execute(OS.get_executable_path(), ["--headless", "--path", here, "--import"], said, true)
	if code != 0:
		printerr("SCENECHECK FAILED: the headless import ended with code %d" % code)
		printerr(str(said[0] if said.size() > 0 else "").right(3000))
		quit(1)
		return
	said = []
	code = OS.execute(OS.get_executable_path(), ["--headless", "--path", here, "--script", SELF, "--", "check"], said, true)
	var text := str(said[0] if said.size() > 0 else "")
	var ended := false
	for line in text.split("\n"):
		# Godot's own lines about a broken file are in the problems already.
		if line.begins_with("SCENECHECK") or line.begins_with("  - "):
			print(line.strip_edges(false))
			ended = ended or line.begins_with(PASSED)
	if code == 0 and ended:
		quit(0)
		return
	if not text.contains("SCENECHECK FAILED"):
		printerr("SCENECHECK FAILED: the check ended with code %d before it was through" % code)
		printerr(text.right(3000))
	quit(1)


func _check() -> void:
	OS.add_logger(_errors)
	_list("res://")
	_index_uids()
	var scenes := 0
	var scripts := 0
	for path: String in _files:
		if _is_text(path) and not _is_others(path):
			scenes += 1
			_check_text(path)
	for path: String in _files:
		if not _is_others(path) and (_is_text(path) or path.ends_with(".gd")):
			scripts += 1 if path.ends_with(".gd") else 0
			_check_loads(path)
	_check_autoloads()
	if _problems.is_empty():
		print("%s: %d scenes and resources, %d scripts" % [PASSED, scenes, scripts])
		quit(0)
		return
	print("SCENECHECK FAILED: %d problem(s)" % _problems.size())
	for problem in _problems.slice(0, MAX_SHOWN):
		print("  - " + problem)
	if _problems.size() > MAX_SHOWN:
		print("  - and %d more" % (_problems.size() - MAX_SHOWN))
	quit(1)


func _problem(path: String, line: int, what: String) -> void:
	var text := "%s:%d: %s" % [path.trim_prefix("res://"), line, what] if line > 0 else "%s: %s" % [path.trim_prefix("res://"), what]
	if not _problems.has(text):
		_problems.append(text)


# ----- the project's files -----------------------------------------------------


func _list(folder: String) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		_problem(folder, 0, "the folder could not be read")
		return
	var names := _names(folder)
	var files: PackedStringArray = names.files
	if folder != "res://" and (files.has(".gdignore") or files.has("project.godot")):
		return
	for file in files:
		if not file.begins_with("."):
			_files[folder.path_join(file)] = true
	for sub: String in names.folders:
		if not sub.begins_with(".") and not dir.is_link(sub):
			_list(folder.path_join(sub))


func _names(folder: String) -> Dictionary:
	if not _folders.has(folder):
		var dir := DirAccess.open(folder)
		if dir != null:
			dir.include_hidden = true
		_folders[folder] = {"files": dir.get_files(), "folders": dir.get_directories()} if dir != null else {"files": PackedStringArray(), "folders": PackedStringArray()}
	return _folders[folder]


func _is_text(path: String) -> bool:
	return path.get_extension().to_lower() in ["tscn", "tres"]


## An addon's files are its author's, and a script template is no script yet.
func _is_others(path: String) -> bool:
	var templates := str(ProjectSettings.get_setting("editor/script/templates_search_path", "")).trim_suffix("/")
	return path.begins_with("res://addons/") or (templates.length() > "res://".length() and path.begins_with(templates + "/"))


func _read(path: String) -> String:
	return FileAccess.get_file_as_string(path).replace("\r\n", "\n").replace("\r", "\n")


## Whether a file is there by exactly this name. Windows opens it under any letter
## case; an exported game does not. Gives the name on the disk, or "".
func _on_disk(path: String) -> String:
	if not path.begins_with("res://"):
		return path if FileAccess.file_exists(path) else ""
	var found := "res://"
	var parts := path.trim_prefix("res://").split("/", false)
	for index in parts.size():
		var names: PackedStringArray = _names(found).files if index == parts.size() - 1 else _names(found).folders
		var name := parts[index]
		if not names.has(name):
			name = ""
			for other in names:
				if other.to_lower() == parts[index].to_lower():
					name = other
		if name == "":
			return ""
		found = found.path_join(name)
	return found


# ----- uids --------------------------------------------------------------------


func _index_uids() -> void:
	var kept := _kept_out_of_git()
	var import_uid := RegEx.create_from_string("(?m)^uid=\"(uid://[^\"]+)\"")
	for path: String in _files:
		if _is_text(path):
			var sections: Array = _parse(path).sections
			if sections.size() > 0:
				_claim(str(sections[0].attrs.get("uid", "")), path, false)
		elif path.ends_with(".uid") and _files.has(path.trim_suffix(".uid")):
			_claim(_read(path).strip_edges(), path.trim_suffix(".uid"), kept.has("*.uid"))
		elif path.ends_with(".import") and _files.has(path.trim_suffix(".import")):
			var found := import_uid.search(_read(path))
			if found:
				_claim(found.get_string(1), path.trim_suffix(".import"), kept.has("*.import"))


func _claim(uid: String, path: String, own: bool) -> void:
	if not uid.begins_with("uid://"):
		return
	if _file_of.has(uid) and _file_of[uid] != path:
		_problem(path, 0, "it has the uid of %s (%s). Two files with one uid: Godot loads only one of them. %s; of a script, delete the copy's .uid file" % [_file_of[uid], uid, SAVE_AGAIN])
		return
	_file_of[uid] = path
	_uid_of[path] = uid
	if own:
		_own_uid[path] = true


## The file with this uid, or "". A binary resource keeps its uid inside: for
## those, what Godot noted at the import is asked.
func _owner(uid: String) -> String:
	if _file_of.has(uid):
		return _file_of[uid]
	var id := ResourceUID.text_to_id(uid) if uid.begins_with("uid://") else ResourceUID.INVALID_ID
	if id == ResourceUID.INVALID_ID or not ResourceUID.has_id(id):
		return ""
	var path := ResourceUID.get_id_path(id)
	return "" if _uid_of.has(path) else _on_disk(path)


## The patterns among *.uid and *.import that a .gitignore of the project names.
func _kept_out_of_git() -> PackedStringArray:
	var kept: PackedStringArray = []
	var folder := ProjectSettings.globalize_path("res://").trim_suffix("/")
	for _up in 8:
		for line in _read(folder.path_join(".gitignore")).split("\n") if FileAccess.file_exists(folder.path_join(".gitignore")) else PackedStringArray():
			var pattern := line.strip_edges().trim_prefix("/").trim_prefix("**/")
			if pattern in ["*.uid", "*.import"]:
				kept.append(pattern)
		if DirAccess.dir_exists_absolute(folder.path_join(".git")) or FileAccess.file_exists(folder.path_join(".git")) or folder == folder.get_base_dir():
			break
		folder = folder.get_base_dir()
	return kept


# ----- a file as text ----------------------------------------------------------


func _parse(path: String) -> Dictionary:
	if not _parsed.has(path):
		_parsed[path] = _parse_text(_read(path))
	return _parsed[path]


## Splits a .tscn or .tres into its section lines and its ExtResource and
## SubResource uses. What is inside a string (a built-in script, a shader) is
## neither.
func _parse_text(text: String) -> Dictionary:
	var sections: Array[Section] = []
	var refs: Array = []
	var cut := ""
	var line := 1
	var depth := 0
	var pos := 0
	var fresh := true
	while pos < text.length():
		if fresh and depth == 0:
			var start := pos
			while start < text.length() and text[start] in [" ", "\t"]:
				start += 1
			if start < text.length() and text[start] == "[":
				sections.append(_section(text, start, line))
			elif start < text.length() and text[start] == ";":
				var end_of_line := text.find("\n", start)
				pos = text.length() if end_of_line == -1 else end_of_line
				fresh = false
				continue
		fresh = false
		var found := _tokens.search(text, pos)
		if found == null:
			break
		var at := found.get_start()
		match found.get_string():
			"\"":
				var end := _string_end(text, at + 1)
				if end == -1:
					cut = "a text that starts in line %d has no end" % line
					break
				line += text.count("\n", at, end)
				pos = end
			"\n":
				line += 1
				pos = at + 1
				fresh = true
			"[", "(", "{":
				depth += 1
				pos = at + 1
			"]", ")", "}":
				depth = maxi(0, depth - 1)
				pos = at + 1
			_:
				var use := _ref.search(text, at)
				if use != null and use.get_start() == at:
					refs.append({"kind": use.get_string(1), "id": use.get_string(2) if use.get_start(2) >= 0 else use.get_string(3), "line": line, "at": at})
					pos = use.get_end()
				else:
					pos = found.get_end()
	if cut == "" and depth > 0:
		cut = "a bracket is opened and never closed"
	if cut == "":
		var last := text.strip_edges(false, true).get_slice("\n", text.strip_edges(false, true).count("\n"))
		if _name_only.search(last) != null:
			cut = "it ends in \"%s\", a property with no value" % last
	return {"sections": sections, "refs": refs, "cut": cut}


## The place after the quote that closes a string, or -1 when none does.
func _string_end(text: String, from: int) -> int:
	while true:
		var quote := text.find("\"", from)
		if quote == -1:
			return -1
		var slashes := 0
		while quote - 1 - slashes >= from and text[quote - 1 - slashes] == "\\":
			slashes += 1
		if slashes % 2 == 0:
			return quote + 1
		from = quote + 1
	return -1


func _section(text: String, at: int, line: int) -> Section:
	var section := Section.new()
	section.line = line
	section.at = at
	var pos := at + 1
	var start := pos
	while pos < text.length() and not text[pos] in [" ", "\t", "]", "\n"]:
		pos += 1
	section.tag = text.substr(start, pos - start)
	while pos < text.length() and not text[pos] in ["]", "\n"]:
		if text[pos] in [" ", "\t"]:
			pos += 1
			continue
		start = pos
		while pos < text.length() and not text[pos] in ["=", " ", "\t", "]", "\n"]:
			pos += 1
		var key := text.substr(start, pos - start)
		if pos >= text.length() or text[pos] != "=":
			break
		pos += 1
		start = pos
		var open := 0
		while pos < text.length():
			var here := text[pos]
			if here == "\"":
				var end := _string_end(text, pos + 1)
				pos = text.length() if end == -1 else end
				continue
			if here in ["(", "[", "{"]:
				open += 1
			elif open > 0 and here in [")", "]", "}"]:
				open -= 1
			elif open == 0 and here in [" ", "\t", "]", "\n"]:
				break
			pos += 1
		var value := text.substr(start, pos - start)
		if value.length() >= 2 and value.begins_with("\"") and value.ends_with("\""):
			value = value.substr(1, value.length() - 2).c_unescape()
		section.attrs[key] = value
	return section


func _check_text(path: String) -> void:
	var parsed := _parse(path)
	var sections: Array = parsed.sections
	if parsed.cut != "":
		_problem(path, 0, "the file is cut short: %s" % parsed.cut)
	var head: String = sections[0].tag if sections.size() > 0 else ""
	var scene := path.get_extension().to_lower() == "tscn"
	if head != ("gd_scene" if scene else "gd_resource"):
		_problem(path, 0, "it does not start with [%s ...]: the file is empty, cut short or no Godot file" % ("gd_scene" if scene else "gd_resource"))
		return
	if not sections.any(func(s: Section) -> bool: return s.tag == ("node" if scene else "resource")):
		_problem(path, 0, "it has no %s: the file is cut short" % ("[node]" if scene else "[resource]"))
	var ext := {}
	var sub := {}
	for section: Section in sections:
		if section.tag != "ext_resource" and section.tag != "sub_resource":
			continue
		var ids := ext if section.tag == "ext_resource" else sub
		var id := str(section.attrs.get("id", ""))
		if id == "":
			_problem(path, section.line, "this [%s] has no id" % section.tag)
		elif ids.has(id):
			_problem(path, section.line, "the %s id \"%s\" is declared twice (first in line %d): what uses it gets only the last one" % [section.tag, id, ids[id].line])
		else:
			ids[id] = section
		if section.tag == "ext_resource":
			_check_ext(path, section)
	for use: Dictionary in parsed.refs:
		var tag := "ext_resource" if use.kind == "ExtResource" else "sub_resource"
		var declared: Section = (ext if tag == "ext_resource" else sub).get(use.id)
		if declared == null:
			_problem(path, use.line, "%s(\"%s\") is used, and no [%s] has that id" % [use.kind, use.id, tag])
		elif declared.at > use.at:
			_problem(path, use.line, "%s(\"%s\") is used before its [%s] in line %d" % [use.kind, use.id, tag, declared.line])
	if scene:
		_tree(path, true)


func _check_ext(path: String, section: Section) -> void:
	var uid := str(section.attrs.get("uid", ""))
	var named := _ext_path(path, section)
	if named == "" and uid == "":
		_problem(path, section.line, "this [ext_resource] has no path")
		return
	var there := _on_disk(named) if named != "" else ""
	var owner := _owner(uid)
	if there == "":
		# A file that was moved in the editor is found by its uid, whatever the path still says.
		if owner == "":
			_problem(path, section.line, "%s is not there%s" % [named, " and no file has %s" % uid if uid != "" else ""])
		return
	if there != named:
		_problem(path, section.line, "%s is %s on the disk: the letter case differs, and an exported game does not find it" % [named, there])
	if uid == "" or owner == there:
		return
	if owner != "":
		_problem(path, section.line, "%s is the uid of %s, not of %s: Godot loads the first. %s" % [uid, owner, there, SAVE_AGAIN])
	elif _uid_of.has(there) and not _own_uid.has(there):
		_problem(path, section.line, "%s is no file's uid; %s has %s. %s" % [uid, there, _uid_of[there], SAVE_AGAIN])


## The file an [ext_resource] names by its path.
func _ext_path(path: String, section: Section) -> String:
	var named := str(section.attrs.get("path", "")).get_slice("::", 0)
	if named == "" or named.begins_with("uid://"):
		return ""
	return (named if named.contains("://") else path.get_base_dir().path_join(named)).simplify_path()


# ----- the nodes of a scene ----------------------------------------------------


## The paths of a scene's nodes from its root, and under which of them there may
## be nodes this cannot see (those of an imported model). Null when the file is
## no text scene. With `report`, says what does not fit.
func _tree(path: String, report := false) -> Variant:
	if path.get_extension().to_lower() != "tscn" or not _files.has(path):
		return null
	if _trees.has(path) and not report:
		return _trees[path]
	# A scene that holds itself ends here. Godot refuses to load it.
	_trees[path] = null
	var known := {}
	var unseen := {}
	var lost := {}
	var ext := {}
	var roots := 0
	for section: Section in _parse(path).sections:
		if section.tag == "ext_resource":
			ext[str(section.attrs.get("id", ""))] = section
		elif section.tag == "node":
			var name := str(section.attrs.get("name", ""))
			var full := ""
			if section.attrs.has("parent"):
				var parent := _node_path(str(section.attrs.parent))
				full = name if parent == "" else parent + "/" + name
				if report and not _has_node(parent, known, unseen) and not section.attrs.has("parent_id_path"):
					_problem(path, section.line, "the node \"%s\" has the parent \"%s\", and no node before it has that path: Godot leaves it out" % [name, section.attrs.parent])
					lost[name] = true
				known[full] = true
			else:
				roots += 1
				if report and roots == 2:
					_problem(path, section.line, "the node \"%s\" has no parent, and the scene has a root already" % name)
			if section.attrs.has("instance"):
				var use := _ref.search(str(section.attrs.instance))
				var inner: Variant = _tree(_target(path, ext.get(use.get_string(2)))) if use != null and ext.has(use.get_string(2)) else null
				if inner == null:
					unseen[full] = true
				else:
					for node: String in inner.known:
						known[node if full == "" else full + "/" + node] = true
					for node: String in inner.unseen:
						unseen[full if node == "" else (node if full == "" else full + "/" + node)] = true
			elif section.attrs.has("instance_placeholder"):
				unseen[full] = true
		elif section.tag == "connection" and report:
			for end: String in ["from", "to"]:
				var node := _node_path(str(section.attrs.get(end, ".")))
				if _has_node(node, known, unseen) or section.attrs.has(end + "_uid_path"):
					continue
				# Under a node that was reported already.
				if not Array(node.split("/")).any(func(part: String) -> bool: return lost.has(part)):
					_problem(path, section.line, "the connection of \"%s\" has %s=\"%s\", and no node has that path: Godot drops it" % [section.attrs.get("signal", ""), end, section.attrs.get(end, "")])
	_trees[path] = {"known": known, "unseen": unseen}
	return _trees[path]


## The file Godot loads for an [ext_resource]: the one with its uid, else the one at its path.
func _target(path: String, section: Section) -> String:
	var owner := _owner(str(section.attrs.get("uid", "")))
	return owner if owner != "" else _ext_path(path, section)


func _node_path(value: String) -> String:
	return "" if value == "." else value.trim_prefix("./")


func _has_node(node: String, known: Dictionary, unseen: Dictionary) -> bool:
	# A path out of the scene, or to a unique name, is not followed.
	if node == "" or known.has(node) or node.begins_with("..") or node.begins_with("/") or node.contains("%"):
		return true
	return unseen.keys().any(func(above: String) -> bool: return above == "" or node.begins_with(above + "/"))


# ----- as Godot loads it -------------------------------------------------------


func _check_loads(path: String) -> void:
	_errors.take()
	var loaded: Resource = ResourceLoader.load(path)
	var said := _errors.take()
	var script := loaded as GDScript
	if loaded != null and (script == null or script.can_instantiate()):
		return
	if script != null and said.is_empty():
		# An earlier file needed it, and Godot said then what is wrong with it.
		script.reload()
		said = _errors.take()
	var why := "; ".join(said.slice(0, 3)).replace("\n", " ")
	_problem(path, 0, "%s%s" % ["the script does not compile" if path.ends_with(".gd") else "Godot cannot load it", ": " + why if why != "" else ""])


func _check_autoloads() -> void:
	for property in ProjectSettings.get_property_list():
		var name: String = property.name
		if not name.begins_with("autoload/"):
			continue
		var path := str(ProjectSettings.get_setting(name)).trim_prefix("*")
		var file: String = _file_of.get(path, "") if path.begins_with("uid://") else path
		if file == "" or _on_disk(file) == "":
			_problem("res://project.godot", 0, "the autoload %s is %s, which is not there" % [name.trim_prefix("autoload/"), path])
