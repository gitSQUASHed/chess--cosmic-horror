@tool
class_name HandRig
extends RefCounted
## Builds a procedural right hand as a tree of joints, so animations can bend each finger.
## The hand is modelled palm down with its fingers along -Z, then turned by its pose.
##
## Structure of the returned node, which is named "Pivot" and carries the pose's turn:
## - Palm and Wrist: meshes
## - Index1 > Index2 > Index3, and the same for Middle, Ring, Little and Thumb: joints from
##   knuckle to tip. Each joint's mesh child "Bone" runs along its -Z axis, and the next joint
##   sits at the end of that bone. A finger joint's rotation.x is its bend (negative bends down).
##   At level 2 the last bone of each finger and the thumb ends in a claw point.

const SEGMENTS := 6
const PALM_SIZE := Vector3(0.62, 0.16, 0.68)
const KNUCKLE_Z := -0.3
const KNUCKLE_Y := 0.01
## Share of a finger's length taken by each of its three bones, from knuckle to tip.
const BONE_SHARES := [0.45, 0.31, 0.24]
## Each bone's tip radius relative to its root radius.
const TAPER := 0.8
## A clawed tip bone narrows further, then ends in a point this many root radii long.
const TIP_TAPER := 0.55
const CLAW_LENGTH := 2.0
## Looks by upgrade level, so an upgraded hand shows its longer reach:
## - finger_scale: finger and thumb length multiplier
## - claws: whether the tip bones end in claw points
## - size: scale of the whole hand
const LEVELS := {
	1: {"finger_scale": 1.0, "claws": false, "size": 1.0},
	2: {"finger_scale": 1.6, "claws": true, "size": 1.25},
}
const FINGER_NAMES := ["Index", "Middle", "Ring", "Little"]
## Fingers in FINGER_NAMES order: knuckle x, length at scale 1, root radius, outward spread in
## degrees.
const FINGERS := [
	[-0.2, 0.42, 0.058, 6.0],
	[-0.065, 0.48, 0.06, 1.5],
	[0.07, 0.45, 0.056, -3.0],
	[0.205, 0.35, 0.05, -9.0],
]
const THUMB_ROOT := Vector3(-0.25, -0.03, 0.06)
const THUMB_RADIUS := 0.075
## Thumb bone lengths at scale 1.
const THUMB_LENGTHS := [0.17, 0.14, 0.11]
const WRIST_ROOT := Vector3(0.0, 0.03, 0.26)
const WRIST_LENGTH := 0.2
const WRIST_RADII := Vector2(0.13, 0.12)

## Poses by action name (the names of src/assets/models/README.md), each with:
## - bends: downward bend at the three finger joints in degrees (negative bends backwards)
## - spread: how far the fingers fan out, 1 being a relaxed hand
## - thumb: direction of each thumb bone, from root to tip
## - wrist: direction the wrist leaves the hand in
## - turn: rotation of the whole hand in degrees (x tips the fingers down, z rolls it sideways)
## - front (optional): the side that leads when the hand moves or reaches, -Z (the fingertips)
##   if missing
const POSES := {
	"rest": {
		"bends": [12.0, 38.0, 32.0],
		"spread": 1.0,
		"thumb": [Vector3(-0.75, -0.35, -0.55), Vector3(-0.45, -0.55, -0.7), Vector3(-0.2, -0.75, -0.65)],
		"wrist": Vector3(0.0, 0.45, 0.9),
		"turn": Vector3.ZERO,
	},
	# Stands on its little-finger edge, slightly cupped, palm facing the way it sweeps.
	"sweep": {
		"bends": [8.0, 22.0, 18.0],
		"spread": 0.3,
		"thumb": [Vector3(-0.6, -0.3, -0.75), Vector3(-0.3, -0.3, -0.9), Vector3(-0.1, -0.3, -0.95)],
		"wrist": Vector3(0.0, 0.0, 1.0),
		"turn": Vector3(0.0, 0.0, -90.0),
		"front": Vector3(-1.0, 0.0, 0.0),
	},
	# A fist falling knuckles first, the wrist pointing up.
	"punch": {
		"bends": [85.0, 105.0, 70.0],
		"spread": 0.0,
		"thumb": [Vector3(-0.5, -0.55, -0.65), Vector3(0.35, -0.75, -0.55), Vector3(0.85, -0.35, -0.4)],
		"wrist": Vector3(0.0, 0.0, 1.0),
		"turn": Vector3(-90.0, 0.0, 0.0),
	},
	# An open palm slammed down from above, fingers splayed and bent slightly back.
	"smash": {
		"bends": [-4.0, 6.0, 6.0],
		"spread": 1.8,
		"thumb": [Vector3(-0.95, -0.05, -0.2), Vector3(-0.85, 0.0, -0.5), Vector3(-0.7, 0.0, -0.7)],
		"wrist": Vector3(0.0, 1.0, 0.25),
		"turn": Vector3.ZERO,
	},
	# A claw closing from above to pinch a piece between fingers and thumb (opening cutscene).
	"snatch": {
		"bends": [35.0, 60.0, 40.0],
		"spread": 0.5,
		"thumb": [Vector3(-0.4, -0.75, -0.4), Vector3(0.0, -0.75, -0.65), Vector3(0.3, -0.55, -0.75)],
		"wrist": Vector3(0.0, 0.75, 0.65),
		"turn": Vector3.ZERO,
	},
	# Lunging flat along the ground to grab the king: the fingers reach straight forward with
	# only their tips hooked.
	"guiding-missile": {
		"bends": [-6.0, 10.0, 22.0],
		"spread": 1.5,
		"thumb": [Vector3(-0.8, -0.1, -0.6), Vector3(-0.5, -0.15, -0.85), Vector3(-0.2, -0.2, -0.95)],
		"wrist": Vector3(0.0, 0.08, 1.0),
		"turn": Vector3.ZERO,
	},
}
## Actions that use another action's pose.
const POSE_ALIASES := {
	"swipe": "sweep",
}


