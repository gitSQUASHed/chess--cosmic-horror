class_name Hands
extends Node3D
## Organiser for all enemy hands. Owns the Hand nodes, the action queue, per-hand cooldowns,
## hand placement and every coordination rule. Hand itself stays a dumb command executor.
##
## Directors decide WHAT is requested (request) and tune the numbers below; Hands decides
## WHICH hand runs it, WHERE it goes and WHEN it may start.

signal hand_count_changed(count: int)
## Emitted when a hand starts an action, at the start of its telegraph (e.g. to mark pillars).
signal action_telegraphed(hand: Hand, command: HandCommand)
## Emitted when any hand's action becomes active (e.g. to remove pillars).
signal action_activated(hand: Hand, command: HandCommand)

## Deliberate combos use at most this many hands at once.
const MAX_COMBO_HANDS := 3

## Seconds a hand waits after finishing an action before it may start the next one.
var action_cooldown := 4.0
## Attack speed multiplier set by the directors as the phase progresses. Telegraph times are
## not affected.
var speed_scale := 1.0
## Seconds between a hand's warning and its attack, set by the directors.
var telegraph_time := 1.0
## Height of the ground surface hands stand on.
var surface_y := 0.0
## Thickness of the white outline every hand gets (Placeholders.OUTLINE_WIDTH_*).
var outline_width := Placeholders.OUTLINE_WIDTH_BOARD
## Phase 2: hands are only drawn within cull_radius metres of cull_center (see Hand).
var cull_center: Node3D
var cull_radius := 0.0
## Phase 2 rule: two simultaneous actions may not share an anchor tile.
var forbid_shared_centers := false
## Phase 2: called with (definition, hand index, combo role) and returns a placement for the
## request, or null to use the board placement. The role is "" outside a combo.
var placement_override: Callable = Callable()
## Phase 1: where hands come from (the players). Each action starts and ends at the nearest one;
## without entry points hands appear in place.
var entry_points: Array[Vector3] = []

var rng: RandomNumberGenerator

var _hands: Array[Hand] = []
var _cooldowns: Array[float] = []
var _queue: Array[Dictionary] = []
var _target_count := 0
var _stopped := false


func setup(random: RandomNumberGenerator) -> void:
	rng = random


func hand_count() -> int:
	return _hands.size()


## Changes the number of hands. Extra hands are only removed once they are idle.
func set_hand_count(count: int, new_hand_delay: float = 1.0) -> void:
	_target_count = maxi(count, 0)
	while _hands.size() < _target_count:
		var hand := Hand.new()
		hand.action_finished.connect(_on_action_finished)
		hand.action_started.connect(func(started: Hand, command: HandCommand) -> void: action_telegraphed.emit(started, command))
		hand.action_became_active.connect(_on_action_activated)
		add_child(hand)
		_hands.append(hand)
		_cooldowns.append(new_hand_delay)
		hand_count_changed.emit(_hands.size())


func request(kind: String, level: int) -> void:
	_queue.append({"kind": kind, "level": level})


## A planned combination: up to MAX_COMBO_HANDS actions that start together once enough hands
## are free. Each entry is {"kind", "level", "role"}; the role tells the placement what part the
## action plays. While a combo waits at the front of the queue, no single request starts, so
## free hands gather for it.
func request_combo(entries: Array[Dictionary]) -> void:
	_queue.append({"combo": entries.slice(0, MAX_COMBO_HANDS)})


func queue_size() -> int:
	return _queue.size()


## Drops the queue and starts no new actions; running actions play out (e.g. the hand that
## just crushed the king finishes landing).
func stop_requests() -> void:
	_queue.clear()
	_stopped = true


func clear() -> void:
	_queue.clear()
	for hand in _hands:
		hand.cancel()


func tick(delta: float) -> void:
	for index in range(_hands.size()):
		var hand := _hands[index]
		hand.tick(delta)
		if not hand.is_busy():
			_cooldowns[index] = maxf(0.0, _cooldowns[index] - delta)
	if not _stopped:
		_assign_requests()
	_remove_surplus_hands()


func busy_hands() -> Array[Hand]:
	var result: Array[Hand] = []
	for hand in _hands:
		if hand.is_busy():
			result.append(hand)
	return result


func all_hands() -> Array[Hand]:
	return _hands


## True while any hand is running the given kind of action.
func is_running(kind: String) -> bool:
	for hand in _hands:
		if hand.is_busy() and hand.current_kind() == kind:
			return true
	return false


func _on_action_activated(hand: Hand, command: HandCommand) -> void:
	action_activated.emit(hand, command)


