class_name TileMesh
extends RefCounted
## Procedural board tile with random wear: chipped corners, small bites out of its edges and
## sometimes a cut through it, whose two halves sit at slightly different heights. Each piece
## is darkened by a small random amount, stored as vertex colour, so a material
## with vertex_color_use_as_albedo keeps its albedo and only darkens a little.
## The origin is the centre of its base; it is 0.98 m square and 0.2 m tall, like the placeholder.
## `scale` and `height` make larger worn blocks from the same wear, such as Phase 2 pillars.

const SIZE := 0.98
const HEIGHT := 0.2
const CORNER_CHIP_CHANCE := 0.35
const CORNER_CHIP_RANGE := Vector2(0.03, 0.1)
const EDGE_BITE_CHANCE := 0.2
const EDGE_BITE_WIDTH := Vector2(0.04, 0.1)
const EDGE_BITE_DEPTH := Vector2(0.015, 0.04)
const CUT_CHANCE := 0.35
const CUT_WIDTH := 0.015
## How far a cut-off piece sits below the rest of the tile, at most.
const CUT_SINK := 0.025
## How much darker than the palette colour a piece may be, at most.
const MAX_DARKENING := 0.08


## The same seed always gives the same tile. `scale` scales its width and wear, `height` is
## its height.
static func build(seed_value: int, scale: float = 1.0, height: float = HEIGHT) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var outline := _worn_outline(rng)
	var pieces: Array[PackedVector2Array] = [outline]
	if rng.randf() < CUT_CHANCE:
		pieces = _cut(outline, rng)
	var builder := MeshBuilder.new()
	for index in range(pieces.size()):
		var shade := 1.0 - rng.randf() * MAX_DARKENING
		builder.colour = Color(shade, shade, shade)
		var top := height - (rng.randf() * CUT_SINK * scale if index > 0 else 0.0)
		var scaled := PackedVector2Array()
		for point in pieces[index]:
			scaled.append(point * scale)
		builder.add_prism(scaled, 0.0, top)
	return builder.commit()


## The tile's square outline, counter-clockwise, with random chipped corners and edge bites.
static func _worn_outline(rng: RandomNumberGenerator) -> PackedVector2Array:
	var half := SIZE * 0.5
	var corners := [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
	var outline := PackedVector2Array()
	for index in range(4):
		var corner: Vector2 = corners[index]
		var previous: Vector2 = corners[(index + 3) % 4]
		var next: Vector2 = corners[(index + 1) % 4]
		if rng.randf() < CORNER_CHIP_CHANCE:
			outline.append(corner + (previous - corner).normalized() * rng.randf_range(CORNER_CHIP_RANGE.x, CORNER_CHIP_RANGE.y))
			outline.append(corner + (next - corner).normalized() * rng.randf_range(CORNER_CHIP_RANGE.x, CORNER_CHIP_RANGE.y))
		else:
			outline.append(corner)
		if rng.randf() < EDGE_BITE_CHANCE:
			outline.append_array(_bite(corner, next, rng))
	return outline


## A small V-shaped bite into the edge from `from` to `to`, away from its corners.
static func _bite(from: Vector2, to: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var along := (to - from).normalized()
	var inward := Vector2(-along.y, along.x)
	var width := rng.randf_range(EDGE_BITE_WIDTH.x, EDGE_BITE_WIDTH.y)
	var start := rng.randf_range(0.2, 0.8 - width / SIZE) * SIZE
	return PackedVector2Array([
		from + along * start,
		from + along * (start + width * 0.5) + inward * rng.randf_range(EDGE_BITE_DEPTH.x, EDGE_BITE_DEPTH.y),
		from + along * (start + width),
	])


## Splits the outline along a thin band through a random point near the centre.
static func _cut(outline: PackedVector2Array, rng: RandomNumberGenerator) -> Array[PackedVector2Array]:
	var through := Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
	var along := Vector2.from_angle(rng.randf() * PI)
	var across := Vector2(-along.y, along.x) * CUT_WIDTH * 0.5
	var reach := along * SIZE * 2.0
	var band := PackedVector2Array([through - reach - across, through + reach - across, through + reach + across, through - reach + across])
	var pieces: Array[PackedVector2Array] = []
	for piece in Geometry2D.clip_polygons(outline, band):
		pieces.append(piece)
	if pieces.is_empty():
		pieces.append(outline)
	return pieces
