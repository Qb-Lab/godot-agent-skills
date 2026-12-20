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
## the file it stands beside; a uid two files have; a file cut short; a comment that
## is none and swallows the property after it; whatever Godot itself reports while
## it loads the file. In a scene also what Godot drops or replaces without a word:
## a node with no parent or no type, or of a type there is not; an instance of what
## is no scene; a script for another type of node; a property the type does not
## have, or a value of the wrong kind; a connection whose ends, signal or method
## are not there. In the project: an autoload that is not there, and a .gd file
## that does not compile, so also one whose parent is gone. Not looked at: what
## Godot itself does not scan (names that start with a dot, folders with a
## .gdignore or a project of their own), script templates, and the files of
## addons/ but those the project autoloads.
##
## No scene is instantiated. That would run the constructors of the game's scripts
## outside the game, where they may fail, write or quit for reasons of their own.
## What Godot read of a scene (SceneState) and what it knows of its own types
## (ClassDB) say the same; the only objects made are bare ones of Godot's types.
##
## What Godot makes of a file can depend on what it loaded before: a script loaded
## ahead of the scene that uses it, and that it preloads itself, leaves the scene
## without its script, and the other way round all is well. So the main scene is
## loaded first, then the other scenes, then the scripts; and what is found then
## counts only when no order is free of it (_stands).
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
## error, and the import, the loading and the check of nodes, properties and
## connections against Godot's own types added. See the NOTICE of
## godot-agent-skills.

const SELF := "res://tools/anticrunch_scenecheck.gd"
const PASSED := "SCENECHECK passed"
const MAX_SHOWN := 30
## How long findings are tried in other orders once one is certain.
const DOUBT_MSEC := 60000
## How long one other order may take.
const ORDER_MSEC := 60000
## What Godot says when a file, or something it needs, cannot be read.
const LOADING: Array[String] = ["Parse Error", "Failed loading", "Failed to load", "No loader found", "Error loading", "Can't load", "Cannot load", "Cannot open", "Can't open", "Unable to open", "Cannot get class"]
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
## What each text file holds: see _parse_text.
var _parsed := {}
var _uid_of := {}
var _file_of := {}
## Files whose uid is made anew on every computer: the project keeps it out of git.
var _own_uid := {}
var _trees := {}
var _renamed := {}
## The nodes of each scene asked about by their paths: { scene, at: { path: index } }.
var _places := {}
## Whether there are scripts in C# and this Godot has none: it then says of their
## nodes that they have no script, so what one lacks is no finding.
var _blind_to_csharp := false
## The files under addons/ that the project itself autoloads.
var _autoloaded := {}
## The properties of each of Godot's own types that was asked about.
var _known := {}
var _tokens := RegEx.create_from_string("\"|\\n|;|#|//|[\\[\\](){}]|\\b(?:ExtResource|SubResource)\\b")
var _complaint := RegEx.create_from_string("(res://[^:\\n]+):\\d+ - Parse Error")
var _number := RegEx.create_from_string("\\d")
var _ref := RegEx.create_from_string("(ExtResource|SubResource)\\s*\\(\\s*(?:\"((?:[^\"\\\\]|\\\\.)*)\"|(\\d+))\\s*\\)")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("order"):
		_check_order(args.slice(args.find("order") + 1))
	elif args.has("check"):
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


func _look() -> void:
	OS.add_logger(_errors)
	_list("res://")
	_index_uids()
	_check_autoloads()
	_blind_to_csharp = not ClassDB.class_exists("CSharpScript") and _files.keys().any(func(path: String) -> bool: return path.ends_with(".cs"))


