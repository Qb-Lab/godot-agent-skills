class_name RiggedCharacter
extends RefCounted
## A generated, rigged character's clips put on the model that plays them.
##
## `generate_model` with `rig: true` writes three files: the rigged model
## (`models/fox.glb`) and its walk and run beside it (`models/fox.walk.glb`,
## `models/fox.run.glb`), each one animation on the same 24-bone skeleton.
## Godot imports each as its own scene. This takes the clip out of each clip
## scene and adds it to the model's AnimationPlayer, in a library named
## `clips`, looping, so the character's script plays `clips/walk` and
## `clips/run`.
##
##   var fox := preload("res://models/fox.glb").instantiate()
##   add_child(fox)
##   var player := RiggedCharacter.add_clips(fox, "res://models/fox.glb")
##   player.play("clips/walk")
##
## Copy it into the game (`scripts/rigged_character.gd`). It returns null, and
## prints why, when the model is not rigged or a clip moves a bone the model
## does not have: a clip from another skeleton would play as nothing.


static func add_clips(character: Node, model_path: String, names: PackedStringArray = ["walk", "run"]) -> AnimationPlayer:
	var player := _first(character, "AnimationPlayer") as AnimationPlayer
	var skeleton := _first(character, "Skeleton3D") as Skeleton3D
	if player == null or skeleton == null:
		push_error("%s has no AnimationPlayer or no Skeleton3D: it is not rigged" % model_path)
		return null
	var library := AnimationLibrary.new()
	var stem := model_path.get_basename()
	for clip in names:
		var path := "%s.%s.%s" % [stem, clip, model_path.get_extension()]
		if not ResourceLoader.exists(path):
			continue
		var source := (load(path) as PackedScene).instantiate()
		var from := _first(source, "AnimationPlayer") as AnimationPlayer
		if from == null or from.get_animation_list().is_empty():
			source.free()
			push_error("%s has no animation" % path)
			return null
		var animation: Animation = from.get_animation(from.get_animation_list()[0]).duplicate()
		source.free()
		var missing := _missing_bones(animation, skeleton)
		if not missing.is_empty():
			push_error("%s moves bones %s does not have: %s" % [path, model_path, ", ".join(missing)])
			return null
		animation.loop_mode = Animation.LOOP_LINEAR
		library.add_animation(clip, animation)
	if library.get_animation_list().is_empty():
		push_error("no clip beside %s (looked for %s)" % [model_path, ", ".join(names)])
		return null
	if player.has_animation_library("clips"):
		player.remove_animation_library("clips")
	player.add_animation_library("clips", library)
	return player


static func _first(node: Node, type: String) -> Node:
	var found := node.find_children("*", type, true, false)
	return found[0] if not found.is_empty() else null


static func _missing_bones(animation: Animation, skeleton: Skeleton3D) -> PackedStringArray:
	var missing: PackedStringArray = []
	for track in animation.get_track_count():
		var path := animation.track_get_path(track)
		if path.get_subname_count() == 0:
			continue
		var bone := path.get_subname(0)
		if skeleton.find_bone(bone) == -1 and not missing.has(bone):
			missing.append(bone)
	return missing
