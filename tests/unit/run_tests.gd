extends SceneTree
## Headless unit tests. Run from the project root:
##   godot --headless --path . -s tests/unit/run_tests.gd
## Every method whose name starts with "test_" runs once; the exit code is the number of failures.

var _failures: Array[String] = []
var _current := ""


func _initialize() -> void:
	GameConfig.reload()
	var names: Array[String] = []
	for method in get_method_list():
		var method_name := String(method["name"])
		if method_name.begins_with("test_"):
			names.append(method_name)
	names.sort()
	for method_name in names:
		_current = method_name
		var before := _failures.size()
		call(method_name)
		print("%s %s" % ["PASS" if _failures.size() == before else "FAIL", method_name])
	print("\n%d tests, %d failed" % [names.size(), _failures.size()])
	for failure in _failures:
		print("  " + failure)
	quit(_failures.size())


func check(condition: bool, message: String) -> void:
	if not condition:
		_failures.append("%s: %s" % [_current, message])


func test_king_stands_on_the_board_surface() -> void:
	var board := Placeholders.board()
	var top := MeshBuilder.node_bounds(board, Transform3D.IDENTITY, "Outline").end.y
	board.free()
	var king_y := Phase1King.tile_to_world(Vector2i(3, 4)).y
	check(is_equal_approx(top, king_y), "board top %.3f, king stands at %.3f" % [top, king_y])


func test_field_has_the_design_size() -> void:
	check(GameConfig.field_size() == 500, "field size is %d" % GameConfig.field_size())


func test_guiding_hand_tops_out_at_three_times_the_king() -> void:
	var ratio := GuidingHand.max_speed() / Phase2King.WALK_SPEED
	check(is_equal_approx(ratio, 3.0), "max speed is %.2f times the king's" % ratio)


func test_guiding_hand_can_turn_back_within_the_revealed_island() -> void:
	# Turning circle at top speed, in tiles; the revealed island has a radius of 8 tiles.
	var radius_tiles := GuidingHand.max_speed() / GuidingHand.turn_rate_at(GuidingHand.max_speed()) / Constants.PHASE2_TILE_SIZE
	check(radius_tiles <= Constants.PILLAR_REVEAL_RADIUS, "turning radius %.1f tiles" % radius_tiles)


func test_safe_route_survives_tile_removal() -> void:
	var field := _field()
	var route_tile: Vector2i = field._spine.keys()[10]
	field.remove_tile(route_tile)
	check(field.is_solid(route_tile), "route tile %s was removed" % route_tile)
	field.free()


func test_nearest_solid_tile_skips_holes() -> void:
	var field := _field()
	var hole := Vector2i(1000000, 0)
	for x in range(3, 200):
		if not field.is_solid(Vector2i(x, 40)):
			hole = Vector2i(x, 40)
			break
	var found := field.nearest_solid(hole, 6)
	check(found != PillarField.NO_TILE and field.is_solid(found), "no solid tile near hole %s" % hole)
	field.free()


func test_void_removal_warning_draws_no_outline() -> void:
	var field := _field()
	root.add_child(field)
	field.update_around(Vector3.ZERO)
	field.mark_area(Vector2i(0, 0), 1)
	var meshes := field.find_children("Outline", "MeshInstance3D", true, false)
	check(meshes.is_empty(), "%d outline meshes on a marked pillar" % meshes.size())
	field.free()


func test_top_down_shadow_has_no_frame() -> void:
	var patch := Placeholders.shadow(Vector2(1.0, 1.0))
	check(patch.get_child_count() == 0, "shadow has %d frame pieces" % patch.get_child_count())
	patch.free()


func test_hands_give_off_light() -> void:
	var model := Placeholders.hand("hand/punch-lvl1", Vector3(1.0, 1.2, 1.0))
	check(not model.find_children("*", "OmniLight3D", true, false).is_empty(), "hand casts no light")
	model.free()


func test_hand_rig_reuses_its_meshes() -> void:
	var first := HandRig.build("punch", 1)
	var second := HandRig.build("punch", 1)
	var first_bone := first.get_node("Index1/Bone") as MeshInstance3D
	var second_bone := second.get_node("Index1/Bone") as MeshInstance3D
	check(first_bone.mesh == second_bone.mesh, "each build makes new meshes")
	first.free()
	second.free()


func test_hand_with_an_entry_point_approaches_first() -> void:
	var hand := Hand.new()
	root.add_child(hand)
	var command := HandCommand.new()
	command.definition = AttackCatalogue.get_definition("sweep", 1)
	command.entry = Vector3(1.5, 0.0, -3.0)
	command.has_entry = true
	hand.execute(command)
	check(hand.state == Hand.State.APPROACHING, "state is %s" % Hand.State.keys()[hand.state])
	hand.free()


func test_procedural_models_have_animations() -> void:
	var hand := Placeholders.hand("hand/sweep-lvl1", Vector3(1.0, 0.3, 1.0))
	var king := Placeholders.king(true)
	for model in [hand, king]:
		var player := model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		check(player != null, "%s has no AnimationPlayer" % model.name)
		model.free()


func test_humans_and_clock_are_modelled() -> void:
	for model in [Placeholders.silhouette("left"), Placeholders.clock()]:
		var body := model.get_node_or_null("Body") as MeshInstance3D
		check(body != null and body.mesh is ArrayMesh, "%s is still a primitive" % model.name)
		model.free()


func test_outline_does_not_reach_below_the_base() -> void:
	var king := Placeholders.king(true)
	Placeholders.add_outline(king, Placeholders.OUTLINE_WIDTH_BOARD)
	var body := king.get_node("Body") as MeshInstance3D
	var hull := body.get_node("Outline") as MeshInstance3D
	var bottom := INF
	var box := hull.mesh.get_aabb()
	for index in range(8):
		bottom = minf(bottom, (body.transform * hull.transform * box.get_endpoint(index)).y)
	check(bottom >= -0.001, "outline reaches %.3f m below the king's base" % -bottom)
	king.free()


func test_players_sit_below_the_board() -> void:
	var players := Silhouettes.new()
	for origin in players.origins():
		var hips := origin.y + SilhouetteMesh.HIP_Y
		check(hips <= 0.0, "hips at %.2f m, above the board top" % hips)
	players.free()


func test_players_fade_into_the_void() -> void:
	var player := Placeholders.silhouette("left")
	var material := (player.get_node("Body") as MeshInstance3D).material_override as ShaderMaterial
	check(material != null and material.shader.resource_path.ends_with("void_fade.gdshader"), "players do not fade towards the bottom")
	player.free()


func test_punches_never_land_on_the_same_tiles() -> void:
	var hands := Hands.new()
	root.add_child(hands)
	# Every request is placed on the same 2x2 square, so a second punch could only overlap it.
	hands.placement_override = func(_definition: AttackDefinition, _index: int, _role: String) -> HandCommand:
		var command := HandCommand.new()
		command.anchor = Vector2i(2, 2)
		return command
	hands.set_hand_count(2, 0.0)
	hands.request("punch", 2)
	hands.request("punch", 1)
	hands.tick(0.0)
	check(hands.busy_hands().size() == 1, "%d punches landing on overlapping squares" % hands.busy_hands().size())
	hands.free()


func _field() -> PillarField:
	var field := PillarField.new()
	field.setup(12345, 1)
	return field