func _check() -> void:
	_look()
	# What is wrong in a file's text is wrong in any order.
	var broken := {}
	var scenes := 0
	var scripts := 0
	for path: String in _files:
		if _is_text(path) and not _is_others(path):
			scenes += 1
			var before := _problems.size()
			_check_text(path)
			if _problems.size() > before:
				broken[path] = true
	var main := _main_scene()
	var order: Array = _files.keys().filter(func(path: String) -> bool: return not _is_others(path) and (_is_text(path) or path.ends_with(".gd")))
	scripts = order.filter(func(path: String) -> bool: return path.ends_with(".gd")).size()
	var sure := _problems
	var doubts := {}
	for turn in 4:
		for path: String in order:
			if turn == (0 if path == main else 1 if path.ends_with(".tscn") else 3 if path.ends_with(".gd") else 2):
				_problems = []
				_check_loads(path)
				if not _problems.is_empty():
					doubts[path] = _problems
	_problems = sure
	var started := Time.get_ticks_msec()
	for path: String in doubts:
		# Once something is certain the check has failed: the rest is looked at for a while only.
		if broken.has(path):
			_problems.append_array(doubts[path])
		elif _problems.is_empty() or Time.get_ticks_msec() - started < DOUBT_MSEC:
			_problems.append_array(_stands(path, doubts[path], main))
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


## What of these findings about a file is left when a fresh Godot loads it by itself,
## after the main scene, and after each file that Godot named in its complaint.
## Nothing, when one of these orders is free of every finding: then it was the
## order of this check. The main scene is always the first a game loads, so for it
## no other order counts.
func _stands(path: String, found: PackedStringArray, main: String) -> PackedStringArray:
	var orders := [[path]]
	if main != "" and path != main:
		orders.append([main, path])
	var left := found
	var at := 0
	while at < orders.size():
		var said: Array = []
		var args := ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--script", SELF, "--", "order"]
		args.append_array(orders[at])
		var code := OS.execute(OS.get_executable_path(), args, said, true)
		var lines: PackedStringArray = []
		for line in str(said[0] if said.size() > 0 else "").split("\n"):
			if code == 0 and line.begins_with(PASSED):
				return []
			if line.begins_with("  - "):
				lines.append(line.trim_prefix("  - ").strip_edges())
		if at == 0:
			# What another file's order put on top of it is left out, when that can be told.
			var same := PackedStringArray(Array(found).filter(func(one: String) -> bool: return lines.has(one)))
			left = same if not same.is_empty() else found
		if path != main:
			for named in _complaint.search_all("\n".join(found) + "\n" + "\n".join(lines)):
				var other := named.get_string(1)
				if other != path and _files.has(other) and orders.size() < 6 and not orders.has([other, path]):
					orders.append([other, path])
		at += 1
	return left


## Loads these files in this order, and fails on anything that is wrong by then.
func _check_order(order: PackedStringArray) -> void:
	# One that hangs is ended from the side, and has then not been free of the finding.
	var ended := [false]
	var clock := Thread.new()
	clock.start(func() -> void:
		var started := Time.get_ticks_msec()
		while not ended[0]:
			if Time.get_ticks_msec() - started > ORDER_MSEC:
				OS.kill(OS.get_process_id())
			OS.delay_msec(50))
	_look()
	_problems = []
	for path in order:
		_check_loads(path)
	for path: String in _files:
		if path.ends_with(".gd") and not _is_others(path) and ResourceLoader.has_cached(path):
			_check_preloads(path, ResourceLoader.load(path) as GDScript)
	for problem in _problems:
		print("  - " + problem)
	if _problems.is_empty():
		print(PASSED)
	ended[0] = true
	clock.wait_to_finish()
	quit(0 if _problems.is_empty() else 1)


func _main_scene() -> String:
	var main := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	main = _owner(main) if main.begins_with("uid://") else main
	return main if _files.has(main) else ""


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


## An addon's files are its author's, but for one the project starts with itself.
## A script template is no script yet.
func _is_others(path: String) -> bool:
	if _autoloaded.has(path):
		return false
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


