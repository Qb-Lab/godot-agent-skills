extends SceneTree
## Lists the placeholders still in the game: Anticrunch's placeholder audit of a Godot game
## (polished-mvp phase 14b). Copied into the game project as tools/anticrunch_placeholders.gd by
## the game-director skill; Anticrunch runs it as the build's audit, after every item has ended.
## The game's saved files (user://) are put aside while it plays, and put back.
##
##   "$GODOT_BIN" --headless --fixed-fps 60 --path . --script res://tools/anticrunch_placeholders.gd
##
## It changes nothing in the project. It puts together:
##
## - every saved scene, each of its nodes held to the rule of what a stand-in is, read as Godot
##   reads it (SceneState) and never instantiated, as the scene check does;
## - every script of the game that draws flat shapes on a Node2D (draw_rect, draw_circle,
##   draw_colored_polygon, draw_polygon in its _draw);
## - what the same rule finds in every frame while the game plays, from its main scene with its
##   play-through (tools/anticrunch_states.gd), for what the game makes in code.
##
## A stand-in is what the player sees in the world that is in the group "placeholder" (what the
## plan's core-loop items put there), or a ColorRect, a Polygon2D or a MeshInstance2D with no
## picture, a sprite of Godot's own icon (res://icon.svg) or of a PlaceholderTexture2D, or a CSG
## shape. A ColorRect, a Polygon2D or a panel inside a Control or a CanvasLayer is interface, not a
## stand-in; one in the group "placeholder" is one anywhere.
##
## A line of art/allowed-placeholders.txt (an id, then " — " or " -- " and the reason) lets one
## finding stand: it moves to `allowed`.
##
## It also looks for each asset of .anticrunch/assets.json, the list Anticrunch keeps of what was
## planned, made and taken from a pack: whether its file is there, whether the game uses it (its
## res:// path is named in a scene, a resource or a script, and Godot has imported it), and
## whether a stand-in of its name is still in the game. What it saw goes into the report's
## `assets`; Anticrunch writes it into the list, and this script never does.
##
## The report (version 1) is .anticrunch/work/audit/placeholders.json. Exits with 0 when nothing
## is found, 10 when something is, 2 when the game cannot be audited.
##
## An id is the scene's path without res:// and .tscn and the node's path in it,
## "actors/player:Player/Body" ("actors/player:Player" for the root); a script that draws,
## "script:actors/platform.gd"; what the game makes in code, "made:<level>:<name without its
## number>".

const States = preload("res://tools/anticrunch_states.gd")

const REPORT := "res://.anticrunch/work/audit/placeholders.json"
const ALLOW_FILE := "art/allowed-placeholders.txt"
const ASSETS_FILE := ".anticrunch/assets.json"
const FINDINGS := 10
const FAILED := 2
## The runner reads at most 500 findings, each text at most 500 characters.
const MOST := 500
const TEXT := 500
## Game seconds the game is played for what it makes, at most.
const PLAY_SECONDS := 60.0
## Names that say what a node is drawn as, not what it is: such a node is named by its parent.
const GENERIC := ["body", "shape", "sprite", "sprite2d", "colorrect", "polygon2d", "rect", "placeholder",
		"visual", "visuals", "art", "graphic", "graphics", "mesh", "meshinstance2d", "look", "skin", "image", "texture"]
const DRAWS := "\\b(draw_rect|draw_circle|draw_colored_polygon|draw_polygon)\\s*\\("
const CONTROLS := ["Control", "Container", "Button", "Label", "Panel", "Rect", "Bar", "Edit", "List", "Tree", "Separator", "Slider", "Box", "Popup"]

var _found := {}
var _playing: States.Playing = null
var _aside := false
var _done := false


