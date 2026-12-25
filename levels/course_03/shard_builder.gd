@tool
extends RefCounted
## Turns a flat outline into a chipped slab of wall, with matching collision.

static func build(body: PhysicsBody3D, polygon: PackedVector2Array, thickness: float, face: Material, edge: Material) -> void:
	var count := polygon.size()
	if count < 3:
		return
	# The underside is chipped smaller than the top so the broken edges look rough.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(polygon)
	var top := PackedVector3Array()
	var bottom := PackedVector3Array()
	for point in polygon:
		var chip := rng.randf_range(0.84, 1.0)
		top.append(Vector3(point.x, thickness / 2, point.y))
		bottom.append(Vector3(point.x * chip, -thickness / 2, point.y * chip))
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var edges := SurfaceTool.new()
	edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(1, count - 1):
		_triangle(faces, top[0], top[i], top[i + 1], Vector3.UP)
		_triangle(faces, bottom[0], bottom[i], bottom[i + 1], Vector3.DOWN)
	for i in count:
		var j := (i + 1) % count
		var out := (top[i] + top[j]) * Vector3(1, 0, 1)
		_triangle(edges, top[i], top[j], bottom[j], out)
		_triangle(edges, top[i], bottom[j], bottom[i], out)
	var mesh := faces.commit()
	edges.commit(mesh)
	mesh.surface_set_material(0, face)
	mesh.surface_set_material(1, edge)
	var visual := MeshInstance3D.new()
	visual.name = "Mesh"
	visual.mesh = mesh
	body.add_child(visual)
	var shape := ConvexPolygonShape3D.new()
	shape.points = top + bottom
	var collision := CollisionShape3D.new()
	collision.name = "Collision"
	collision.shape = shape
	body.add_child(collision)

## Adds a flat triangle wound so that it is visible from the outward side.
static func _triangle(tool: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, outward: Vector3) -> void:
	var normal := (c - a).cross(b - a).normalized()
	if normal.dot(outward) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	for point in [a, b, c]:
		tool.set_normal(normal)
		tool.add_vertex(point)
