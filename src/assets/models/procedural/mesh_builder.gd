@tool
class_name MeshBuilder
extends RefCounted
## Builds one flat-shaded low-poly mesh from simple parts: surfaces of revolution, boxes,
## tapered limbs and extruded outlines. Each part is added at its final position, then
## `commit` returns the mesh.

## Applied to every part added after it is set, for example to pose a whole hand.
var transform := Transform3D.IDENTITY
## Vertex colour of the parts added after it is set. Materials that use vertex colours multiply
## their albedo with it, so a light gray darkens a part slightly.
var colour := Color.WHITE

var _positions := PackedVector3Array()
var _normals := PackedVector3Array()
var _colours := PackedColorArray()


## `offset` moves every vertex, for example to put a model's base on the ground.
func commit(offset: Vector3 = Vector3.ZERO) -> ArrayMesh:
	var positions := PackedVector3Array()
	for position in _positions:
		positions.append(position + offset)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = positions
	arrays[Mesh.ARRAY_NORMAL] = _normals
	arrays[Mesh.ARRAY_COLOR] = _colours
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## Bounds of everything added so far.
func bounds() -> AABB:
	if _positions.is_empty():
		return AABB()
	var box := AABB(_positions[0], Vector3.ZERO)
	for position in _positions:
		box = box.expand(position)
	return box


## The offset that puts the bounds' lowest point on the ground and its centre over the origin.
static func ground_offset(box: AABB) -> Vector3:
	var centre := box.get_center()
	return Vector3(-centre.x, -box.position.y, -centre.z)


## Adds a triangle whose corners run counter-clockwise when seen from outside.
func add_triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	a = transform * a
	b = transform * b
	c = transform * c
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	# Godot treats clockwise triangles as front faces, so the order is reversed here.
	for corner in [a, c, b]:
		_positions.append(corner)
		_normals.append(normal)
		_colours.append(colour)


