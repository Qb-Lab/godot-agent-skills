extends Node2D
## A platform drawn as a flat rectangle: a stand-in the audit finds by its code.


func _draw() -> void:
	draw_rect(Rect2(-80, -10, 160, 20), Color("#7a7a7a"))
