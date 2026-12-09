class_name Placeholders
extends RefCounted
## Single factory for every model (no name labels). A real model in src/assets/models/ wins (see
## try_real_model); otherwise every model is a procedural model (src/assets/models/procedural/).
## Real models replace them here without touching gameplay code.
## Hands are red, the king is green, tiles and pillars are white/gray.

const MODEL_DIR := "res://src/assets/models/"
const VOID_FADE_SHADER := preload("res://src/models/void_fade.gdshader")
const SHADOW_SHADER := preload("res://src/models/shadow.gdshader")
## Worn pillar shapes; each pillar takes one by its tile, so a revisited tile looks the same.
const PILLAR_VARIANTS := 12
## The light every hand gives off: near-white, reaching this many times the hand's footprint.
const HAND_LIGHT_COLOUR := Color("e6ffe0")
const HAND_LIGHT_REACH := 1.6
const HAND_LIGHT_ENERGY := 1.4
## The players fade from full colour at this world height (about their chests) to the void
## colour this many metres lower (their hips, below the board).
const SILHOUETTE_FADE_FROM := 1.4
const SILHOUETTE_FADE_DEPTH := 1.8
## Procedural hand scene by placeholder name with "/" replaced by "_", e.g. hand_sweep-lvl1.
const PROCEDURAL_HAND_SCENE := "res://src/assets/models/procedural/hands/%s.tscn"
## Which way a hand that does not move faces in its own space: its leading side towards the
## camera, so it reaches from the players' side of the board.
const HAND_DEFAULT_FACING := Vector3.BACK
## Outline thickness in metres, about one screen pixel cell at each phase's zoom.
const OUTLINE_WIDTH_BOARD := 0.05
const OUTLINE_WIDTH_FIELD := 0.12

## Real-model lookups by placeholder name (PackedScene, or null when there is none), so the
## disk is checked once per name instead of once per model built.
static var _real_models: Dictionary = {}
## Primitive meshes by shape and size, shared by every model of that shape.
static var _meshes: Dictionary = {}
## The one material all pillars share; brightness is a per-instance shader parameter.
static var _pillar_material: ShaderMaterial
## The players' material, fading into the void toward the bottom.
static var _silhouette_material: ShaderMaterial
## Board tile materials by colour; tiles are never brightened, so they share them.
static var _tile_materials: Dictionary = {}


## Builds a placeholder (or the real model, if present) for `placeholder_name`.
static func make(placeholder_name: String, shape: String, size: Vector3, colour: Color) -> Node3D:
	var real := try_real_model(placeholder_name)
	if real != null:
		return real
	var root := Node3D.new()
	root.name = placeholder_name.replace("/", "_")
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = _mesh(shape, size)
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	body.material_override = material
	body.position.y = size.y * 0.5
	root.add_child(body)
	return root


## Hook for T-20: returns an instance of res://src/assets/models/<name>.tscn or .glb if it exists.
static func try_real_model(placeholder_name: String) -> Node3D:
	if not _real_models.has(placeholder_name):
		_real_models[placeholder_name] = _find_real_model(placeholder_name)
	var scene := _real_models[placeholder_name] as PackedScene
	return scene.instantiate() as Node3D if scene != null else null


static func _find_real_model(placeholder_name: String) -> PackedScene:
	var base := MODEL_DIR + placeholder_name.replace("/", "_")
	for extension in [".tscn", ".glb"]:
		if ResourceLoader.exists(base + extension):
			var scene := load(base + extension) as PackedScene
			if scene != null:
				return scene
	return null


## A model from a procedural `mesh` with its origin at the centre of its base, or the real model
## for `placeholder_name` if there is one. Built like `make`, so set_brightness works on it.
static func _mesh_model(placeholder_name: String, mesh: Mesh, material: Material) -> Node3D:
	var real := try_real_model(placeholder_name)
	if real != null:
		return real
	var root := Node3D.new()
	root.name = placeholder_name.replace("/", "_")
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = mesh
	body.material_override = material
	root.add_child(body)
	return root


static func _plain_material(colour: Color) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = colour
	material.roughness = 0.9
	return material


## Procedural meshes every model of that kind shares: "king" or "pawn".
static func _procedural_mesh(kind: String) -> Mesh:
	var key := "procedural:" + kind
	if not _meshes.has(key):
		_meshes[key] = KingMesh.build() if kind == "king" else PawnMesh.build()
	return _meshes[key] as Mesh