## Splits a .tscn or .tres into its section lines, the properties under them, its
## ExtResource and SubResource uses, and the lines that are none of these
## (`stray`). What is inside a string (a built-in script, a shader) is nothing.
func _parse_text(text: String) -> Dictionary:
	var sections: Array[Section] = []
	var refs: Array = []
	var props: Array = []
	var stray: Array = []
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
			var rest := text.substr(start, _line_end(text, start) - start)
			if not props.is_empty() and props[-1].end == -1 and rest != "":
				props[-1].end = start
			if rest.begins_with("["):
				sections.append(_section(text, start, line))
			elif rest.contains("=") and not rest[0] in [";", "#"] and not rest.begins_with("//"):
				props.append({"name": rest.get_slice("=", 0).strip_edges().trim_prefix("\"").trim_suffix("\""), "line": line, "section": sections.size() - 1, "at": start + rest.find("=") + 1, "end": -1})
			elif rest != "" and not rest[0] in [";", "#"] and not rest.begins_with("//"):
				if text.substr(_line_end(text, start)).strip_edges() == "":
					cut = "it ends in \"%s\", a property with no value" % rest.left(60)
				else:
					stray.append({"line": line, "what": "\"%s\" is no property: it has no =" % rest.left(60)})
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
			";":
				pos = _line_end(text, at)
			"#", "//" when not props.is_empty() and at < props[-1].at and at > 0 and not text[at - 1] in [" ", "\t", "\n"]:
				# In the name of a property, as in metadata/a#b.
				pos = found.get_end()
			"#", "//":
				stray.append({"line": line, "what": "\"%s\" is no comment, only ; starts one: Godot reads it as part of the next property's name, and loses that property" % text.substr(at, _line_end(text, at) - at).left(60)})
				pos = _line_end(text, at)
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
	if not props.is_empty() and props[-1].end == -1:
		props[-1].end = text.length()
	return {"text": text, "sections": sections, "props": props, "refs": refs, "stray": stray, "cut": cut}


func _line_end(text: String, from: int) -> int:
	var end := text.find("\n", from)
	return text.length() if end == -1 else end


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
		while pos < text.length() and text[pos] in [" ", "\t"]:
			pos += 1
		if pos >= text.length() or text[pos] != "=":
			break
		pos += 1
		while pos < text.length() and text[pos] in [" ", "\t"]:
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
	for found: Dictionary in parsed.stray:
		_problem(path, found.line, found.what)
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
	# A scene that holds itself ends here. Godot reports it when it loads the file.
	_trees[path] = null
	var known := {}
	var unseen := {}
	var lost := {}
	# The nodes that the scenes used here bring, and those this file makes.
	var brought := {}
	var made := {}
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
				var makes: bool = section.attrs.has("type") or section.attrs.has("instance") or section.attrs.has("instance_placeholder")
				if report and roots == 0:
					roots = 1
					_problem(path, section.line, "the first node, \"%s\", has a parent. It is the root and must have none, or Godot cannot make the scene" % name)
				elif report and not _has_node(parent, known, unseen) and not section.attrs.has("parent_id_path"):
					_problem(path, section.line, "the node \"%s\" has the parent \"%s\", and no node before it has that path: Godot leaves it out" % [name, section.attrs.parent])
					lost[name] = true
				elif report and makes and made.has(full):
					_problem(path, section.line, "the node \"%s\" is there already (line %d): Godot gives this one another name" % [full, made[full]])
				elif report and not makes and not brought.has(full) and not _is_under(full, unseen) and not section.attrs.has("parent_id_path"):
					_problem(path, section.line, "the node \"%s\" has no type and no instance, and no scene used here brings a node of that path: Godot leaves it out" % full)
				if makes:
					made[full] = section.line
				known[full] = true
			else:
				roots += 1
				if report and roots == 2:
					_problem(path, section.line, "the node \"%s\" has no parent, and the scene has a root already" % name)
				elif report and not section.attrs.has("type") and not section.attrs.has("instance"):
					_problem(path, section.line, "the root \"%s\" has no type and no instance" % name)
			if section.attrs.has("instance"):
				var use := _ref.search(str(section.attrs.instance))
				var inner: Variant = _tree(_target(path, ext.get(use.get_string(2)))) if use != null and ext.has(use.get_string(2)) else null
				if inner == null:
					unseen[full] = true
				else:
					for node: String in inner.known:
						known[node if full == "" else full + "/" + node] = true
						brought[node if full == "" else full + "/" + node] = true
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
	return _is_under(node, unseen)


