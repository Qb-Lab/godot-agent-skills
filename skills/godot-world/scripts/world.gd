extends RefCounted
## Builds a small outdoor world for a Godot 4 project: a terrain with collision,
## foliage scattered over it, water, and lighting. Copied into the game project by
## the godot-world skill as res://world/scripts/world.gd. Do not edit the copy:
## a world is one short script that uses this file, so it can be built again.
##
##   extends SceneTree
##   const World := preload("res://world/scripts/world.gd")
##   var result := 1
##   func _initialize() -> void:
##       var w := World.new("meadow", 42)
##       w.terrain({size = 128.0, height = 14.0})
##       w.foliage("pine", {count = 300})
##       w.lighting("noon")
##       result = w.save()
##   func _process(_delta: float) -> bool:
##       quit(result)
##       return true
##
## Units are metres, Y is up, and the world is centred on the origin.

const PRESETS := {
	"noon": {
		sun_angle = Vector2(-55.0, -35.0), sun_color = Color(1.0, 0.97, 0.9), sun_energy = 1.3,
		sky_top = Color(0.22, 0.42, 0.75), sky_horizon = Color(0.62, 0.74, 0.86),
		ground = Color(0.42, 0.5, 0.56), ambient = 0.9,
		fog_color = Color(0.66, 0.76, 0.86), fog_density = 0.0012,
	},
	"dusk": {
		sun_angle = Vector2(-12.0, -70.0), sun_color = Color(1.0, 0.62, 0.36), sun_energy = 1.1,
		sky_top = Color(0.16, 0.18, 0.38), sky_horizon = Color(0.95, 0.55, 0.35),
		ground = Color(0.4, 0.28, 0.26), ambient = 0.7,
		fog_color = Color(0.85, 0.55, 0.42), fog_density = 0.003,
	},
	"overcast": {
		sun_angle = Vector2(-65.0, 20.0), sun_color = Color(0.85, 0.88, 0.92), sun_energy = 0.5,
		sky_top = Color(0.5, 0.54, 0.58), sky_horizon = Color(0.7, 0.72, 0.74),
		ground = Color(0.55, 0.57, 0.59), ambient = 1.3,
		fog_color = Color(0.68, 0.7, 0.72), fog_density = 0.003,
	},
	"night": {
		sun_angle = Vector2(-40.0, 140.0), sun_color = Color(0.55, 0.65, 1.0), sun_energy = 0.25,
		sky_top = Color(0.01, 0.015, 0.04), sky_horizon = Color(0.05, 0.07, 0.14),
		ground = Color(0.01, 0.01, 0.02), ambient = 0.5,
		fog_color = Color(0.04, 0.06, 0.12), fog_density = 0.004,
	},
}

const TERRAIN_DEFAULTS := {
	size = 128.0,          # metres along X and along Z
	cell = 1.0,            # metres between two height samples
	height = 12.0,         # the highest the ground can be, in metres above 0
	frequency = 0.012,     # lower is broader hills
	octaves = 4,
	sharpness = 1.6,       # above 1 flattens the valleys and keeps the peaks
	flat_radius = 0.0,     # metres around the origin kept level, for the play area
	flat_height = 1.0,     # how high that level area is
	flat_blend = 12.0,     # metres over which it meets the hills
	rim = 0.0,             # metres the border is raised by, to close the world in
	snow_above = -1.0,     # heights above this are snow; below 0 means no snow
	sand_below = -1.0,     # heights below this are sand; below 0 means no sand
	grass = Color(0.32, 0.5, 0.22),
	rock = Color(0.42, 0.4, 0.38),
	sand = Color(0.76, 0.7, 0.5),
	snow = Color(0.93, 0.95, 0.97),
}

const FOLIAGE_DEFAULTS := {
	count = 200,
	min_height = -1000.0,  # only where the ground is at least this high
	max_height = 1000.0,   # and at most this high
	max_slope = 30.0,      # degrees; steeper ground is left bare
	clear_radius = 0.0,    # metres around the origin left empty
	scale = Vector2(0.8, 1.3),
	sink = 0.05,           # metres pushed into the ground, so nothing floats on a slope
	shadows = true,
}

var name: String
var seed: int
var root: Node3D
var errors: PackedStringArray = []

