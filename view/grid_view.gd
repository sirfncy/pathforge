class_name GridView
extends Node3D
## Ritar rutnätet och det som står på det. Läser bara från SimWorld.

const TERRAIN_SHADER := preload("res://view/shaders/terrain.gdshader")
const MARGIN := 14  ## terräng utanför spelplanen, så att den inte svävar i tomma intet

## Prismans spets (lokal +Y) pekar mot +X, och den ligger platt på marken.
const ARROW_FLAT := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))

var _world: SimWorld
var _cell_nodes := {}  # Vector2i -> MeshInstance3D
var _fence_mesh: BoxMesh
var _log_mesh: CylinderMesh
var _post_mesh: CylinderMesh
var _tower_base_mesh: CylinderMesh
var _tower_top_mesh: CylinderMesh
var _range_ring: MeshInstance3D
var _build_kind: int = SimGrid.Cell.FENCE
var _build_tower: String = "gun"
var _gun_range: float
var _cannon_top_mesh: SphereMesh
var _cannon_base_mesh: CylinderMesh
var _build_dir: int = 0
var _ghost_arrow: MeshInstance3D
var _arrow_mesh: PrismMesh
var _belt_mesh: BoxMesh
var _miner_mesh: BoxMesh
var _miner_top_mesh: CylinderMesh
var _factory_mesh: BoxMesh
var _factory_top_mesh: BoxMesh
var _tower_empty_mat: StandardMaterial3D
var _tower_tops := {}  # Vector2i -> MeshInstance3D, för att visa tomt ammo
var _hover: MeshInstance3D
var _hover_mat: StandardMaterial3D
var _path_mm: MultiMeshInstance3D
var _path_version := -1
var _terrain_mat: ShaderMaterial
var _mask_img: Image
var _mask_tex: ImageTexture
var _building := false  ## har spelaren valt något att bygga? Styr rutnät och vägprickar.