func _is_under(node: String, unseen: Dictionary) -> bool:
	return unseen.keys().any(func(above: String) -> bool: return above == "" or node.begins_with(above + "/"))


# ----- as Godot loads it -------------------------------------------------------


func _check_loads(path: String) -> void:
	_errors.take()
	# One that is there already, for an autoload or for an earlier file, is read again:
	# what Godot said of it then was not heard, or is another file's finding.
	var again := _is_text(path) and ResourceLoader.has_cached(path)
	var loaded: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE if again else ResourceLoader.CACHE_MODE_REUSE)
	var said := _errors.take()
	var script := loaded as GDScript
	# The loaders' own words. What a setter says ("index is out of range") is also
	# said about files that Godot saved itself, whose properties come in an order it minds.
	said = PackedStringArray(Array(said).filter(func(line: String) -> bool: return LOADING.any(func(words: String) -> bool: return line.contains(words))))
	if _blind_to_csharp:
		said = PackedStringArray(Array(said).filter(func(line: String) -> bool: return not line.contains(".cs")))
	var whole := loaded != null and (script == null or script.can_instantiate())
	if whole and said.is_empty():
		if loaded is PackedScene:
			_check_nodes(path, (loaded as PackedScene).get_state())
		if _is_text(path):
			_check_resources(path)
		if script != null:
			_check_preloads(path, script)
		return
	if script != null and said.is_empty():
		# An earlier file needed it, and Godot said then what is wrong with it.
		script.reload()
		said = _errors.take()
	var why := "; ".join(said.slice(0, 3)).replace("\n", " ")
	_problem(path, 0, "%s%s" % ["Godot cannot load all of it" if whole else "the script does not compile" if path.ends_with(".gd") else "Godot cannot load it", ": " + why if why != "" else ""])


## A script that preloads a scene or a resource which needs that script to load:
## Godot reports nothing, and leaves the script with an empty one.
func _check_preloads(path: String, script: GDScript) -> void:
	var constants := script.get_script_constant_map() if script != null else {}
	for name: String in constants:
		if _is_emptied(constants[name]):
			_problem(path, 0, "what is preloaded as %s is empty: it needs this script to load, in a circle. Use load() in one of them, at the moment it is needed" % name)


## A preloaded resource knows its file, however little is in it; an emptied one does
## not. A scene that preloads itself does not either, and is whole.
func _is_emptied(value: Variant) -> bool:
	if value is Array or value is Dictionary:
		return (value if value is Array else value.values()).any(_is_emptied)
	if value is PackedScene:
		return (value as PackedScene).get_state().get_node_count() == 0
	return value is Resource and not value is Script and value.resource_path == ""


# ----- what Godot read, against what it knows of its types -----------------------


func _check_nodes(path: String, state: SceneState) -> void:
	var sections: Array = _parse(path).sections.filter(func(s: Section) -> bool: return s.tag == "node")
	if sections.size() != state.get_node_count():
		return _problem(path, 0, "Godot read %d of its %d nodes" % [state.get_node_count(), sections.size()])
	for index in state.get_node_count():
		var section: Section = sections[index]
		var name := str(section.attrs.get("name", ""))
		var type := str(state.get_node_type(index))
		if section.attrs.has("instance") and state.get_node_instance(index) == null:
			_problem(path, section.line, "the instance of \"%s\" is %s, which is no scene. It must be ExtResource(\"id\") of a scene, or Godot cannot make this one" % [name, section.attrs.instance])
			continue
		if type != "" and not _is_node_type(type):
			_problem(path, section.line, "the node \"%s\" is a %s, and Godot has no such type of node: it puts an empty Node there%s" % [name, type, ". It is the class of a script: use the type that extends, and set script" if _is_script_class(type) else ""])
			continue
		var met := _meet(state, _plain(state.get_node_path(index)))
		for at in state.get_node_property_count(index):
			var property := str(state.get_node_property_name(index, at))
			var value: Variant = state.get_node_property_value(index, at)
			var wrong := _script_misfit(met.type, value) if property == "script" else _misfit(met, property, value)
			if wrong != "":
				_problem(path, section.line, "the node \"%s\": %s" % [name, wrong])
	for index in state.get_connection_count():
		_check_connection(path, _plain(state.get_connection_source(index)), str(state.get_connection_signal(index)), _plain(state.get_connection_target(index)), str(state.get_connection_method(index)), state)