static func _mesh(shape: String, size: Vector3) -> Mesh:
	var key := "%s:%s" % [shape, size]
	if _meshes.has(key):
		return _meshes[key] as Mesh
	var mesh: Mesh
	match shape:
		"capsule":
			var capsule := CapsuleMesh.new()
			capsule.radius = minf(size.x, size.z) * 0.5
			capsule.height = size.y
			mesh = capsule
		"cylinder":
			var cylinder := CylinderMesh.new()
			cylinder.top_radius = size.x * 0.5
			cylinder.bottom_radius = size.x * 0.5
			cylinder.height = size.y
			mesh = cylinder
		_:
			var box := BoxMesh.new()
			box.size = size
			mesh = box
	_meshes[key] = mesh
	return mesh


static func set_brightness(model: Node3D, brightness: float) -> void:
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if body != null and body.material_override is ShaderMaterial:
		body.set_instance_shader_parameter("brightness", brightness)
		return
	# Models of several parts (procedural hands) keep the material all parts share as metadata.
	var material: StandardMaterial3D = model.get_meta("material") as StandardMaterial3D if model.has_meta("material") else null
	if material == null and body != null:
		material = body.material_override as StandardMaterial3D
	if material != null:
		if not model.has_meta("base_colour"):
			model.set_meta("base_colour", material.albedo_color)
		var base: Color = model.get_meta("base_colour")
		material.albedo_color = Color(base.r * brightness, base.g * brightness, base.b * brightness, base.a)
		if model.has_meta("glow"):
			# Hands are celestial: always emissive with a near-white light, so they stay the
			# brightest thing on screen after the palette mapping (a pure red would map dark).
			material.emission_enabled = true
			material.emission = base.lerp(Color.WHITE, 0.6)
			material.emission_energy_multiplier = brightness * 1.2
			var light := model.get_node_or_null("Glow") as OmniLight3D
			if light != null:
				light.light_energy = brightness * HAND_LIGHT_ENERGY
		else:
			material.emission_enabled = brightness > 1.0
			material.emission = base


## Adds a solid white outline to every mesh of `model` (placeholder or real model): an unshaded,
## front-culled hull slightly larger than the mesh, so lights and shadows never affect it.
static func add_outline(model: Node3D, width: float = OUTLINE_WIDTH_FIELD) -> void:
	if model.has_meta("outlined"):
		return
	model.set_meta("outlined", true)
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = Color.WHITE
	material.cull_mode = BaseMaterial3D.CULL_FRONT
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	for source in meshes:
		if source.mesh == null:
			continue
		# The hull is grown in the mesh's own space, so undo the scale between it and the model.
		var local_width := width / _scale_within(model, source)
		var bounds := source.mesh.get_aabb()
		var hull := MeshInstance3D.new()
		hull.name = "Outline"
		hull.mesh = source.mesh
		hull.material_override = material
		hull.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var grow := Vector3.ONE
		for axis in range(3):
			if bounds.size[axis] > 0.001:
				grow[axis] = (bounds.size[axis] + 2.0 * local_width) / bounds.size[axis]
		var pivot := bounds.get_center()
		# A mesh whose origin is its base (king, pieces) stands on the ground: its hull grows
		# upward from the base, so the outline never reaches into the board under it.
		if absf(bounds.position.y) < 0.001 and bounds.size.y > 0.001:
			grow.y = (bounds.size.y + local_width) / bounds.size.y
			pivot.y = 0.0
		hull.transform = Transform3D(Basis.from_scale(grow), pivot - pivot * grow)
		source.add_child(hull)


static func remove_outline(model: Node3D) -> void:
	if not model.has_meta("outlined"):
		return
	model.remove_meta("outlined")
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(model, meshes)
	for source in meshes:
		for child in source.get_children():
			if child is MeshInstance3D and child.name == "Outline":
				child.queue_free()


## The uniform scale `node` is drawn at relative to `model`, counting `node`'s own scale.
static func _scale_within(model: Node3D, node: Node3D) -> float:
	var scale := 1.0
	var current: Node = node
	while current != null and current != model:
		if current is Node3D:
			scale *= (current as Node3D).transform.basis.get_scale().x
		current = current.get_parent()
	return maxf(scale, 0.001)


