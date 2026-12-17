extends Control
@export var target: Label
@export var many: Array[Node]
@export_enum("a","b") var kind: String = "a"
@export_flags("x","y") var flags := 0
@export var data: Resource
@export var any: Variant
@export_file var f: String
@export var c: Color
@export var m: Dictionary[String, int]
@onready var later := 3