var _size := 0.0
var _cell := 1.0
var _n := 0
var _heights := PackedFloat32Array()
var _low := 0.0
var _high := 0.0
var _notes: PackedStringArray = []
var _layers := 0
var _has_camera := false
var _written: PackedStringArray = []


func _init(world_name: String, world_seed: int = 1) -> void:
	name = world_name
	seed = world_seed
	root = Node3D.new()
	root.name = world_name.to_pascal_case()
	if not world_name.is_valid_filename() or world_name.contains(" ") or world_name.contains("."):
		_fail("the name '%s' cannot be a file name: use letters, digits and dashes" % world_name)
	DirAccess.make_dir_recursive_absolute("res://world")


## The ground: a mesh shaped by noise, coloured by height and slope, with collision.
func terrain(options: Dictionary = {}) -> void:
	var o := _options(options, TERRAIN_DEFAULTS, "terrain")
	_size = float(o.size)
	_cell = float(o.cell)
	if _size <= 0.0 or _cell <= 0.0:
		return _fail("terrain: size and cell must be above 0")
	_n = int(round(_size / _cell)) + 1
	if _n < 3 or _n > 513:
		return _fail("terrain: size / cell gives %d samples a side; keep it between 2 and 512" % (_n - 1))

	var noise := FastNoiseLite.new()
	noise.seed = seed
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = int(o.octaves)
	noise.frequency = float(o.frequency)

	var half := _size / 2.0
	_heights.resize(_n * _n)
	_low = INF
	_high = -INF
	for j in _n:
		for i in _n:
			var x := -half + i * _cell
			var z := -half + j * _cell
			var t := clampf(noise.get_noise_2d(x, z) * 0.5 + 0.5, 0.0, 1.0)
			var h := pow(t, float(o.sharpness)) * float(o.height)
			var edge := maxf(absf(x), absf(z)) / half
			if float(o.rim) > 0.0:
				h += smoothstep(0.7, 1.0, edge) * float(o.rim)
			if float(o.flat_radius) > 0.0:
				var d := Vector2(x, z).length()
				var k := smoothstep(float(o.flat_radius), float(o.flat_radius) + float(o.flat_blend), d)
				h = lerpf(float(o.flat_height), h, k)
			_heights[j * _n + i] = h
			_low = minf(_low, h)
			_high = maxf(_high, h)

	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	vertices.resize(_n * _n)
	normals.resize(_n * _n)
	colors.resize(_n * _n)
	var tint := FastNoiseLite.new()
	tint.seed = seed + 7
	tint.frequency = 0.08
	for j in _n:
		for i in _n:
			var at := j * _n + i
			var x := -half + i * _cell
			var z := -half + j * _cell
			var h := _heights[at]
			var normal := _grid_normal(i, j)
			vertices[at] = Vector3(x, h, z)
			normals[at] = normal
			var color: Color = o.grass
			color = color.lerp(o.rock, smoothstep(0.86, 0.68, normal.y))
			if float(o.sand_below) >= 0.0:
				color = color.lerp(o.sand, smoothstep(float(o.sand_below) + 0.6, float(o.sand_below), h))
			if float(o.snow_above) >= 0.0:
				color = color.lerp(o.snow, smoothstep(float(o.snow_above), float(o.snow_above) + 1.5, h))
			colors[at] = color.darkened(0.08 * (tint.get_noise_2d(x, z) + 1.0))
	for j in _n - 1:
		for i in _n - 1:
			var a := j * _n + i
			var b := a + 1
			var c := a + _n
			var d := c + 1
			indices.append_array(PackedInt32Array([a, b, c, b, d, c]))

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.roughness = 1.0
	mesh.surface_set_material(0, material)
	_keep(mesh, "terrain")

	var body := StaticBody3D.new()
	body.name = "Terrain"
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	body.add_child(visual)
	var shape := ConcavePolygonShape3D.new()
	shape.set_faces(mesh.get_faces())
	_keep(shape, "collision")
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	body.add_child(collision)
	root.add_child(body)
	_notes.append("%d x %d m, ground %.1f to %.1f m, %d triangles" % [
		int(_size), int(_size), _low, _high, (_n - 1) * (_n - 1) * 2])


