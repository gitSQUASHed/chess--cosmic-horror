class_name BlackHold
extends Node3D
## A silent pause on the black screen left by the previous state, e.g. between the board
## collapse and the arrival. Finishes by itself after `seconds`.

signal finished(result: String)

var seconds := 1.0


func _ready() -> void:
	get_tree().create_timer(seconds).timeout.connect(func() -> void: finished.emit("continue"))
