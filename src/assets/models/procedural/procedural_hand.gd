@tool
class_name ProceduralHand
extends Node3D
## A hand in one pose and upgrade level, built by HandRig as soon as its pose or level is set,
## so an instanced scene has its meshes before it enters the tree (Placeholders measures them).
## Also builds in the editor. Each pose and level has its own scene in hands/, so each can get
## its own animations: an AnimationPlayer saved in the scene is kept; without one, the hand gets
## the procedural clips of ProceduralAnimations.

@export_enum("rest", "sweep", "punch", "swipe", "smash", "snatch", "guiding-missile") var pose: String = "rest":
	set(value):
		pose = value
		_rebuild()
## Upgrade level; level 2 is larger, with longer, clawed fingers.
@export_range(1, 2) var level: int = 1:
	set(value):
		level = value
		_rebuild()

var _procedural_player: AnimationPlayer


func _ready() -> void:
	if get_node_or_null("Pivot") == null:
		_rebuild()


func _rebuild() -> void:
	var old := get_node_or_null("Pivot")
	if old != null:
		remove_child(old)
		old.free()
	var pivot := HandRig.build(pose, level)
	add_child(pivot)
	var player := get_node_or_null("AnimationPlayer") as AnimationPlayer
	if player != null and player != _procedural_player:
		return
	if player == null:
		player = AnimationPlayer.new()
		player.name = "AnimationPlayer"
		add_child(player)
		_procedural_player = player
	if player.has_animation_library(""):
		player.remove_animation_library("")
	player.add_animation_library("", ProceduralAnimations.hand_library(pivot, "%s:%d" % [pose, level]))