## The height of the ground at a point, in metres. 0 outside the terrain.
func height_at(x: float, z: float) -> float:
	if _n == 0:
		return 0.0
	var half := _size / 2.0
	var fx := clampf((x + half) / _cell, 0.0, _n - 1.001)
	var fz := clampf((z + half) / _cell, 0.0, _n - 1.001)
	var i := int(fx)
	var j := int(fz)
	var u := fx - i
	var v := fz - j
	var top := lerpf(_heights[j * _n + i], _heights[j * _n + i + 1], u)
	var bottom := lerpf(_heights[(j + 1) * _n + i], _heights[(j + 1) * _n + i + 1], u)
	return lerpf(top, bottom, v)


## How steep the ground is at a point, in degrees. 0 is level.
func slope_at(x: float, z: float) -> float:
	if _n == 0:
		return 0.0
	var half := _size / 2.0
	var i := clampi(int(round((x + half) / _cell)), 0, _n - 1)
	var j := clampi(int(round((z + half) / _cell)), 0, _n - 1)
	return rad_to_deg(acos(clampf(_grid_normal(i, j).y, -1.0, 1.0)))


## Many copies of one mesh scattered over the terrain. `what` is one of the
## built-in shapes (pine, tree, bush, rock, grass) or the path of a model in the
## project, such as "res://art/models/crate.glb".
func foliage(what: String, options: Dictionary = {}) -> void:
	var o := _options(options, FOLIAGE_DEFAULTS, "foliage " + what)
	if _n == 0:
		return _fail("foliage %s: build the terrain first" % what)
	var mesh := _foliage_mesh(what)
	if mesh == null:
		return
	_layers += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed, what, _layers])
	var half := _size / 2.0 - _cell
	var placed: Array[Transform3D] = []
	var tries := 0
	var wanted := int(o.count)
	while placed.size() < wanted and tries < wanted * 30:
		tries += 1
		var x := rng.randf_range(-half, half)
		var z := rng.randf_range(-half, half)
		if Vector2(x, z).length() < float(o.clear_radius):
			continue
		var h := height_at(x, z)
		if h < float(o.min_height) or h > float(o.max_height):
			continue
		if slope_at(x, z) > float(o.max_slope):
			continue
		var scale: Vector2 = o.scale
		var s := rng.randf_range(scale.x, scale.y)
		var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3(s, s, s))
		placed.append(Transform3D(basis, Vector3(x, h - float(o.sink), z)))

	var label := what.get_file().get_basename().to_snake_case()
	var many := _many(mesh, placed, "%s%d" % [label, _layers])
	if many == null:
		return
	var node := MultiMeshInstance3D.new()
	node.name = "%s%d" % [label.to_pascal_case(), _layers]
	node.multimesh = many
	if not bool(o.shadows):
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	_notes.append("%s %d" % [label, placed.size()])
	if placed.size() < wanted:
		# Not an error: the terrain may simply have less room than was asked for.
		print("NOTE foliage %s: room for %d of %d (height and slope limits)" % [what, placed.size(), wanted])


## A flat sheet of water across the whole terrain at a height. No collision.
func water(level: float, color: Color = Color(0.15, 0.38, 0.5, 0.75)) -> void:
	if _n == 0:
		return _fail("water: build the terrain first")
	var plane := PlaneMesh.new()
	plane.size = Vector2(_size, _size)
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.08
	material.metallic = 0.2
	plane.material = material
	var node := MeshInstance3D.new()
	node.name = "Water"
	node.mesh = plane
	node.position.y = level
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(node)
	_notes.append("water at %.1f m" % level)


## A sun, a sky, ambient light, fog and tone mapping. `preset` is noon, dusk,
## overcast or night; `overrides` replaces single values of the preset.
func lighting(preset: String = "noon", overrides: Dictionary = {}) -> void:
	if not PRESETS.has(preset):
		return _fail("lighting: no preset '%s'; there are %s" % [preset, ", ".join(PRESETS.keys())])
	var p := _options(overrides, PRESETS[preset], "lighting")

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	var angle: Vector2 = p.sun_angle
	sun.rotation_degrees = Vector3(angle.x, angle.y, 0.0)
	sun.light_color = p.sun_color
	sun.light_energy = float(p.sun_energy)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = maxf(_size, 100.0)
	root.add_child(sun)

	var sky_material := ProceduralSkyMaterial.new()
	sky_material.sky_top_color = p.sky_top
	sky_material.sky_horizon_color = p.sky_horizon
	sky_material.ground_horizon_color = p.sky_horizon
	sky_material.ground_bottom_color = p.ground
	var sky := Sky.new()
	sky.sky_material = sky_material
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = float(p.ambient)
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = float(p.fog_density) > 0.0
	environment.fog_light_color = p.fog_color
	environment.fog_density = float(p.fog_density)
	environment.fog_sky_affect = 0.2
	var node := WorldEnvironment.new()
	node.name = "Environment"
	node.environment = environment
	root.add_child(node)
	_notes.append("light " + preset)


