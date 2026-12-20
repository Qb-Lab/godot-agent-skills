extends SceneTree
## Checks a work items file by the rules Anticrunch applies when it reads it, and
## prints every problem at once. Run it from the project folder:
##
##   "$GODOT_BIN" --headless --path . --script "<folder of the SKILL.md>/scripts/check_items.gd" -- .anticrunch/work/items.json code,level
##
## The first argument is the file, the second the kinds the pipeline's work
## step builds, with commas. Exit 0 when Anticrunch can use the file, 1 when not.

const MAX_ITEMS := 80
const MAX_SPEC := 4000
const MAX_TITLE := 120
const MAX_LINE := 500
const ASSET_KINDS: Array[String] = ["image", "sound", "music", "model", "pack", "other"]
## The kinds of item that can have files made: each says which, or [] for none.
const MAKERS: Array[String] = ["art", "audio"]

var _problems: PackedStringArray = []
## Every asset declared so far, as [id, path]: one asset has one id and one path.
var _assets: Array = []
var _id_rule := RegEx.create_from_string("^[a-z0-9][a-z0-9-]*$")
var _need_rule := RegEx.create_from_string("^(R-[0-9]{3,6}|STATE-[a-z]{1,20})$")
var _look_rule := RegEx.create_from_string("^LOOK-[A-Z]{2,12}-[a-z0-9][a-z0-9-]{0,59}$")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 2:
		printerr("ITEMS: name the file and the kinds: ... -- .anticrunch/work/items.json code,level")
		quit(1)
		return
	var kinds := args[1].split(",", false)
	var path := args[0] if args[0].is_absolute_path() else "res://" + args[0]
	if not FileAccess.file_exists(path):
		printerr("ITEMS: %s is not there" % args[0])
		quit(1)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var list: Variant = parsed.get("items") if parsed is Dictionary else null
	if not (list is Array) or (list as Array).is_empty():
		printerr('ITEMS: it must be { "items": [...] } with at least one item')
		quit(1)
		return
	var items: Array = list
	if items.size() > MAX_ITEMS:
		_problems.append("it has %d items; a work step takes at most %d" % [items.size(), MAX_ITEMS])
	var seen := {}
	for index in items.size():
		var raw: Variant = items[index]
		if not (raw is Dictionary):
			_problems.append("item %d: must be an object" % (index + 1))
			continue
		var item: Dictionary = raw
		var id: Variant = item.get("id")
		var where := 'item "%s": ' % id if _text(id) else "item %d: " % (index + 1)
		if not _text(id) or _id_rule.search(id) == null:
			_problems.append(where + "`id` must be lower-case letters, digits and dashes")
		elif seen.has(id):
			_problems.append(where + "this `id` is used by an earlier item")
		var title: Variant = item.get("title")
		if not _text(title):
			_problems.append(where + "`title` is missing")
		elif (title as String).length() > MAX_TITLE:
			_problems.append(where + "`title` is longer than %d characters" % MAX_TITLE)
		if not _text(item.get("kind")) or not kinds.has(item.get("kind")):
			_problems.append(where + "`kind` must be one of: %s" % ", ".join(kinds))
		var spec: Variant = item.get("spec")
		if not _text(spec):
			_problems.append(where + "`spec` is missing")
		elif (spec as String).length() > MAX_SPEC:
			_problems.append(where + "`spec` is %d characters; at most %d" % [(spec as String).length(), MAX_SPEC])
		var accept: Variant = item.get("accept")
		if not (accept is Array) or (accept as Array).is_empty() or not (accept as Array).all(_line):
			_problems.append(where + "`accept` must be a list of at least one line, each at most %d characters" % MAX_LINE)
		var after: Variant = item.get("after", [])
		if not (after is Array) or not (after as Array).all(_text):
			_problems.append(where + "`after` must be a list of item ids")
		else:
			for earlier: String in after:
				if not seen.has(earlier):
					_problems.append(where + '`after` names "%s", which is not an earlier item' % earlier)
		var milestone: Variant = item.get("milestone")
		if milestone != null and (not _text(milestone) or (milestone as String).length() > MAX_TITLE):
			_problems.append(where + "`milestone` must be a short name")
		_check_links(item, where)
		if _text(id):
			seen[id] = true
	if _problems.is_empty():
		print("ITEMS ok: %d items" % items.size())
		quit(0)
		return
	for problem in _problems:
		printerr("ITEMS: " + problem)
	quit(1)


## What an item makes: ids of the contract, ids of the Look Spec, and the files
## it has made. Whether the ids are known is Anticrunch's to say.
func _check_links(item: Dictionary, where: String) -> void:
	if not _ids(item.get("reqs", []), _need_rule):
		_problems.append(where + "`reqs` must be a list of ids of the contract, such as R-001 or STATE-title")
	if not _ids(item.get("look", []), _look_rule):
		_problems.append(where + "`look` must be a list of ids of the Look Spec, such as LOOK-CHAR-hero")
	var assets: Variant = item.get("assets")
	if assets == null:
		if MAKERS.has(item.get("kind")):
			_problems.append(where + "`assets` is missing: list the files it is to have made, or [] when it makes none")
		return
	if not (assets is Array):
		_problems.append(where + "`assets` must be a list")
		return
	for index in (assets as Array).size():
		var asset: Dictionary = assets[index] if assets[index] is Dictionary else {}
		var id: Variant = asset.get("id")
		var named := _text(id) and _id_rule.search(id) != null and (id as String).length() <= 60
		var which := where + ('asset "%s": ' % id if named else "asset %d: " % (index + 1))
		if not named:
			_problems.append(which + "`id` must be lower-case letters, digits and dashes, at most 60")
		if not ASSET_KINDS.has(asset.get("kind")):
			_problems.append(which + "`kind` must be one of: %s" % ", ".join(ASSET_KINDS))
		var path: Variant = asset.get("path")
		if not _in_project(path):
			_problems.append(which + "`path` must be a file inside the project, such as art/hero.png")
		elif named:
			for other: Array in _assets:
				if (other[0] == id) != ((other[1] as String).to_lower() == (path as String).to_lower()):
					_problems.append(which + '%s is also "%s" at %s: one asset has one id and one path' % [path, other[0], other[1]])
					break
			_assets.append([id, path])


func _ids(value: Variant, rule: RegEx) -> bool:
	if not (value is Array):
		return false
	for one: Variant in value:
		if not (one is String) or rule.search(one) == null:
			return false
	return true


## A file of the project, not in git's folder or Anticrunch's.
func _in_project(value: Variant) -> bool:
	if not _text(value):
		return false
	var path := value as String
	if path.contains("\\") or path.contains(":") or path != path.strip_edges():
		return false
	var parts := path.split("/")
	for part in parts:
		if part in ["", ".", ".."]:
			return false
	return not (parts[0].to_lower() in [".git", ".anticrunch"])


func _text(value: Variant) -> bool:
	return value is String and (value as String).strip_edges() != ""


func _line(value: Variant) -> bool:
	return _text(value) and (value as String).length() <= MAX_LINE