## Adds a triangle facing `outward`, whatever order its corners come in.
func add_triangle_facing(a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	if (b - a).cross(c - a).dot(outward) >= 0.0:
		add_triangle(a, b, c)
	else:
		add_triangle(a, c, b)


## Adds a quad whose corners run counter-clockwise when seen from outside.
func add_quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
	add_triangle(a, b, c)
	add_triangle(a, c, d)


## Turns a profile of (radius, height) points, listed from bottom to top, around the Y axis.
## A radius of 0 at either end closes that end. `angle_offset` rotates the corners, for example
## PI / 8 with 8 segments puts flat sides on the X and Z axes.
func add_lathe(profile: PackedVector2Array, segments: int, place: Transform3D = Transform3D.IDENTITY, angle_offset: float = 0.0) -> void:
	var rings: Array[PackedVector3Array] = []
	for point in profile:
		var ring := PackedVector3Array()
		for step in range(segments):
			var angle := TAU * step / segments + angle_offset
			ring.append(place * Vector3(point.x * cos(angle), point.y, point.x * sin(angle)))
		rings.append(ring)
	for level in range(profile.size() - 1):
		var lower := rings[level]
		var upper := rings[level + 1]
		for step in range(segments):
			var next := (step + 1) % segments
			add_quad(lower[step], upper[step], upper[next], lower[next])


func add_box(size: Vector3, place: Transform3D = Transform3D.IDENTITY) -> void:
	var half := size * 0.5
	var corners := PackedVector3Array()
	for index in range(8):
		var corner := Vector3(
			half.x if (index & 1) != 0 else -half.x,
			half.y if (index & 2) != 0 else -half.y,
			half.z if (index & 4) != 0 else -half.z)
		corners.append(place * corner)
	add_block(corners)


## A convex block from eight corners, ordered like a box's: bit 1 of the index picks +x, bit 2
## +y and bit 4 +z (corner 0 is left, bottom, back; corner 7 right, top, front). The corners may
## be moved freely, e.g. to slope a face, as long as the block stays convex.
func add_block(corners: PackedVector3Array) -> void:
	var centre := Vector3.ZERO
	for corner in corners:
		centre += corner / 8.0
	for face in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
		var a := corners[face[0]]
		var b := corners[face[1]]
		var c := corners[face[2]]
		var d := corners[face[3]]
		var outward := (a + b + c + d) * 0.25 - centre
		add_triangle_facing(a, b, c, outward)
		add_triangle_facing(a, c, d, outward)


## Adds a rounded, tapered cylinder from `from` to `to`, like a finger bone. Its rounded ends
## reach past both points, so limbs that share a joint overlap without a gap. A `point_length`
## above 0 replaces the rounded end at `to` with a spike that long, like a claw.
func add_limb(from: Vector3, to: Vector3, radius_from: float, radius_to: float, segments: int = 6, point_length: float = 0.0) -> void:
	var axis := to - from
	var length := axis.length()
	if length < 1e-6:
		return
	var profile := PackedVector2Array([
		Vector2(0.0, -radius_from * 0.7),
		Vector2(radius_from * 0.75, -radius_from * 0.45),
		Vector2(radius_from, 0.0),
		Vector2(radius_to, length),
	])
	if point_length > 0.0:
		profile.append(Vector2(0.0, length + point_length))
	else:
		profile.append(Vector2(radius_to * 0.75, length + radius_to * 0.45))
		profile.append(Vector2(0.0, length + radius_to * 0.7))
	add_lathe(profile, segments, Transform3D(_basis_along(axis / length), from))


## Extrudes a flat outline of (x, z) points from `bottom` up to `top`. The outline may be
## concave but must not cross itself.
func add_prism(outline: PackedVector2Array, bottom: float, top: float) -> void:
	if _signed_area(outline) < 0.0:
		outline.reverse()
	var triangles := Geometry2D.triangulate_polygon(outline)
	for index in range(0, triangles.size(), 3):
		var a := outline[triangles[index]]
		var b := outline[triangles[index + 1]]
		var c := outline[triangles[index + 2]]
		add_triangle_facing(Vector3(a.x, top, a.y), Vector3(b.x, top, b.y), Vector3(c.x, top, c.y), Vector3.UP)
		add_triangle_facing(Vector3(a.x, bottom, a.y), Vector3(b.x, bottom, b.y), Vector3(c.x, bottom, c.y), Vector3.DOWN)
	for index in range(outline.size()):
		var from := outline[index]
		var to := outline[(index + 1) % outline.size()]
		var edge := to - from
		# With a positive signed area, the outside lies at (edge.y, -edge.x) from each edge.
		var outward := Vector3(edge.y, 0.0, -edge.x)
		var a := Vector3(from.x, bottom, from.y)
		var b := Vector3(to.x, bottom, to.y)
		var c := Vector3(to.x, top, to.y)
		var d := Vector3(from.x, top, from.y)
		add_triangle_facing(a, b, c, outward)
		add_triangle_facing(a, c, d, outward)


## Bounds of every mesh vertex under `node`, seen through `parent`, leaving out any child
## named `skip` and everything under it.
static func node_bounds(node: Node3D, parent: Transform3D = Transform3D.IDENTITY, skip: String = "") -> AABB:
	var points: Array[Vector3] = []
	collect_points(node, parent, skip, points)
	if points.is_empty():
		return AABB()
	var box := AABB(points[0], Vector3.ZERO)
	for point in points:
		box = box.expand(point)
	return box


## Appends every mesh vertex under `node`, seen through `parent`, to `points`, leaving out any
## child named `skip` and everything under it.
static func collect_points(node: Node3D, parent: Transform3D, skip: String, points: Array[Vector3]) -> void:
	var place := parent * node.transform
	var part := node as MeshInstance3D
	if part != null and part.mesh != null:
		var vertices: PackedVector3Array = part.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		for vertex in vertices:
			points.append(place * vertex)
	for child in node.get_children():
		if child is Node3D and child.name != skip:
			collect_points(child as Node3D, place, skip, points)


static func _signed_area(outline: PackedVector2Array) -> float:
	var area := 0.0
	for index in range(outline.size()):
		var from := outline[index]
		var to := outline[(index + 1) % outline.size()]
		area += from.x * to.y - to.x * from.y
	return area * 0.5


## A basis whose Y axis points along `direction` (a unit vector).
static func _basis_along(direction: Vector3) -> Basis:
	if direction.dot(Vector3.UP) < -0.9999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, direction))
