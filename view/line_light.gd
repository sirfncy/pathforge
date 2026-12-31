class_name LineLight
extends Node3D
## The light on a line of belts: a soft ribbon on their surface that runs with the goods, and corners round
## the buildings that the line runs between. One mesh, built anew only when the line changes.

const OVER := 0.003  ## above the belt's surface, under the goods

var _ribbon := MeshInstance3D.new()
var _material := ShaderMaterial.new()
var _corners: Array[Node3D] = []
var _key := []


func _init() -> void:
	_material.shader = preload("res://view/shaders/line_light.gdshader")
	_ribbon.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ribbon)


## key: what the line depends on; find gives {"ways": [...], "ends": [...]} and is asked only when it changes.
func show_line(world: SimWorld, key: Array, find: Callable) -> void:
	if key == _key:
		return
	_key = key
	for c in _corners:
		c.queue_free()
	_corners.clear()
	_ribbon.mesh = null
	if key.is_empty():
		return
	var line: Dictionary = find.call()
	_ribbon.mesh = _mesh_of(world, line.ways)
	for b: SimBuilding in line.ends:
		_corners.append(_around(b))


func _mesh_of(world: SimWorld, ways: Array) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var some := false
	for b: SimBuilding in ways:
		if not b is SimBelt or b.construction > 0:
			continue
		some = true
		var shape := BeltShapes.shape_of(world, b)
		var n := BeltShapes.SAMPLES if shape in [BeltShapes.CURVE_A, BeltShapes.CURVE_B] else 1
		var high := BeltShapes.SURFACE_Y + OVER + (BeltShapes.BRIDGE_Y if b.elevated else 0.0)
		var place := Transform3D(Basis(Vector3.UP, GridView.dir_yaw(b.dir)), GridView.cell_to_world(b.cell))
		for i in n:
			var t0 := i / float(n)
			var t1 := (i + 1) / float(n)
			for c: Array in [[t0, -1.0], [t1, 1.0], [t0, 1.0], [t0, -1.0], [t1, -1.0], [t1, 1.0]]:
				st.set_uv(Vector2(0.5 + c[1] * 0.5, c[0]))
				st.add_vertex(place * BeltShapes.beside(shape, c[0], c[1] * BeltShapes.HALF_WIDTH, high))
	if not some:
		return null
	st.set_material(_material)
	return st.commit()


func _around(b: SimBuilding) -> Node3D:
	var lo := b.cell
	var hi := b.cell
	for f in b.footprint():
		lo = lo.min(f)
		hi = hi.max(f)
	var half := Vector2(hi - lo + Vector2i.ONE) * 0.5
	var ring := Node3D.new()
	ring.position = Vector3((lo.x + hi.x + 1) / 2.0, 0.03, (lo.y + hi.y + 1) / 2.0)
	for i in 4:
		var corner: Node3D = Buildings.corner()
		corner.rotation.y = -i * PI / 2.0
		corner.position = Vector3(half.x * [-1, 1, 1, -1][i], 0, half.y * [-1, -1, 1, 1][i])
		ring.add_child(corner)
	add_child(ring)
	return ring
