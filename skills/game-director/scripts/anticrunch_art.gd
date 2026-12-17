extends SceneTree
## Turns a generated picture into what the game draws. A generator's picture is
## never on the grid it was asked for, so everything here goes by where the
## pixels are. Copied into the game project as tools/anticrunch_art.gd by the
## game-director skill's install.gd. Run it from the project folder:
##
##   "$GODOT_BIN" --headless --path . --script res://tools/anticrunch_art.gd -- <mode> <paths> [key=value ...]
##
##   trim   <in.png> <out.png> [height=96]
##       One sprite, cut to what is drawn, and scaled to that height when given.
##   atlas  <in.png> <out.png> bands=2,top,bottom [cols=4] [tile=64]
##       A tile atlas. The columns are on the grid; the rows are found. `bands`
##       says what each band of rows found is, from the top: a number is that
##       many rows of tiles filling the band, `top` one row hanging from the top
##       of its cell (a platform), `bottom` one row standing on the bottom of its
##       cell (decorations). Without `bands` it prints the bands it found.
##   sheet  <in.png> <out.png> [cols=4] [rows=4] [height=140] [air=4]
##       A sprite sheet. Each cell's own drawing is cut out, what pokes in from
##       a neighbour is dropped, and the frames stand on one line. The last
##       `air` frames (a jump) keep the height they were drawn at.
##   parts  <in.png> <out folder> names=head,torso,arm,leg,tail [rows=2,3] [scale=0.5]
##       A parts picture, split into its separate drawings. `rows` says how many
##       lie in each row from the top; in a row they are named left to right.
##   mirror <in.png> <out.png> [height=720]
##       A background followed by its mirror image, which repeats without a seam.
##   board  <out.png> <in.png> [<in.png> ...] [bg=808080]
##       Pictures side by side at their own size, for a reviewer to compare.
##
## Paths are inside the project. atlas, sheet and parts also write a .json with
## what they measured, beside what they wrote. Exit 0 when the result is
## written, 1 with the reason when not.

const SOLID := 40  # alpha above this counts as drawn

var _opts := {}


func _init() -> void:
	var paths: PackedStringArray = []
	var args := OS.get_cmdline_user_args()
	var option := RegEx.create_from_string("^([a-z]+)=(.*)$")
	for arg in args.slice(1):
		var found := option.search(arg)
		if found:
			_opts[found.get_string(1)] = found.get_string(2)
		else:
			paths.append(arg)
	var mode: String = args[0] if args.size() > 0 else ""
	var problem := "unknown mode. The modes: trim, atlas, sheet, parts, mirror, board"
	if mode == "board" and paths.size() >= 2:
		problem = _board(paths)
	elif mode in ["trim", "atlas", "sheet", "parts", "mirror"]:
		problem = "name the picture and where the result goes"
		if paths.size() == 2:
			var image := _load(paths[0])
			problem = "%s is not a picture that loads" % paths[0] if image == null else str(call("_" + mode, image, paths[1]))
	if problem != "":
		printerr("ART FAILED %s: %s" % [mode, problem])
	quit(1 if problem != "" else 0)


func _int(key: String, fallback: int) -> int:
	return int(_opts.get(key, fallback))


func _load(path: String) -> Image:
	var file := ProjectSettings.globalize_path(path if path.is_absolute_path() else "res://" + path)
	if not FileAccess.file_exists(file):
		return null
	var image := Image.load_from_file(file)
	if image == null or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGBA8)
	return image


func _save(image: Image, path: String) -> String:
	var file := ProjectSettings.globalize_path(path if path.is_absolute_path() else "res://" + path)
	DirAccess.make_dir_recursive_absolute(file.get_base_dir())
	var saved := image.save_png(file)
	return "" if saved == OK else "%s could not be written (%s)" % [path, error_string(saved)]


func _note(path: String, numbers: Dictionary) -> void:
	var file := FileAccess.open(ProjectSettings.globalize_path("res://" + path), FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(numbers, " ") + "\n")


## The picture's alpha, one byte a pixel.
func _alpha(image: Image) -> PackedByteArray:
	var data := image.get_data()
	var alpha := PackedByteArray()
	alpha.resize(image.get_width() * image.get_height())
	for i in alpha.size():
		alpha[i] = data[i * 4 + 3]
	return alpha


