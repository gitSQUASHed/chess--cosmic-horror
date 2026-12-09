class_name ClockMesh
extends RefCounted
## Procedural chess clock: a wide case whose front slopes back, two round dials on the front
## and the two press buttons on top. The origin is the centre of its base; it is 1.6 m wide,
## 2 m tall and 0.6 m deep, the size of the clock placeholder (Phase 2 uses that size for its
## collision box).

const WIDTH := 1.6
const DEPTH := 0.6
const CASE_HEIGHT := 1.75
## Depth of the case at its top; the front slopes back from the full depth at the bottom.
const TOP_DEPTH := 0.38
const DIAL_RADIUS := 0.3
const DIAL_DEPTH := 0.05
const DIAL_X := 0.4
const DIAL_Y := 0.95
const BUTTON_RADIUS := 0.12
const BUTTON_HEIGHT := 2.0 - CASE_HEIGHT
const BUTTON_X := 0.45


static func build() -> ArrayMesh:
	var builder := MeshBuilder.new()
	var half_width := WIDTH * 0.5
	var back := -DEPTH * 0.5
	var corners := PackedVector3Array()
	for index in range(8):
		var x := half_width if (index & 1) != 0 else -half_width
		var y := CASE_HEIGHT if (index & 2) != 0 else 0.0
		var front := (index & 4) != 0
		var z := back
		if front:
			z = back + (TOP_DEPTH if y > 0.0 else DEPTH)
		corners.append(Vector3(x, y, z))
	builder.add_block(corners)
	# The dials sit on the sloped front, facing along its normal.
	var slope := Vector3(0.0, CASE_HEIGHT, -(DEPTH - TOP_DEPTH)).normalized()
	var normal := slope.cross(Vector3.RIGHT).normalized()
	if normal.z < 0.0:
		normal = -normal
	var dial_profile := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(DIAL_RADIUS, 0.0),
		Vector2(DIAL_RADIUS, DIAL_DEPTH),
		Vector2(DIAL_RADIUS * 0.85, DIAL_DEPTH * 1.6),
		Vector2(0.0, DIAL_DEPTH * 1.6),
	])
	var dial_basis := Basis(Quaternion(Vector3.UP, normal))
	for side in [-1.0, 1.0]:
		var surface_z := back + lerpf(DEPTH, TOP_DEPTH, DIAL_Y / CASE_HEIGHT)
		builder.add_lathe(dial_profile, 12, Transform3D(dial_basis, Vector3(DIAL_X * side, DIAL_Y, surface_z - 0.01)))
	var button_profile := PackedVector2Array([
		Vector2(0.0, 0.0),
		Vector2(BUTTON_RADIUS, 0.0),
		Vector2(BUTTON_RADIUS, BUTTON_HEIGHT * 0.7),
		Vector2(BUTTON_RADIUS * 0.6, BUTTON_HEIGHT),
		Vector2(0.0, BUTTON_HEIGHT),
	])
	for side in [-1.0, 1.0]:
		var pressed := 0.06 if side > 0.0 else 0.0
		builder.add_lathe(button_profile, 8, Transform3D(Basis.IDENTITY, Vector3(BUTTON_X * side, CASE_HEIGHT - pressed - 0.01, back + TOP_DEPTH * 0.5)))
	return builder.commit()
