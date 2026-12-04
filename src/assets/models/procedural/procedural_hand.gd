@tool
class_name ProceduralHand
extends Node3D
## A hand in one pose and upgrade level, built by HandRig when it enters the tree, also in the
## editor. Each pose and level has its own scene in hands/, so each can get its own animations.

@export_enum("rest", "sweep", "punch", "swipe", "smash", "snatch", "guiding-missile") var pose: String = "rest":
	set(value):
		pose = value
		if is_inside_tree():
			_rebuild()
## Upgrade level; level 2 has longer fingers.
@export_range(1, 2) var level: int = 1:
	set(value):
		level = value
		if is_inside_tree():
			_rebuild()


func _ready() -> void:
	_rebuild()


func _rebuild() -> void:
	var old := get_node_or_null("Pivot")
	if old != null:
		remove_child(old)
		old.queue_free()
	add_child(HandRig.build(pose, level))
