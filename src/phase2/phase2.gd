class_name Phase2
extends Node3D
## Phase 2 "Beyond the Board": the pillar field, free movement, hands, guiding hands and the
## four endings (captured, void, escaped, endurance).

signal finished(result: String)

## The chess clock floats in the void past the escape edge: this much larger than in Phase 1,
## its top CLOCK_DROP metres below the field and CLOCK_GAP metres out from the edge.
const CLOCK_SCALE := 6.0
const CLOCK_DROP := 5.0
const CLOCK_GAP := 6.0

## Metres per Phase 2 tile.
const TILE := Constants.PHASE2_TILE_SIZE
## Visible ground area around the king, in camera-aligned tiles (x across, y down the screen).
## Asymmetric because of perspective: the far side (up the screen) reaches farther than the near
## side. Derived from the Phase 2 camera pose in Constants; update both together.
const VIEW_RECT_TILES := Rect2(-11.0, -17.0, 22.0, 25.5)
## Placement: share of top-down attacks aimed at where the king will be (the rest close routes
## around him), how far to look for a pillar to land on, how far beside his path combo punches
## land, and how far ahead of him a combo swipe starts (inside the revealed island).
const AIM_AT_KING_CHANCE := 0.5
const SOLID_SEARCH_TILES := 3
const FLANK_TILES := 1.5
const CUT_START_TILES := 7.0

var context: GameContext
## Highest threat value of all guiding hands, 0 to 1 (used by the screen effects).
var threat := 0.0

var _field: PillarField
var _king: Phase2King
var _hands: Hands
var _director := Phase2Director.new()
var _guiding: Array[GuidingHand] = []
var _ended := false
var _falling := false
var _clock: Node3D
var _debug_label: Label


func setup(game_context: GameContext) -> void:
	context = game_context


func _ready() -> void:
	var start := PillarField.tile_to_world(Vector2i.ZERO) + Vector3(0.0, 8.0, 0.0)
	context.camera.release()
	context.camera.snap_to(CameraRig.phase_two_pose(PillarField.tile_to_world(Vector2i.ZERO)))
	_field = PillarField.new()
	add_child(_field)
	_field.setup(context.run_config.run_seed, context.run_config.escape_side)
	_field.void_entered.connect(_on_void_entered)
	_king = Phase2King.new()
	_king.setup(context.run_config.king_is_white, context.camera)
	_king.position = start
	_king.crushed.connect(_on_crushed)
	_king.grabbed.connect(_on_grabbed)
	add_child(_king)
	context.camera.follow(_king)
	context.effects.set_mode(ScreenEffects.Mode.PHASE_TWO)
	_hands = Hands.new()
	_hands.setup(context.run_config.rng)
	_hands.forbid_shared_centers = true
	_hands.placement_override = Callable(self, "_place")
	_hands.outline_width = Placeholders.OUTLINE_WIDTH_FIELD
	_hands.cull_center = _king
	_hands.cull_radius = _view_radius()
	_hands.action_telegraphed.connect(_on_action_telegraphed)
	_hands.action_activated.connect(_on_action_activated)
	add_child(_hands)
	_director.setup(_hands, context.run_config.rng)
	_director.endurance_reached.connect(func() -> void: _finish_with_fade("endurance"))
	_field.update_around(start)
	_build_clock()
	context.pixelation.set_fade(1.0)
	context.pixelation.animate_fade(0.0, 1.2)
	# The board-collapse fall left the pixels large (Presets.FALL); they settle back while the
	# field fades in.
	context.pixelation.animate_pixel_size(Presets.NORMAL, 1.2)
	_build_debug_label()


## Hands and the schedule run on the physics tick, so moving hand volumes stay in step with
## the king's collisions whatever the frame rate.
func _physics_process(delta: float) -> void:
	# After the end, running hands still play out, e.g. the punch that just crushed the king lands.
	_hands.tick(delta)
	if _ended:
		return
	_director.tick(delta)


