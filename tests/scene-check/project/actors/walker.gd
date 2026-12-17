extends "res://actors/actor.gd"

@export var speed := 40.0


func _process(delta: float) -> void:
	position.x += speed * delta
