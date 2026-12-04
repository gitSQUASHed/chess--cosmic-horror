@tool
class_name ProceduralHand
extends Node3D
## A hand in one pose and upgrade level, built by HandRig as soon as its pose or level is set,
## so an instanced scene has its meshes before it enters the tree (Placeholders measures them).
## Also builds in the editor. Each pose and level has its own scene in hands/, so each can get
## its own animations.

@export_enum("rest", "sweep", "punch", "swipe", "smash", "snatch", "guiding-missile") var pose: String = "rest":
	set(value):
		pose = value
		_rebuild()
## Upgrade level; level 2 is larger, with longer, clawed fingers.
@export_range(1, 2) var level: int = 1:
	set(value):
		level = value
		_rebuild()


func _ready() -> void:
	if get_node_or_null("Pivot") == null:
		_rebuild()


func _rebuild() -> void:
	var old := get_node_or_null("Pivot")
	if old != null:
		remove_child(old)
		old.free()
	add_child(HandRig.build(pose, level))