func _process(_delta: float) -> void:
	if _ended:
		return
	_field.update_around(_king.global_position)
	_follow_clock()
	# Falling into a hole: the camera stays at the surface so the king visibly drops into the dark.
	# Only over a hole: a king riding a pillar that is still rising out of the void also sits
	# below the surface for a moment.
	var over_hole := not _field.has_pillar(PillarField.world_to_tile(_king.global_position))
	if not _falling and over_hole and _king.global_position.y < PillarField.SURFACE_Y - 0.5:
		_falling = true
		context.camera.release()
	while AttackToggles.is_enabled("phase2", "guiding_hand") and _guiding.size() < _director.guiding_hands_wanted():
		_spawn_guiding_hand()
	threat = 0.0
	for guiding in _guiding:
		threat = maxf(threat, guiding.threat(_king.global_position))
		guiding.visible = _in_view(guiding.global_position)
	context.effects.set_threat(threat)
	if Input.is_action_just_pressed("jump") and _at_escape_edge():
		_escape()
	if _debug_label != null:
		_debug_label.text = "DEBUG phase 2  t=%d s  hands=%d  guiding=%d  threat=%.2f  pillars=%d  edge in %d tiles\nWASD move | Space jump (at the edge: jump down) | F3 +60s | F10 hide | R restart | [ ] pixel size" % [
		int(_director.elapsed), _hands.hand_count(), _guiding.size(), threat, _field.pillar_count(), _tiles_to_edge()]


func _unhandled_input(event: InputEvent) -> void:
	if _debug_label == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	match (event as InputEventKey).keycode:
		KEY_F3:
			_director.skip_forward(60.0)
		KEY_F10:
			_debug_label.visible = not _debug_label.visible


func _tiles_to_edge() -> int:
	var tile := PillarField.world_to_tile(_king.global_position)
	return maxi(0, GameConfig.field_half_size() - tile.x * context.run_config.escape_side)


func _at_escape_edge() -> bool:
	return _tiles_to_edge() == 0 and _king.is_on_floor()


## Camera-aligned placement for Phase 2 actions around the king. Top-down hands and void
## removal aim at where the king will be when they strike, or at the ground around him to close
## his routes, and always land on a pillar if one is near. Combo roles (see
## Phase2Director.request_combo): "flank_left" and "flank_right" punch beside his path,
## "cut" swipes towards him along it.
func _place(definition: AttackDefinition, _hand_index: int, role: String = "") -> HandCommand:
	var rng := context.run_config.rng
	var king_position := _king.global_position
	var right := context.camera.screen_to_world_dir(Vector2.RIGHT)
	var down := context.camera.screen_to_world_dir(Vector2.DOWN)
	var command := HandCommand.new()
	command.definition = definition
	command.tile_size = TILE
	var ahead := _predicted_king_position()
	var heading := ahead - king_position
	heading.y = 0.0
	heading = heading.normalized() if heading.length() > 0.1 else down
	var side := heading.cross(Vector3.UP).normalized()
	if role == "cut":
		_place_swipe_towards_king(command, king_position, heading)
		return command
	if definition.kind == "swipe":
		_place_swipe(command, king_position, right, down, rng)
		return command
	var target: Vector3
	match role:
		"flank_left":
			target = ahead - side * FLANK_TILES * TILE
		"flank_right":
			target = ahead + side * FLANK_TILES * TILE
		_:
			if rng.randf() < AIM_AT_KING_CHANCE:
				target = ahead + Vector3(rng.randf_range(-1.0, 1.0), 0.0, rng.randf_range(-1.0, 1.0)) * TILE
			else:
				# Close a route: somewhere on a ring around the king.
				var angle := rng.randf_range(0.0, TAU)
				target = king_position + Vector3(cos(angle), 0.0, sin(angle)) * rng.randf_range(2.0, 5.0) * TILE
	var tile := PillarField.world_to_tile(target)
	var solid := _field.nearest_solid(tile, SOLID_SEARCH_TILES)
	if solid != PillarField.NO_TILE:
		tile = solid
	# The square's first tile, so it covers the target tile.
	command.anchor = tile - Vector2i(int(definition.size / 2.0), int(definition.size / 2.0))
	return command


## Where the king will be when a top-down hand requested now lands: his position moved on by his
## current velocity over the telegraph and the fall.
func _predicted_king_position() -> Vector3:
	var lead := _hands.telegraph_time + Hand.DROP_SECONDS / maxf(_hands.speed_scale, 0.01)
	var velocity := _king.velocity
	velocity.y = 0.0
	return _king.global_position + velocity * lead


## A swipe that starts ahead of the king on his path and slides back along it, through him.
func _place_swipe_towards_king(command: HandCommand, king_position: Vector3, heading: Vector3) -> void:
	var start := king_position + heading * CUT_START_TILES * TILE
	start.y = 0.0
	command.start = start
	command.anchor = PillarField.world_to_tile(start)
	command.direction = -heading
	command.heading = atan2(command.direction.x, command.direction.z)
	command.active_override = (CUT_START_TILES * 2.0) / AttackDefinition.SWIPE_SPEED


