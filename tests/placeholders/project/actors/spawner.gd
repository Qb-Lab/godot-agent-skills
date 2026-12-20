extends Node
## Makes a spark in code when the level starts: a stand-in only the audit's run sees.


func _ready() -> void:
	var spark := ColorRect.new()
	spark.name = "Spark"
	spark.color = Color("#ffd23f")
	spark.size = Vector2(12, 12)
	get_parent().add_child.call_deferred(spark)