func _check_connection(path: String, from: String, sign: String, to: String, method: String, state: SceneState) -> void:
	var line := 0
	for section: Section in _parse(path).sections:
		if section.tag == "connection" and section.attrs.get("signal") == sign and section.attrs.get("method") == method:
			line = section.line
	var sender := _meet(state, from)
	var receiver := _meet(state, to)
	if sender.type != "" and not (_blind_to_csharp and sender.script == null) and not ClassDB.class_has_signal(sender.type, sign) and not (sender.script != null and (sender.script.has_script_signal(sign) or _adds_signals(sender.script))):
		_problem(path, line, "the connection of \"%s\": the node \"%s\" has no such signal" % [sign, from if from != "" else "."])
	if receiver.type == "" or (_blind_to_csharp and receiver.script == null) or ClassDB.class_has_method(receiver.type, method):
		return
	if receiver.script == null or not receiver.script.get_script_method_list().any(func(one: Dictionary) -> bool: return one.name == method):
		_problem(path, line, "the connection of \"%s\" calls %s(), which the node \"%s\" does not have" % [sign, method, to if to != "" else "."])


func _adds_signals(script: Script) -> bool:
	return script != null and (script.source_code.contains("add_user_signal") or _adds_signals(script.get_base_script()))


func _plain(node: NodePath) -> String:
	return _node_path(str(node))


## The type and the script of a node by its path, found through the scenes a scene
## is made of. The type is "" when it cannot be told for certain: a placeholder, a
## node found by its unique id only, a script that is not GDScript.
func _meet(state: SceneState, node: String, depth := 0) -> Dictionary:
	var unsure := {"type": "", "script": null}
	if state == null or depth > 32:
		return unsure
	var places := _places_in(state)
	var own: Variant = null
	if places.has(node):
		var index: int = places[node]
		for at in state.get_node_property_count(index):
			if state.get_node_property_name(index, at) == &"script":
				own = state.get_node_property_value(index, at)
				if own != null and not own is GDScript:
					return unsure
		if state.get_node_type(index) != &"":
			return {"type": _real_type(str(state.get_node_type(index))), "script": own}
	# The nearest node above it, or itself, that is an instance of a scene.
	var above := node
	while not (places.has(above) and state.get_node_instance(places[above]) != null):
		if above == "":
			return unsure
		above = above.get_base_dir()
	var met := _meet(state.get_node_instance(places[above]).get_state(), node.substr(above.length()).trim_prefix("/"), depth + 1)
	if own != null:
		met.script = own
	return met


func _places_in(state: SceneState) -> Dictionary:
	var id := state.get_instance_id()
	if not _places.has(id):
		var at := {}
		for index in state.get_node_count():
			at[_plain(state.get_node_path(index))] = index
		# The scene is kept, so that no other gets its id.
		_places[id] = {"scene": state, "at": at}
	return _places[id].at


func _is_node_type(type: String) -> bool:
	# The editor's own types are no nodes in a game, and a tool of the project may use them.
	if ClassDB.class_exists(type) and ClassDB.class_get_api_type(type) in [ClassDB.API_EDITOR, ClassDB.API_EDITOR_EXTENSION]:
		return true
	if ClassDB.class_exists(type):
		return ClassDB.is_parent_class(type, "Node") and ClassDB.can_instantiate(type)
	# An extension that is not built for this computer: its types are unknown here only.
	for path: String in _files:
		if path.ends_with(".gdextension") and not GDExtensionManager.is_extension_loaded(path):
			return true
	return _real_type(type) != ""