## Where the screenshot is taken from. Without a call, save() puts the camera
## above a corner of the terrain, looking at its middle. The camera is never the
## current one: the game brings its own.
func camera(from: Vector3, looking_at: Vector3, fov: float = 60.0) -> void:
	var old := root.get_node_or_null("ShotCamera")
	if old:
		root.remove_child(old)
		old.free()
	var floor_here := height_at(from.x, from.z) + 1.5
	if from.y < floor_here:
		print("NOTE camera: %.1f m is under the ground there; lifted to %.1f m" % [from.y, floor_here])
		from.y = floor_here
	var node := Camera3D.new()
	node.name = "ShotCamera"
	node.fov = fov
	node.far = maxf(_size * 4.0, 500.0)
	node.transform = Transform3D(Basis.looking_at(looking_at - from, Vector3.UP), from)
	root.add_child(node)
	_has_camera = true


## Writes res://world/<name>.tscn and prints the WORLD line. Returns the exit
## code: 0 when the world was saved, 1 when anything went wrong.
func save() -> int:
	if _n == 0:
		_fail("there is no terrain: call terrain() first")
	if errors.is_empty() and not _has_camera:
		var reach := _size * 0.42
		var eye := Vector3(reach, maxf(_high, height_at(reach, reach)) + _size * 0.16, reach)
		camera(eye, Vector3(0.0, height_at(0.0, 0.0) + (_high - _low) * 0.25, 0.0))
	var path := "res://world/%s.tscn" % name
	if errors.is_empty():
		for node in root.find_children("*", "", true, false):
			node.owner = root
		var scene := PackedScene.new()
		var packed := scene.pack(root)
		if packed != OK:
			_fail("the scene could not be packed (%s)" % error_string(packed))
		else:
			var saved := ResourceSaver.save(scene, path)
			if saved != OK:
				_fail("%s could not be written (%s)" % [path, error_string(saved)])
	root.free()
	if not errors.is_empty():
		for line in errors:
			printerr("WORLD ERROR %s: %s" % [name, line])
		# Half a world is worse than none: the files of this run go again.
		for file in _written:
			DirAccess.remove_absolute(file)
		return 1
	print("WORLD %s: %s, seed %d -> %s" % [name, ", ".join(_notes), seed, path.trim_prefix("res://")])
	return 0


func _grid_normal(i: int, j: int) -> Vector3:
	var left := _heights[j * _n + maxi(i - 1, 0)]
	var right := _heights[j * _n + mini(i + 1, _n - 1)]
	var back := _heights[maxi(j - 1, 0) * _n + i]
	var front := _heights[mini(j + 1, _n - 1) * _n + i]
	return Vector3(left - right, 2.0 * _cell, back - front).normalized()


func _foliage_mesh(what: String) -> Mesh:
	match what:
		"pine":
			return _join([
				[_cylinder(0.12, 0.16, 1.0), Vector3(0, 0.5, 0), Color(0.33, 0.23, 0.15)],
				[_cylinder(0.0, 1.1, 2.2), Vector3(0, 1.9, 0), Color(0.13, 0.33, 0.2)],
				[_cylinder(0.0, 0.8, 1.8), Vector3(0, 3.1, 0), Color(0.15, 0.38, 0.22)],
			])
		"tree":
			return _join([
				[_cylinder(0.16, 0.22, 2.0), Vector3(0, 1.0, 0), Color(0.36, 0.26, 0.17)],
				[_ball(1.5, 2.4), Vector3(0, 3.0, 0), Color(0.24, 0.45, 0.18)],
			])
		"bush":
			return _join([[_ball(0.7, 0.9), Vector3(0, 0.35, 0), Color(0.22, 0.4, 0.17)]])
		"rock":
			return _join([[_ball(0.8, 0.9, 6, 4), Vector3(0, 0.25, 0), Color(0.45, 0.44, 0.42)]])
		"grass":
			return _join([[_cylinder(0.0, 0.12, 0.5, 4), Vector3(0, 0.25, 0), Color(0.38, 0.58, 0.24)]])
	if not ResourceLoader.exists(what):
		_fail("foliage: '%s' is neither a built-in shape (pine, tree, bush, rock, grass) nor a file Godot has imported; run the import first" % what)
		return null
	var loaded: Resource = load(what)
	if loaded is Mesh:
		return loaded.duplicate(true)
	if loaded is PackedScene:
		var instance: Node = loaded.instantiate()
		var found: Mesh = null
		var meshes := instance.find_children("*", "MeshInstance3D", true, false)
		if instance is MeshInstance3D:
			meshes.push_front(instance)
		if not meshes.is_empty():
			# A copy, so the world does not point into Godot's import cache.
			found = (meshes[0] as MeshInstance3D).mesh.duplicate(true)
		instance.free()
		if found:
			if meshes.size() > 1:
				print("NOTE foliage %s: the file holds %d meshes, the first is used" % [what, meshes.size()])
			return found
	_fail("foliage: '%s' holds no mesh" % what)
	return null


