class_name Actor
extends Node2D

signal hurt

var health := 3


func hit() -> void:
	health -= 1
	Score.points += 1
	hurt.emit()