## A type by the name Godot has for it now: it still reads some of Godot 3's
## ("Sprite" is made a Sprite2D). "" when it makes nothing of it.
func _real_type(type: String) -> String:
	if ClassDB.class_exists(type):
		return type
	if not _renamed.has(type):
		var object: Object = ClassDB.instantiate(type)
		_renamed[type] = object.get_class() if object is Node else ""
		_let_go(object)
	return _renamed[type]


func _is_script_class(type: String) -> bool:
	return ProjectSettings.get_global_class_list().any(func(one: Dictionary) -> bool: return one["class"] == type)


## A bare object of one of Godot's own types, with no script: none of the game's
## code runs. Null for what is no node or resource, and for an extension's type.
func _bare(type: String) -> Object:
	if not ClassDB.class_exists(type) or ClassDB.class_get_api_type(type) != ClassDB.API_CORE or not ClassDB.can_instantiate(type):
		return null
	return ClassDB.instantiate(type) if ClassDB.is_parent_class(type, "Node") or ClassDB.is_parent_class(type, "Resource") else null


func _let_go(object: Object) -> void:
	if object != null and not object is RefCounted:
		object.free()


## The properties of one of Godot's own types, by name. Empty for any other type.
func _properties(type: String) -> Dictionary:
	if not _known.has(type):
		var properties := {}
		var object := _bare(type)
		for property in object.get_property_list() if object != null else []:
			properties[property.name] = property
		_let_go(object)
		_known[type] = properties
	return _known[type]


func _script_misfit(type: String, value: Variant) -> String:
	if value == null:
		return ""
	if not value is Script:
		return "its script is %s, and must be ExtResource(\"id\") or SubResource(\"id\") of a script: Godot attaches none" % _told(value)
	var base := str((value as GDScript).get_instance_base_type()) if value is GDScript else ""
	if type == "" or base == "" or type == base or ClassDB.is_parent_class(type, base):
		return ""
	return "its script extends %s, and the node is a %s: Godot does not attach it" % [base, type]


## Why Godot drops this property of a node or a resource without a word, or "".
func _misfit(met: Dictionary, name: String, value: Variant) -> String:
	# Names with a / or a number are made up by the object as it goes, from what it holds.
	if value == null or name.contains("/") or name.contains(":") or name.begins_with("_") or _number.search(name) != null:
		return ""
	var properties := _properties(met.type)
	if properties.is_empty():
		return ""
	if properties.has(name):
		if _fits(properties[name], value) or (value is Object and _takes(met.type, name, value)):
			return ""
		return "%s is %s, and must be %s: the value is lost" % [name, _told(value), _wanted(properties[name])]
	if met.script != null:
		for property: Dictionary in met.script.get_script_property_list():
			if property.name == name and not _fits(property, value):
				return "%s is %s, and must be %s: the value is lost" % [name, _told(value), _wanted(property)]
		# A value left over from a variable the script no longer has does no harm.
		return ""
	return "" if _blind_to_csharp or _takes(met.type, name, value) else "a %s has no property \"%s\": the value is lost" % [met.type, name]


## Whether setting it changes anything of such an object: an old name that Godot
## still knows, or a resource of a class its list of classes leaves out.
func _takes(type: String, name: String, value: Variant) -> bool:
	var object := _bare(type)
	var before := _stored(object)
	object.set(name, value)
	var takes := _stored(object) != before or (not _properties(type).has(name) and object.get(name) != null)
	_let_go(object)
	return takes


func _stored(object: Object) -> Array:
	var values := []
	for property in object.get_property_list():
		if property.usage & PROPERTY_USAGE_STORAGE:
			values.append([property.name, object.get(property.name)])
	return values