func _on_action_finished(hand: Hand, _command: HandCommand) -> void:
	var index := _hands.find(hand)
	if index >= 0:
		_cooldowns[index] = action_cooldown


func _assign_requests() -> void:
	if not _queue.is_empty() and _queue[0].has("combo"):
		_start_combo()
		return
	for index in range(_hands.size()):
		if not _is_free(index):
			continue
		for queue_index in range(_queue.size()):
			if _queue[queue_index].has("combo"):
				break
			var command := _place(_queue[queue_index], index)
			if command == null:
				continue
			if forbid_shared_centers and _shares_center(command):
				continue
			# The request stays queued and is placed afresh on the next tick.
			if _lands_on_taken_tiles(command):
				continue
			_queue.remove_at(queue_index)
			_run(index, command)
			break


func _is_free(index: int) -> bool:
	return not _hands[index].is_busy() and _cooldowns[index] <= 0.0


## Starts the combo at the front of the queue once a free hand is ready for each of its parts.
func _start_combo() -> void:
	var parts: Array = _queue[0]["combo"]
	var free: Array[int] = []
	for index in range(_hands.size()):
		if _is_free(index):
			free.append(index)
	if free.size() < parts.size():
		return
	_queue.remove_at(0)
	for part in range(parts.size()):
		var command := _place(parts[part], free[part])
		# A part that would land on another hand's tiles is dropped; the rest still run.
		if command != null and not _lands_on_taken_tiles(command):
			_run(free[part], command)


func _run(index: int, command: HandCommand) -> void:
	var hand := _hands[index]
	hand.outline_width = outline_width
	hand.cull_center = cull_center
	hand.cull_radius = cull_radius
	if not entry_points.is_empty():
		command.entry = _nearest_entry(command.definition.rest_position(command))
		command.has_entry = true
	hand.execute(command)


func _nearest_entry(target: Vector3) -> Vector3:
	var best := entry_points[0]
	for point in entry_points:
		if point.distance_squared_to(target) < best.distance_squared_to(target):
			best = point
	return best


## True if `command` is a top-down hand (punch, smash) whose square overlaps the square of
## another top-down hand that is still coming down or standing there. Two such hands never land
## on the same tiles.
func _lands_on_taken_tiles(command: HandCommand) -> bool:
	if not command.definition.from_above:
		return false
	var square := _landing_square(command)
	for hand in _hands:
		if not hand.is_busy() or hand.state == Hand.State.RETREATING:
			continue
		var other := hand.current_command()
		if other.definition.from_above and square.intersects(_landing_square(other)):
			return true
	return false


func _landing_square(command: HandCommand) -> Rect2i:
	return Rect2i(command.anchor, Vector2i(command.definition.size, command.definition.size))


func _shares_center(command: HandCommand) -> bool:
	for hand in _hands:
		if hand.is_busy() and hand.current_command().anchor == command.anchor:
			return true
	return false


func _remove_surplus_hands() -> void:
	while _hands.size() > _target_count:
		var last := _hands.size() - 1
		if _hands[last].is_busy():
			return
		_hands[last].queue_free()
		_hands.remove_at(last)
		_cooldowns.remove_at(last)
		hand_count_changed.emit(_hands.size())


func _place(entry: Dictionary, hand_index: int) -> HandCommand:
	var definition := AttackCatalogue.get_definition(String(entry["kind"]), int(entry["level"]))
	var command: HandCommand = null
	if placement_override.is_valid():
		command = placement_override.call(definition, hand_index, String(entry.get("role", ""))) as HandCommand
	if command == null:
		command = _place_on_board(definition)
	command.definition = definition
	command.telegraph_time = telegraph_time
	command.speed_scale = speed_scale
	command.surface_y = surface_y
	return command


func _place_on_board(definition: AttackDefinition) -> HandCommand:
	var command := HandCommand.new()
	var board := Constants.BOARD_TILES
	match definition.kind:
		"sweep":
			var sides := ["left", "right", "top", "bottom"]
			command.side = sides[rng.randi_range(0, sides.size() - 1)]
			var lane := rng.randi_range(0, board - definition.size)
			match command.side:
				"left":
					command.anchor = Vector2i(0, lane)
				"right":
					command.anchor = Vector2i(board - 1, lane)
				"top":
					command.anchor = Vector2i(lane, 0)
				_:
					command.anchor = Vector2i(lane, board - 1)
		_:
			# Punches: a square of `size` tiles inside the board.
			command.anchor = Vector2i(
				rng.randi_range(0, board - definition.size),
				rng.randi_range(0, board - definition.size))
	return command
