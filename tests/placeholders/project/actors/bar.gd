extends Control
## The HUD's bar, drawn by the interface: not a stand-in.


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#30c060"))
