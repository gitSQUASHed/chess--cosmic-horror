class_name Hand
extends Node3D
## One enemy hand. A simple command executor: it runs exactly one HandCommand at a time
## (telegraph, act, recover) and reports back. It knows nothing about scheduling, cooldowns or
## other hands; Hands decides that.
##
## Hands stand directly on the field. A command with an entry point (Phase 1: the players behind
## the board) first moves the hand from there to its place (APPROACHING) and back afterwards
## (RETREATING); a top-down hand rises out of the frame instead of reaching its place. During
## the telegraph a ground hand (sweep, swipe) already stands where it will act; a top-down hand
## (punch, smash) stays hidden and only its soft shadow marks where it lands, growing darker and
## sharper. It then falls from above the top of the screen (DROPPING); the shadow vanishes when
## it lands, and the action becomes active. There are no other warnings.
##
## Physics: an Area3D on the hand_danger layer tagged with its effect. A top-down hand crushes
## while falling (the area moves down with it, so it crushes what it falls on); a ground hand
## pushes while ACTIVE and publishes its velocity for the king to be shoved with. A blocking action (punch) enables a StaticBody3D on the wall layer
## while ACTIVE: the landed hand is the wall.

signal action_started(hand: Hand, command: HandCommand)
signal action_became_active(hand: Hand, command: HandCommand)
signal action_finished(hand: Hand, command: HandCommand)
signal command_refused(hand: Hand, command: HandCommand)

enum State { IDLE, APPROACHING, EMERGING, DROPPING, ACTIVE, RECOVERING, RETREATING }

## Top-down hands fall from this many tiles up, which is above the top of the screen in both
## phases.
const DROP_TILES := 20.0
## Seconds the fall takes at speed scale 1.
const DROP_SECONDS := 0.35
## After landing, a top-down hand still crushes for this long. The fall covers several metres per
## physics frame near its end, so the moving crush volume alone can skip past the king; this
## window makes the landing itself always count.
const IMPACT_SECONDS := 0.12
## Seconds the way from the entry point to the hand's place and back takes at speed scale 1.
const APPROACH_SECONDS := 0.7
const RETREAT_SECONDS := 0.6
## How high the hand arcs on its way, in tiles.
const PATH_ARC_TILES := 1.5

var state: State = State.IDLE
## Phase 2: the hand is only drawn within `cull_radius` metres (horizontally) of this node, so
## nothing shows outside the revealed field. Null draws it everywhere.
var cull_center: Node3D
var cull_radius := 0.0
## Thickness of the hand model's white outline, set by Hands per phase.
var outline_width := Placeholders.OUTLINE_WIDTH_BOARD

var _command: HandCommand
var _elapsed := 0.0
var _visual: Node3D
var _shadow: MeshInstance3D
var _danger: Area3D
var _wall: StaticBody3D
var _danger_shape: CollisionShape3D
var _wall_shape: CollisionShape3D
## Start and end of the current approach or retreat.
var _path_from := Vector3.ZERO
var _path_to := Vector3.ZERO


func _ready() -> void:
	visible = false


func is_busy() -> bool:
	return state != State.IDLE


func current_command() -> HandCommand:
	return _command


## Kind of the running action, or "" while idle.
func current_kind() -> String:
	return _command.definition.kind if _command != null else ""


## Accepts a command only while idle. Returns false (and emits command_refused) otherwise.
func execute(command: HandCommand) -> bool:
	if is_busy():
		command_refused.emit(self, command)
		return false
	_command = command
	_build_nodes()
	rotation.y = command.heading
	if command.has_entry:
		_path_from = command.entry
		_path_to = _ground(command.definition.rest_position(command))
		if command.definition.from_above:
			_path_to += Vector3.UP * DROP_TILES * command.tile_size
		_enter(State.APPROACHING)
	else:
		_enter(State.EMERGING)
	action_started.emit(self, command)
	return true


func cancel() -> void:
	if not is_busy():
		return
	var finished_command := _command
	_finish()
	action_finished.emit(self, finished_command)


func tick(delta: float) -> void:
	if state == State.IDLE:
		return
	_elapsed += delta
	match state:
		State.APPROACHING:
			if _elapsed >= _path_time(APPROACH_SECONDS):
				_enter(State.EMERGING)
		State.EMERGING:
			if _elapsed >= _command.telegraph_time:
				if _command.definition.from_above:
					_enter(State.DROPPING)
				else:
					_enter(State.ACTIVE)
					action_became_active.emit(self, _command)
		State.DROPPING:
			if _elapsed >= _drop_time():
				_enter(State.ACTIVE)
				action_became_active.emit(self, _command)
		State.ACTIVE:
			if _command.definition.from_above and _danger_shape != null and _elapsed >= IMPACT_SECONDS:
				_danger_shape.disabled = true
			if _elapsed >= _command.active_time():
				_enter(State.RECOVERING)
		State.RECOVERING:
			if _elapsed >= _command.recovery_time():
				if _command.has_entry:
					_path_from = position
					_path_to = _command.entry
					_enter(State.RETREATING)
				else:
					_end_action()
					return
		State.RETREATING:
			if _elapsed >= _path_time(RETREAT_SECONDS):
				_end_action()
				return
	_update_visual()


func _end_action() -> void:
	var finished_command := _command
	_finish()
	action_finished.emit(self, finished_command)


