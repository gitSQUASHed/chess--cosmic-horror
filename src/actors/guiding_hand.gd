class_name GuidingHand
extends Node3D
## A guiding missile hand: a continuous pursuit entity, not a normal action. It accelerates
## to a multiple of the king's walking speed. Its turn rate is highest when slow and falls
## toward a minimum as it speeds up, so sharp direction changes make it overshoot; at top speed
## it still turns within the revealed island, so it stays a pursuer rather than a fly-by.
## Speed and turning come from config/timing.cfg [guiding].
## Distance at which the threat value reaches 1.
const THREAT_NEAR := 1.5 * Constants.PHASE2_TILE_SIZE
## Distance at which the threat value reaches 0.
const THREAT_FAR := 20.0 * Constants.PHASE2_TILE_SIZE

static func max_speed() -> float:
	return Phase2King.WALK_SPEED * float(GameConfig.value("timing", "guiding", "max_speed_factor", 3.0))


## Metres per second gained each second, so the top speed is reached after
## `seconds_to_max_speed`.
static func acceleration() -> float:
	return max_speed() / maxf(float(GameConfig.value("timing", "guiding", "seconds_to_max_speed", 4.0)), 0.01)


## Radians per second the hand can turn at `at_speed`: from turn_rate_slow at a standstill down
## to turn_rate_fast at top speed.
static func turn_rate_at(at_speed: float) -> float:
	var slow := float(GameConfig.value("timing", "guiding", "turn_rate_slow", 5.0))
	var fast := float(GameConfig.value("timing", "guiding", "turn_rate_fast", 2.6))
	return lerpf(slow, fast, clampf(at_speed / max_speed(), 0.0, 1.0))


var target: Node3D
var speed := 0.0
var heading := Vector3.FORWARD

var _visual: Node3D
var _carrying: Node3D


func setup(chase_target: Node3D, start: Vector3) -> void:
	target = chase_target
	position = start
	_visual = Placeholders.guiding_hand()
	Placeholders.add_outline(_visual)
	add_child(_visual)
	var danger := Area3D.new()
	danger.set_meta(AttackDefinition.EFFECT_META, AttackDefinition.EFFECT_GRAB)
	danger.collision_layer = Layers.HAND_DANGER
	danger.collision_mask = 0
	danger.monitoring = false
	danger.monitorable = true
	var shape_node := CollisionShape3D.new()
	var shape := SphereShape3D.new()
	shape.radius = 0.8
	shape_node.shape = shape
	shape_node.position.y = 0.6
	danger.add_child(shape_node)
	add_child(danger)
	# Not in the tree yet, so measured from `start` rather than this node's global position.
	var to_target := target.global_position - start
	to_target.y = 0.0
	if to_target.length() > 0.01:
		heading = to_target.normalized()


## 0 (far) to 1 (touching distance). Distances are in metres and scale with the tile size.
## Squared, so a hand at the edge of the island (about 10 tiles away, as in the reference image) is only a mild threat and the response
## ramps up steeply as it closes in.
func threat(from_position: Vector3) -> float:
	var distance := from_position.distance_to(global_position)
	var linear := clampf(1.0 - (distance - THREAT_NEAR) / (THREAT_FAR - THREAT_NEAR), 0.0, 1.0)
	return linear * linear


## Closes on `subject` and keeps flying straight on, carrying it off and slowly rising.
func carry(subject: Node3D) -> void:
	_carrying = subject
	subject.reparent(self)
	target = null


func _physics_process(delta: float) -> void:
	var top_speed := max_speed()
	if _carrying != null:
		speed = minf(top_speed, speed + acceleration() * delta)
		global_position += heading * speed * delta + Vector3.UP * 2.0 * delta
		return
	if target == null or not is_instance_valid(target):
		return
	var to_target := target.global_position - global_position
	to_target.y = 0.0
	if to_target.length() > 0.1:
		var angle := heading.signed_angle_to(to_target.normalized(), Vector3.UP)
		var turn_rate := turn_rate_at(speed)
		heading = heading.rotated(Vector3.UP, clampf(angle, -turn_rate * delta, turn_rate * delta)).normalized()
	speed = minf(top_speed, speed + acceleration() * delta)
	global_position += heading * speed * delta
	_visual.rotation.y = atan2(heading.x, heading.z)
