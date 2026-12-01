extends SceneTree
## Loads every world/*.tscn in a fresh process and says what is in it. Exits
## with 0 only when each one loads and has ground with collision. Copied into
## the game project by the godot-world skill.
##
##   "$GODOT_BIN" --headless --path . --script res://world/scripts/check_world.gd


func _init() -> void:
	var names: PackedStringArray = OS.get_cmdline_user_args()
	if names.is_empty():
		for file in DirAccess.get_files_at("res://world"):
			if file.ends_with(".tscn"):
				names.append(file.get_basename())
	var good := 0
	for name in names:
		if _check(name):
			good += 1
	print("check_world: %d of %d good" % [good, names.size()])
	quit(0 if good == names.size() and good > 0 else 1)


func _check(name: String) -> bool:
	var path := "res://world/%s.tscn" % name
	var scene := load(path) as PackedScene if ResourceLoader.exists(path) else null
	if scene == null:
		printerr("CHECK ERROR %s: %s does not load" % [name, path])
		return false
	var world := scene.instantiate()
	var problems: PackedStringArray = []
	var parts: PackedStringArray = []

	var terrain := world.get_node_or_null("Terrain") as StaticBody3D
	var mesh := terrain.get_node_or_null("Mesh") as MeshInstance3D if terrain else null
	var collision := terrain.get_node_or_null("Collision") as CollisionShape3D if terrain else null
	if mesh == null or mesh.mesh == null:
		problems.append("no terrain mesh")
	else:
		var box := mesh.mesh.get_aabb()
		parts.append("terrain %.0f x %.0f m, %.1f to %.1f m high" % [
			box.size.x, box.size.z, box.position.y, box.end.y])
	var shape := collision.shape as ConcavePolygonShape3D if collision else null
	if shape == null or shape.get_faces().is_empty():
		problems.append("no collision on the terrain")
	else:
		parts.append("collision %d triangles" % (shape.get_faces().size() / 3))

	var planted := 0
	for node in world.find_children("*", "MultiMeshInstance3D", true, false):
		var many := (node as MultiMeshInstance3D).multimesh
		if many == null or many.mesh == null:
			problems.append("%s has no mesh" % node.name)
		else:
			planted += many.instance_count
	parts.append("foliage %d" % planted)
	parts.append("sun" if world.get_node_or_null("Sun") is DirectionalLight3D else "no sun")
	var environment := world.get_node_or_null("Environment") as WorldEnvironment
	parts.append("sky" if environment and environment.environment and environment.environment.sky else "no sky")
	if not world.get_node_or_null("ShotCamera") is Camera3D:
		problems.append("no ShotCamera")
	world.free()

	if not problems.is_empty():
		printerr("CHECK ERROR %s: %s" % [name, "; ".join(problems)])
		return false
	print("CHECK %s: %s" % [name, ", ".join(parts)])
	return true