func _initialize() -> void:
	var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
	var allowed: Variant = read_allowed(project)
	if allowed is String:
		return _end(_failed(allowed))
	for path in scene_files(project, ""):
		var why := scan_scene("res://" + path, path.get_basename())
		if why != "":
			return _end(_failed(why))
	scan_scripts(project)
	# The play-through plays with a new player's saved files, never the player's own (user:// is
	# put aside, and back once the audit ends).
	var aside: Variant = States.put_aside()
	if aside != null:
		return _end(_failed(aside.why))
	_aside = true
	_playing = States.Playing.new(self, "")
	var why := _playing.start()
	if why != "":
		return _end(_failed("the game could not be played: %s" % why))
	set_meta("allowed", allowed)


func _process(delta: float) -> bool:
	if _done:
		return true
	if _playing == null:
		return false
	var ended := _playing.frame(delta)
	scan_running()
	if ended or _playing.played >= PLAY_SECONDS:
		var project := ProjectSettings.globalize_path("res://").trim_suffix("/")
		return _end(write_report(project, get_meta("allowed")))
	return false


func _end(code: int) -> bool:
	_done = true
	if _aside:
		_aside = false
		States.put_back()
	quit(code)
	return true


func _failed(why: String) -> int:
	print("PLACEHOLDERS: the game could not be audited: %s" % why)
	return FAILED


# ---- what is a stand-in ------------------------------------------------------------------------


## Why a node of this type, with these properties and groups, is a stand-in, or "". `ui` says it is
## inside a Control or a CanvasLayer.
static func stand_in(type: String, props: Dictionary, groups: Array, ui: bool) -> String:
	if "placeholder" in groups:
		return "it is in the group placeholder"
	if type.begins_with("CSG"):
		return "a %s, a blockout shape" % type
	var texture: Variant = props.get("texture")
	if texture is PlaceholderTexture2D:
		return "a %s of a PlaceholderTexture2D" % type
	if texture is Texture2D and (texture as Texture2D).resource_path == "res://icon.svg":
		return "a %s of Godot's own icon" % type
	if ui:
		return ""
	if type == "ColorRect":
		return "a flat ColorRect in the world"
	if type == "Polygon2D" and texture == null:
		return "a flat Polygon2D with no picture"
	if type == "MeshInstance2D" and texture == null:
		return "a MeshInstance2D with no picture"
	return ""


## What a finding is of, for grouping: the node's name, or its parent's when the node is named for
## what it is drawn as ("Player/Body" is "player"), or the scene's when it is the root: "Enemy3" is
## "enemy", "ReactorCore_Base" "reactor core".
static func subject_of(names: Array) -> String:
	var name := ""
	for index in range(names.size() - 1, -1, -1):
		name = str(names[index])
		var plain := name.to_lower().replace("_", "").rstrip("0123456789")
		if not plain in GENERIC:
			break
	var head := name.split("_", false)[0] if name.split("_", false).size() > 0 else name
	head = head.split(" ", false)[0] if head.split(" ", false).size() > 0 else head
	head = head.rstrip("0123456789")
	var words := RegEx.create_from_string("(?<=[a-z0-9])(?=[A-Z])").sub(head, " ", true)
	return words.to_lower().strip_edges() if words.strip_edges() != "" else name.to_lower()


func add(id: String, where: String, what: String, why: String, subject: String) -> void:
	if _found.has(id):
		return
	_found[id] = {"id": id, "where": where, "what": what, "why": why, "subject": subject}


# ---- the saved scenes --------------------------------------------------------------------------


## Every .tscn of the game, as paths in the project: res://tools, res://addons and what Godot
## ignores left out.
static func scene_files(project: String, relative: String) -> Array:
	var found: Array = []
	var at := project.path_join(relative) if relative != "" else project
	if FileAccess.file_exists(at.path_join(".gdignore")):
		return found
	for file in DirAccess.get_files_at(at):
		if file.get_extension() == "tscn":
			found.append(relative.path_join(file) if relative != "" else file)
	for dir in DirAccess.get_directories_at(at):
		if dir.begins_with(".") or (relative == "" and dir in ["tools", "addons"]):
			continue
		found.append_array(scene_files(project, relative.path_join(dir) if relative != "" else dir))
	return found