func _fits(info: Dictionary, value: Variant) -> bool:
	if info.type == TYPE_OBJECT:
		# A node is stored as the path to it.
		if not value is Object:
			return value is NodePath
		if info.hint != PROPERTY_HINT_RESOURCE_TYPE:
			return true
		var classes := Array(str(info.hint_string).split(",", false))
		return classes.is_empty() or classes.any(func(one: String) -> bool: return not one.begins_with("-") and (not ClassDB.class_exists(one) or value.is_class(one)))
	var wanted := _kind(info.type)
	var given := _kind(typeof(value))
	return wanted == given or wanted == "" or given == "" or (wanted == "color" and given in ["text", "number"])


## The kinds between which Godot converts nothing. "" for one that is not judged.
func _kind(type: int) -> String:
	match type:
		TYPE_BOOL, TYPE_INT, TYPE_FLOAT:
			return "number"
		TYPE_STRING, TYPE_STRING_NAME, TYPE_NODE_PATH:
			return "text"
		TYPE_VECTOR2, TYPE_VECTOR2I:
			return "vector2"
		TYPE_VECTOR3, TYPE_VECTOR3I:
			return "vector3"
		TYPE_RECT2, TYPE_RECT2I:
			return "rect2"
		TYPE_COLOR:
			return "color"
		TYPE_OBJECT:
			return "object"
		TYPE_DICTIONARY:
			return "dictionary"
	return "list" if type >= TYPE_ARRAY else ""


func _told(value: Variant) -> String:
	if value is Resource:
		return "a %s (%s)" % [value.get_class(), value.resource_path.get_file()]
	return "%s (a %s)" % [var_to_str(value).left(60).replace("\n", " "), type_string(typeof(value))]


func _wanted(info: Dictionary) -> String:
	if info.type != TYPE_OBJECT:
		return "a " + type_string(info.type)
	return "ExtResource(\"id\") or SubResource(\"id\") of a %s" % (str(info.hint_string).get_slice(",", 0) if info.hint_string != "" else "resource")


## The resources written inside a file, and a .tres itself. Godot gives no account
## of what it read of them, so their text is held to their type. One with a script
## is left out: its own code may take what its type does not have.
func _check_resources(path: String) -> void:
	var parsed := _parse(path)
	var sections: Array = parsed.sections
	var files := {}
	var scripted := {}
	for section: Section in sections:
		if section.tag == "ext_resource":
			files[str(section.attrs.get("id", ""))] = _target(path, section)
	for prop: Dictionary in parsed.props:
		if prop.name == "script":
			scripted[prop.section] = true
	for prop: Dictionary in parsed.props:
		if prop.section < 0 or scripted.has(prop.section) or not sections[prop.section].tag in ["sub_resource", "resource"]:
			continue
		var of: Section = sections[0] if sections[prop.section].tag == "resource" else sections[prop.section]
		var text: String = parsed.text.substr(prop.at, prop.end - prop.at).strip_edges()
		var use := _ref.search(text)
		var value: Variant = null
		if use == null:
			value = str_to_var(text) if text.length() < 20000 else null
		elif use.get_string() == text and use.get_string(1) == "ExtResource" and ResourceLoader.exists(files.get(use.get_string(2), "")):
			value = ResourceLoader.load(files[use.get_string(2)])
		var wrong := _misfit({"type": str(of.attrs.get("type", "")), "script": null}, prop.name, value)
		if wrong != "":
			_problem(path, prop.line, wrong)


func _check_autoloads() -> void:
	for property in ProjectSettings.get_property_list():
		var name: String = property.name
		if not name.begins_with("autoload/"):
			continue
		var path := str(ProjectSettings.get_setting(name)).trim_prefix("*")
		var file: String = _file_of.get(path, "") if path.begins_with("uid://") else path
		_autoloaded[file] = true
		if file == "" or _on_disk(file) == "":
			_problem("res://project.godot", 0, "the autoload %s is %s, which is not there" % [name.trim_prefix("autoload/"), path])
