class_name GridView
extends Node3D
## Ritar rutnätet och det som står på det. Läser bara från SimWorld.

const GROUND_SHADER := """
shader_type spatial;
render_mode unshaded;
uniform vec3 base_color : source_color = vec3(0.035, 0.04, 0.06);
uniform vec3 line_color : source_color = vec3(0.12, 0.22, 0.35);
varying vec3 world_pos;
void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 g = abs(fract(world_pos.xz + 0.5) - 0.5) / fwidth(world_pos.xz);
	float line = 1.0 - min(min(g.x, g.y), 1.0);
	ALBEDO = mix(base_color, line_color, line);
}
"""

var _world: SimWorld
var _cell_nodes := {}  # Vector2i -> MeshInstance3D
var _fence_mesh: BoxMesh
var _tower_base_mesh: CylinderMesh
var _tower_top_mesh: SphereMesh
var _range_ring: MeshInstance3D
var _build_kind: int = SimGrid.Cell.FENCE
var _hover: MeshInstance3D
var _hover_mat: StandardMaterial3D
var _path_mm: MultiMeshInstance3D
var _path_version := -1


func setup(world: SimWorld) -> void:
	_world = world
	var g := world.grid

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(g.width, g.height)
	ground.mesh = plane
	ground.position = Vector3(g.width / 2.0, 0, g.height / 2.0)
	var mat := ShaderMaterial.new()
	var sh := Shader.new()
	sh.code = GROUND_SHADER
	mat.shader = sh
	ground.material_override = mat
	add_child(ground)

	_fence_mesh = BoxMesh.new()
	_fence_mesh.size = Vector3(0.9, 0.5, 0.9)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.15, 0.5, 0.9)
	fmat.emission_enabled = true
	fmat.emission = Color(0.2, 0.6, 1.0)
	fmat.emission_energy_multiplier = 1.6
	_fence_mesh.material = fmat

	_tower_base_mesh = CylinderMesh.new()
	_tower_base_mesh.top_radius = 0.3
	_tower_base_mesh.bottom_radius = 0.42
	_tower_base_mesh.height = 0.7
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.45, 0.5, 0.62)
	bmat.metallic = 0.6
	bmat.roughness = 0.4
	_tower_base_mesh.material = bmat
	_tower_top_mesh = SphereMesh.new()
	_tower_top_mesh.radius = 0.2
	_tower_top_mesh.height = 0.4
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(1.0, 0.6, 0.2)
	tmat.emission_enabled = true
	tmat.emission = Color(1.0, 0.55, 0.15)
	tmat.emission_energy_multiplier = 3.0
	_tower_top_mesh.material = tmat

	_range_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	var r := SimTower.new(0, Vector2i.ZERO).range_units / float(SimWorld.UNIT)
	ring.inner_radius = r - 0.04
	ring.outer_radius = r + 0.04
	ring.rings = 64
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = Color(1.0, 0.6, 0.2) * 1.5
	ring.material = rmat
	_range_ring.mesh = ring
	_range_ring.visible = false
	add_child(_range_ring)

	_hover = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(0.96, 0.96)
	_hover_mat = StandardMaterial3D.new()
	_hover_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_hover_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	quad.material = _hover_mat
	_hover.mesh = quad
	_hover.visible = false
	add_child(_hover)

	_add_marker(world.spawn_cell, Color(1.0, 0.3, 0.2))
	_add_marker(world.exit_cell, Color(0.3, 1.0, 0.5))

	# Vägen monstren tar, som små lysande prickar.
	var dot := PlaneMesh.new()
	dot.size = Vector2(0.18, 0.18)
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.75, 0.3) * 1.8
	dot.material = dmat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = dot
	_path_mm = MultiMeshInstance3D.new()
	_path_mm.multimesh = mm
	add_child(_path_mm)


func _add_marker(c: Vector2i, color: Color) -> void:
	var m := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.32
	ring.outer_radius = 0.45
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color * 2.5
	ring.material = mat
	m.mesh = ring
	m.position = cell_to_world(c) + Vector3(0, 0.05, 0)
	add_child(m)


static func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, 0.0, c.y + 0.5)


static func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


func set_build_kind(kind: int) -> void:
	_build_kind = kind


func set_hover(c: Variant) -> void:
	if c == null or not _world.grid.in_bounds(c):
		_hover.visible = false
		_range_ring.visible = false
		return
	_hover.visible = true
	_hover.position = cell_to_world(c) + Vector3(0, 0.01, 0)
	var show_range: bool = _build_kind == SimGrid.Cell.TOWER or _world.grid.get_cell(c) == SimGrid.Cell.TOWER
	_range_ring.visible = show_range
	_range_ring.position = cell_to_world(c) + Vector3(0, 0.03, 0)
	var ok := _world.grid.get_cell(c) != SimGrid.Cell.EMPTY or _world.can_build(c)
	_hover_mat.albedo_color = Color(1.0, 0.85, 0.3, 0.35) if ok else Color(1.0, 0.1, 0.1, 0.45)


## Synka visningen mot simuleringens tillstånd. Anropas efter ticks.
func sync() -> void:
	var g := _world.grid
	if _path_version != _world.path_version:
		_path_version = _world.path_version
		_rebuild_path()
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var cell := g.get_cell(c)
			var node: Node3D = _cell_nodes.get(c)
			if node != null and node.get_meta("kind") != cell:
				node.queue_free()
				_cell_nodes.erase(c)
				node = null
			if node == null and cell != SimGrid.Cell.EMPTY:
				node = _make_fence() if cell == SimGrid.Cell.FENCE else _make_tower()
				node.set_meta("kind", cell)
				node.position = cell_to_world(c)
				add_child(node)
				_cell_nodes[c] = node


func _make_fence() -> Node3D:
	var node := MeshInstance3D.new()
	node.mesh = _fence_mesh
	var root := Node3D.new()
	node.position.y = 0.25
	root.add_child(node)
	return root


func _make_tower() -> Node3D:
	var root := Node3D.new()
	var base := MeshInstance3D.new()
	base.mesh = _tower_base_mesh
	base.position.y = 0.35
	root.add_child(base)
	var top := MeshInstance3D.new()
	top.mesh = _tower_top_mesh
	top.position.y = 0.85
	root.add_child(top)
	return root


func _rebuild_path() -> void:
	var path := _world.flow.path_from(_world.spawn_cell)
	var mm := _path_mm.multimesh
	mm.instance_count = path.size()
	for i in path.size():
		mm.set_instance_transform(i, Transform3D(Basis(), cell_to_world(path[i]) + Vector3(0, 0.02, 0)))