## The side of the posed hand that leads when it moves or reaches, on the ground plane.
static func front(pose_name: String) -> Vector3:
	var pose: Dictionary = POSES.get(POSE_ALIASES.get(pose_name, pose_name), POSES["rest"])
	return pose.get("front", Vector3.FORWARD)


## Built hands by "pose:level": {"scene": PackedScene, "points": PackedVector3Array}. Each pose
## and level is built once; later builds instance the packed scene, sharing its meshes.
static var _built: Dictionary = {}


## The hand in `pose_name` at upgrade `level`, turned and moved so that its lowest point is on
## the ground and the centre of the hand (without the wrist) is over the origin.
static func build(pose_name: String, level: int = 1) -> Node3D:
	return (_prototype(pose_name, level)["scene"] as PackedScene).instantiate() as Node3D


## Every mesh vertex of the built hand, in the space of the node the hand is added to. Used to
## measure the hand in any orientation without walking its meshes.
static func points(pose_name: String, level: int = 1) -> PackedVector3Array:
	return _prototype(pose_name, level)["points"]


static func _prototype(pose_name: String, level: int) -> Dictionary:
	var key := "%s:%d" % [POSE_ALIASES.get(pose_name, pose_name), level]
	if not _built.has(key):
		var pivot := _assemble(pose_name, level)
		var collected: Array[Vector3] = []
		MeshBuilder.collect_points(pivot, Transform3D.IDENTITY, "", collected)
		_own(pivot, pivot)
		var scene := PackedScene.new()
		scene.pack(pivot)
		pivot.free()
		_built[key] = {"scene": scene, "points": PackedVector3Array(collected)}
	return _built[key]


static func _own(node: Node, owner_node: Node) -> void:
	for child in node.get_children():
		child.owner = owner_node
		_own(child, owner_node)


static func _assemble(pose_name: String, level: int) -> Node3D:
	var pose: Dictionary = POSES.get(POSE_ALIASES.get(pose_name, pose_name), POSES["rest"])
	var level_look: Dictionary = LEVELS.get(level, LEVELS[1])
	var finger_scale: float = level_look["finger_scale"]
	var claws: bool = level_look["claws"]
	var size: float = level_look["size"]
	var pivot := Node3D.new()
	pivot.name = "Pivot"
	pivot.add_child(_part("Palm", _palm_mesh()))
	var spread: float = pose["spread"]
	for index in range(FINGERS.size()):
		pivot.add_child(_finger(FINGER_NAMES[index], FINGERS[index], finger_scale, claws, spread, pose["bends"]))
	pivot.add_child(_thumb(pose["thumb"], finger_scale, claws))
	var wrist := _part("Wrist", _bone_mesh(WRIST_LENGTH, WRIST_RADII.x, WRIST_RADII.y, 8))
	wrist.transform = Transform3D(_basis_toward((pose["wrist"] as Vector3).normalized()), WRIST_ROOT)
	pivot.add_child(wrist)

	var turn: Vector3 = pose["turn"]
	var turned := Transform3D(Basis.from_scale(Vector3.ONE * size) * Basis.from_euler(turn * (PI / 180.0)), Vector3.ZERO)
	var offset := MeshBuilder.ground_offset(MeshBuilder.node_bounds(pivot, turned, "Wrist"))
	offset.y = -MeshBuilder.node_bounds(pivot, turned).position.y
	pivot.transform = Transform3D(turned.basis, offset)
	return pivot