func setup(world: SimWorld) -> void:
	_world = world
	var g := world.grid

	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(g.width + MARGIN * 2, g.height + MARGIN * 2)
	ground.mesh = plane
	ground.position = Vector3(g.width / 2.0, 0, g.height / 2.0)
	_mask_img = Image.create(g.width, g.height, false, Image.FORMAT_RGBA8)
	_mask_tex = ImageTexture.create_from_image(_mask_img)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain_mat.set_shader_parameter("mask", _mask_tex)
	_terrain_mat.set_shader_parameter("map_size", Vector2(g.width, g.height))
	ground.material_override = _terrain_mat
	add_child(ground)

	_fence_mesh = BoxMesh.new()
	_fence_mesh.size = Vector3(0.9, 0.5, 0.9)
	_fence_mesh.material = _mat(Color(0.45, 0.3, 0.17), 0.0)
	_post_mesh = CylinderMesh.new()
	_post_mesh.top_radius = 0.0
	_post_mesh.bottom_radius = 0.15
	_post_mesh.height = 0.28
	_post_mesh.material = _mat(Color(0.55, 0.38, 0.2), 0.0)
	_log_mesh = CylinderMesh.new()
	_log_mesh.top_radius = 0.13
	_log_mesh.bottom_radius = 0.15
	_log_mesh.height = 0.75
	_log_mesh.material = _mat(Color(0.45, 0.3, 0.17), 0.0)

	_tower_base_mesh = CylinderMesh.new()
	_tower_base_mesh.top_radius = 0.3
	_tower_base_mesh.bottom_radius = 0.42
	_tower_base_mesh.height = 0.7
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.58, 0.55, 0.5)
	bmat.roughness = 0.95
	_tower_base_mesh.material = bmat
	_tower_top_mesh = CylinderMesh.new()  # spetsigt tak i "lagfärg"
	_tower_top_mesh.top_radius = 0.0
	_tower_top_mesh.bottom_radius = 0.4
	_tower_top_mesh.height = 0.45
	_tower_top_mesh.material = _mat(Color(0.2, 0.35, 0.85), 0.25)
	_cannon_base_mesh = CylinderMesh.new()
	_cannon_base_mesh.top_radius = 0.38
	_cannon_base_mesh.bottom_radius = 0.46
	_cannon_base_mesh.height = 0.5
	_cannon_base_mesh.material = _mat(Color(0.5, 0.47, 0.42), 0.0)
	_cannon_top_mesh = SphereMesh.new()
	_cannon_top_mesh.radius = 0.28
	_cannon_top_mesh.height = 0.4
	_cannon_top_mesh.material = _mat(Color(0.18, 0.17, 0.17), 0.0)

	_tower_empty_mat = StandardMaterial3D.new()
	_tower_empty_mat.albedo_color = Color(0.25, 0.2, 0.2)

	# Pil som visar riktning på band, gruvor och fabriker. Pekar längs +X.
	_arrow_mesh = PrismMesh.new()
	_arrow_mesh.size = Vector3(0.35, 0.35, 0.04)
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(1.0, 0.92, 0.6)
	_arrow_mesh.material = amat

	_belt_mesh = BoxMesh.new()
	_belt_mesh.size = Vector3(0.96, 0.08, 0.7)
	_belt_mesh.material = _mat(Color(0.35, 0.24, 0.14), 0.0)

	_miner_mesh = BoxMesh.new()
	_miner_mesh.size = Vector3(0.85, 0.45, 0.85)
	_miner_mesh.material = _mat(Color(0.5, 0.36, 0.22), 0.0)
	_miner_top_mesh = CylinderMesh.new()
	_miner_top_mesh.top_radius = 0.18
	_miner_top_mesh.bottom_radius = 0.28
	_miner_top_mesh.height = 0.3
	_miner_top_mesh.material = _mat(Color(0.75, 0.55, 0.25), 0.3)

	_factory_mesh = BoxMesh.new()
	_factory_mesh.size = Vector3(0.92, 0.7, 0.92)
	_factory_mesh.material = _mat(Color(0.55, 0.3, 0.22), 0.0)
	_factory_top_mesh = BoxMesh.new()
	_factory_top_mesh.size = Vector3(0.5, 0.12, 0.5)
	_factory_top_mesh.material = _mat(Color(0.85, 0.55, 0.25), 0.6)

	_ghost_arrow = MeshInstance3D.new()
	_ghost_arrow.mesh = _arrow_mesh
	_ghost_arrow.visible = false
	add_child(_ghost_arrow)

	_add_ore_crystals()

	_range_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	var r := SimTowerTypes.TYPES.gun.range / float(SimWorld.UNIT)
	_gun_range = r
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
	_path_mm.visible = false
	add_child(_path_mm)