## The box of what is drawn inside `area`. Its size is zero when nothing is.
func _box(alpha: PackedByteArray, width: int, area: Rect2i) -> Rect2i:
	var left := area.end.x
	var top := area.end.y
	var right := area.position.x - 1
	var bottom := area.position.y - 1
	for y in range(area.position.y, area.end.y):
		for x in range(area.position.x, area.end.x):
			if alpha[y * width + x] > SOLID:
				left = mini(left, x)
				right = maxi(right, x)
				top = mini(top, y)
				bottom = maxi(bottom, y)
	if right < left:
		return Rect2i()
	return Rect2i(left, top, right - left + 1, bottom - top + 1)


## The share of a row that is drawn, between two columns.
func _row_cover(alpha: PackedByteArray, width: int, y: int, from: int, to: int) -> float:
	var drawn := 0
	for x in range(from, to):
		if alpha[y * width + x] > SOLID:
			drawn += 1
	return float(drawn) / float(maxi(1, to - from))


func _scaled(image: Image, width: int, height: int) -> Image:
	var copy := image.duplicate() as Image
	# Without this the colour of the transparent pixels bleeds into the edges.
	copy.fix_alpha_edges()
	copy.resize(maxi(1, width), maxi(1, height), Image.INTERPOLATE_LANCZOS)
	return copy


## The separate drawings inside `area`, largest first, found at 1/shrink size:
## { area, box } with the box in the picture's own pixels, and `labels`, which
## says for each small cell which drawing it belongs to (0 for none).
func _islands(alpha: PackedByteArray, width: int, area: Rect2i, shrink: int) -> Dictionary:
	@warning_ignore("integer_division")
	var w := area.size.x / shrink
	@warning_ignore("integer_division")
	var h := area.size.y / shrink
	var small := PackedByteArray()
	small.resize(w * h)
	for y in h * shrink:
		var row := (area.position.y + y) * width + area.position.x
		@warning_ignore("integer_division")
		var to := (y / shrink) * w
		for x in w * shrink:
			if alpha[row + x] > SOLID:
				@warning_ignore("integer_division")
				small[to + x / shrink] = 1
	var labels := PackedInt32Array()
	labels.resize(w * h)
	var found: Array[Dictionary] = []
	for start in w * h:
		if small[start] == 0 or labels[start] != 0:
			continue
		var id := found.size() + 1
		var queue := PackedInt32Array([start])
		labels[start] = id
		var at := 0
		var left := w
		var right := 0
		var top := h
		var bottom := 0
		while at < queue.size():
			var cell := queue[at]
			at += 1
			var cx := cell % w
			@warning_ignore("integer_division")
			var cy := cell / w
			left = mini(left, cx)
			right = maxi(right, cx)
			top = mini(top, cy)
			bottom = maxi(bottom, cy)
			for ny in range(maxi(cy - 1, 0), mini(cy + 2, h)):
				for nx in range(maxi(cx - 1, 0), mini(cx + 2, w)):
					var near := ny * w + nx
					if small[near] == 1 and labels[near] == 0:
						labels[near] = id
						queue.append(near)
		var box := Rect2i(
			area.position + Vector2i(left, top) * shrink,
			Vector2i(right - left + 1, bottom - top + 1) * shrink
		)
		found.append({"id": id, "area": queue.size(), "box": box})
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["area"] > b["area"])
	return {"found": found, "labels": labels, "w": w, "shrink": shrink, "origin": area.position}


## One drawing cut out of the picture: its box, with what belongs to another drawing made clear.
func _cut(image: Image, islands: Dictionary, island: Dictionary) -> Image:
	var box: Rect2i = island["box"]
	var out := image.get_region(box)
	var labels: PackedInt32Array = islands["labels"]
	var shrink: int = islands["shrink"]
	var origin: Vector2i = islands["origin"]
	var clear := Color(0, 0, 0, 0)
	for y in box.size.y:
		@warning_ignore("integer_division")
		var row := ((box.position.y + y - origin.y) / shrink) * int(islands["w"])
		for x in box.size.x:
			@warning_ignore("integer_division")
			if labels[row + (box.position.x + x - origin.x) / shrink] != island["id"]:
				out.set_pixel(x, y, clear)
	return out


