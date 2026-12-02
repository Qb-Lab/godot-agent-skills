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

var _problems: PackedStringArray = []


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
	var id_rule := RegEx.create_from_string("^[a-z0-9][a-z0-9-]*$")
	for index in items.size():
		var raw: Variant = items[index]
		if not (raw is Dictionary):
			_problems.append("item %d: must be an object" % (index + 1))
			continue
		var item: Dictionary = raw
		var id: Variant = item.get("id")
		var where := 'item "%s": ' % id if _text(id) else "item %d: " % (index + 1)
		if not _text(id) or id_rule.search(id) == null:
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
		if _text(id):
			seen[id] = true
	if _problems.is_empty():
		print("ITEMS ok: %d items" % items.size())
		quit(0)
		return
	for problem in _problems:
		printerr("ITEMS: " + problem)
	quit(1)


func _text(value: Variant) -> bool:
	return value is String and (value as String).strip_edges() != ""


func _line(value: Variant) -> bool:
	return _text(value) and (value as String).length() <= MAX_LINE
