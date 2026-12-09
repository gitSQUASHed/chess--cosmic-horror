class_name SilhouetteMesh
extends RefCounted
## Procedural chess player: a huge seated human facing +Z (towards the board), with forearms
## resting forward at the board's edge. Built from rounded limbs so it reads as a body in
## silhouette. The origin is on the ground under the hips; seated it is about 5 m tall,
## 2.4 m wide and reaches 1.9 m forward with its hands, the size of the silhouette placeholder.

const SEGMENTS := 8
const HIP_Y := 2.2
const HIP_X := 0.45
const KNEE := Vector3(0.5, 2.3, 1.3)
const ANKLE := Vector3(0.55, 0.15, 1.45)
const SHOULDER := Vector3(0.85, 3.95, 0.05)
const ELBOW := Vector3(1.0, 3.0, 0.45)
const HEAD_CENTRE := Vector3(0.0, 4.75, 0.12)
const HEAD_RADIUS := 0.42
## (radius, height) of the torso from the hips to the shoulders; it is flattened front to back.
const TORSO_PROFILE := [
	Vector2(0.0, 2.05),
	Vector2(0.62, 2.1),
	Vector2(0.72, 2.6),
	Vector2(0.66, 3.2),
	Vector2(0.8, 3.85),
	Vector2(0.55, 4.15),
	Vector2(0.18, 4.3),
	Vector2(0.0, 4.32),
]
const TORSO_DEPTH := 0.62
## Where each hand rests, per variant, so the two players do not sit as mirror images.
const HAND_RESTS := [
	[Vector3(-0.6, 2.85, 1.85), Vector3(0.75, 2.9, 1.7)],
	[Vector3(-0.8, 2.9, 1.65), Vector3(0.55, 2.85, 1.9)],
]


## `variant` 0 or 1 changes the arm pose slightly.
static func build(variant: int = 0) -> ArrayMesh:
	var builder := MeshBuilder.new()
	for side in [-1.0, 1.0]:
		var hip := Vector3(HIP_X * side, HIP_Y, 0.0)
		var knee := Vector3(KNEE.x * side, KNEE.y, KNEE.z)
		var ankle := Vector3(ANKLE.x * side, ANKLE.y, ANKLE.z)
		builder.add_limb(hip, knee, 0.36, 0.28, SEGMENTS)
		builder.add_limb(knee, ankle, 0.26, 0.18, SEGMENTS)
		builder.add_box(Vector3(0.36, 0.2, 0.6), Transform3D(Basis.IDENTITY, ankle + Vector3(0.0, -0.05, 0.2)))
		var shoulder := Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)
		var elbow := Vector3(ELBOW.x * side, ELBOW.y, ELBOW.z)
		var hand: Vector3 = HAND_RESTS[variant % HAND_RESTS.size()][0 if side < 0.0 else 1]
		builder.add_limb(shoulder, elbow, 0.24, 0.2, SEGMENTS)
		builder.add_limb(elbow, hand, 0.19, 0.15, SEGMENTS)
		builder.add_limb(hand, hand + Vector3(0.0, -0.05, 0.3), 0.17, 0.12, SEGMENTS)
	var torso := Transform3D(Basis(Vector3.RIGHT, -0.08).scaled(Vector3(1.0, 1.0, TORSO_DEPTH)), Vector3.ZERO)
	builder.add_lathe(PackedVector2Array(TORSO_PROFILE), SEGMENTS, torso)
	var head := PackedVector2Array()
	for latitude in range(-90, 91, 30):
		var angle := deg_to_rad(latitude)
		head.append(Vector2(HEAD_RADIUS * cos(angle), HEAD_RADIUS * sin(angle)))
	builder.add_lathe(head, SEGMENTS, Transform3D(Basis.IDENTITY, HEAD_CENTRE))
	return builder.commit()