func scan_scene(path: String, short: String) -> String:
	var packed := ResourceLoader.load(path, "PackedScene") as PackedScene
	if packed == null:
		return "%s does not load: run the scene check (tools/anticrunch_scenecheck.gd)" % path
	var state := packed.get_state()
	var types: Dictionary = {}
	var root_name := str(state.get_node_name(0)) if state.get_node_count() > 0 else short
	for index in state.get_node_count():
		var node_path := str(state.get_node_path(index))
		var type := str(state.get_node_type(index))
		var instanced := state.get_node_instance(index)
		var props := {}
		for prop in state.get_node_property_count(index):
			props[str(state.get_node_property_name(index, prop))] = state.get_node_property_value(index, prop)
		var groups: Array = Array(state.get_node_groups(index)).map(func(group): return str(group))
		# An instance is held to the rule as what it is: its scene's root, through instances of
		# instances, with what this scene changes of it. A scene whose root is a ColorRect is interface
		# by itself, a stand-in once it is put in the world, and is found where it is put.
		if type == "" and instanced != null:
			var inner := root_of(instanced)
			type = inner[0]
			var own := props
			props = inner[1]
			props.merge(own, true)
			groups.append_array(inner[2])
		types[node_path] = type
		var parent := str(state.get_node_path(index, true))
		var ui := false
		var up := parent
		while up != "" and up != "..":
			var above := str(types.get(up, ""))
			if above == "CanvasLayer" or ClassDB.is_parent_class(above, "Control"):
				ui = true
				break
			up = up.get_base_dir() if "/" in up else ("." if up != "." else "")
		if index == 0 and ClassDB.is_parent_class(type, "Control"):
			ui = true
		var why := stand_in(type, props, groups, ui)
		if why == "":
			continue
		var inside := root_name if node_path == "." else "%s/%s" % [root_name, node_path.trim_prefix("./")]
		var names: Array = Array(inside.split("/"))
		if node_path == ".":
			names = [short.get_file(), root_name]
		add("%s:%s" % [short, inside], path, inside, "%s, in the saved scene" % why, subject_of(names))
	return ""


## The type, properties and groups of a scene's root, as an instance of it is: an instance's root
## that is itself an instance is followed down, what each level sets winning over the one below.
static func root_of(packed: PackedScene, depth: int = 0) -> Array:
	var state := packed.get_state()
	if state.get_node_count() == 0 or depth > 16:
		return ["", {}, []]
	var props := {}
	for prop in state.get_node_property_count(0):
		props[str(state.get_node_property_name(0, prop))] = state.get_node_property_value(0, prop)
	var groups: Array = Array(state.get_node_groups(0)).map(func(group): return str(group))
	var type := str(state.get_node_type(0))
	var inner := state.get_node_instance(0)
	if type == "" and inner != null:
		var below := root_of(inner, depth + 1)
		type = below[0]
		var own := props
		props = below[1]
		props.merge(own, true)
		groups.append_array(below[2])
	return [type, props, groups]


func scan_scripts(project: String) -> void:
	var draws := RegEx.create_from_string(DRAWS)
	var sources := States.game_sources(project)
	var paths := sources.keys()
	paths.sort()
	for path in paths:
		var text: String = sources[path]
		var base := ""
		for line in text.split("\n"):
			if line.strip_edges().begins_with("extends "):
				base = line.strip_edges().trim_prefix("extends ").strip_edges()
				break
		var interface := false
		for word in CONTROLS:
			if base.ends_with(word):
				interface = true
		if interface or draws.search(text) == null:
			continue
		var found: PackedStringArray = []
		for match in draws.search_all(text):
			if not match.get_string(1) in found:
				found.append(match.get_string(1))
		add("script:%s" % path, "res://" + path, path.get_file(),
				"it draws flat shapes on a %s with %s" % [base if base != "" else "node", ", ".join(found)],
				subject_of([path.get_file().get_basename()]))


# ---- what the game makes while it plays ---------------------------------------------------------


