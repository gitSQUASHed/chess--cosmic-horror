extends Node3D
## Preview of the procedural models on a board of procedural tiles, without the game's
## pixelation. Run this scene on its own (F6). Space pauses the turning models, O toggles the
## in-game outline, R rolls new tiles.

const TURN_SPEED := 0.4
const HAND_SCENE_DIR := "res://src/assets/models/procedural/hands/hand_%s.tscn"
## Hand scenes (without "hand_") and where they stand on the board.
const HAND_SPOTS := {
	"sweep-lvl1": Vector3(-3.0, 0.0, -3.0),
	"sweep-lvl2": Vector3(-1.0, 0.0, -3.0),
	"swipe-lvl1": Vector3(1.0, 0.0, -3.0),
	"swipe-lvl2": Vector3(3.0, 0.0, -3.0),
	"punch-lvl1": Vector3(-3.0, 0.0, -1.0),
	"punch-lvl2": Vector3(-1.0, 0.0, -1.0),
	"smash-lvl1": Vector3(1.0, 0.0, -1.0),
	"smash-lvl2": Vector3(3.0, 0.0, -1.0),
	"rest": Vector3(-3.0, 0.0, 1.0),
	"snatch": Vector3(-1.0, 0.0, 1.0),
	"guiding-missile": Vector3(1.5, 0.0, 1.0),
}

var _board := Node3D.new()
var _models: Array[Node3D] = []
var _turning := true
var _outlined := false


func _ready() -> void:
	_add_environment()
	add_child(_board)
	_lay_board(randi())
	for pose in HAND_SPOTS:
		var hand := (load(HAND_SCENE_DIR % pose) as PackedScene).instantiate() as Node3D
		_add_model(hand, Palette.HAND, HAND_SPOTS[pose], pose)
	_add_model(_mesh_model(KingMesh.build()), Palette.KING_WHITE_SIDE, Vector3(-1.5, 0.0, 3.0), "king white")
	_add_model(_mesh_model(KingMesh.build()), Palette.KING_BLACK_SIDE, Vector3(0.0, 0.0, 3.0), "king black")
	_add_model(_mesh_model(PawnMesh.build()), Palette.PROP, Vector3(1.5, 0.0, 3.0), "pawn")
	var camera := Camera3D.new()
	add_child(camera)
	camera.look_at_from_position(Vector3(0.0, 7.0, 9.0), Vector3(0.0, 0.0, 0.3))


func _process(delta: float) -> void:
	if _turning:
		for model in _models:
			model.rotate_y(TURN_SPEED * delta)


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_SPACE:
			_turning = not _turning
		KEY_O:
			_outlined = not _outlined
			for model in _models:
				if _outlined:
					Placeholders.add_outline(model, Placeholders.OUTLINE_WIDTH_BOARD)
				else:
					Placeholders.remove_outline(model)
		KEY_R:
			_lay_board(randi())


## An 8x8 board of procedural tiles centred on the origin, their tops at y 0.
func _lay_board(seed_value: int) -> void:
	for tile in _board.get_children():
		tile.queue_free()
	var materials := [_tile_material(Palette.TILE_LIGHT), _tile_material(Palette.TILE_DARK)]
	for x in range(Constants.BOARD_TILES):
		for z in range(Constants.BOARD_TILES):
			var tile := MeshInstance3D.new()
			tile.mesh = TileMesh.build(hash([seed_value, x, z]))
			tile.material_override = materials[(x + z) % 2]
			tile.position = Vector3(x - 3.5, -TileMesh.HEIGHT, z - 3.5)
			_board.add_child(tile)


func _tile_material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.9
	return material


func _mesh_model(mesh: ArrayMesh) -> Node3D:
	var model := Node3D.new()
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	model.add_child(body)
	return model


func _add_model(model: Node3D, colour: Color, at: Vector3, caption: String) -> void:
	model.position = at
	add_child(model)
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	_paint(model, material)
	_models.append(model)
	# Captions are for this preview only; the game has no name labels.
	var label := Label3D.new()
	label.text = caption
	label.font_size = 32
	label.pixel_size = 0.01
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.position = at + Vector3(0.0, 1.5, 0.0)
	add_child(label)


func _paint(node: Node, material: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = material
	for child in node.get_children():
		_paint(child, material)


func _add_environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.12, 0.13, 0.12)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.35, 0.37, 0.35)
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	add_child(sun)
	sun.look_at_from_position(Vector3(2.0, 4.0, 3.0), Vector3.ZERO)