static func _finger(finger_name: String, finger: Array, finger_scale: float, claws: bool, spread: float, bends: Array) -> Node3D:
	var length: float = finger[1] * finger_scale
	var radius: float = finger[2]
	var root: Node3D = null
	var parent: Node3D = null
	for bone in range(BONE_SHARES.size()):
		var bone_length: float = length * BONE_SHARES[bone]
		var joint := Node3D.new()
		joint.name = "%s%d" % [finger_name, bone + 1]
		if parent == null:
			joint.position = Vector3(finger[0], KNUCKLE_Y, KNUCKLE_Z)
			joint.rotation.y = deg_to_rad(finger[3] * spread)
			root = joint
		else:
			joint.position = Vector3(0.0, 0.0, -length * BONE_SHARES[bone - 1])
			parent.add_child(joint)
		joint.rotation.x = -deg_to_rad(bends[bone])
		joint.add_child(_part("Bone", _finger_bone_mesh(bone_length, radius, claws and bone == BONE_SHARES.size() - 1)))
		parent = joint
		radius *= TAPER
	return root


## The thumb's bones are given as directions in the hand's space; each joint stores the turn
## from its parent bone, like a finger joint.
static func _thumb(directions: Array, finger_scale: float, claws: bool) -> Node3D:
	var root: Node3D = null
	var parent: Node3D = null
	var parent_basis := Basis.IDENTITY
	var radius := THUMB_RADIUS
	for bone in range(directions.size()):
		var bone_basis := _basis_toward((directions[bone] as Vector3).normalized())
		var joint := Node3D.new()
		joint.name = "Thumb%d" % (bone + 1)
		joint.basis = parent_basis.inverse() * bone_basis
		if parent == null:
			joint.position = THUMB_ROOT
			root = joint
		else:
			joint.position = Vector3(0.0, 0.0, -float(THUMB_LENGTHS[bone - 1]) * finger_scale)
			parent.add_child(joint)
		var bone_length: float = THUMB_LENGTHS[bone] * finger_scale
		joint.add_child(_part("Bone", _finger_bone_mesh(bone_length, radius, claws and bone == directions.size() - 1)))
		parent = joint
		parent_basis = bone_basis
		radius *= TAPER
	return root


static func _part(part_name: String, mesh: ArrayMesh) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = part_name
	part.mesh = mesh
	return part


## A bone running from the origin along -Z.
static func _bone_mesh(length: float, radius_from: float, radius_to: float, segments: int, point_length: float = 0.0) -> ArrayMesh:
	var builder := MeshBuilder.new()
	builder.add_limb(Vector3.ZERO, Vector3(0.0, 0.0, -length), radius_from, radius_to, segments, point_length)
	return builder.commit()


## A finger or thumb bone, narrowing into a claw point if `is_claw`.
static func _finger_bone_mesh(length: float, radius: float, is_claw: bool) -> ArrayMesh:
	if is_claw:
		return _bone_mesh(length, radius, radius * TIP_TAPER, SEGMENTS, radius * CLAW_LENGTH)
	return _bone_mesh(length, radius, radius * TAPER, SEGMENTS)


## An octagonal slab centred on the origin, slightly bevelled at the top and bottom edges.
static func _palm_mesh() -> ArrayMesh:
	var profile := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(0.85, 0.0),
		Vector2(1.0, 0.25),
		Vector2(1.0, 0.75),
		Vector2(0.85, 1.0),
		Vector2(0.0, 1.0),
	])
	var scale := Vector3(PALM_SIZE.x * 0.5, PALM_SIZE.y, PALM_SIZE.z * 0.5)
	var builder := MeshBuilder.new()
	builder.add_lathe(profile, 8, Transform3D(Basis.from_scale(scale), Vector3(0.0, -PALM_SIZE.y * 0.5, 0.0)), PI / 8.0)
	return builder.commit()


## A basis whose -Z axis points along `direction` (a unit vector).
static func _basis_toward(direction: Vector3) -> Basis:
	var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.BACK
	return Basis.looking_at(direction, up)