func _cylinder(top: float, bottom: float, height: float, sides: int = 8) -> Mesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return mesh


func _ball(radius: float, height: float, sides: int = 10, rings: int = 6) -> Mesh:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = rings
	return mesh


## One mesh out of several coloured parts: a surface per part.
func _join(parts: Array) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	for part in parts:
		var tool := SurfaceTool.new()
		tool.append_from(part[0], 0, Transform3D(Basis.IDENTITY, part[1]))
		tool.commit(mesh)
		var material := StandardMaterial3D.new()
		material.albedo_color = part[2]
		material.roughness = 1.0
		mesh.surface_set_material(mesh.get_surface_count() - 1, material)
	return mesh


## A MultiMesh of the placed copies, saved beside the scene. The file is written
## as text by hand: with --headless nothing is drawn, Godot keeps no instance
## positions, and a MultiMesh saved the usual way comes back with every copy at
## the origin.
func _many(mesh: Mesh, placed: Array[Transform3D], label: String) -> MultiMesh:
	_keep(mesh, label + ".mesh")
	var numbers := PackedStringArray()
	for t in placed:
		var b := t.basis
		var o := t.origin
		for v in [b.x.x, b.y.x, b.z.x, o.x, b.x.y, b.y.y, b.z.y, o.y, b.x.z, b.y.z, b.z.z, o.z]:
			numbers.append("%.4f" % v)
	var path := "res://world/%s.%s.tres" % [name, label]
	var file := FileAccess.open(path, FileAccess.WRITE)
	_written.append(path)
	if file == null:
		_fail("%s could not be written (%s)" % [path, error_string(FileAccess.get_open_error())])
		return null
	file.store_string("
".join([
		'[gd_resource type="MultiMesh" format=3]',
		'',
		'[ext_resource type="ArrayMesh" path="%s" id="1"]' % mesh.resource_path,
		'',
		'[resource]',
		'transform_format = 1',
		'instance_count = %d' % placed.size(),
		'mesh = ExtResource("1")',
		'buffer = PackedFloat32Array(%s)' % ", ".join(numbers),
		'',
	]))
	file.close()
	var many := ResourceLoader.load(path, "MultiMesh", ResourceLoader.CACHE_MODE_REPLACE) as MultiMesh
	if many == null:
		_fail("%s was written and does not load" % path)
	return many


## Saves a large resource in a file of its own beside the scene, so the .tscn stays small.
func _keep(resource: Resource, label: String) -> void:
	var path := "res://world/%s.%s.res" % [name, label]
	_written.append(path)
	var saved := ResourceSaver.save(
		resource, path, ResourceSaver.FLAG_COMPRESS)
	if saved != OK:
		return _fail("%s could not be written (%s)" % [path, error_string(saved)])
	# So that the scene points at the file instead of holding a second copy.
	resource.take_over_path(path)


func _options(given: Dictionary, defaults: Dictionary, where: String) -> Dictionary:
	var merged := defaults.duplicate()
	for key in given:
		if not defaults.has(key):
			_fail("%s: no option '%s'; there are %s" % [where, key, ", ".join(defaults.keys())])
			continue
		merged[key] = given[key]
	return merged


func _fail(message: String) -> void:
	errors.append(message)