func scan_running() -> void:
	var level := current_scene.scene_file_path.get_file().get_basename() if current_scene != null else "game"
	for node in root.find_children("*", "", true, false):
		# What a saved scene holds was read above; here only what code made: a node with no owner,
		# a scene instanced by code among them (its root is held to the rule as a placed one is).
		if node.owner != null or node == current_scene:
			continue
		if node.get_parent() == root:
			continue
		var groups: Array = node.get_groups().map(func(group): return str(group))
		var props := {"texture": node.get("texture")}
		var why := stand_in(node.get_class(), props, groups, _in_ui(node))
		if why == "":
			continue
		var name := str(node.name).lstrip("@").rstrip("0123456789@")
		if name == "" or name.begins_with(node.get_class()):
			name = node.get_class()
		var names: Array = [name]
		var parent := node.get_parent()
		if parent != null and parent != root:
			names = [str(parent.name), name]
		add("made:%s:%s" % [level, "/".join(PackedStringArray(names))], "while the game played, in %s" % level,
				"/".join(PackedStringArray(names)), "%s, made by the game's code" % why, subject_of(names))


static func _in_ui(node: Node) -> bool:
	var up := node.get_parent()
	while up != null:
		if up is Control or up is CanvasLayer:
			return true
		up = up.get_parent()
	return false


# ---- the allow list and the assets -------------------------------------------------------------


## {id: reason} from art/allowed-placeholders.txt; # starts a comment. A String says what is wrong.
static func read_allowed(project: String) -> Variant:
	var path := project.path_join(ALLOW_FILE)
	var allowed := {}
	if not FileAccess.file_exists(path):
		return allowed
	var line_rule := RegEx.create_from_string("^(.+?)\\s+(?:—|--)\\s+(.+)$")
	var number := 0
	for line in FileAccess.get_file_as_string(path).split("\n"):
		number += 1
		var text := line.strip_edges()
		if text == "" or text.begins_with("#"):
			continue
		var found := line_rule.search(text)
		if found == null:
			return "%s line %d is not '<id> — <reason>': %s" % [ALLOW_FILE, number, text]
		allowed[found.get_string(1)] = "%s (%s line %d)" % [found.get_string(2).strip_edges(), ALLOW_FILE, number]
	return allowed


## The assets Anticrunch lists, but for concept pictures and entries that cannot be used. A String
## says the list cannot be read.
static func read_assets(project: String) -> Variant:
	var path := project.path_join(ASSETS_FILE)
	if not FileAccess.file_exists(path):
		return []
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary or not parsed.get("assets") is Array:
		return "%s cannot be read: put it back as it was in the last commit, then audit again" % ASSETS_FILE
	var usable: Array = []
	for asset in parsed["assets"]:
		if not asset is Dictionary:
			continue
		var fine := true
		for key in ["id", "path", "kind", "source"]:
			if not asset.get(key) is String or asset.get(key) == "":
				fine = false
		if not fine:
			print("PLACEHOLDERS: %s has an entry that cannot be used: %s" % [ASSETS_FILE, str(asset).substr(0, 120)])
		elif asset["kind"] != "concept" and not ".." in str(asset["path"]).split("/") and not str(asset["path"]).begins_with("/"):
			usable.append(asset)
	return usable


## Every res:// path named in the game's scenes, resources and scripts.
static func named_paths(project: String, relative: String, into: Dictionary) -> void:
	var at := project.path_join(relative) if relative != "" else project
	if FileAccess.file_exists(at.path_join(".gdignore")):
		return
	var pattern := RegEx.create_from_string("res://[^\"'\\s)]+")
	for file in DirAccess.get_files_at(at):
		if file.get_extension() in ["tscn", "tres", "gd", "gdshader", "cfg"]:
			for match in pattern.search_all(FileAccess.get_file_as_string(at.path_join(file))):
				into[match.get_string()] = true
	for dir in DirAccess.get_directories_at(at):
		if dir.begins_with(".") or (relative == "" and dir in ["tools", "addons"]):
			continue
		named_paths(project, relative.path_join(dir) if relative != "" else dir, into)