func _mat(color: Color, glow: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	return m


## Mineralnoder ritas som små kristaller. Positionerna är fasta per ruta (inte slump),
## så det ser likadant ut varje gång.
func _add_ore_crystals() -> void:
	var looks := {
		SimGrid.Ore.MINERAL: [Color(0.25, 0.85, 1.0), Color(0.05, 0.18, 0.25)],
		SimGrid.Ore.METAL: [Color(0.95, 0.55, 0.25), Color(0.22, 0.12, 0.06)],
	}
	var crystals := {}
	var grounds := {}
	for ore in looks:
		var crystal := PrismMesh.new()
		crystal.size = Vector3(0.16, 0.4, 0.16) if ore == SimGrid.Ore.MINERAL else Vector3(0.28, 0.22, 0.28)
		crystal.material = _mat(looks[ore][0], 0.6)
		crystals[ore] = crystal
		var ground := PlaneMesh.new()
		ground.size = Vector2(1.0, 1.0)
		var gmat := StandardMaterial3D.new()
		gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gmat.albedo_color = looks[ore][1]
		ground.material = gmat
		grounds[ore] = ground
	var g := _world.grid
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var ore := g.get_resource(c)
			if not crystals.has(ore):
				continue
			var crystal: Mesh = crystals[ore]
			for k in 3:
				var h := hash(Vector3i(x, y, k))
				var m := MeshInstance3D.new()
				m.mesh = crystal
				m.position = cell_to_world(c) + Vector3(((h & 255) / 255.0 - 0.5) * 0.6, 0.2, (((h >> 8) & 255) / 255.0 - 0.5) * 0.6)
				m.rotation = Vector3(0.0, (h >> 16 & 255) / 40.0, ((h >> 24 & 255) / 255.0 - 0.5) * 0.5)
				m.scale = Vector3.ONE * (0.7 + ((h >> 4) & 7) / 14.0)
				add_child(m)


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


func set_build_kind(kind: int, tower_type: String = "gun") -> void:
	_build_kind = kind
	_build_tower = tower_type
	_building = kind != SimGrid.Cell.EMPTY
	_path_mm.visible = _building
	_terrain_mat.set_shader_parameter("grid_alpha", 1.0 if _building else 0.0)


func set_build_dir(dir: int) -> void:
	_build_dir = dir


static func dir_yaw(dir: int) -> float:
	return -dir * PI / 2.0  # 0 = +X (öst), 1 = +Z (syd), ...


static func is_directional(kind: int) -> bool:
	return kind in [SimGrid.Cell.BELT, SimGrid.Cell.MINER, SimGrid.Cell.FACTORY]


func set_hover(c: Variant) -> void:
	if c == null or not _world.grid.in_bounds(c):
		_hover.visible = false
		_range_ring.visible = false
		_ghost_arrow.visible = false
		return
	_terrain_mat.set_shader_parameter("cursor", Vector2(c.x + 0.5, c.y + 0.5))
	_hover.visible = _building or _world.grid.get_cell(c) != SimGrid.Cell.EMPTY
	_hover.position = cell_to_world(c) + Vector3(0, 0.01, 0)
	var existing: SimBuilding = _world.buildings.get(c)
	var range_type := ""
	if existing is SimTower:
		range_type = existing.type
	elif _build_kind == SimGrid.Cell.TOWER and _world.grid.get_cell(c) == SimGrid.Cell.EMPTY:
		range_type = _build_tower
	_range_ring.visible = range_type != ""
	if range_type != "":
		_range_ring.scale = Vector3.ONE * (SimTowerTypes.TYPES[range_type].range / float(SimWorld.UNIT)) / _gun_range
	_range_ring.position = cell_to_world(c) + Vector3(0, 0.03, 0)
	var empty: bool = _world.grid.get_cell(c) == SimGrid.Cell.EMPTY
	_ghost_arrow.visible = empty and is_directional(_build_kind)
	_ghost_arrow.position = cell_to_world(c) + Vector3(0, 0.12, 0)
	_ghost_arrow.basis = Basis(Vector3.UP, dir_yaw(_build_dir)) * ARROW_FLAT
	var ok := not empty or (_world.can_build(c, _build_kind) and _world.can_afford(_build_kind, _build_tower))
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
			var b: SimBuilding = _world.buildings.get(c)
			# Nyckel: byggnadens id (nytt id = ny byggnad, även om typen är samma).
			# Fabriker byggs om när receptet byts, så att färgen följer med.
			var key: String = str(b.id) if b != null else ("fence" if cell == SimGrid.Cell.FENCE else "")
			if b is SimFactory:
				key += ":" + b.recipe
			var node: Node3D = _cell_nodes.get(c)
			if node != null and node.get_meta("key") != key:
				node.queue_free()
				_cell_nodes.erase(c)
				_tower_tops.erase(c)
				node = null
			if node == null and cell != SimGrid.Cell.EMPTY:
				node = _make_building(cell, c, b)
				node.set_meta("key", key)
				node.position = cell_to_world(c)
				if b != null:
					node.rotation.y = dir_yaw(b.dir)
				add_child(node)
				_cell_nodes[c] = node


## Uppdateras varje bildruta: saker som ändras utan att byggnaden byts ut.
func draw() -> void:
	for c in _tower_tops:
		var t: SimTower = _world.buildings.get(c)
		var top: MeshInstance3D = _tower_tops[c]
		var empty := t != null and t.ammo <= 0 and not _world.infinite_ammo
		top.material_override = _tower_empty_mat if empty else null


func _make_building(kind: int, c: Vector2i, b: SimBuilding) -> Node3D:
	match kind:
		SimGrid.Cell.FENCE:
			return _make_fence()
		SimGrid.Cell.TOWER:
			var t := _make_tower(b.type if b is SimTower else "gun")
			_tower_tops[c] = t.get_child(1)
			return t
		SimGrid.Cell.BELT:
			return _make_simple([[_belt_mesh, 0.04]], 0.1)
		SimGrid.Cell.MINER:
			return _make_simple([[_miner_mesh, 0.225], [_miner_top_mesh, 0.6]], 0.47)
		SimGrid.Cell.FACTORY:
			var f := _make_simple([[_factory_mesh, 0.35], [_factory_top_mesh, 0.76]], 0.72)
			if b is SimFactory and b.recipe == "shell":
				(f.get_child(1) as MeshInstance3D).material_override = _mat(Color(0.9, 0.25, 0.15), 0.8)
			return f
	return Node3D.new()


## Bygger en nod av [mesh, höjd]-par plus en riktningspil på höjden arrow_y.
func _make_simple(parts: Array, arrow_y: float) -> Node3D:
	var root := Node3D.new()
	for p in parts:
		var m := MeshInstance3D.new()
		m.mesh = p[0]
		m.position.y = p[1]
		root.add_child(m)
	var arrow := MeshInstance3D.new()
	arrow.mesh = _arrow_mesh
	arrow.position = Vector3(0.1 if arrow_y < 0.2 else 0.0, arrow_y, 0)
	arrow.basis = ARROW_FLAT
	root.add_child(arrow)
	return root


## Palissad av tre spetsade stockar.
func _make_fence() -> Node3D:
	var root := Node3D.new()
	for i in 3:
		var x := (i - 1) * 0.31
		var log := MeshInstance3D.new()
		log.mesh = _log_mesh
		log.position = Vector3(x, 0.375, 0)
		root.add_child(log)
		var tip := MeshInstance3D.new()
		tip.mesh = _post_mesh
		tip.position = Vector3(x, 0.89, 0)
		root.add_child(tip)
	return root


func _make_tower(type: String) -> Node3D:
	var cannon := type == "cannon"
	var root := Node3D.new()
	var base := MeshInstance3D.new()
	base.mesh = _cannon_base_mesh if cannon else _tower_base_mesh
	base.position.y = 0.25 if cannon else 0.35
	root.add_child(base)
	var top := MeshInstance3D.new()
	top.mesh = _cannon_top_mesh if cannon else _tower_top_mesh
	top.position.y = 0.65 if cannon else 0.92
	root.add_child(top)
	return root


func _rebuild_path() -> void:
	var path := _world.flow.path_from(_world.spawn_cell)
	_update_mask(path)
	var mm := _path_mm.multimesh
	mm.instance_count = path.size()
	for i in path.size():
		mm.set_instance_transform(i, Transform3D(Basis(), cell_to_world(path[i]) + Vector3(0, 0.02, 0)))


## Terrängmasken: väg i röd kanal, mineral i grön, metall i blå.
func _update_mask(path: Array[Vector2i]) -> void:
	var g := _world.grid
	_mask_img.fill(Color(0, 0, 0, 1))
	for y in g.height:
		for x in g.width:
			var ore := g.get_resource(Vector2i(x, y))
			if ore == SimGrid.Ore.MINERAL:
				_mask_img.set_pixel(x, y, Color(0, 1, 0, 1))
			elif ore == SimGrid.Ore.METAL:
				_mask_img.set_pixel(x, y, Color(0, 0, 1, 1))
	for c in path:
		var px := _mask_img.get_pixelv(c)
		px.r = 1.0
		_mask_img.set_pixelv(c, px)
	_mask_tex.update(_mask_img)