## A flat hand appears just inside the frame and slides across at any angle until it leaves it.
func _place_swipe(command: HandCommand, king_position: Vector3, right: Vector3, down: Vector3, rng: RandomNumberGenerator) -> void:
	var edge := rng.randi_range(0, 3)
	var spot := Vector2.ZERO
	var inward := Vector2.ZERO
	var low := VIEW_RECT_TILES.position
	var high := VIEW_RECT_TILES.end
	match edge:
		0:
			spot = Vector2(low.x, rng.randf_range(low.y, high.y))
			inward = Vector2.RIGHT
		1:
			spot = Vector2(high.x, rng.randf_range(low.y, high.y))
			inward = Vector2.LEFT
		2:
			spot = Vector2(rng.randf_range(low.x, high.x), low.y)
			inward = Vector2.DOWN
		_:
			spot = Vector2(rng.randf_range(low.x, high.x), high.y)
			inward = Vector2.UP
	var screen_dir := inward.rotated(rng.randf_range(-1.0, 1.0))
	spot = _first_solid_spot(king_position, right, down, spot, screen_dir)
	command.start = king_position + (right * spot.x + down * spot.y) * TILE
	command.start.y = 0.0
	# Its start tile is its centre for the rule that simultaneous actions do not share one.
	command.anchor = PillarField.world_to_tile(command.start)
	command.direction = (right * screen_dir.x + down * screen_dir.y).normalized()
	command.heading = atan2(command.direction.x, command.direction.z)
	var travel := _exit_distance(spot, screen_dir, VIEW_RECT_TILES) + 2.0
	command.active_override = travel / AttackDefinition.SWIPE_SPEED


## Moves a swipe start inward along its path until it stands on a revealed pillar, so the
## hand starts on the field instead of over the void. Keeps `spot` if no pillar is found.
func _first_solid_spot(king_position: Vector3, right: Vector3, down: Vector3, spot: Vector2, direction: Vector2) -> Vector2:
	var probe := spot
	for step in range(60):
		var world := king_position + (right * probe.x + down * probe.y) * TILE
		if _field.has_pillar(PillarField.world_to_tile(world)):
			return probe
		probe += direction * 0.5
	return spot


func _exit_distance(spot: Vector2, direction: Vector2, view: Rect2) -> float:
	var distance := INF
	if direction.x > 0.001:
		distance = minf(distance, (view.end.x - spot.x) / direction.x)
	elif direction.x < -0.001:
		distance = minf(distance, (view.position.x - spot.x) / direction.x)
	if direction.y > 0.001:
		distance = minf(distance, (view.end.y - spot.y) / direction.y)
	elif direction.y < -0.001:
		distance = minf(distance, (view.position.y - spot.y) / direction.y)
	return maxf(distance, 1.0) if distance != INF else 1.0


## Void removal: the target pillars go dark with an outline for the telegraph, then sink.
func _on_action_telegraphed(_hand: Hand, command: HandCommand) -> void:
	if command.definition.kind == "void_removal":
		_field.mark_area(command.anchor, command.definition.size)


func _on_action_activated(_hand: Hand, command: HandCommand) -> void:
	var kind := command.definition.kind
	if kind == "void_removal" or kind == "smash":
		_field.remove_area(command.anchor, command.definition.size)


func _spawn_guiding_hand() -> void:
	var angle := context.run_config.rng.randf_range(0.0, TAU)
	var start := _king.global_position + Vector3(cos(angle), 0.0, sin(angle)) * 22.0 * TILE
	start.y = 0.0
	var guiding := GuidingHand.new()
	guiding.setup(_king, start)
	add_child(guiding)
	_guiding.append(guiding)


func _on_crushed() -> void:
	if _ended:
		return
	_stop_everything()
	_king.freeze()
	_king.squash()
	context.camera.release()
	context.camera.shake(0.3, 0.3)
	await get_tree().create_timer(0.8).timeout
	if is_inside_tree():
		_finish_with_fade("captured", false)


## The guiding hand closes on the king and flies on with him; the camera stays behind.
func _on_grabbed(by: Node3D) -> void:
	if _ended:
		return
	_stop_everything(by)
	_king.freeze()
	context.camera.release()
	var carrier := by as GuidingHand
	if carrier != null:
		# The grab arrives in a physics callback, where the king's body may not change parent.
		carrier.carry.call_deferred(_king)
	context.pixelation.animate_pixel_size(Presets.GRAB, 1.2)
	await get_tree().create_timer(1.2).timeout
	if is_inside_tree():
		_finish_with_fade("captured", false)