func _trim(image: Image, out: String) -> String:
	var whole := Rect2i(Vector2i.ZERO, image.get_size())
	var alpha := _alpha(image)
	var box := _box(alpha, image.get_width(), whole)
	if box.size == Vector2i.ZERO:
		return "nothing is drawn in it"
	if box.size == whole.size and alpha.count(255) > alpha.size() * 0.9:
		return "it has no transparent background, so there is nothing to trim to. Generate it with transparent: true"
	var cut := image.get_region(box)
	var height := _int("height", 0)
	if height > 0:
		cut = _scaled(cut, roundi(float(box.size.x) * height / box.size.y), height)
	var problem := _save(cut, out)
	if problem == "":
		print("ART trim: %d x %d -> %s" % [cut.get_width(), cut.get_height(), out])
	return problem


func _mirror(image: Image, out: String) -> String:
	var height := _int("height", 0)
	if height > 0 and height != image.get_height():
		image = _scaled(image, roundi(float(image.get_width()) * height / image.get_height()), height)
	var size := image.get_size()
	# How far the picture is from repeating by itself: the jump across its edge against the jump inside it.
	var across := 0.0
	var inside := 0.0
	for y in size.y:
		var last := image.get_pixel(size.x - 1, y)
		var first := image.get_pixel(0, y)
		var before := image.get_pixel(size.x - 2, y)
		across += absf(last.r - first.r) + absf(last.g - first.g) + absf(last.b - first.b) + absf(last.a - first.a)
		inside += absf(last.r - before.r) + absf(last.g - before.g) + absf(last.b - before.b) + absf(last.a - before.a)
	var doubled := Image.create(size.x * 2, size.y, false, Image.FORMAT_RGBA8)
	doubled.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i.ZERO)
	image.flip_x()
	doubled.blit_rect(image, Rect2i(Vector2i.ZERO, size), Vector2i(size.x, 0))
	var problem := _save(doubled, out)
	if problem == "":
		print("ART mirror: %d x %d -> %s (its own edge jumped %.1f times what it does inside)" % [size.x * 2, size.y, out, across / maxf(inside, 0.001)])
	return problem


## The runs of rows that have something drawn in them: [top, bottom) each.
func _bands(alpha: PackedByteArray, size: Vector2i) -> Array[Vector2i]:
	var found: Array[Vector2i] = []
	var start := -1
	for y in size.y + 1:
		var on := y < size.y and _row_cover(alpha, size.x, y, 0, size.x) > 0.02
		if on and start < 0:
			start = y
		elif not on and start >= 0:
			# A thin gap inside one band is not the end of it.
			if not found.is_empty() and start - found[-1].y < size.y * 0.012:
				found[-1].y = y
			else:
				found.append(Vector2i(start, y))
			start = -1
	return found.filter(func(band: Vector2i) -> bool: return band.y - band.x > size.y * 0.04)