## What the audit saw of each asset, as Unreal's audit says it: `imported` when the game uses this
## very file, `not-imported` when it is there and unused, `missing` when it was made and is gone;
## `placeholder` true while a stand-in of its name is found, false once it is used without one.
static func see_assets(project: String, assets: Array, findings: Array) -> Array:
	var named := {}
	named_paths(project, "", named)
	var subjects := {}
	for finding in findings:
		subjects[finding["subject"]] = true
	var seen: Array = []
	for asset in assets:
		var one := {"id": asset["id"]}
		var rel := str(asset["path"])
		var full := project.path_join(rel)
		var there := FileAccess.file_exists(full) or DirAccess.dir_exists_absolute(full)
		if not there:
			if asset["source"] != "planned":
				one["importStatus"] = "missing"
		else:
			var used := named.has("res://" + rel)
			if not used and DirAccess.dir_exists_absolute(full):
				for path in named:
					if str(path).begins_with("res://" + rel.trim_suffix("/") + "/"):
						used = true
			var imported := not FileAccess.file_exists(full) or FileAccess.file_exists(full + ".import") or rel.get_extension() in ["tres", "res", "tscn", "gd"]
			one["importStatus"] = "imported" if used and imported else "not-imported"
		for name in names_of(asset):
			if subjects.has(name):
				one["placeholder"] = true
		if not one.has("placeholder") and one.get("importStatus") == "imported":
			one["placeholder"] = false
		if one.size() > 1:
			seen.append(one)
	return seen


## What a finding's subject would be if it were a stand-in of this asset: by its id and its file.
static func names_of(asset: Dictionary) -> Array:
	var found: Array = []
	for name in [str(asset["id"]).get_file(), str(asset["path"]).get_file().get_basename()]:
		var spoken := RegEx.create_from_string("[_\\s.-]+").sub(name, " ", true).to_lower().strip_edges()
		spoken = RegEx.create_from_string("\\s*\\d+$").sub(spoken, "")
		if spoken != "" and not spoken in found:
			found.append(spoken)
	return found


func write_report(project: String, allowed_ids: Dictionary) -> int:
	var findings: Array = []
	var allowed: Array = []
	var ids := _found.keys()
	ids.sort()
	for id in ids:
		var entry: Dictionary = _found[id]
		if allowed_ids.has(id):
			allowed.append({"id": id, "reason": allowed_ids[id]})
			continue
		for key in ["where", "what", "why", "subject"]:
			if str(entry[key]).length() > TEXT:
				entry[key] = str(entry[key]).substr(0, TEXT - 3) + "..."
		findings.append(entry)
	for id in allowed_ids:
		if not _found.has(id):
			print("PLACEHOLDERS: allowed but not found: %s" % id)
	if findings.size() > MOST:
		print("PLACEHOLDERS: %d found; the report lists the first %d" % [findings.size(), MOST])
		findings = findings.slice(0, MOST)
	var report := {"version": 1, "findings": findings, "allowed": allowed}
	var assets: Variant = read_assets(project)
	if assets is String:
		return _failed(assets)
	if not (assets as Array).is_empty():
		report["assets"] = see_assets(project, assets, findings)
	var path := ProjectSettings.globalize_path(REPORT)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var out := FileAccess.open(path, FileAccess.WRITE)
	if out == null:
		return _failed("%s could not be written" % path)
	out.store_string(JSON.stringify(report, "  ") + "\n")
	out.close()
	for finding in findings:
		print("PLACEHOLDER %s (%s)" % [finding["id"], finding["why"]])
	for entry in report.get("assets", []):
		print("ASSET %s: %s%s" % [entry["id"], entry.get("importStatus", "not looked for"), ", a stand-in is in its place" if entry.get("placeholder", false) else ""])
	for entry in allowed:
		print("ALLOWED %s: %s" % [entry["id"], entry["reason"]])
	print("PLACEHOLDERS: %d found, %d allowed. The report is .anticrunch/work/audit/placeholders.json" % [findings.size(), allowed.size()])
	return FINDINGS if findings.size() > 0 else 0