func _on_void_entered(body: Node3D) -> void:
	if body == _king:
		_finish_with_fade("void")


func _escape() -> void:
	if _ended:
		return
	_stop_everything()
	context.camera.release()
	_king.freeze()
	# Jump off the edge and land on top of the clock.
	var top := _clock_top()
	var apex := (_king.global_position + top) * 0.5 + Vector3(0.0, 3.0, 0.0)
	var tween := create_tween()
	tween.tween_property(_king, "global_position", apex, 0.45).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_king, "global_position", top, 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.tween_callback(func() -> void: context.camera.shake(0.2, 0.25))
	tween.tween_interval(0.6)
	tween.tween_callback(func() -> void: _finish_with_fade("escaped", false))


## The Phase 1 clock, huge, floating in the void beyond the escape edge. It stays level with the
## king along the edge and is solid: landing on its top, by jumping or walking off the edge,
## triggers the escape ending.
func _build_clock() -> void:
	_clock = Placeholders.clock()
	_clock.scale = Vector3.ONE * CLOCK_SCALE
	Placeholders.set_clock_time(_clock, "0:00")
	# Unscaled clock size; the node's scale enlarges the shapes with the model.
	var size := Vector3(1.6, 2.0, 0.6)
	var body := StaticBody3D.new()
	body.collision_layer = Layers.PILLAR
	body.collision_mask = 0
	var body_shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	body_shape.shape = box
	body_shape.position.y = size.y * 0.5
	body.add_child(body_shape)
	_clock.add_child(body)
	var landing := Area3D.new()
	landing.collision_layer = Layers.TRIGGER
	landing.collision_mask = Layers.KING
	landing.monitoring = true
	landing.monitorable = false
	var landing_shape := CollisionShape3D.new()
	var slab := BoxShape3D.new()
	slab.size = Vector3(size.x, 0.1, size.z)
	landing_shape.shape = slab
	landing_shape.position.y = size.y + 0.05
	landing.add_child(landing_shape)
	landing.body_entered.connect(_on_clock_reached)
	_clock.add_child(landing)
	add_child(_clock)
	_follow_clock()


func _on_clock_reached(body: Node3D) -> void:
	if body != _king or _ended:
		return
	_stop_everything()
	_king.freeze()
	context.camera.shake(0.2, 0.25)
	await get_tree().create_timer(0.6).timeout
	if is_inside_tree():
		_finish_with_fade("escaped", false)


func _follow_clock() -> void:
	var side := float(context.run_config.escape_side)
	var border := PillarField.tile_to_world(Vector2i(_field.edge_x(), 0)).x + side * TILE * 0.5
	var height := 2.0 * CLOCK_SCALE
	_clock.global_position = Vector3(border + side * CLOCK_GAP, PillarField.SURFACE_Y - CLOCK_DROP - height, _king.global_position.z)
	# Only in view once the king is within the revealed radius of the edge.
	_clock.visible = absf(_king.global_position.x - border) <= _view_radius()


## Radius in metres around the king inside which the field, hands and clock are shown.
func _view_radius() -> float:
	return _field.reveal_radius * TILE


func _in_view(point: Vector3) -> bool:
	var offset := point - _king.global_position
	return Vector2(offset.x, offset.z).length() <= _view_radius()


## Centre of the clock's top surface, where the king lands in the good ending.
func _clock_top() -> Vector3:
	return _clock.global_position + Vector3(0.0, 2.0 * CLOCK_SCALE, 0.0)


func _finish_with_fade(result: String, stop: bool = true) -> void:
	if _ended and stop:
		return
	if stop:
		_stop_everything()
	context.pixelation.animate_pixel_size(Presets.ENDING, 1.4)
	context.pixelation.animate_fade(1.0, 1.0)
	await get_tree().create_timer(1.3).timeout
	if is_inside_tree():
		finished.emit(result)


## Ends play: no new hand actions start (running ones play out) and every guiding hand stops,
## except `keep_moving` (the one carrying the king away).
func _stop_everything(keep_moving: Node3D = null) -> void:
	_ended = true
	_hands.stop_requests()
	for guiding in _guiding:
		if guiding != keep_moving:
			guiding.set_physics_process(false)


func _build_debug_label() -> void:
	if not DebugTools.enabled():
		return
	var layer := CanvasLayer.new()
	layer.layer = 120
	add_child(layer)
	_debug_label = Label.new()
	_debug_label.position = Vector2(16, 12)
	_debug_label.add_theme_font_size_override("font_size", 14)
	layer.add_child(_debug_label)
