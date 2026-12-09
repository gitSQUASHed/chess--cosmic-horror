@tool
class_name ProceduralAnimations
extends RefCounted
## Animation clips for the procedural models, built in code with the clip names of
## src/assets/models/README.md. Hands bend their finger joints; the king moves his whole body.
## Libraries are cached, so every model of a kind shares them.

## Hand clips: name -> [length in seconds, loops].
const HAND_CLIPS := {
	"approaching": [0.6, true],
	"emerging": [1.6, true],
	"dropping": [0.3, false],
	"active": [0.2, false],
	"recovering": [0.4, false],
	"retreating": [0.6, true],
}
const HAND_FRAMES := 8
## The thumb bends about different axes than the fingers, so it follows at a reduced amount.
const THUMB_SHARE := 0.5
const FINGER_CHAINS := ["Index", "Middle", "Ring", "Little", "Thumb"]

static var _hand_libraries: Dictionary = {}
static var _king_library: AnimationLibrary


## Clips for a hand built by HandRig, keyed by `key` (pose and level). `pivot` is the built
## hand; the clips start from its pose and are played by an AnimationPlayer whose root holds it.
static func hand_library(pivot: Node3D, key: String) -> AnimationLibrary:
	if _hand_libraries.has(key):
		return _hand_libraries[key]
	var joints := _hand_joints(pivot)
	var library := AnimationLibrary.new()
	for clip_name in HAND_CLIPS:
		var spec: Array = HAND_CLIPS[clip_name]
		library.add_animation(clip_name, _hand_clip(joints, String(clip_name), spec[0], spec[1]))
	_hand_libraries[key] = library
	return library


## Clips for a king whose mesh is the node "Body" next to the AnimationPlayer.
static func king_library() -> AnimationLibrary:
	if _king_library != null:
		return _king_library
	_king_library = AnimationLibrary.new()
	# Each clip keys position y, scale and roll, so no clip leaves another's pose behind.
	_king_library.add_animation("idle", _king_clip(2.4, true, [
		[0.0, 0.0, Vector3.ONE, 0.0], [1.2, 0.0, Vector3(1.0, 1.025, 1.0), 0.0], [2.4, 0.0, Vector3.ONE, 0.0]]))
	_king_library.add_animation("move", _king_clip(0.16, false, [
		[0.0, 0.0, Vector3(1.05, 0.95, 1.05), 0.0], [0.08, 0.14, Vector3(0.95, 1.06, 0.95), 0.0], [0.16, 0.0, Vector3(1.08, 0.92, 1.08), 0.0]]))
	_king_library.add_animation("walk", _king_clip(0.32, true, [
		[0.0, 0.0, Vector3.ONE, -0.14], [0.08, 0.05, Vector3.ONE, 0.0], [0.16, 0.0, Vector3.ONE, 0.14], [0.24, 0.05, Vector3.ONE, 0.0], [0.32, 0.0, Vector3.ONE, -0.14]]))
	_king_library.add_animation("jump", _king_clip(0.3, false, [
		[0.0, 0.0, Vector3(1.1, 0.88, 1.1), 0.0], [0.1, 0.0, Vector3(0.88, 1.15, 0.88), 0.0], [0.3, 0.0, Vector3(0.95, 1.05, 0.95), 0.0]]))
	return _king_library


## Every finger and thumb joint: its node path from the AnimationPlayer's root, its rest bend,
## its chain (0 index to 4 thumb) and depth (0 at the knuckle).
static func _hand_joints(pivot: Node3D) -> Array[Dictionary]:
	var joints: Array[Dictionary] = []
	for chain in range(FINGER_CHAINS.size()):
		var chain_name: String = FINGER_CHAINS[chain]
		var path := "Pivot"
		var node: Node = pivot
		for depth in range(3):
			var joint_name := "%s%d" % [chain_name, depth + 1]
			node = node.get_node_or_null(joint_name)
			if node == null:
				break
			path += "/" + joint_name
			joints.append({"path": path, "rest": (node as Node3D).rotation.x, "chain": chain, "depth": depth})
	return joints


## A clip that bends every joint by _curl degrees (positive closes the hand) over time.
static func _hand_clip(joints: Array[Dictionary], clip_name: String, length: float, loops: bool) -> Animation:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	for joint in joints:
		var track := animation.add_track(Animation.TYPE_VALUE)
		animation.track_set_path(track, NodePath(String(joint["path"]) + ":rotation:x"))
		var share := THUMB_SHARE if int(joint["chain"]) == FINGER_CHAINS.size() - 1 else 1.0
		for frame in range(HAND_FRAMES + 1):
			var progress := float(frame) / HAND_FRAMES
			var degrees := _curl(clip_name, int(joint["chain"]), int(joint["depth"]), progress)
			animation.track_insert_key(track, length * progress, float(joint["rest"]) - deg_to_rad(degrees * share))
	return animation


## How far a joint bends in `clip_name` at `progress` (0..1), in degrees past its pose.
static func _curl(clip_name: String, chain: int, depth: int, progress: float) -> float:
	match clip_name:
		"approaching", "retreating":
			# Crawling: a wave runs through the fingers.
			return 14.0 * sin(TAU * (progress + chain * 0.15))
		"emerging":
			# Waiting on the field: a slow, uneven twitch.
			return 6.0 * (1.0 + depth * 0.3) * sin(TAU * (progress + chain * 0.21))
		"dropping":
			# Falling: the fingers open wide.
			return -12.0 * progress
		"active":
			# Striking: from wide open to clenched.
			return lerpf(-12.0, 18.0, minf(progress * 2.0, 1.0))
		"recovering":
			# Letting go: back to the pose.
			return lerpf(18.0, 0.0, progress)
	return 0.0


## `keys` are [time, position y, scale, roll] of the node "Body".
static func _king_clip(length: float, loops: bool, keys: Array) -> Animation:
	var animation := Animation.new()
	animation.length = length
	animation.loop_mode = Animation.LOOP_LINEAR if loops else Animation.LOOP_NONE
	var lift := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(lift, NodePath("Body:position:y"))
	var stretch := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(stretch, NodePath("Body:scale"))
	var roll := animation.add_track(Animation.TYPE_VALUE)
	animation.track_set_path(roll, NodePath("Body:rotation:z"))
	for key in keys:
		animation.track_insert_key(lift, key[0], key[1])
		animation.track_insert_key(stretch, key[0], key[2])
		animation.track_insert_key(roll, key[0], key[3])
	return animation
