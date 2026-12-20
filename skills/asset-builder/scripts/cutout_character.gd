extends Node2D
## A character put together from generated parts (head, torso, arm, leg, tail)
## and moved by code. Copy it into the game (res://characters/cutout_character.gd,
## or beside the character it is for) and change the numbers: where each part
## joins the body, and the poses. A new action is one more branch in `show_state`.
##
## The parts are the files tools/anticrunch_art.gd wrote in `parts` mode: one PNG per
## part in `parts_dir`, all at one scale. The arm and the leg are each used
## twice, the far one darker. A part that is not there is left out, so a
## character without a tail needs no change.
##
## The node's own position is where the feet stand. The owner calls
## `show_state("idle" | "run" | "jump", vertical_speed, delta)` every frame and
## sets `scale.x = -1` to face left.

## The folder of the parts, for example "res://assets/player/parts".
@export_dir var parts_dir := ""
## How much darker the far arm and the far leg are drawn.
@export var far_tint := Color(0.72, 0.68, 0.8)

var _body: Node2D
var _head: Sprite2D
var _torso: Sprite2D
var _tail: Sprite2D
var _arms: Array[Sprite2D] = []
var _legs: Array[Sprite2D] = []
var _hip := 0.0
var _time := 0.0


func _ready() -> void:
	var torso := _size("torso")
	var head := _size("head")
	var leg := _size("leg")
	var arm := _size("arm")
	var tail := _size("tail")
	# The hip sits a little below the top of the leg, so the torso's hem covers the joint.
	_hip = -leg.y * 0.85
	_body = Node2D.new()
	_body.position = Vector2(0.0, _hip)
	add_child(_body)
	# Back to front. Each pivot is where the part joins the body; each position is
	# given in shares of the torso, so parts of another size still meet.
	_tail = _part("tail", Vector2(tail.x * 0.9, tail.y * 0.5), Vector2(-torso.x * 0.3, -torso.y * 0.2))
	_legs.append(_part("leg", Vector2(leg.x * 0.5, 0.0), Vector2(-torso.x * 0.14, -leg.y * 0.1), far_tint))
	_arms.append(_part("arm", Vector2(arm.x * 0.5, 0.0), Vector2(-torso.x * 0.05, -torso.y * 0.72), far_tint))
	_legs.append(_part("leg", Vector2(leg.x * 0.5, 0.0), Vector2(torso.x * 0.14, -leg.y * 0.1)))
	_torso = _part("torso", Vector2(torso.x * 0.5, torso.y), Vector2(0.0, torso.y * 0.08))
	_head = _part("head", Vector2(head.x * 0.45, head.y), Vector2(torso.x * 0.06, -torso.y * 0.78))
	_arms.append(_part("arm", Vector2(arm.x * 0.5, 0.0), Vector2(torso.x * 0.05, -torso.y * 0.72)))


func _texture(part: String) -> Texture2D:
	var path := parts_dir.path_join(part + ".png")
	return load(path) as Texture2D if ResourceLoader.exists(path) else null


func _size(part: String) -> Vector2:
	var texture := _texture(part)
	return texture.get_size() if texture else Vector2.ZERO


func _part(part: String, pivot: Vector2, at: Vector2, tint: Color = Color.WHITE) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.name = part.capitalize()
	sprite.texture = _texture(part)
	sprite.centered = false
	sprite.offset = -pivot
	sprite.position = at
	sprite.modulate = tint
	_body.add_child(sprite, true)
	return sprite


## Moves the parts towards the pose of `state`. `vy` is the vertical speed, negative while rising.
func show_state(state: String, vy: float, delta: float) -> void:
	_time += delta
	# The pose of standing still: a slow breath.
	var lean := 0.0
	var bob := sin(_time * 2.2) * 1.5
	var legs := [0.0, 0.0]
	var arms := [0.06, -0.06]
	var head := sin(_time * 2.2) * 0.03
	var tail := sin(_time * 1.6) * 0.12
	if state == "run":
		var step := _time * 13.0
		lean = 0.12
		bob = -absf(sin(step)) * 4.0
		legs = [sin(step) * 0.75, -sin(step) * 0.75]
		arms = [-sin(step) * 0.65, sin(step) * 0.65]
		head = -0.05
		tail = 0.25 + sin(step) * 0.2
	elif state == "jump":
		var rising := vy < 0.0
		lean = 0.08 if rising else -0.05
		bob = 0.0
		legs = [0.55, -0.35] if rising else [0.2, -0.25]
		arms = [-2.3, -2.0] if rising else [-1.1, -0.9]
		head = -0.08 if rising else 0.08
		tail = 0.5 if rising else -0.4
	# Every part eases to its pose, so a change of state never snaps.
	var blend := 1.0 - exp(-18.0 * delta)
	_body.rotation = lerp_angle(_body.rotation, lean, blend)
	_body.position.y = lerpf(_body.position.y, _hip + bob, blend)
	_head.rotation = lerp_angle(_head.rotation, head, blend)
	_tail.rotation = lerp_angle(_tail.rotation, tail, blend)
	for i in 2:
		_legs[i].rotation = lerp_angle(_legs[i].rotation, legs[i], blend)
		_arms[i].rotation = lerp_angle(_arms[i].rotation, arms[i], blend)
