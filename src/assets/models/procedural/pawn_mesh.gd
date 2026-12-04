class_name PawnMesh
extends RefCounted
## Procedural chess pawn: a turned body with a ball head, two thirds the height of the king.
## The origin is the centre of its base; it is 0.4 m wide and 0.6 m tall.

const SEGMENTS := 16
## (radius, height) from the bottom of the base up to the collar under the head.
const BODY_PROFILE := [
	Vector2(0.0, 0.0),
	Vector2(0.2, 0.0),
	Vector2(0.2, 0.035),
	Vector2(0.18, 0.05),
	Vector2(0.18, 0.065),
	Vector2(0.15, 0.08),
	Vector2(0.11, 0.12),
	Vector2(0.085, 0.2),
	Vector2(0.07, 0.3),
	Vector2(0.12, 0.33),
	Vector2(0.12, 0.355),
	Vector2(0.07, 0.37),
]
const HEAD_CENTRE_Y := 0.46
const HEAD_RADIUS := 0.11
## Latitudes of the head's rings in degrees, from where it meets the collar to the top.
const HEAD_LATITUDES := [-55.0, -30.0, 0.0, 30.0, 60.0, 90.0]


static func build() -> ArrayMesh:
	var profile := PackedVector2Array(BODY_PROFILE)
	for latitude in HEAD_LATITUDES:
		var angle := deg_to_rad(latitude)
		profile.append(Vector2(HEAD_RADIUS * cos(angle), HEAD_CENTRE_Y + HEAD_RADIUS * sin(angle)))
	var builder := MeshBuilder.new()
	builder.add_lathe(profile, SEGMENTS)
	return builder.commit()