static func _collect_meshes(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D and node.name != "Outline":
		result.append(node as MeshInstance3D)
	for child in node.get_children():
		_collect_meshes(child, result)


## Soft shadow on the ground where a top-down hand will land. `size` is (x, z) in metres. It has
## no outline; set_shadow_strength makes it darker and sharper as the hand comes down.
static func shadow(size: Vector2) -> MeshInstance3D:
	var plane := PlaneMesh.new()
	plane.size = size
	var material := ShaderMaterial.new()
	material.shader = SHADOW_SHADER
	var patch := MeshInstance3D.new()
	patch.name = "Shadow"
	patch.mesh = plane
	patch.material_override = material
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	patch.position.y = 0.02
	set_shadow_strength(patch, 0.0)
	return patch


## `progress` 0 is a faint, blurred, oversized shadow (the hand far above), 1 a dark, sharp one
## the size of the hand's footprint (the hand about to land).
static func set_shadow_strength(patch: MeshInstance3D, progress: float) -> void:
	var material := patch.material_override as ShaderMaterial
	if material == null:
		return
	var t := clampf(progress, 0.0, 1.0)
	material.set_shader_parameter("strength", lerpf(0.2, 0.8, t * t))
	material.set_shader_parameter("softness", lerpf(0.9, 0.25, t))
	var spread := lerpf(1.5, 1.0, t)
	patch.scale = Vector3(spread, 1.0, spread)


static func king(is_white: bool) -> Node3D:
	var colour := Palette.KING_WHITE_SIDE if is_white else Palette.KING_BLACK_SIDE
	var model := _mesh_model("king_white" if is_white else "king_black", _procedural_mesh("king"), _plain_material(colour))
	# A faint self-light lifts the king above the surfaces around it after the palette mapping.
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if body != null and body.material_override is StandardMaterial3D:
		var material := body.material_override as StandardMaterial3D
		material.emission_enabled = true
		material.emission = colour
		material.emission_energy_multiplier = 0.35
	# The procedural king gets the procedural clips; a real model brings its own.
	if body != null and model.find_child("AnimationPlayer", true, false) == null:
		var player := AnimationPlayer.new()
		player.name = "AnimationPlayer"
		player.add_animation_library("", ProceduralAnimations.king_library())
		model.add_child(player)
	return model


## A hand for `asset_label` (e.g. "hand/sweep-lvl1") filling the footprint `size` (x, height, z).
## `facing` is the direction it moves or reaches in, in its own space: the procedural hand turns
## its leading side (the palm of a sweep, the fingertips of the others) that way. Without one it
## faces HAND_DEFAULT_FACING.
static func hand(asset_label: String, size: Vector3 = Vector3(1.0, 0.5, 1.0), facing: Vector3 = Vector3.ZERO) -> Node3D:
	var model := try_real_model(asset_label)
	if model == null:
		model = _procedural_hand(asset_label, size, facing)
	if model == null:
		model = make(asset_label, "box", size, Palette.HAND)
	var light := OmniLight3D.new()
	light.name = "Glow"
	light.light_color = HAND_LIGHT_COLOUR
	light.omni_range = maxf(size.x, size.z) * HAND_LIGHT_REACH + 1.0
	light.position.y = maxf(size.y, 0.5)
	light.shadow_enabled = false
	model.add_child(light)
	model.set_meta("glow", true)
	set_brightness(model, 1.0)
	return model


## The procedural hand scene for `asset_label`, scaled evenly to fit the footprint `size` and
## turned towards `facing`, or null if there is no such scene.
static func _procedural_hand(asset_label: String, size: Vector3, facing: Vector3) -> Node3D:
	var path := PROCEDURAL_HAND_SCENE % asset_label.replace("/", "_")
	if not ResourceLoader.exists(path):
		return null
	var hand_model := (load(path) as PackedScene).instantiate() as ProceduralHand
	if hand_model == null:
		return null
	var heading := facing if facing.length_squared() > 1e-6 else HAND_DEFAULT_FACING
	var front := HandRig.front(hand_model.pose)
	var turn := Basis(Vector3.UP, atan2(heading.x, heading.z) - atan2(front.x, front.z))
	var bounds := _turned_bounds(HandRig.points(hand_model.pose, hand_model.level), turn)
	var fit := minf(size.x / maxf(bounds.size.x, 0.01), size.z / maxf(bounds.size.z, 0.01))
	hand_model.transform = Transform3D(turn.scaled(Vector3.ONE * fit), Vector3.ZERO)
	var root := Node3D.new()
	root.name = asset_label.replace("/", "_")
	root.add_child(hand_model)
	var material := _plain_material(Palette.HAND)
	var meshes: Array[MeshInstance3D] = []
	_collect_meshes(hand_model, meshes)
	for part in meshes:
		part.material_override = material
	root.set_meta("material", material)
	return root


static func _turned_bounds(points: PackedVector3Array, turn: Basis) -> AABB:
	var box := AABB(turn * points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(turn * point)
	return box


static func guiding_hand() -> Node3D:
	# The guiding hand turns its own +Z to its heading, so it reaches along +Z.
	return hand("hand/guiding-missile", Vector3(1.2, 0.8, 1.2), Vector3.BACK)


## A worn board tile; `wear_seed` picks its chips, cuts and shading (random if negative).
static func tile(is_light: bool, wear_seed: int = -1) -> Node3D:
	var colour := Palette.TILE_LIGHT if is_light else Palette.TILE_DARK
	if not _tile_materials.has(colour):
		var material := _plain_material(colour)
		# The tile mesh darkens some of its pieces through vertex colours.
		material.vertex_color_use_as_albedo = true
		_tile_materials[colour] = material
	var seed_value := wear_seed if wear_seed >= 0 else randi()
	return _mesh_model("tile_light" if is_light else "tile_dark", TileMesh.build(seed_value), _tile_materials[colour])


## The 8x8 chessboard, tiles spanning x and z from 0 to 8 with their top at y 0. Used by Phase 1
## and the opening cutscene.
static func board() -> Node3D:
	var root := Node3D.new()
	root.name = "Board"
	for x in range(Constants.BOARD_TILES):
		for z in range(Constants.BOARD_TILES):
			var piece := tile((x + z) % 2 == 0)
			piece.position = Vector3(x + 0.5, -TileMesh.HEIGHT, z + 0.5)
			root.add_child(piece)
	return root


## A worn pillar block: `width` is the tile size in metres (a small gap leaves visible seams),
## `height` its full height so its top lines up with the collision box. Its sides fade into the
## void colour below `surface_y` (void_fade.gdshader). set_pillar_variant picks its wear.
static func pillar(width: float = 1.0, height: float = 1.0, surface_y: float = 0.0) -> Node3D:
	var model := _mesh_model("pillar", _pillar_mesh(0, width, height), null)
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if body != null:
		model.set_meta("pillar_size", Vector2(width, height))
		if _pillar_material == null:
			_pillar_material = ShaderMaterial.new()
			_pillar_material.shader = VOID_FADE_SHADER
			_pillar_material.set_shader_parameter("albedo", Palette.PILLAR)
			_pillar_material.set_shader_parameter("mist_color", Palette.VOID_BLACK)
		_pillar_material.set_shader_parameter("surface_y", surface_y)
		body.material_override = _pillar_material
	return model


## Gives a procedural pillar the worn shape for `cell`, the same every time for that tile.
static func set_pillar_variant(model: Node3D, cell: Vector2i) -> void:
	var body := model.get_node_or_null("Body") as MeshInstance3D
	if body == null or not model.has_meta("pillar_size"):
		return
	var size: Vector2 = model.get_meta("pillar_size")
	body.mesh = _pillar_mesh(posmod(hash(cell), PILLAR_VARIANTS), size.x, size.y)


static func _pillar_mesh(variant: int, width: float, height: float) -> Mesh:
	var key := "pillar:%d:%s:%s" % [variant, width, height]
	if not _meshes.has(key):
		_meshes[key] = TileMesh.build(variant * 7919 + 17, width * 0.94 / TileMesh.SIZE, height)
	return _meshes[key] as Mesh


static func clock() -> Node3D:
	if not _meshes.has("procedural:clock"):
		_meshes["procedural:clock"] = ClockMesh.build()
	var model := _mesh_model("clock", _meshes["procedural:clock"], _plain_material(Palette.PROP))
	# The clock's time readout: large digits so they survive the pixelation.
	var face := Label3D.new()
	face.name = "Time"
	face.font = GameFont.get_font()
	face.font_size = GameFont.size(5)
	face.pixel_size = 0.008
	face.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	face.outline_size = 12
	face.position = Vector3(0.0, 1.2, 0.35)
	model.add_child(face)
	return model


static func set_clock_time(model: Node3D, text: String) -> void:
	var face := model.get_node_or_null("Time") as Label3D
	if face != null:
		face.text = text


## A huge seated chess player facing the board (+Z); the right one sits slightly differently.
## Set below the board (Silhouettes.SEAT_DEPTH), it fades into the void colour from the
## chest down, so only torso and head rise out of the dark.
static func silhouette(side: String) -> Node3D:
	var variant := 1 if side == "right" else 0
	var key := "procedural:silhouette:%d" % variant
	if not _meshes.has(key):
		_meshes[key] = SilhouetteMesh.build(variant)
	if _silhouette_material == null:
		_silhouette_material = ShaderMaterial.new()
		_silhouette_material.shader = VOID_FADE_SHADER
		_silhouette_material.set_shader_parameter("albedo", Palette.PROP.darkened(0.7))
		_silhouette_material.set_shader_parameter("mist_color", Palette.VOID_BLACK)
		_silhouette_material.set_shader_parameter("surface_y", SILHOUETTE_FADE_FROM)
		_silhouette_material.set_shader_parameter("mist_top", 0.0)
		_silhouette_material.set_shader_parameter("mist_depth", SILHOUETTE_FADE_DEPTH)
	return _mesh_model("silhouette_" + side, _meshes[key], _silhouette_material)


## The opening cutscene's surviving pieces, which are pawns.
static func chess_piece(piece_name: String) -> Node3D:
	return _mesh_model("piece_" + piece_name, _procedural_mesh("pawn"), _plain_material(Palette.PROP))