func _atlas(image: Image, out: String) -> String:
	var size := image.get_size()
	var alpha := _alpha(image)
	var cols := _int("cols", 4)
	var tile := _int("tile", 64)
	@warning_ignore("integer_division")
	var cell := size.x / cols
	var bands := _bands(alpha, size)
	var said := ", ".join(bands.map(func(band: Vector2i) -> String: return "%d to %d" % [band.x, band.y]))
	var wanted: PackedStringArray = str(_opts.get("bands", "")).split(",", false)
	if wanted.size() != bands.size():
		return "%d bands of rows found (%s px, of %d) and `bands` names %d. Look at the picture and say what each band is, from the top: bands=2,top,bottom" % [bands.size(), said, size.y, wanted.size()]
	# Each output row: where it is cut from, and the rows outside its band, which are made clear.
	var rows: Array[Dictionary] = []
	for index in bands.size():
		var band := bands[index]
		var kind := wanted[index]
		if kind == "top":
			rows.append({"top": band.x, "height": cell, "from": band.x, "to": band.y})
		elif kind == "bottom":
			rows.append({"top": maxi(band.y - cell, 0), "height": cell, "from": band.x, "to": band.y, "stands": true})
		elif kind.is_valid_int() and int(kind) > 0:
			for part in int(kind):
				@warning_ignore("integer_division")
				var top := band.x + (band.y - band.x) * part / int(kind)
				@warning_ignore("integer_division")
				var bottom := band.x + (band.y - band.x) * (part + 1) / int(kind)
				rows.append({"top": top, "height": bottom - top, "from": top, "to": bottom})
		else:
			return "`bands` has \"%s\"; each is a number of rows, `top` or `bottom`" % kind
	var sheet := Image.create(tile * cols, tile * rows.size(), false, Image.FORMAT_RGBA8)
	var surfaces: Array[int] = []
	var clear := Color(0, 0, 0, 0)
	for y in rows.size():
		var row := rows[y]
		var top: int = row["top"]
		var height: int = mini(row["height"], size.y - top)
		# Where feet stand: the first row drawn most of the way across.
		var surface := -1
		for line in range(maxi(top, row["from"]), mini(top + height, row["to"])):
			if row.has("stands"):
				break  # decorations stand on the cell's bottom edge: there is no surface
			if _row_cover(alpha, size.x, line, 0, size.x) > 0.7:
				surface = roundi(float(line - top) * tile / height)
				break
		surfaces.append(surface)
		for x in cols:
			var cut := image.get_region(Rect2i(x * cell, top, cell, height))
			for line in height:
				if top + line < row["from"] or top + line >= row["to"]:
					for column in cell:
						cut.set_pixel(column, line, clear)
			sheet.blit_rect(_scaled(cut, tile, tile), Rect2i(0, 0, tile, tile), Vector2i(x, y) * tile)
	var problem := _save(sheet, out)
	if problem == "":
		_note(out.get_basename() + ".json", {"tile": tile, "cols": cols, "rows": rows.size(), "surface": surfaces, "bands_found": bands.map(func(band: Vector2i) -> Array: return [band.x, band.y])})
		print("ART atlas: %d x %d tiles of %d px -> %s (bands at %s; surface at %s)" % [cols, rows.size(), tile, out, said, surfaces])
	return problem


func _spread(values: Array) -> float:
	var mean := 0.0
	for value: float in values:
		mean += value / values.size()
	var sum := 0.0
	for value: float in values:
		sum += (value - mean) * (value - mean) / values.size()
	return snappedf(sqrt(sum), 0.1)


func _sheet(image: Image, out: String) -> String:
	var cols := _int("cols", 4)
	var rows := _int("rows", 4)
	var air := clampi(_int("air", 0), 0, cols * rows - 1)
	@warning_ignore("integer_division")
	var cell := Vector2i(image.get_width() / cols, image.get_height() / rows)
	var alpha := _alpha(image)
	var frames: Array[Image] = []
	var boxes: Array[Rect2i] = []
	var strays := 0
	for index in cols * rows:
		@warning_ignore("integer_division")
		var origin := Vector2i(index % cols, index / cols) * cell
		var islands := _islands(alpha, image.get_width(), Rect2i(origin, cell), 2)
		var found: Array[Dictionary] = islands["found"]
		if found.is_empty():
			return "cell %d of %d has no drawing" % [index + 1, cols * rows]
		strays += found.size() - 1
		frames.append(_cut(image, islands, found[0]))
		boxes.append(Rect2i((found[0]["box"] as Rect2i).position - origin, (found[0]["box"] as Rect2i).size))
	var ground := boxes.slice(0, boxes.size() - air)
	var tallest := 1
	for box in ground:
		tallest = maxi(tallest, box.size.y)
	var lowest := 0
	for box in boxes.slice(boxes.size() - air):
		lowest = maxi(lowest, box.end.y)
	var scale := float(_int("height", tallest)) / tallest
	var side := roundi(maxi(cell.x, cell.y) * scale) + 8
	var baseline := side - 6
	var sheet := Image.create(side * cols, side * rows, false, Image.FORMAT_RGBA8)
	for index in frames.size():
		var box := boxes[index]
		var frame := _scaled(frames[index], roundi(box.size.x * scale), roundi(box.size.y * scale))
		@warning_ignore("integer_division")
		var corner := Vector2i(index % cols, index / cols) * side
		# A standing or running frame stands on the line; a jump keeps the height it was drawn at.
		var lift := 0 if index < frames.size() - air else roundi((lowest - box.end.y) * scale)
		var y := maxi(baseline - lift - frame.get_height(), 0)
		sheet.blit_rect(frame, Rect2i(Vector2i.ZERO, frame.get_size()), corner + Vector2i(roundi(box.position.x * scale) + 4, y))
	var problem := _save(sheet, out)
	if problem == "":
		var numbers := {
			"cell": side, "baseline": baseline, "cols": cols, "rows": rows,
			"height_spread_px": _spread(ground.map(func(box: Rect2i) -> float: return box.size.y)),
			"baseline_spread_px": _spread(ground.map(func(box: Rect2i) -> float: return box.end.y)),
			"strays_from_other_cells": strays,
		}
		_note(out.get_basename() + ".json", numbers)
		print("ART sheet: %d frames in cells of %d px, baseline %d -> %s (as drawn: heights spread %.1f px, baselines %.1f px, %d strays dropped)" % [frames.size(), side, baseline, out, numbers["height_spread_px"], numbers["baseline_spread_px"], strays])
	return problem


