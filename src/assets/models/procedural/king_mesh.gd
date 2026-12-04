class_name KingMesh
extends RefCounted
## Procedural chess king: a turned body with a cross on top. The origin is the centre of its
## base; it is 0.5 m wide and 0.9 m tall, the size of the king placeholder.

const SEGMENTS := 16
## (radius, height) from the bottom of the base to the top of the crown.
const PROFILE := [
	Vector2(0.0, 0.0),
	Vector2(0.25, 0.0),
	Vector2(0.25, 0.04),
	Vector2(0.23, 0.06),
	Vector2(0.23, 0.08),
	Vector2(0.19, 0.1),
	Vector2(0.15, 0.14),
	Vector2(0.12, 0.2),
	Vector2(0.1, 0.3),
	Vector2(0.09, 0.44),
	Vector2(0.15, 0.47),
	Vector2(0.15, 0.5),
	Vector2(0.1, 0.52),
	Vector2(0.1, 0.54),
	Vector2(0.14, 0.62),
	Vector2(0.17, 0.7),
	Vector2(0.17, 0.72),
	Vector2(0.12, 0.74),
	Vector2(0.0, 0.75),
]
const CROSS_STEM := Vector3(0.05, 0.16, 0.05)
const CROSS_BAR := Vector3(0.14, 0.045, 0.05)


static func build() -> ArrayMesh:
	var builder := MeshBuilder.new()
	builder.add_lathe(PackedVector2Array(PROFILE), SEGMENTS)
	var crown_top: float = PROFILE[PROFILE.size() - 1].y
	builder.add_box(CROSS_STEM, Transform3D(Basis.IDENTITY, Vector3(0.0, crown_top + CROSS_STEM.y * 0.5 - 0.01, 0.0)))
	builder.add_box(CROSS_BAR, Transform3D(Basis.IDENTITY, Vector3(0.0, crown_top + CROSS_STEM.y * 0.6, 0.0)))
	return builder.commit()