func _path_time(seconds: float) -> float:
	return seconds / _command.speed_scale


func _enter(new_state: State) -> void:
	state = new_state
	_elapsed = 0.0
	var active := new_state == State.ACTIVE
	if _danger_shape != null:
		if _command.definition.from_above:
			# Crushes while falling and at the moment of impact (see IMPACT_SECONDS).
			_danger_shape.disabled = new_state != State.DROPPING and new_state != State.ACTIVE
		else:
			_danger_shape.disabled = new_state != State.ACTIVE
	if _wall_shape != null:
		_wall_shape.disabled = not active
	if _visual != null:
		ModelAnimator.play(_visual, String(State.keys()[new_state]).to_lower())
	_update_visual()


func _finish() -> void:
	state = State.IDLE
	_command = null
	_elapsed = 0.0
	visible = false
	_clear_nodes()


func _clear_nodes() -> void:
	for child in get_children():
		child.queue_free()
	_visual = null
	_shadow = null
	_danger = null
	_wall = null
	_danger_shape = null
	_wall_shape = null


func _build_nodes() -> void:
	_clear_nodes()
	var definition := _command.definition
	var volume := definition.volume_size(_command)
	if definition.shows_hand:
		# A blocking hand stands as tall as its blocking volume, so it reads as a wall.
		var height := AttackDefinition.VOLUME_HEIGHT if definition.blocks_movement else 0.3
		# The hand leads with its striking side in the direction it moves, in this node's space.
		var facing := Basis(Vector3.UP, _command.heading).inverse() * definition.active_velocity(_command)
		_visual = Placeholders.hand(definition.placeholder_name(), Vector3(volume.x, height, volume.z), facing)
		Placeholders.add_outline(_visual, outline_width)
		add_child(_visual)
	if definition.from_above:
		_shadow = Placeholders.shadow(Vector2(volume.x, volume.z))
		add_child(_shadow)
	if definition.damages or definition.pushes:
		_danger_shape = _make_shape(definition)
		_danger = Area3D.new()
		_danger.set_meta(AttackDefinition.EFFECT_META, AttackDefinition.EFFECT_CRUSH if definition.damages else AttackDefinition.EFFECT_PUSH)
		_danger.set_meta(AttackDefinition.PUSH_VELOCITY_META, definition.active_velocity(_command))
		_danger.collision_layer = Layers.HAND_DANGER
		_danger.collision_mask = 0
		_danger.monitoring = false
		_danger.monitorable = true
		_danger.add_child(_danger_shape)
		add_child(_danger)
	if definition.blocks_movement:
		_wall_shape = _make_shape(definition)
		_wall = StaticBody3D.new()
		_wall.collision_layer = Layers.WALL
		_wall.collision_mask = 0
		_wall.add_child(_wall_shape)
		add_child(_wall)


func _make_shape(definition: AttackDefinition) -> CollisionShape3D:
	var shape_node := CollisionShape3D.new()
	shape_node.shape = definition.make_shape(_command)
	shape_node.position.y = AttackDefinition.VOLUME_HEIGHT * 0.5
	shape_node.disabled = true
	return shape_node


func _update_visual() -> void:
	if _command == null:
		return
	var definition := _command.definition
	var drop := 0.0
	match state:
		State.APPROACHING, State.RETREATING:
			var seconds := APPROACH_SECONDS if state == State.APPROACHING else RETREAT_SECONDS
			var t := clampf(_elapsed / _path_time(seconds), 0.0, 1.0)
			var eased := t * t * (3.0 - 2.0 * t)
			position = _path_from.lerp(_path_to, eased) + Vector3.UP * PATH_ARC_TILES * _command.tile_size * sin(PI * t)
		State.EMERGING:
			position = _ground(definition.rest_position(_command))
			if _shadow != null:
				Placeholders.set_shadow_strength(_shadow, clampf(_elapsed / maxf(_command.telegraph_time, 0.001), 0.0, 1.0))
		State.DROPPING:
			position = _ground(definition.rest_position(_command))
			# Accelerating fall onto the shadow.
			var fall := clampf(_elapsed / _drop_time(), 0.0, 1.0)
			drop = DROP_TILES * _command.tile_size * (1.0 - fall * fall)
			if _shadow != null:
				Placeholders.set_shadow_strength(_shadow, 1.0)
		State.ACTIVE:
			position = _ground(definition.active_position(_command, _elapsed))
		State.RECOVERING:
			position = _ground(definition.active_position(_command, _command.active_time()))
	if _shadow != null:
		_shadow.visible = state == State.EMERGING or state == State.DROPPING
	if _visual != null:
		# Top-down hands are not on screen before their attack.
		_visual.visible = not (definition.from_above and state == State.EMERGING)
		_visual.position.y = drop
	if _danger != null:
		# The crush volume falls with the hand.
		_danger.position.y = drop
	visible = _in_view()


func _in_view() -> bool:
	if cull_center == null or not is_instance_valid(cull_center):
		return true
	var offset := global_position - cull_center.global_position
	return Vector2(offset.x, offset.z).length() <= cull_radius


func _drop_time() -> float:
	return DROP_SECONDS / _command.speed_scale


func _ground(point: Vector3) -> Vector3:
	return Vector3(point.x, _command.surface_y, point.z)