func _parts(image: Image, out: String) -> String:
	var names: PackedStringArray = str(_opts.get("names", "")).split(",", false)
	if names.is_empty():
		return "name the parts in reading order: names=head,torso,arm,leg,tail"
	var counts: Array[int] = []
	for count in str(_opts.get("rows", names.size())).split(",", false):
		counts.append(int(count))
	if counts.reduce(func(sum: int, count: int) -> int: return sum + count, 0) != names.size():
		return "`rows` must add up to the %d names" % names.size()
	var islands := _islands(_alpha(image), image.get_width(), Rect2i(Vector2i.ZERO, image.get_size()), 4)
	@warning_ignore("integer_division")
	var least := image.get_width() * image.get_height() / 16 * 0.003
	var found: Array = (islands["found"] as Array).filter(func(island: Dictionary) -> bool: return island["area"] > least)
	if found.size() < names.size():
		return "%d separate drawings found, %d needed. Parts that touch count as one: generate the picture again with the parts further apart" % [found.size(), names.size()]
	var kept := found.slice(0, names.size())
	kept.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["box"] as Rect2i).get_center().y < (b["box"] as Rect2i).get_center().y)
	var scale := float(_opts.get("scale", 1.0))
	var sizes := {}
	var next := 0
	for count in counts:
		var row := kept.slice(next, next + count)
		row.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return (a["box"] as Rect2i).position.x < (b["box"] as Rect2i).position.x)
		for island: Dictionary in row:
			var part := _cut(image, islands, island)
			if scale != 1.0:
				part = _scaled(part, roundi(part.get_width() * scale), roundi(part.get_height() * scale))
			var problem := _save(part, out.path_join(names[next] + ".png"))
			if problem != "":
				return problem
			sizes[names[next]] = [part.get_width(), part.get_height()]
			next += 1
	_note(out.path_join("parts.json"), {"sizes": sizes, "extra_drawings": found.size() - names.size()})
	print("ART parts: %s -> %s (%d more drawings in the picture were left out)" % [sizes, out, found.size() - names.size()])
	return ""


func _board(paths: PackedStringArray) -> String:
	var pictures: Array[Image] = []
	var width := 16
	var height := 0
	for path in paths.slice(1):
		var picture := _load(path)
		if picture == null:
			return "%s is not a picture that loads" % path
		pictures.append(picture)
		width += picture.get_width() + 16
		height = maxi(height, picture.get_height())
	var board := Image.create(width, height + 32, false, Image.FORMAT_RGBA8)
	board.fill(Color.html(str(_opts.get("bg", "808080"))))
	var x := 16
	for picture in pictures:
		# Each stands on the same line, as in the game.
		board.blend_rect(picture, Rect2i(Vector2i.ZERO, picture.get_size()), Vector2i(x, 16 + height - picture.get_height()))
		x += picture.get_width() + 16
	var problem := _save(board, paths[0])
	if problem == "":
		print("ART board: %d pictures, left to right as named -> %s" % [pictures.size(), paths[0]])
	return problem
