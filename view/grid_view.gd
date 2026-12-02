class_name GridView
extends Node3D
## Draws the grid and what stands on it. Only reads from SimWorld.

const TERRAIN_SHADER := preload("res://view/shaders/terrain.gdshader")
const MARGIN := 14  ## terrain outside the playfield, so it doesn't float in empty space

## The prism's tip (local +Y) points toward +X, and it lies flat on the ground.
const ARROW_FLAT := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
## Forward direction of the weapon models relative to +Z (adjust if they point the wrong way).
const WEAPON_YAW_OFFSET := 0.0

var _world: SimWorld
var _cell_nodes := {}  # Vector2i -> MeshInstance3D
var _fence_mesh: BoxMesh
var _log_mesh: CylinderMesh
var _post_mesh: CylinderMesh
var _tower_base_mesh: CylinderMesh
var _tower_top_mesh: CylinderMesh
var _range_ring: MeshInstance3D
var _min_ring: MeshInstance3D
var _build_kind: int = SimGrid.Cell.FENCE
var _build_tower: String = "arrow"
var _gun_range: float
var demolish_mode := false   ## set by main: the building under the mouse turns red
var _red_node: Node3D        ## building currently tinted red for demolishing
var _red_mat: ShaderMaterial
var _hole_mat: StandardMaterial3D
var _cannon_top_mesh: SphereMesh
var _cannon_base_mesh: CylinderMesh
var _build_dir: int = 0
var _ghost_arrow: MeshInstance3D
var _arrow_mesh: PrismMesh
var _belt_mesh: BoxMesh
var _rail_mesh: BoxMesh
var _belt_meshes := {}  ## BeltShapes shape -> ArrayMesh
var _water: MeshInstance3D
var _drill_mesh: CylinderMesh
var _gear_mesh: TorusMesh
var _chimney_mesh: CylinderMesh
var _furnace_mesh: QuadMesh
var _furnace_mats := {}
var _smoke_mesh: SphereMesh
var _smoke_process: ParticleProcessMaterial
var _spinners: Array[Node3D] = []
var _miner_mesh: BoxMesh
var _miner_top_mesh: CylinderMesh
var _factory_mesh: BoxMesh
var _factory_top_mesh: BoxMesh
var _tower_empty_mat: StandardMaterial3D
var _tower_tops := {}  # Vector2i -> the weapon's Node3D, for aiming and empty ammo
var _ore_nodes := {}  # Vector2i -> Node3D, hidden when a mine stands on the node
var _decor := {}      # Vector2i -> Node3D, small props hidden when the cell is built on
var _hover: MeshInstance3D
var _hover_mat: StandardMaterial3D
var _path_mm: MultiMeshInstance3D
var _path_version := -1
var _terrain_mat: ShaderMaterial
var _mask_img: Image
var _mask_tex: ImageTexture
var _terrain_img: Image          ## natural terrain: r = rock, g = water
var _terrain_tex: ImageTexture
var _building := false  ## has the player chosen something to build? Controls the grid and path dots.
var _ghost: Node3D        ## semi-transparent model of what is about to be built
var _ghost_key := ""
var _ghost_bad_mat: StandardMaterial3D
var _selection: Node3D    ## ring around the selected building
var _selected: Variant = null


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
	_terrain_img = Image.create(g.width, g.height, false, Image.FORMAT_RGBA8)
	_terrain_tex = ImageTexture.create_from_image(_terrain_img)
	_terrain_mat = ShaderMaterial.new()
	_terrain_mat.shader = TERRAIN_SHADER
	_terrain_mat.set_shader_parameter("mask", _mask_tex)
	_terrain_mat.set_shader_parameter("terrain_mask", _terrain_tex)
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
	_tower_top_mesh = CylinderMesh.new()  # pointed roof in "team color"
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

	_tower_empty_mat = StandardMaterial3D.new()  # overlay on the weapon when ammo runs out
	_tower_empty_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tower_empty_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tower_empty_mat.albedo_color = Color(0.32, 0.32, 0.34, 0.7)  # greyed out: no ammo

	# Arrow showing the direction of belts, mines and factories. Points along +X.
	_arrow_mesh = PrismMesh.new()
	_arrow_mesh.size = Vector3(0.26, 0.26, 0.03)
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.albedo_color = Color(0.95, 0.8, 0.45)
	_arrow_mesh.material = amat

	_belt_mesh = BoxMesh.new()
	_belt_mesh.size = Vector3(0.98, 0.08, 0.7)
	_add_water(g)

	var surface := ShaderMaterial.new()
	surface.shader = preload("res://view/shaders/belt.gdshader")
	surface.set_shader_parameter("speed", SimBelt.SPEED * SimWorld.TICK_RATE / float(SimWorld.UNIT))
	var base := _mat(Color(0.05, 0.05, 0.05), 0.0)
	base.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rail := _mat(Color(0.32, 0.3, 0.28), 0.0)
	rail.metallic = 0.6
	rail.roughness = 0.45
	rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	for shape in [BeltShapes.STRAIGHT, BeltShapes.CURVE_A, BeltShapes.CURVE_B, BeltShapes.RAMP_UP, BeltShapes.RAMP_DOWN]:
		_belt_meshes[shape] = BeltShapes.build_mesh(shape, surface, base, rail)
	# Tier-1 belts: all wood – planks on the belt, a dark timber bed and light wooden rails.
	var wood_surface := surface.duplicate() as ShaderMaterial
	wood_surface.set_shader_parameter("wood", true)
	var wood_base := _mat(Color(0.25, 0.16, 0.09), 0.0)
	wood_base.cull_mode = BaseMaterial3D.CULL_DISABLED
	var wood_rail := _mat(Color(0.55, 0.36, 0.2), 0.0)
	wood_rail.roughness = 0.9
	wood_rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	for shape in [BeltShapes.STRAIGHT, BeltShapes.CURVE_A, BeltShapes.CURVE_B, BeltShapes.RAMP_UP, BeltShapes.RAMP_DOWN]:
		_wood_belt_meshes[shape] = BeltShapes.build_mesh(shape, wood_surface, wood_base, wood_rail)
	# Mk2: the same wooden planks as Mk1, in a frame of grey stone.
	var stone_base := _mat(Color(0.34, 0.33, 0.32), 0.0)
	stone_base.cull_mode = BaseMaterial3D.CULL_DISABLED
	var stone_rail := _mat(Color(0.62, 0.6, 0.57), 0.0)
	stone_rail.roughness = 0.95
	stone_rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dark_wood := wood_surface.duplicate() as ShaderMaterial  # Mk2: darker, oiled planks
	dark_wood.set_shader_parameter("plank", Color(0.36, 0.22, 0.12))
	dark_wood.set_shader_parameter("alt_plank", Color(0.36, 0.22, 0.12))
	for shape in [BeltShapes.STRAIGHT, BeltShapes.CURVE_A, BeltShapes.CURVE_B, BeltShapes.RAMP_UP, BeltShapes.RAMP_DOWN]:
		_stone_belt_meshes[shape] = BeltShapes.build_mesh(shape, dark_wood, stone_base, stone_rail)
	# Belts the monsters' path runs over: dusty rails in the path's dirt colour, so the
	# gravel strip on top does not show dark rail arcs through it (curves especially).
	var dust_rail := _mat(Color(0.5, 0.43, 0.34), 0.0)
	dust_rail.roughness = 1.0
	dust_rail.cull_mode = BaseMaterial3D.CULL_DISABLED
	var dust_base := _mat(Color(0.36, 0.31, 0.25), 0.0)
	dust_base.cull_mode = BaseMaterial3D.CULL_DISABLED
	# The belt itself is dirt-coloured too: dark belt showing at the edges of the gravel strip
	# (worst in curves) looked like black seams.
	var dust_surface := _mat(Color(0.47, 0.4, 0.31), 0.0)
	dust_surface.roughness = 1.0
	dust_surface.cull_mode = BaseMaterial3D.CULL_DISABLED
	for shape in [BeltShapes.STRAIGHT, BeltShapes.CURVE_A, BeltShapes.CURVE_B]:
		_dusty_belt_meshes[shape] = BeltShapes.build_mesh(shape, dust_surface, dust_base, dust_rail)

	_rail_mesh = BoxMesh.new()
	_rail_mesh.size = Vector3(1.0, 0.1, 0.08)
	_rail_mesh.material = _mat(Color(0.5, 0.35, 0.18), 0.0)
	_belt_mesh.material = _mat(Color(0.2, 0.15, 0.11), 0.0)

	_miner_mesh = BoxMesh.new()
	_miner_mesh.size = Vector3(0.85, 0.45, 0.85)
	_miner_mesh.material = _mat(Color(0.5, 0.36, 0.22), 0.0)
	_miner_top_mesh = CylinderMesh.new()
	_miner_top_mesh.top_radius = 0.18
	_miner_top_mesh.bottom_radius = 0.28
	_miner_top_mesh.height = 0.3
	_miner_top_mesh.material = _mat(Color(0.75, 0.55, 0.25), 0.3)

	_drill_mesh = CylinderMesh.new()
	_drill_mesh.top_radius = 0.16
	_drill_mesh.bottom_radius = 0.02
	_drill_mesh.height = 0.45
	_drill_mesh.radial_segments = 6
	var steel := _mat(Color(0.55, 0.57, 0.6), 0.0)
	steel.metallic = 0.7
	steel.roughness = 0.4
	_drill_mesh.material = steel
	_gear_mesh = TorusMesh.new()
	_gear_mesh.inner_radius = 0.12
	_gear_mesh.outer_radius = 0.2
	_gear_mesh.ring_segments = 8
	_gear_mesh.rings = 8
	_gear_mesh.material = _mat(Color(0.75, 0.55, 0.25), 0.0)
	_chimney_mesh = CylinderMesh.new()
	_chimney_mesh.top_radius = 0.09
	_chimney_mesh.bottom_radius = 0.12
	_chimney_mesh.height = 0.6
	_chimney_mesh.material = _mat(Color(0.25, 0.22, 0.2), 0.0)
	_furnace_mesh = QuadMesh.new()
	_furnace_mesh.size = Vector2(0.3, 0.22)
	_furnace_mats = {"arrows": _mat(Color(1.0, 0.6, 0.2), 3.0), "boulders": _mat(Color(0.6, 0.75, 1.0), 3.0),
		"item_works": _mat(Color(0.85, 0.55, 1.0), 3.0),
		"": _mat(Color(0.12, 0.1, 0.09), 0.0)}  # no recipe yet: a cold furnace
	_smoke_mesh = SphereMesh.new()
	_smoke_mesh.radius = 0.1
	_smoke_mesh.height = 0.2
	_smoke_mesh.radial_segments = 6
	_smoke_mesh.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.vertex_color_use_as_albedo = true
	_smoke_mesh.material = smat
	_smoke_process = ParticleProcessMaterial.new()
	_smoke_process.direction = Vector3.UP
	_smoke_process.spread = 12.0
	_smoke_process.initial_velocity_min = 0.25
	_smoke_process.initial_velocity_max = 0.4
	_smoke_process.gravity = Vector3(0.08, 0.05, 0.04)
	_smoke_process.scale_min = 0.8
	_smoke_process.scale_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.6))
	grow.add_point(Vector2(1, 2.4))
	var grow_tex := CurveTexture.new()
	grow_tex.curve = grow
	_smoke_process.scale_curve = grow_tex
	var fade := Gradient.new()
	fade.set_color(0, Color(0.6, 0.6, 0.6, 0.55))
	fade.set_color(1, Color(0.7, 0.7, 0.7, 0.0))
	var fade_tex := GradientTexture1D.new()
	fade_tex.gradient = fade
	_smoke_process.color_ramp = fade_tex

	_factory_mesh = BoxMesh.new()
	_factory_mesh.size = Vector3(0.92, 0.7, 0.92)
	_factory_mesh.material = _mat(Color(0.55, 0.3, 0.22), 0.0)
	_factory_top_mesh = BoxMesh.new()
	_factory_top_mesh.size = Vector3(0.5, 0.12, 0.5)
	_factory_top_mesh.material = _mat(Color(0.85, 0.55, 0.25), 0.6)

	_ghost_arrow = MeshInstance3D.new()
	_ghost_arrow.mesh = _arrow_mesh
	_ghost_arrow.material_override = _mat(Color(1.0, 0.82, 0.3), 2.2)
	_ghost_arrow.visible = false
	add_child(_ghost_arrow)

	_add_ore_crystals()
	_add_scenery()

	_ghost_bad_mat = StandardMaterial3D.new()
	_ghost_bad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_bad_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_bad_mat.albedo_color = Color(1.0, 0.1, 0.05, 0.55)
	_selection = Models.make("td/selection-a")
	Models.tint(_selection, Color(1.0, 0.85, 0.35), 1.2)
	_selection.visible = false
	add_child(_selection)

	_range_ring = MeshInstance3D.new()
	var ring := TorusMesh.new()
	var r := SimTowerTypes.TYPES.arrow.range / float(SimWorld.UNIT)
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
	# The blind spot of siege towers (Trebuchet, Bombard): a red inner ring.
	_min_ring = MeshInstance3D.new()
	var mring := ring.duplicate() as TorusMesh
	var mmat := rmat.duplicate() as StandardMaterial3D
	mmat.albedo_color = Color(1.0, 0.2, 0.15) * 1.6
	mring.material = mmat
	_min_ring.mesh = mring
	_min_ring.visible = false
	add_child(_min_ring)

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

	# The path the monsters take, shown while building: a faint line of arrows toward the exit.
	var dot := _arrow_mesh.duplicate() as Mesh
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.albedo_color = Color(1.0, 0.25, 0.2, 0.55)
	dmat.no_depth_test = true
	(dot as PrimitiveMesh).material = dmat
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


## The nodes. Mineral: grey-blue rock lump with glowing cyan crystal shards.
## Metal: dark rock formation with glowing copper ore. The per-cell variation comes from a
## hash, not randomness, so the map looks the same every time.
func _add_ore_crystals() -> void:
	var g := _world.grid
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var ore := g.get_resource(c)
			if ore == SimGrid.Ore.NONE:
				continue
			var h := hash(Vector3i(x, y, 7))
			var n: Node3D
			match ore:
				SimGrid.Ore.WOOD: n = _wood_node(h)
				SimGrid.Ore.STONE: n = _stone_node(h)
				SimGrid.Ore.AETHER: n = _mineral_node(h, AETHER_SHARD)
				SimGrid.Ore.IRON: n = _iron_node(h)
				_: n = _mineral_node(h)
			n.position = cell_to_world(c)
			n.rotation.y = (h >> 4 & 255) / 40.0
			_ore_nodes[c] = n
			add_child(n)


## Preview models for the UI icons.
func mineral_preview() -> Node3D:
	return _mineral_node(7)


func stone_preview() -> Node3D:
	return _stone_node(4)


const AETHER_SHARD := Color(1.0, 0.4, 0.9)


func _mineral_node(h: int, shard_color := Color(0.3, 0.8, 0.95)) -> Node3D:
	var root := Node3D.new()
	var base := Models.make("castle/rocks-large" if h & 1 else "castle/rocks-small")
	Models.tint(base, Color(0.45, 0.47, 0.52))
	base.scale = Vector3.ONE * (0.75 if h & 1 else 0.95)
	root.add_child(base)
	# 3–5 crystal shards sticking up, tilted in different directions.
	var count := 3 + (h >> 8) % 3
	for i in count:
		var k := hash(Vector2i(h, i))
		var shard := Models.make("td/detail-crystal")
		Models.tint(shard, shard_color, 0.35)
		var ang := i * TAU / count + (k & 63) / 40.0
		var r := 0.12 + ((k >> 6) & 15) / 80.0
		shard.position = Vector3(cos(ang) * r, 0.12 + ((k >> 10) & 7) / 60.0, sin(ang) * r)
		shard.rotation = Vector3(((k >> 13) & 31) / 60.0 - 0.25, ang, ((k >> 18) & 31) / 60.0 - 0.25)
		shard.scale = Vector3.ONE * (0.75 + ((k >> 23) & 15) / 30.0)
		root.add_child(shard)
	return root


## Wood node: a small copse of dark pines with a stump and cut logs.
func _wood_node(h: int) -> Node3D:
	var root := Node3D.new()
	var trees := ["nature/tree_pineRoundA", "nature/tree_pineRoundC", "nature/tree_pineDefaultA", "nature/tree_pineTallA_detailed"]
	for i in 2:
		var k := hash(Vector2i(h, i + 3))
		var t := Models.make(trees[k % trees.size()])
		var shade := 0.75 + ((k >> 4) & 3) * 0.06
		Models.tint(t, Color(0.24 * shade, 0.46 * shade, 0.2 * shade), 0.0, true)  # deep green pines
		var ang := i * PI + (k & 63) / 40.0
		t.position = Vector3(cos(ang) * 0.22, 0, sin(ang) * 0.22)
		t.scale = Vector3.ONE * (0.75 + ((k >> 8) & 7) / 25.0)
		t.rotation.y = ((k >> 12) & 255) / 40.0
		root.add_child(t)
	var extra := Models.make("nature/log_stack" if h & 2 else "nature/stump_old")
	Models.tint(extra, Color(0.7, 0.62, 0.55))
	extra.position = Vector3(0.18, 0, -0.2)
	extra.scale = Vector3.ONE * 0.9
	root.add_child(extra)
	return root


## Iron node: grey boulders with rusty ore bulging out of them and lumps lying around.
func _iron_node(h: int) -> Node3D:
	var root := Node3D.new()
	var rock := Models.make("castle/rocks-large" if h & 1 else "castle/rocks-small")
	Models.tint(rock, Color(0.62, 0.58, 0.56))  # grey iron-stone
	rock.scale = Vector3.ONE * (0.75 if h & 1 else 1.0)
	root.add_child(rock)
	var rust := _mat(Color(0.46, 0.27, 0.19), 0.0)  # a muted rust red-brown
	rust.roughness = 0.8
	for i in 6:  # rusty lumps of ore around the boulders
		var k := hash(Vector2i(h, i + 11))
		var a := TAU * i / 6.0 + (k & 31) / 20.0
		var lump := MeshInstance3D.new()
		var lm := SphereMesh.new()
		lm.radius = 0.06 + (k >> 5 & 3) * 0.015
		lm.height = lm.radius * 1.4
		lm.radial_segments = 5
		lm.rings = 3
		lump.mesh = lm
		lump.material_override = rust
		lump.position = Vector3(cos(a) * 0.38, 0.04, sin(a) * 0.38)
		lump.rotation = Vector3(k & 7, (k >> 3) & 7, 0)
		root.add_child(lump)
	for i in 5:  # rusty ore bulging out of the boulders themselves
		var k := hash(Vector2i(h, i + 41))
		var a := TAU * i / 5.0 + 0.6
		var knob := MeshInstance3D.new()
		var km := SphereMesh.new()
		km.radius = 0.07
		km.height = 0.08
		km.radial_segments = 6
		km.rings = 2
		knob.mesh = km
		knob.material_override = rust
		knob.position = Vector3(cos(a) * 0.2, 0.3 + (k & 3) * 0.04, sin(a) * 0.2)
		root.add_child(knob)
	return root


## Stone node: grey boulders.
func _stone_node(h: int) -> Node3D:
	var root := Node3D.new()
	var rock := Models.make("castle/rocks-large" if h & 1 else "castle/rocks-small")
	Models.tint(rock, Color(0.76, 0.75, 0.72))  # light, like the stone it gives
	rock.scale = Vector3.ONE * (0.8 if h & 1 else 1.05)
	root.add_child(rock)
	var chunk := Models.make("nature/stone_largeA")
	Models.tint(chunk, Color(0.55, 0.55, 0.53))
	chunk.position = Vector3(-0.15, 0, 0.18)
	chunk.scale = Vector3.ONE * 0.55
	root.add_child(chunk)
	return root


## Forest and rocks around the map, and small details (grass, flowers) on empty cells inside the map.
func _add_scenery() -> void:
	var g := _world.grid
	var trees := ["nature/tree_oak", "nature/tree_oak_dark", "nature/tree_detailed", "nature/tree_default",
		"nature/tree_default_dark", "nature/tree_fat", "nature/tree_pineRoundA", "nature/tree_pineRoundC",
		"nature/tree_pineTallA_detailed", "nature/tree_pineTallB_detailed", "nature/tree_detailed_dark"]
	var rocks := ["nature/rock_tallA", "nature/rock_tallC", "nature/stone_tallB", "nature/rock_largeA",
		"nature/stump_old", "nature/log_stack", "nature/plant_bushDetailed"]
	var small := ["nature/grass_large", "nature/plant_bush", "nature/plant_bushSmall", "nature/rock_smallA",
		"nature/grass_large", "nature/mushroom_redGroup"]
	# Everything outside the map (and the terrain rocks) never changes: draw it batched.
	var batch := StaticBatch.new()
	for y in g.height:
		for x in g.width:
			var rc := Vector2i(x, y)
			if g.get_cell(rc) == SimGrid.Cell.ROCK:
				_batch_rock(batch, rc)
	for y in range(-MARGIN, g.height + MARGIN):
		for x in range(-MARGIN, g.width + MARGIN):
			var c := Vector2i(x, y)
			var h := hash(Vector3i(x, y, 3))
			var jitter := Vector3(((h & 255) / 255.0 - 0.5) * 0.7, 0, (((h >> 8) & 255) / 255.0 - 0.5) * 0.7)
			if g.in_bounds(c):
				# Inside the map: sparse small props, hidden when something is built on the cell.
				if g.get_resource(c) != SimGrid.Ore.NONE or (h >> 16) % 100 > 4:
					continue
				var d := Models.make(small[(h >> 20) % small.size()])
				Models.tint(d, Color(0.3, 0.5, 0.2), 0.0, true)  # fresh green plants, natural stems
				d.position = cell_to_world(c) + jitter
				d.rotation.y = (h >> 4 & 255) / 40.0
				d.scale = Vector3.ONE * 1.2
				add_child(d)
				_decor[c] = d
				continue
			# No trees where a stream leaves the map.
			var edge := Vector2i(clampi(x, 0, g.width - 1), clampi(y, 0, g.height - 1))
			if g.get_cell(edge) == SimGrid.Cell.WATER:
				continue
			# Outside: denser further out, with a clearing nearest the edge.
			var dist := maxi(maxi(-x, x - g.width + 1), maxi(-y, y - g.height + 1))
			if dist > MARGIN - 5:
				continue  # past here the edge fade is fully black: nothing would show but stray tops
			var chance := clampi((dist - 1) * 22, 0, 85)
			if (h >> 16) % 100 >= chance:
				if (h >> 24) % 100 < 18:
					batch.add(small[(h >> 20) % small.size()], _xform(cell_to_world(c) + jitter, 0.0, 1.4),
						Color(0.45, 0.6, 0.35) * clampf(snappedf(1.0 - (dist - 2) / 7.0, 0.25), 0.1, 1.0))
				continue
			var is_rock := (h >> 24) % 100 < 12
			var list: Array = rocks if is_rock else trees
			var tint: Variant = Color(0.42, 0.41, 0.39)  # rocks and stumps: muted grey-brown
			if not is_rock:
				# Kenney's trees are light mint green; tint them toward the darker, painted terrain.
				# Dark, grey, almost dead trees.
				# Lively, saturated pines and oaks, a little varied per tree.
				# Trees further out sink into the dark (their tops can rise above the edge fade).
				# Several greens (deep, yellowish, bluish), darker further out.
				var greens := [Color(0.3, 0.6, 0.2), Color(0.42, 0.64, 0.2), Color(0.24, 0.5, 0.26), Color(0.36, 0.56, 0.16)]
				var shade := clampf(snappedf(1.0 - (dist - 2) / 7.0, 0.25), 0.1, 1.0)
				tint = (greens[(h >> 28) & 3] as Color) * shade
			batch.add(list[(h >> 20) % list.size()], _xform(cell_to_world(c) + jitter, (h >> 4 & 255) / 40.0,
				(1.3 if is_rock else 1.5) + ((h >> 12) & 15) / 25.0), tint)
	batch.build(self)
	_add_edge_fade(g)
	if _world.fog:
		_add_fog(g)


var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_version := -1


## Fog of war over the map: a plane above the treetops, see of fog_of_war.gdshader.
func _add_fog(g: SimGrid) -> void:
	_fog_img = Image.create(g.width, g.height, false, Image.FORMAT_L8)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	var plane := PlaneMesh.new()
	plane.size = Vector2(g.width + MARGIN * 2, g.height + MARGIN * 2)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/fog_of_war.gdshader")
	mat.set_shader_parameter("margin", float(MARGIN))
	mat.set_shader_parameter("reveal", _fog_tex)
	mat.set_shader_parameter("map_size", Vector2(g.width, g.height))
	mat.render_priority = 1
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(g.width / 2.0, 2.9, g.height / 2.0)
	add_child(mi)
	_update_fog()


func _update_fog() -> void:
	if _fog_img == null or _fog_version == _world.reveal_version:
		return
	_fog_version = _world.reveal_version
	var w := _world.grid.width
	for y in _world.grid.height:
		for x in w:
			_fog_img.set_pixel(x, y, Color(1, 1, 1) if _world.revealed[y * w + x] == 1 else Color(0, 0, 0))
	_fog_tex.update(_fog_img)


## Black fade over the forest outside the map, so the edge of the world melts into darkness.
func _add_edge_fade(g: SimGrid) -> void:
	var pad := MARGIN + 12.0
	var plane := PlaneMesh.new()
	plane.size = Vector2(g.width + pad * 2.0, g.height + pad * 2.0)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/edge_fade.gdshader")
	mat.set_shader_parameter("map_size", Vector2(g.width, g.height))
	mat.set_shader_parameter("fade_start", 0.5)
	mat.set_shader_parameter("fade_end", MARGIN - 6.0)
	mat.render_priority = 2
	plane.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(g.width / 2.0, 3.2, g.height / 2.0)  # above the treetops
	add_child(mi)


static func _xform(pos: Vector3, yaw: float, scale: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * scale), pos)


## Portal at the entrance and exit: a stone pad with a glowing ring and rising sparks.
func _add_marker(c: Vector2i, color: Color) -> void:
	var root := Node3D.new()
	root.position = cell_to_world(c)
	add_child(root)
	var pad := Models.make("td/spawn-round")
	pad.scale = Vector3.ONE * 1.3
	root.add_child(pad)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.44
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color * 2.2
	torus.material = mat
	ring.mesh = torus
	ring.position.y = 0.16
	root.add_child(ring)
	_spinners.append(ring)
	var light := OmniLight3D.new()
	light.light_color = color
	light.light_energy = 1.6
	light.omni_range = 2.5
	light.position.y = 0.6
	root.add_child(light)
	var sparks := GPUParticles3D.new()
	sparks.amount = 24
	sparks.lifetime = 1.6
	var dot := SphereMesh.new()
	dot.radius = 0.035
	dot.height = 0.07
	dot.radial_segments = 4
	dot.rings = 2
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = color * 3.0
	dot.material = dmat
	sparks.draw_pass_1 = dot
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pm.emission_ring_axis = Vector3.UP
	pm.emission_ring_radius = 0.4
	pm.emission_ring_inner_radius = 0.3
	pm.emission_ring_height = 0.02
	pm.direction = Vector3.UP
	pm.spread = 5.0
	pm.initial_velocity_min = 0.4
	pm.initial_velocity_max = 0.9
	pm.gravity = Vector3.ZERO
	sparks.process_material = pm
	sparks.position.y = 0.15
	root.add_child(sparks)


static func cell_to_world(c: Vector2i) -> Vector3:
	return Vector3(c.x + 0.5, 0.0, c.y + 0.5)


static func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x), floori(p.z))


func set_build_kind(kind: int, tower_type: String = "arrow") -> void:
	_build_kind = kind
	_build_tower = tower_type
	_building = kind != SimGrid.Cell.EMPTY
	_path_mm.visible = _building
	_terrain_mat.set_shader_parameter("grid_alpha", 1.0 if _building else 0.0)


func set_build_dir(dir: int) -> void:
	_build_dir = dir


## Select a building (or null for none).
func set_selected(c: Variant) -> void:
	_selected = c


## Small gold diamonds at the foot of a tower, one per level above 1.
func _update_rank(c: Vector2i, t: SimTower) -> void:
	var node: Node3D = _cell_nodes.get(c)
	if node == null:
		return
	var lv := mini(t.level(), 6)
	if node.get_meta("rank", 1) == lv:
		return
	node.set_meta("rank", lv)
	var old := node.get_node_or_null("Rank")
	if old != null:
		old.free()
	if lv <= 1:
		return
	if _rank_mesh == null:
		_rank_mesh = BoxMesh.new()
		_rank_mesh.size = Vector3(0.08, 0.03, 0.08)
		_rank_mesh.material = _mat(Color(1.0, 0.8, 0.35), 1.2)
	var rank := Node3D.new()
	rank.name = "Rank"
	var n := lv - 1
	for i in n:
		var pip := MeshInstance3D.new()
		pip.mesh = _rank_mesh
		pip.rotation.y = PI / 4.0  # a diamond
		pip.position = Vector3((i - (n - 1) / 2.0) * 0.13, 0.06, 0.5)
		rank.add_child(pip)
	node.add_child(rank)


var _rank_mesh: BoxMesh


func _update_selection() -> void:
	var c: Variant = _selected
	if c != null and _world.grid.in_bounds(c) and _world.grid.get_cell(c) != SimGrid.Cell.EMPTY:
		_selection.visible = true
		# Large buildings: the ring covers their whole footprint.
		var b := _world.building_at(c)
		var cells: Array[Vector2i] = b.footprint() if b != null else [c] as Array[Vector2i]
		var lo: Vector2i = cells[0]
		var hi: Vector2i = cells[0]
		for f in cells:
			lo = lo.min(f)
			hi = hi.max(f)
		var span := hi - lo + Vector2i.ONE
		_selection.position = Vector3((lo.x + hi.x + 1) / 2.0, 0.03, (lo.y + hi.y + 1) / 2.0)
		var pulse := 1.0 + 0.04 * sin(Time.get_ticks_msec() / 160.0)
		_selection.scale = Vector3(span.x * pulse, 1, span.y * pulse)
	else:
		_selection.visible = false


func _update_ghost(c: Variant, ok: bool) -> void:
	var id := ""
	if _building and c != null:
		id = BuildCatalog.by_id(_build_tower).get("id", "") if _build_kind == SimGrid.Cell.TOWER else ""
		if _build_kind == SimGrid.Cell.BELT:  # the ghost is the belt tier being built
			id = {"t2": "belt2", "t3": "belt3"}.get(_build_tower, "belt")
		if id == "":
			for e in BuildCatalog.ENTRIES:
				if e.kind == _build_kind and e.kind != SimGrid.Cell.TOWER:
					id = e.id
					break
	var key := "%s:%d" % [id, _build_dir]
	if key != _ghost_key:
		_ghost_key = key
		if _ghost != null:
			_ghost.queue_free()
			_ghost = null
		if id != "":
			_ghost = make_preview(id, _build_dir)
			for gi in _ghost.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).transparency = 0.45
				(gi as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(_ghost)
	if _ghost == null:
		return
	var empty: bool = c != null and _world.grid.in_bounds(c) and _world.grid.get_cell(c) in [SimGrid.Cell.EMPTY, SimGrid.Cell.WATER]
	# A splitter may also be placed onto a belt: show it there too, lifted above the belt.
	var on_belt: bool = c != null and _build_kind in [SimGrid.Cell.SPLITTER, SimGrid.Cell.BRIDGE] \
		and _world.grid.in_bounds(c) and (_world.buildings.get(c) is SimBelt \
		or (_build_kind == SimGrid.Cell.BRIDGE and _world.buildings.get(c) is SimPipe))
	on_belt = on_belt or (c != null and _build_kind == SimGrid.Cell.WALL_HOLE and _world.grid.in_bounds(c) \
		and (_world.buildings.get(c) is SimBelt or _world.grid.get_cell(c) == SimGrid.Cell.FENCE))
	empty = empty or on_belt
	_ghost.visible = empty
	if empty:
		_ghost.position = cell_to_world(c) + (Vector3(0, 0.05, 0) if on_belt else Vector3.ZERO)
		if (not _ghost.has_meta("bad") or _ghost.get_meta("bad") != (not ok)):
			_ghost.set_meta("bad", not ok)
			Models.overlay(_ghost, null if ok else _ghost_bad_mat)


static func dir_yaw(dir: int) -> float:
	return -dir * PI / 2.0  # 0 = +X (east), 1 = +Z (south), ...


static func is_directional(kind: int) -> bool:
	return kind in [SimGrid.Cell.BELT, SimGrid.Cell.FACTORY, SimGrid.Cell.SPLITTER, SimGrid.Cell.STOREHOUSE]  # mines work on every side


## In demolish mode the whole building under the mouse turns red.
func _update_demolish_highlight(c: Variant) -> void:
	var target: Node3D = null
	if demolish_mode and c != null and _world.grid.in_bounds(c):
		var b := _world.building_at(c)
		var at: Vector2i = b.cell if b != null else c
		if _bridge_nodes.has(c):
			target = _bridge_nodes[c]  # a raised belt is removed before the belt under it
		elif _world.grid.get_cell(at) != SimGrid.Cell.EMPTY and not _world.grid.is_terrain(at):
			target = _cell_nodes.get(at)
	if target == _red_node:
		return
	if _red_node != null and is_instance_valid(_red_node):
		Models.overlay(_red_node, null)
	_red_node = target
	if _red_node != null:
		if _red_mat == null:
			_red_mat = ShaderMaterial.new()
			_red_mat.shader = load("res://view/shaders/demolish.gdshader")
		Models.overlay(_red_node, _red_mat)


func set_hover(c: Variant) -> void:
	_update_demolish_highlight(c)
	if c == null or not _world.grid.in_bounds(c):
		_hover.visible = false
		_ghost_arrow.visible = false
		_update_ghost(null, true)
		# Still show the range of a selected tower.
		var sel: SimBuilding = _world.buildings.get(_selected) if _selected != null else null
		_range_ring.visible = sel is SimTower
		if sel is SimTower:
			_range_ring.scale = Vector3.ONE * (sel.range_units / float(SimWorld.UNIT)) / _gun_range
			_range_ring.position = cell_to_world(_selected) + Vector3(0, 0.03, 0)
		_show_min_ring(cell_to_world(_selected) if sel is SimTower else Vector3.ZERO, sel.min_range if sel is SimTower else 0)
		return
	_terrain_mat.set_shader_parameter("cursor", Vector2(c.x + 0.5, c.y + 0.5))
	_hover.visible = _building or _world.grid.get_cell(c) != SimGrid.Cell.EMPTY
	_hover.position = cell_to_world(c) + Vector3(0, 0.01, 0)
	_hover.scale = Vector3.ONE
	if _building:  # large buildings: the marker covers their whole footprint
		var cells: Array[Vector2i] = []
		match _build_kind:
			SimGrid.Cell.TOWN_HALL: cells = SimTownHall.footprint_at(c)
			SimGrid.Cell.ARMORY, SimGrid.Cell.ACADEMY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.EATER:
				cells = SimArmory.footprint_at(c, _build_dir)
			SimGrid.Cell.FACTORY: cells = SimFactory.footprint_at(c, _build_dir)
			SimGrid.Cell.SMELTER: cells = SimSmelter.footprint_at(c, _build_dir)
			SimGrid.Cell.PUMP: cells = SimPump.footprint_at(c, _build_dir)
		if cells.size() > 1:
			var lo: Vector2i = cells[0]
			var hi: Vector2i = cells[0]
			for f in cells:
				lo = lo.min(f)
				hi = hi.max(f)
			var span := hi - lo + Vector2i.ONE
			_hover.position = Vector3((lo.x + hi.x + 1) / 2.0, 0.01, (lo.y + hi.y + 1) / 2.0)
			_hover.scale = Vector3(span.x + (span.x - 1) * 0.04, 1, span.y + (span.y - 1) * 0.04)
	var existing: SimBuilding = _world.buildings.get(c)
	var rc: Vector2i = c  # where the range ring is drawn
	if not _building and not (existing is SimTower) and _selected != null and _world.buildings.get(_selected) is SimTower:
		existing = _world.buildings.get(_selected)
		rc = _selected
	var range_u := 0  # the real range: research and items (Eagle Eye) included
	if existing is SimTower:
		range_u = existing.range_units
	elif _build_kind == SimGrid.Cell.TOWER and _world.grid.get_cell(c) == SimGrid.Cell.EMPTY:
		range_u = SimTowerTypes.TYPES[_build_tower].range
	_range_ring.visible = range_u > 0
	if range_u > 0:
		_range_ring.scale = Vector3.ONE * (range_u / float(SimWorld.UNIT)) / _gun_range
	_range_ring.position = cell_to_world(rc) + Vector3(0, 0.03, 0)
	var min_u := 0
	if existing is SimTower:
		min_u = existing.min_range
	elif _build_kind == SimGrid.Cell.TOWER and range_u > 0:
		min_u = SimTowerTypes.TYPES[_build_tower].get("min_range", 0)
	_show_min_ring(cell_to_world(rc), min_u)
	# Water is open ground for this check: building there shows the ghost, red where it cannot go.
	var empty: bool = _world.grid.get_cell(c) in [SimGrid.Cell.EMPTY, SimGrid.Cell.WATER]
	_ghost_arrow.visible = false  # the buildings show their own input and output markers
	_ghost_arrow.position = cell_to_world(c) + Vector3(0, 0.5, 0)  # above the ghost, easy to read
	_ghost_arrow.basis = Basis(Vector3.UP, dir_yaw(_build_dir)) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 2.0)
	if _build_kind == SimGrid.Cell.BRIDGE:  # on open ground, a belt or a pipe: the world decides
		empty = true
	var ok := not empty or (_world.can_build(c, _build_kind, _build_dir) and _world.can_afford(_build_kind, _build_tower) \
		and not (_build_kind == SimGrid.Cell.BELT and _world.belt_faces_belt(c, _build_dir)))
	_update_ghost(c, ok)
	_hover_mat.albedo_color = Color(1.0, 0.85, 0.3, 0.35) if ok else Color(1.0, 0.1, 0.1, 0.45)


## Sync the view with the simulation state. Called after ticks.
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
			# Key: the building's id (new id = new building, even if the type is the same).
			# Factories are rebuilt when the recipe changes, so the color follows.
			var key: String = str(b.id) if b != null else ("fence" if cell == SimGrid.Cell.FENCE else str(cell))
			if b is SimTower:
				key += ":" + b.type  # an upgrade turns it into another tower: rebuild the model
			if b is SimFactory:
				key += ":%s:%d" % [b.recipe, b.dir]  # recipe colour and output side
			if b is SimSplitter:
				key += ":%d:%d" % [splitter_mask(b), int(_splitter_wooden(b))]  # redraw when belts are connected
			if b is SimTownHall:
				key += ":%d" % _world.tier  # the hall grows with its tier
			if b is SimPipe:
				key += ":%d:%s:%d" % [_pipe_mask(c), _world.water.has(c), _path_cells.get(c, -1)]  # joins its neighbours
			if b != null and b.construction > 0:
				key += ":building"
			if cell == SimGrid.Cell.FENCE:
				key += ":%d" % _fence_mask(c)
			if b is SimBelt:
				key += ":%d:%d:%d:%d:%s" % [b.dir, BeltShapes.shape_of(_world, b), _path_cells.get(c, -1), b.tier, b.walled]
			if b is SimStorehouse:
				key += ":%d" % _store_mask(b)  # redraw when a kind of goods comes or goes
			if _decor.has(c):
				_decor[c].visible = cell == SimGrid.Cell.EMPTY
			if _ore_nodes.has(c):
				_ore_nodes[c].visible = cell != SimGrid.Cell.MINER and cell != SimGrid.Cell.HARVESTER
			var node: Node3D = _cell_nodes.get(c)
			if node != null and node.get_meta("key") != key:
				if cell == SimGrid.Cell.EMPTY:
					_collapse(node)  # demolished: it caves in before it disappears
				else:
					node.queue_free()
				_cell_nodes.erase(c)
				_tower_tops.erase(c)
				node = null
			if node == null and cell != SimGrid.Cell.EMPTY:
				var anim_from := _anim.size()
				var spin_from := _spinners.size()
				node = _make_building(cell, c, b)
				if b != null and cell in FOUNDATION_KINDS + [SimGrid.Cell.STOREHOUSE, SimGrid.Cell.TOWN_HALL, SimGrid.Cell.ACADEMY]:
					_add_tufts(node, b)  # grass tufts round its foot: it sits in the meadow
				if b != null and not (b is SimTower):  # its moving parts rest while it is idle
					for ai in range(anim_from, _anim.size()):
						_anim[ai].append(b)
					for si in range(spin_from, _spinners.size()):
						_spinner_owner[_spinners[si]] = b
					for pt in node.find_children("*", "GPUParticles3D", true, false):
						_particle_owner[pt] = b
				if b != null and cell in FOUNDATION_KINDS:
					node.add_child(_foundation(-2 if (b is SimFactory and not (b is SimArmory) and not (b is SimSmelter) and b.footprint().size() == 2) else b.footprint().size()))
				if b != null and b.construction > 0:
					node = _under_construction(node, b)
				node.set_meta("key", key)
				node.position = cell_to_world(c)
				if b != null and not (b is SimTower) and not (b is SimPipe):
					node.rotation.y = dir_yaw(b.dir)
				add_child(node)
				_cell_nodes[c] = node
	_sync_bridges()


var _bridge_nodes := {}  ## cell -> Node3D for each raised belt
var _dusty_belt_meshes := {}  ## belt shape -> mesh with dirt-coloured rails (on the path)
var _path_cells := {}    ## cells on the monsters' current path
var _gravel_mesh: PlaneMesh
var _pebble_mesh: BoxMesh


## Where the monsters' path crosses a belt: a strip of light path dirt along the path, soft at
## its edges and thin enough for the belt to show through, with a scatter of small stones.
## path_dir: the path's direction here; belt_dir: the belt's (the node is turned by it).
func _path_gravel(c: Vector2i, path_dir: int, belt_dir: int) -> Node3D:
	if _gravel_mesh == null:
		var fade := Gradient.new()  # across the strip: soft edges, solid middle
		fade.set_color(0, Color(1, 1, 1, 0.0))
		fade.set_color(1, Color(1, 1, 1, 0.0))
		fade.add_point(0.25, Color(1, 1, 1, 0.62))
		fade.add_point(0.75, Color(1, 1, 1, 0.62))
		var tex := GradientTexture2D.new()
		tex.gradient = fade
		tex.width = 64
		tex.height = 4
		var m := StandardMaterial3D.new()
		m.albedo_texture = tex
		m.albedo_color = Color(0.62, 0.54, 0.43)  # the path's dirt, as light as it looks on the ground
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.roughness = 1.0
		_gravel_mesh = PlaneMesh.new()
		_gravel_mesh.size = Vector2(0.95, 1.0)  # x: across the path (faded), z: along it
		_gravel_mesh.material = m
		_pebble_mesh = BoxMesh.new()
		_pebble_mesh.size = Vector3(0.05, 0.025, 0.04)
		var pm := StandardMaterial3D.new()
		pm.albedo_color = Color(0.5, 0.46, 0.4)
		pm.roughness = 1.0
		_pebble_mesh.material = pm
	var root := Node3D.new()
	root.rotation.y = dir_yaw(path_dir) + PI / 2.0 - dir_yaw(belt_dir)  # strip along the path
	var strip := MeshInstance3D.new()
	strip.mesh = _gravel_mesh
	strip.position.y = 0.152
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(strip)
	# Small stones, scattered the same way every time for this tile.
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = _pebble_mesh
	mm.instance_count = 9
	for i in 9:
		var k := hash(Vector3i(c.x, c.y, i))
		var px := ((k & 255) / 255.0 - 0.5) * 0.55
		var pz := (((k >> 8) & 255) / 255.0 - 0.5) * 0.9
		var sc := 0.7 + ((k >> 16) & 15) / 15.0 * 0.7
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, ((k >> 20) & 63) / 10.0).scaled(Vector3.ONE * sc),
			Vector3(px, 0.162, pz)))
	var pebbles := MultiMeshInstance3D.new()
	pebbles.multimesh = mm
	pebbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(pebbles)
	return root


## A demolished building shudders, then sinks straight into the ground while chunks of it
## tumble out and a soft ring of dust rolls outward. Then it is removed.
func _collapse(node: Node3D) -> void:
	if node == _red_node:
		_red_node = null
	Models.overlay(node, null)
	var base := node.position
	var tw := create_tween()
	for i in 4:  # a short shudder
		var j := Vector3(0.035 if i % 2 == 0 else -0.035, 0, 0.025 if i < 2 else -0.025)
		tw.tween_property(node, "position", base + j, 0.035)
	tw.tween_property(node, "position", base, 0.035)
	tw.set_parallel(true)
	tw.tween_property(node, "position:y", base.y - 1.4, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "rotation:z", node.rotation.z + 0.08, 0.55).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(node.queue_free)
	var at := Vector3(base.x, 0.0, base.z)
	_spawn_fx(_debris_fx(), at + Vector3(0, 0.3, 0), 0.15)
	_spawn_fx(_dust_fx(), at + Vector3(0, 0.08, 0), 0.12)


func _spawn_fx(fx: CPUParticles3D, at: Vector3, delay: float) -> void:
	fx.position = at
	fx.emitting = false
	add_child(fx)
	get_tree().create_timer(delay).timeout.connect(func(): fx.emitting = true)
	get_tree().create_timer(delay + fx.lifetime + 0.5).timeout.connect(fx.queue_free)


var _debris_mesh: BoxMesh
var _dust_mesh: QuadMesh


## Chunks of stone and timber thrown up and out, falling back with gravity.
func _debris_fx() -> CPUParticles3D:
	if _debris_mesh == null:
		_debris_mesh = BoxMesh.new()
		_debris_mesh.size = Vector3(0.09, 0.07, 0.08)
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.roughness = 0.95
		_debris_mesh.material = m
	var p := CPUParticles3D.new()
	p.mesh = _debris_mesh
	p.one_shot = true
	p.amount = 16
	p.lifetime = 0.9
	p.explosiveness = 0.9
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 0.3
	p.direction = Vector3.UP
	p.spread = 55.0
	p.initial_velocity_min = 1.4
	p.initial_velocity_max = 2.6
	p.gravity = Vector3(0, -7.5, 0)
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -400.0
	p.angular_velocity_max = 400.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.3
	var cols := Gradient.new()  # stone grey to timber brown
	cols.set_color(0, Color(0.36, 0.34, 0.31))
	cols.set_color(1, Color(0.3, 0.21, 0.13))
	p.color_initial_ramp = cols
	return p


## Soft round dust puffs that roll out along the ground, grow and fade.
func _dust_fx() -> CPUParticles3D:
	if _dust_mesh == null:
		var tex := GradientTexture2D.new()
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color(1, 1, 1, 1))
		g.set_color(1, Color(1, 1, 1, 0))
		tex.gradient = g
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = tex
		_dust_mesh = QuadMesh.new()
		_dust_mesh.size = Vector2(0.55, 0.55)
		_dust_mesh.material = m
	var p := CPUParticles3D.new()
	p.mesh = _dust_mesh
	p.one_shot = true
	p.amount = 22
	p.lifetime = 1.5
	p.explosiveness = 0.85
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 0.45
	p.emission_ring_inner_radius = 0.2
	p.emission_ring_height = 0.05
	p.direction = Vector3(1, 0.15, 0)
	p.spread = 180.0
	p.flatness = 0.85
	p.initial_velocity_min = 0.5
	p.initial_velocity_max = 1.1
	p.damping_min = 0.8
	p.damping_max = 1.4
	p.gravity = Vector3(0, 0.12, 0)
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.2
	var grow := Curve.new()
	grow.add_point(Vector2(0, 0.5))
	grow.add_point(Vector2(1, 1.8))
	p.scale_amount_curve = grow
	var ramp := Gradient.new()
	ramp.set_color(0, Color(0.66, 0.6, 0.52, 0.8))
	ramp.set_color(1, Color(0.68, 0.62, 0.54, 0.0))
	p.color_ramp = ramp
	return p


## Raised belts live in their own layer (SimWorld.bridges), drawn above the ground belts.
func _sync_bridges() -> void:
	for c in _bridge_nodes.keys():
		var br: SimBelt = _world.bridges.get(c)
		var node: Node3D = _bridge_nodes[c]
		if br == null or node.get_meta("key") != "%d:%d:%d" % [br.id, 1 if br.construction > 0 else 0, br.tier]:
			if br == null:
				_collapse(node)
			else:
				node.queue_free()
			_bridge_nodes.erase(c)
	for c in _world.bridges:
		if _bridge_nodes.has(c):
			continue
		var br: SimBelt = _world.bridges[c]
		var node := _make_bridge(br)
		node.set_meta("key", "%d:%d:%d" % [br.id, 1 if br.construction > 0 else 0, br.tier])
		node.position = cell_to_world(c)
		node.rotation.y = dir_yaw(br.dir)
		if br.construction > 0:
			for gi in node.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).transparency = 0.5
		add_child(node)
		_bridge_nodes[c] = node


## A raised belt on two timber trestles, high enough for a ground belt to pass underneath.
func _make_bridge(br: SimBelt) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var tier_n: int = br.tier if br != null else 1  # a bridge looks like the line it carries
	mi.mesh = _wood_belt_meshes[BeltShapes.STRAIGHT] if tier_n == 1 else (_stone_belt_meshes[BeltShapes.STRAIGHT] if tier_n == 2 else _belt_meshes[BeltShapes.STRAIGHT])
	mi.set_instance_shader_parameter("tier_stripe", BELT_TIER_STRIPES[tier_n - 1])
	mi.position.y = BeltShapes.BRIDGE_Y
	root.add_child(mi)
	if br != null:
		_moving_belts[mi] = br
	if _bridge_wood == null:
		_bridge_wood = _mat(Color(0.42, 0.3, 0.19), 0.0)
	for x: float in [-0.38, 0.38]:  # a trestle at each end, straddling the belt below
		for z: float in [-0.44, 0.44]:
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.07, BeltShapes.BRIDGE_Y, 0.07)
			pm.material = _bridge_wood
			post.mesh = pm
			post.position = Vector3(x, BeltShapes.BRIDGE_Y / 2.0, z)
			root.add_child(post)
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.08, 0.06, 0.96)
		bm.material = _bridge_wood
		beam.mesh = bm
		beam.position = Vector3(x, BeltShapes.BRIDGE_Y + 0.03, 0)
		root.add_child(beam)
	return root


var _bridge_wood: StandardMaterial3D


var _anim: Array = []  ## [node, axis, speed, mode, phase, base]: moving parts of buildings


func _show_min_ring(at: Vector3, min_u: int) -> void:
	_min_ring.visible = min_u > 0
	if min_u > 0:
		_min_ring.scale = Vector3.ONE * (min_u / float(SimWorld.UNIT)) / _gun_range
		_min_ring.position = at + Vector3(0, 0.035, 0)


## Where a tower's shot leaves from: just in front of its weapon (null if not drawn).
func muzzle_point(cell: Vector2i) -> Variant:
	var w: Node3D = _tower_tops.get(cell)
	if w == null or not is_instance_valid(w) or not w.is_inside_tree():
		return null
	var t: SimTower = _world.buildings.get(cell)
	if t != null and t.type == "trebuchet":
		var arm := w.find_child("arm", true, false) as Node3D
		var sling := arm.get_node_or_null("catapult") as Node3D if arm != null else null
		if sling != null:
			return sling.global_position  # the stone leaves from the sling
		return w.global_position + Vector3(0, 1.0, 0)
	var bolt := w.find_child("arrow", true, false) as Node3D  # a ballista's bolt, a cannon's barrel
	if bolt == null:
		bolt = w.find_child("barrel", true, false) as Node3D
	if bolt != null:
		return bolt.global_position + w.global_basis.z.normalized() * 0.2
	return w.global_position + w.global_basis.z.normalized() * 0.3 + Vector3(0, 0.15, 0)


## A tower just fired: its weapon moves. Cannons kick back (recoil), the trebuchet swings its
## arm over, the catapult snaps its arm forward, ballistas give a small jolt.
func tower_fired(cell: Vector2i, type: String) -> void:
	var w: Node3D = _tower_tops.get(cell)
	if w == null or not is_instance_valid(w):
		return
	match type:
		"trebuchet":
			var arm := w.find_child("arm", true, false) as Node3D
			if arm != null:
				var tw := create_tween()
				tw.tween_property(arm, "rotation:z", -1.8, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
				tw.tween_property(arm, "rotation:z", 0.0, 0.9).set_trans(Tween.TRANS_SINE)
			return
		"splash":
			var cat := w.find_child("catapult", true, false) as Node3D
			if cat != null:
				var tw := create_tween()
				tw.tween_property(cat, "rotation:x", -1.1, 0.12).set_ease(Tween.EASE_IN)
				tw.tween_property(cat, "rotation:x", 0.0, 0.6).set_trans(Tween.TRANS_SINE)
			return
	var kick := 0.16 if type == "rockfall" else 0.05
	if not w.has_meta("rest"):
		w.set_meta("rest", w.position)
	var rest: Vector3 = w.get_meta("rest")
	var back := rest - (w.basis.z.normalized() * kick) / maxf(w.get_parent_node_3d().global_basis.get_scale().x, 0.01)
	var tw2 := create_tween()
	tw2.tween_property(w, "position", back, 0.05).set_ease(Tween.EASE_OUT)
	tw2.tween_property(w, "position", rest, 0.35).set_trans(Tween.TRANS_SINE)


## Registers a moving part. mode "spin": turns around axis; "flicker": a glow that pulses;
## "bob": moves up and down along axis (speed = cycles per second, axis length = height);
## "swing": rocks back and forth around axis.
func _spin(node: Node3D, axis: Vector3, speed: float, flicker := false, mode := "") -> void:
	var m := mode if mode != "" else ("flicker" if flicker else "spin")
	_anim.append([node, axis, speed, m, randf() * TAU, node.position if m == "bob" else node.rotation])


## A few grass tufts and pebbles round a building's footprint, so it grows out of the ground.
func _add_tufts(node: Node3D, b: SimBuilding) -> void:
	var n := b.footprint().size()
	var centre := Vector3(1.0, 0, 0.5) if n == 6 else (Vector3(0.5, 0, 0.5) if n >= 4 else (Vector3(0.5, 0, 0) if (b is SimFactory and not (b is SimArmory) and not (b is SimSmelter) and b.footprint().size() == 2) else Vector3.ZERO))
	var half := Vector2(1.5, 1.0) if n == 6 else (Vector2(1.0, 1.0) if n >= 4 else Vector2(0.5, 0.5))
	if b is SimTownHall:
		centre = Vector3(0.5, 0, 0.5)
	for k in 4:
		var h := hash(Vector3i(b.id, k, 17))
		var side := h % 4
		var along := ((h >> 4) & 255) / 255.0 * 2.0 - 1.0
		var p := centre + Vector3(half.x * (1 if side == 0 else -1) if side < 2 else half.x * along, 0,
			half.y * (1 if side == 2 else -1) if side >= 2 else half.y * along)
		var tuft := Models.make("nature/grass_large" if k % 3 != 2 else "nature/plant_bushSmall")
		Models.tint(tuft, Color(0.3, 0.5, 0.18), 0.0, true)
		tuft.position = p * 0.98
		tuft.scale = Vector3.ONE * (0.8 + ((h >> 12) & 7) / 14.0)
		tuft.rotation.y = (h >> 16 & 255) / 40.0
		node.add_child(tuft)


var _spinner_owner := {}   ## spinning part -> the building it belongs to
var _particle_owner := {}  ## smoke, chips, dust -> the building they belong to


## Is a building doing its job right now? Idle ones (full output, no inputs, no recipe)
## keep their axes, drills, wheels and smoke still.
func _working(b: SimBuilding) -> bool:
	if b == null:
		return true
	if b.construction > 0:
		return false
	if b is SimMiner:
		return (b as SimMiner).buffer < SimMiner.BUFFER_MAX
	if b is SimWorkshop:
		return (b as SimWorkshop).progress > 0
	if b is SimFactory:
		return (b as SimFactory).recipe != "" and (b as SimFactory).progress > 0
	if b is SimAcademy:
		return (b as SimAcademy).target != ""
	if b is SimEater:
		return (b as SimEater).chew > 0  # it chews while it is being fed
	return true


func _animate_parts() -> void:
	if Engine.get_process_frames() % 15 == 0:  # smoke and chips follow the work, a few times a second
		for pt in _particle_owner.keys():
			if not is_instance_valid(pt):
				_particle_owner.erase(pt)
			else:
				(pt as GPUParticles3D).emitting = _working(_particle_owner[pt])
	var t := Time.get_ticks_msec() / 1000.0
	var dt := get_process_delta_time()
	for i in range(_anim.size() - 1, -1, -1):
		var a: Array = _anim[i]
		if not is_instance_valid(a[0]):
			_anim.remove_at(i)
			continue
		if a.size() > 6 and not _working(a[6]):
			continue  # an idle building stands still
		var n: Node3D = a[0]
		match a[3]:
			"spin": n.rotate_object_local(a[1].normalized(), a[2] * dt)
			"flicker": n.scale = Vector3.ONE * (0.92 + 0.1 * sin(t * 9.0 + a[4]) + 0.05 * sin(t * 23.0 + a[4]))
			"bob": n.position = a[5] + a[1] * (0.5 + 0.5 * sin(t * TAU * a[2] + a[4]))
			"swing": n.rotation = a[5] + a[1] * sin(t * TAU * a[2] + a[4])


## Updated every frame: things that change without the building being replaced.
func draw() -> void:
	_update_selection()
	_scroll_belts()
	_update_warnings()
	for model in _constructing.keys():
		var b: SimBuilding = _constructing[model]
		if not is_instance_valid(model) or b.construction <= 0:
			_constructing.erase(model)
			continue
		var p := 1.0 - b.construction / float(maxi(b.construction_total, 1))
		model.scale = Vector3(1.0, maxf(p, 0.04), 1.0)
	for i in range(_spinners.size() - 1, -1, -1):
		if not is_instance_valid(_spinners[i]):
			_spinners.remove_at(i)
		elif _working(_spinner_owner.get(_spinners[i])):
			_spinners[i].rotate_y(0.12)
	_animate_parts()
	_update_fog()
	for c in _tower_tops.keys():
		var t: SimTower = _world.buildings.get(c)
		var weapon: Node3D = _tower_tops[c]
		if t == null or not is_instance_valid(weapon):
			_tower_tops.erase(c)
			continue
		var empty := not t.has_ammo() and not _world.infinite_ammo and t.construction <= 0
		_update_rank(c, t)
		if weapon.get_meta("empty", false) != empty:
			weapon.set_meta("empty", empty)
			Models.overlay(weapon, _tower_empty_mat if empty else null)
		# The weapon turns toward the monster closest to the exit within range (display only).
		var origin := SimWorld.cell_center(c)
		var best: SimMonster = null
		var best_rem := 0
		var picked := _world._targets_in_range(origin, t.range_units, 1, t.aim, t.min_range)  # the tower's own priority
		if not picked.is_empty():
			best = picked[0]
		var turns: bool = t.chain == 0 and not t.pulse and not t.is_aura()  # crystals and orbs spin by themselves
		if turns and best != null and (t.has_ammo() or _world.infinite_ammo):  # no ammo: the weapon stays still
			var dir := Vector2(best.pos - origin)
			var target_yaw := atan2(dir.x, dir.y) + WEAPON_YAW_OFFSET
			# A smooth, frame-rate independent turn toward the target.
			weapon.rotation.y = lerp_angle(weapon.rotation.y, target_yaw, 1.0 - exp(-7.0 * get_process_delta_time()))
		_animate_weapon(weapon, t)


## The weapon on top shows its next shot loaded (a boulder in the catapult's bucket, an arrow
## on the ballista) and jerks when it fires.
func _animate_weapon(weapon: Node3D, t: SimTower) -> void:
	var base: String = SimTowerTypes.TYPES[t.type].get("base", t.type)
	if t.ammo_item == SimBuilding.Item.NONE or not base in ["splash", "arrow"]:
		return
	var load: Node3D = weapon.get_meta("load") if weapon.has_meta("load") else null
	if load == null:
		if t.type == "rockfall":
			return  # the cannon loads inside its barrel: nothing shows
		if t.type == "trebuchet":  # a boulder in the sling hanging from the end of the arm
			var arm := weapon.find_child("arm", true, false) as Node3D
			var sling := arm.get_node_or_null("catapult") as Node3D if arm != null else null
			if sling == null or not sling.is_inside_tree():
				return
			load = Models.make("td/weapon-ammo-boulder")
			Models.naturalize(load, Models.STONE)
			var ss := maxf(sling.global_basis.get_scale().y, 0.01)
			load.scale = Vector3.ONE * 1.5 / ss
			load.position = Vector3(0, -0.38, 0)  # down in the sling's pouch
			sling.add_child(load)
			weapon.set_meta("load_pos", load.position)
			weapon.set_meta("load_scale", load.scale.x)
		elif base == "splash":  # a boulder in the bucket at the end of the catapult arm
			load = Models.make("td/weapon-ammo-boulder")
			Models.naturalize(load, Models.STONE)
			load.scale = Vector3.ONE * 1.35
			load.position = LOAD_POS
			weapon.add_child(load)
			weapon.set_meta("load_pos", LOAD_POS)
			weapon.set_meta("load_scale", 1.35)
		else:
			# Only Splitshot's own bolts come and go. The ballista models' "arrow" node is the
			# bow and the bolt together: hiding it made the whole ballista vanish on each shot.
			if t.type != "bombard":
				return
			load = weapon.find_child("arrow", true, false) as Node3D
			if load == null:
				return
		weapon.set_meta("load", load)
	var ready: bool = (t.has_ammo() or _world.infinite_ammo) and t.cooldown < t.cooldown_ticks / 2
	load.visible = ready and t.construction <= 0
	if base == "splash" and weapon.has_meta("load_pos"):
		# The stone is lifted up into the bucket (or sling) and rests there a while before the
		# shot: it appears at 40 % of the reload, rises until 60 %, then waits.
		var f := 1.0 - t.cooldown / float(maxi(t.cooldown_ticks, 1))
		load.visible = (t.has_ammo() or _world.infinite_ammo) and t.construction <= 0 and f >= 0.4
		var k := smoothstep(0.4, 0.6, f)
		var lp: Vector3 = weapon.get_meta("load_pos")
		load.position = lp + Vector3(0, -0.4 * (1.0 - k), 0)
		load.scale = Vector3.ONE * float(weapon.get_meta("load_scale")) * lerpf(0.5, 1.0, k)
	for side_bolt in ["arrow_l", "arrow_r"]:  # Splitshot's two extra bolts
		var sbn := weapon.find_child(side_bolt, true, false) as Node3D
		if sbn != null:
			sbn.visible = load.visible
	if t.type == "bombard":
		# The bow snaps forward when it fires, then is wound back while new bolts are laid on.
		var fr := 1.0 - t.cooldown / float(maxi(t.cooldown_ticks, 1))
		Models.ballista_draw(weapon, smoothstep(0.5, 0.85, fr) if load.visible else 0.0)
	var last: int = weapon.get_meta("last_cd", 0)
	weapon.set_meta("last_cd", t.cooldown)
	if t.cooldown > last:  # it just fired
		var kick := -0.35 if base == "splash" else -0.12
		var tw := create_tween()
		tw.tween_property(weapon, "rotation:x", kick, 0.07).set_ease(Tween.EASE_OUT)
		tw.tween_property(weapon, "rotation:x", 0.0, 0.3).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)


## Where the boulder sits in the catapult's bucket (the weapon model's local space).
const LOAD_POS := Vector3(0, 0.55, -0.36)


## Which neighbours are walls too: bit d set for DIRS[d] (east, south, west, north).
func _fence_mask(c: Vector2i) -> int:
	var g := _world.grid
	var mask := 0
	for d in 4:
		var n := c + SimBuilding.DIRS[d]
		if g.in_bounds(n) and (g.get_cell(n) == SimGrid.Cell.FENCE \
				or (g.get_cell(n) == SimGrid.Cell.WALL_HOLE and _world.building_at(n) is SimBelt and (_world.building_at(n) as SimBelt).dir % 2 != d % 2)):
			mask |= 1 << d  # a Wall hole joins walls that meet its wall (across its belt)
	# Diagonal neighbours (bits 4..7) join with a slanted wall, unless a wall on one of the
	# two tiles between them already links them.
	for k in 4:
		var a := k
		var b := (k + 1) % 4
		var n: Vector2i = c + SimBuilding.DIRS[a] + SimBuilding.DIRS[b]
		if g.in_bounds(n) and g.get_cell(n) == SimGrid.Cell.FENCE and not (mask & (1 << a)) and not (mask & (1 << b)):
			mask |= 1 << (4 + k)
	return mask


## Standalone model of a catalog entry (for icons and the ghost model while building).
func make_preview(id: String, dir: int = 0, for_icon := false) -> Node3D:
	var e := BuildCatalog.by_id(id)
	if e.is_empty():
		return Node3D.new()
	_preview_for_icon = for_icon
	var fake: SimBuilding = null
	_preview_belt_tier = int(e.tower.substr(1)) if e.kind == SimGrid.Cell.BELT and e.tower.begins_with("t") else 1
	match e.kind:
		SimGrid.Cell.TOWER:
			fake = SimTower.new(0, Vector2i.ZERO, 0, e.tower)
		SimGrid.Cell.FACTORY:
			fake = SimFactory.new(0, Vector2i.ZERO, dir)
	var n := _make_building(e.kind, Vector2i(-1000, -1000), fake, true)
	_preview_for_icon = false
	if e.kind != SimGrid.Cell.TOWER and e.kind != SimGrid.Cell.TOWN_HALL:  # the hall never turns
		n.rotation.y = dir_yaw(dir)
	return n


func _make_building(kind: int, c: Vector2i, b: SimBuilding, preview := false) -> Node3D:
	match kind:
		SimGrid.Cell.ROCK:
			return Node3D.new()  # drawn by the static batch (see _add_scenery)
		SimGrid.Cell.WATER:
			return Node3D.new()  # drawn by the single lake plane (see _add_water)
		SimGrid.Cell.FENCE:
			return Models.fence(0b0011 if preview else _fence_mask(c))  # preview: a corner with its pillar
		SimGrid.Cell.TOWER:
			var t := Models.tower(b.type if b is SimTower else "arrow")
			if not preview:
				_tower_tops[c] = t.get_meta("weapon")
				for an in t.find_children("*", "Node3D", true, false):  # moving parts the model marked
					if an.has_meta("anim"):
						var spec: Array = an.get_meta("anim")
						_spin(an, spec[0], spec[1], false, spec[2])
				var base: String = SimTowerTypes.TYPES.get(b.type, {}).get("base", "arrow") if b is SimTower else "arrow"
				_add_intake_holes(t, [0, 1, 2, 3], 0.49 if base == "splash" else 0.42)
			return t
		SimGrid.Cell.EATER:
			if b == null and not preview:
				return Node3D.new()  # the other three tiles: drawn by the first
			return _make_eater()
		SimGrid.Cell.WALL_HOLE:  # the belt, with a stretch of wall over it and a framed opening
			var hole := _make_building(SimGrid.Cell.BELT, c, b, preview)
			hole.add_child(Models.wall_hole())
			return hole
		SimGrid.Cell.BELT:
			var shape := BeltShapes.shape_of(_world, b) if b is SimBelt and not preview else BeltShapes.STRAIGHT
			var belt := Node3D.new()
			var mi := MeshInstance3D.new()
			var btier: int = b.tier if b is SimBelt else _preview_belt_tier
			mi.mesh = _wood_belt_meshes[shape] if btier == 1 else (_stone_belt_meshes[shape] if btier == 2 else _belt_meshes[shape])
			belt.add_child(mi)
			if b != null and not preview and _path_cells.has(c):
				mi.mesh = _dusty_belt_meshes.get(shape, mi.mesh)
				belt.add_child(_path_gravel(c, _path_cells[c], b.dir))  # the monsters' path runs over it
			if b != null and not preview:
				_moving_belts[mi] = b
			var tier_n: int = b.tier if b is SimBelt else (3 if preview and _preview_belt_tier == 3 else (2 if preview and _preview_belt_tier == 2 else 1))
			mi.set_instance_shader_parameter("tier_stripe", BELT_TIER_STRIPES[tier_n - 1])
			return belt
		SimGrid.Cell.BRIDGE:
			return _make_bridge(null)
		SimGrid.Cell.MINER:
			return _make_miner()
		SimGrid.Cell.HARVESTER:
			return _make_harvester()
		SimGrid.Cell.FACTORY:
			if b == null and not preview:
				return Node3D.new()  # the other tiles: drawn by the first
			return _make_ammo_factory_long(b.recipe if b is SimFactory else "")
		SimGrid.Cell.SMELTER:
			if b == null and not preview:
				return Node3D.new()
			return _make_smelter()
		SimGrid.Cell.STOREHOUSE:
			return _make_storehouse(b as SimStorehouse, not _preview_for_icon)
		SimGrid.Cell.SPLITTER:
			return _make_splitter(b as SimSplitter)
		SimGrid.Cell.ARMORY:
			if b == null and not preview:
				return Node3D.new()  # second tile: drawn by the first
			var plus := _as_big(_make_armory(b.recipe if b is SimFactory else "fire_arrows"), Vector3(1.8, 1.4, 1.0), Vector3(0.5, 0, 0))
			var pf := _mat(Color(0.3, 0.2, 0.12), 0.0)
			_tunnel(plus, -0.36, 0.0, -1.0, pf)  # the two intakes at the back
			_tunnel(plus, -0.36, 1.0, -1.0, pf)
			_tunnel(plus, 1.36, 0.0, 1.0, pf)    # the output at the front
			_arcane_touch(plus)
			return plus
		SimGrid.Cell.WORKSHOP:
			if b == null and not preview:
				return Node3D.new()  # second tile: drawn by the first
			return _make_item_works()
		SimGrid.Cell.PUMP:
			if b == null and not preview:
				return Node3D.new()  # the second tile: drawn by the first
			return _make_pump()
		SimGrid.Cell.PIPE:
			var pipe := _make_pipe(0b0101 if preview else _pipe_mask(c), not preview and _world.water.has(c))
			if b != null and not preview and _path_cells.has(c):
				pipe.add_child(_path_gravel(c, _path_cells[c], 0))  # the monsters' path runs over it
			return pipe
		SimGrid.Cell.ACADEMY:
			if b == null and not preview:
				return Node3D.new()  # second tile: drawn by the first
			return _as_big(_make_academy(), Vector3(1.8, 1.4, 1.0), Vector3(0.5, 0, 0), false)
		SimGrid.Cell.TOWN_HALL:
			if b == null and not preview:
				return Node3D.new()  # the other tiles of the hall: drawn by its top-left tile
			return _make_town_hall(1 if preview else _world.tier)
	return Node3D.new()


## One water plane over the whole map; the shader finds the lakes in the terrain mask.
func _add_water(g: SimGrid) -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(g.width, g.height)
	plane.subdivide_width = 0
	plane.subdivide_depth = 0
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://view/shaders/water.gdshader")
	mat.set_shader_parameter("mask", _terrain_tex)
	mat.set_shader_parameter("map_size", Vector2(g.width, g.height))
	mat.set_shader_parameter("ripple_a", _noise_texture(11, 0.035, true))
	mat.set_shader_parameter("ripple_b", _noise_texture(29, 0.06, true))
	mat.set_shader_parameter("noise", _noise_texture(47, 0.02, false))
	plane.material = mat
	_water = MeshInstance3D.new()
	_water.mesh = plane
	_water.position = Vector3(g.width / 2.0, 0.04, g.height / 2.0)
	_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_water)
	# Where water touches the map's edge (a stream), let it run on into the forest: a narrow
	# strip of the same water outward. The shader stretches the mask's edge, so it lines up.
	for x in g.width:
		for y in [0, g.height - 1]:
			if g.get_cell(Vector2i(x, y)) == SimGrid.Cell.WATER:
				_water_strip(Vector2(x + 0.5, -RIVER_OUT / 2.0 if y == 0 else g.height + RIVER_OUT / 2.0), Vector2(1.0, RIVER_OUT), mat)
	for y in g.height:
		for x in [0, g.width - 1]:
			if g.get_cell(Vector2i(x, y)) == SimGrid.Cell.WATER:
				_water_strip(Vector2(-RIVER_OUT / 2.0 if x == 0 else g.width + RIVER_OUT / 2.0, y + 0.5), Vector2(RIVER_OUT, 1.0), mat)


const RIVER_OUT := float(MARGIN)  ## how far streams run on beyond the map edge: they end under the black edge fade


func _water_strip(centre: Vector2, size: Vector2, mat: Material) -> void:
	var p := PlaneMesh.new()
	p.size = size
	p.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = p
	mi.position = Vector3(centre.x, 0.04, centre.y)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _noise_texture(seed_value: int, freq: float, normal: bool) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = freq
	n.fractal_octaves = 4
	var t := NoiseTexture2D.new()
	t.width = 256
	t.height = 256
	t.seamless = true
	t.noise = n
	t.generate_mipmaps = true
	if normal:
		t.as_normal_map = true
		t.bump_strength = 6.0
	return t


## Natural rock: a weathered boulder or crag, varied per cell from a hash.
## Terrain rock on a cell, added to the static batch (rocks never change during a game).
func _batch_rock(batch: StaticBatch, c: Vector2i) -> void:
	var models := ["nature/rock_tallA", "nature/rock_tallC", "nature/stone_tallA", "nature/stone_tallC",
		"castle/rocks-large", "nature/stone_tallB"]
	var h := hash(Vector3i(c.x, c.y, 91))
	var shade := 0.42 + ((h >> 8) & 7) * 0.025
	batch.add(models[h % models.size()], _xform(cell_to_world(c), ((h >> 16) & 255) / 40.0,
		1.4 + ((h >> 12) & 7) / 12.0), Color(shade, shade * 0.98, shade * 0.95))  # big crags: clearly not a node


## Storehouse: a timber shed with stacked logs and stone.
var _store_logs: ArrayMesh


## Bit per kind of goods (SimStorehouse.ACCEPTS order) that the storehouse holds.
func _store_mask(sh: SimStorehouse) -> int:
	var m := 0
	for i in SimStorehouse.ACCEPTS.size():
		if sh.stock(SimStorehouse.ACCEPTS[i]) > 0:
			m |= 1 << i
	return m


## Storehouse: an open timber shed. It shows what it holds: a pile of logs once there is
## wood, stones, a crystal cluster for minerals, rusty ore, and stacks of bars and steel.
var _preview_for_icon := false  ## make_preview is drawing an icon: no input/output arrows


func _make_storehouse(sh: SimStorehouse = null, arrows := true) -> Node3D:
	var root := Node3D.new()
	# A timber shed under a slate roof, so full that its goods spill out on every side.
	var frame := Models.stack(root, "td/wood-structure", 0.0)
	frame.scale = Vector3(0.9, 1.45, 0.9)
	var roof := Models.stack(root, "castle/tower-square-top-roof", 0.72)
	roof.scale = Vector3(0.6, 0.3, 0.6)  # a small, high roof: the goods show all round under it
	Models.naturalize(frame, Models.WOOD, 0.15)
	Models.naturalize(roof, Models.SLATE)
	var floor_box := MeshInstance3D.new()
	var fbm := BoxMesh.new()
	fbm.size = Vector3(0.9, 0.04, 0.9)
	floor_box.mesh = fbm
	floor_box.material_override = _mat(Color(0.4, 0.27, 0.15), 0.0)
	floor_box.position.y = 0.02
	root.add_child(floor_box)
	var mask := _store_mask(sh) if sh != null else 0b11  # the icon shows wood and stone
	# The floor is shared out in strips between the kinds of goods it holds; each strip is
	# heaped full, so a storehouse with stone in it looks full of stone.
	var kinds: Array = []
	for i in SimStorehouse.ACCEPTS.size():
		if mask & (1 << i):
			kinds.append(SimStorehouse.ACCEPTS[i])
	var I := SimBuilding.Item
	var w := 0.8 / maxf(kinds.size(), 1)
	for k in kinds.size():
		var x0 := -0.4 + w * (k + 0.5)
		var pile := Node3D.new()
		pile.position.x = x0
		root.add_child(pile)
		var cols := maxi(1, int(w / 0.2))
		match kinds[k]:
			I.WOOD:  # the same log bundles that ride the belts, stacked up
				if _store_logs == null:
					_store_logs = ItemView.log_bundle_mesh(_mat(Color(0.5, 0.33, 0.18), 0.0), _mat(Color(0.82, 0.66, 0.42), 0.0))
				for r in 3:
					for lay in 2:
						var lg := MeshInstance3D.new()
						lg.mesh = _store_logs
						lg.transform = Transform3D(Basis(Vector3(0, 0, 1), -PI / 2.0) * Basis.from_scale(Vector3.ONE * minf(1.0, w / 0.36)),
							Vector3(0, 0.07 + lay * 0.15, -0.3 + r * 0.3))
						pile.add_child(lg)
			I.STONE, I.IRON:
				for r in 4:
					for c in cols:
						var st := Models.stack(pile, "castle/rocks-small", 0.0, 0.42)
						st.position += Vector3((c - (cols - 1) / 2.0) * 0.15, 0, -0.33 + r * 0.22)
						st.rotation.y = (r * 3 + c) * 1.1
						Models.tint(st, ItemView.IRON_ORE if kinds[k] == I.IRON else Color(0.66, 0.66, 0.63))
			I.MINERAL:
				for r in 3:
					var cr := MeshInstance3D.new()
					cr.mesh = Models.crystal_cluster_mesh(Color(0.3, 0.85, 1.0), 0.32, 1.8)
					cr.position = Vector3(0, 0, -0.3 + r * 0.3)
					pile.add_child(cr)
			I.IRON_BAR, I.STEEL:
				var bar_mesh: Mesh = ItemView.ingot_mesh(ItemView.IRON_BAR) if kinds[k] == I.IRON_BAR else ItemView.steel_mesh()
				for r in 4:
					for lay in 3:
						for c in cols:
							var bar := MeshInstance3D.new()
							bar.mesh = bar_mesh
							bar.position = Vector3((c - (cols - 1) / 2.0) * 0.15, 0.05 + lay * 0.1, -0.33 + r * 0.22)
							pile.add_child(bar)
	# Blue arrows in at the back and sides, an orange one out at the front (local +X) – on
	# the map only, not on the icon or the ghost.
	if arrows:  # on the map and on the ghost, so it is clear which way round it goes
		_port_arrow(root, Vector2(1, 0), false)
		for side in [Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
			_port_arrow(root, side, true)
	return root


## The standard input/output marker: a flat arrow at the edge of the tile on `side` (local
## x/z), pointing in (blue) or out (orange). z_off moves it to a building's second tile.
func _port_arrow(parent: Node3D, side: Vector2, inward: bool, z_off := 0.0, x_off := 0.0) -> void:
	_ensure_port_mats()
	var a := MeshInstance3D.new()
	a.mesh = _arrow_mesh
	a.material_override = _port_mats["in" if inward else "out"]
	var yaw := atan2(side.y, -side.x) + (0.0 if inward else PI)
	a.transform = Transform3D(Basis(Vector3.UP, yaw) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 1.1),
		Vector3(side.x * 0.58 + x_off, 0.12, side.y * 0.58 + z_off))
	parent.add_child(a)


## Goblin mine: wooden scaffold over the node with a spinning drill.
func _make_miner() -> Node3D:
	var root := _make_simple([], -1.0)  # no direction arrow: mines output to every side
	# An open timber derrick: four legs leaning in to a head frame, so the drill shows.
	var leg_mat := _mat(Color(0.45, 0.3, 0.17), 0.0)
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var leg := MeshInstance3D.new()
		var lgm := BoxMesh.new()
		lgm.size = Vector3(0.07, 1.25, 0.07)
		leg.mesh = lgm
		leg.material_override = leg_mat
		var foot := Vector3(corner.x * 0.42, 0, corner.y * 0.42)
		var top := Vector3(corner.x * 0.16, 1.15, corner.y * 0.16)
		leg.position = (foot + top) / 2.0
		leg.basis = Basis(Vector3.UP.cross(top - foot).normalized(), Vector3.UP.angle_to(top - foot)) if not (top - foot).normalized().is_equal_approx(Vector3.UP) else Basis()
		root.add_child(leg)
	var head_frame := MeshInstance3D.new()
	var hfm := BoxMesh.new()
	hfm.size = Vector3(0.44, 0.1, 0.44)
	head_frame.mesh = hfm
	head_frame.material_override = leg_mat
	head_frame.position.y = 1.12
	root.add_child(head_frame)
	# The open ground of the node: a dark bore hole ringed with broken rock and spoil.
	var hole := MeshInstance3D.new()
	var hcm := CylinderMesh.new()
	hcm.top_radius = 0.4
	hcm.bottom_radius = 0.4
	hcm.height = 0.02
	hole.mesh = hcm
	hole.material_override = _hole()
	hole.position.y = 0.012
	root.add_child(hole)
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		var chunk := Models.stack(root, "castle/rocks-small", 0.0, 0.32 + (k % 3) * 0.06)
		chunk.position += Vector3(cos(a) * 0.46, 0, sin(a) * 0.46)
		chunk.rotation.y = k * 1.3
		Models.tint(chunk, Color(0.55, 0.53, 0.5))
	# A big drill bit boring down into the node, on a shaft from a geared head up top.
	var steel := _mat(Color(0.55, 0.57, 0.6), 0.0)
	steel.metallic = 0.75
	steel.roughness = 0.35
	var drill := Node3D.new()
	drill.position.y = 0.2
	root.add_child(drill)
	var bit := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.36
	bm.bottom_radius = 0.03
	bm.height = 0.8
	bm.radial_segments = 6
	bit.mesh = bm
	bit.material_override = steel
	bit.position.y = 0.0  # its tip sunk into the ground
	drill.add_child(bit)
	for k in 3:  # the spiral flutes
		var fl := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.7 - k * 0.18, 0.04, 0.08)
		fl.mesh = fm
		fl.material_override = _mat(Color(0.4, 0.42, 0.45), 0.0)
		fl.position.y = 0.25 - k * 0.15
		fl.rotation.y = k * 1.05
		drill.add_child(fl)
	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.05
	sm.bottom_radius = 0.05
	sm.height = 0.9
	shaft.mesh = sm
	shaft.material_override = steel
	shaft.position.y = 0.6
	drill.add_child(shaft)
	_spin(drill, Vector3.UP, 7.0)
	_spin(drill, Vector3(0, 0.22, 0), 0.45, false, "bob")  # it bores in, lifts, bores again
	var wheel := MeshInstance3D.new()
	wheel.mesh = _gear_mesh
	wheel.position = Vector3(0, 1.22, 0)
	wheel.scale = Vector3.ONE * 1.3
	root.add_child(wheel)
	_spinners.append(wheel)
	var dust := GPUParticles3D.new()  # rock dust where the bit bites
	dust.amount = 10
	dust.lifetime = 1.0
	dust.draw_pass_1 = _smoke_mesh
	dust.process_material = _smoke_process
	dust.position.y = 0.05
	dust.scale = Vector3.ONE * 0.5
	root.add_child(dust)
	return root


## Town Hall: a stone keep with a banner; each tier adds a storey and more flags.
## Town Hall: a walled keep on a stone platform over 2×2 tiles – corner towers, a tall
## central keep with a gate, and banners. Tier 2 adds a storey and more flags.
## The model is built relative to the hall's top-left tile.
func _make_town_hall(tier: int) -> Node3D:
	var root := Node3D.new()
	var c := Node3D.new()
	c.position = Vector3(0.5, 0, 0.5)  # centre of the 2×2 footprint
	root.add_child(c)
	var plinth := Models.stack(c, "castle/tower-square-base", 0.0)
	plinth.scale = Vector3(1.95, 0.3, 1.95)
	var keep := Node3D.new()
	keep.position.y = 0.3
	keep.scale = Vector3.ONE * 0.95
	c.add_child(keep)
	var y := 0.0
	Models.stack(keep, "castle/tower-square-base", y)
	y += 1.0
	# Each storey is its own: plain windows, then flower boxes, a timber balcony, hanging
	# banners and at last a gilded cornice.
	var flower_cols := [Color(0.95, 0.4, 0.35), Color(1.0, 0.85, 0.3), Color(0.8, 0.5, 0.95), Color(1.0, 1.0, 1.0)]
	for i in tier:
		Models.stack(keep, "castle/tower-square-mid-windows" if i != 1 else "castle/tower-square-mid", y)
		match i:
			1:  # flower boxes under the windows
				for side in [-0.25, 0.25]:
					var fbox := MeshInstance3D.new()
					var fbm := BoxMesh.new()
					fbm.size = Vector3(0.26, 0.08, 0.1)
					fbox.mesh = fbm
					fbox.material_override = _mat(Color(0.45, 0.28, 0.15), 0.0)
					fbox.position = Vector3(side, y + 0.42, 0.53)
					keep.add_child(fbox)
					for k in 4:
						var fl := MeshInstance3D.new()
						var flm := SphereMesh.new()
						flm.radius = 0.035
						flm.height = 0.06
						fl.mesh = flm
						fl.material_override = _mat(flower_cols[(k + int(side > 0)) % 4], 0.2)
						fl.position = Vector3(side - 0.09 + k * 0.06, y + 0.49, 0.54)
						keep.add_child(fl)
			2:  # a timber balcony round the storey
				var bal := MeshInstance3D.new()
				var bam := BoxMesh.new()
				bam.size = Vector3(1.12, 0.06, 1.12)
				bal.mesh = bam
				bal.material_override = _mat(Color(0.48, 0.3, 0.17), 0.0)
				bal.position = Vector3(0, y + 0.08, 0)
				keep.add_child(bal)
				for k in 4:
					var rail := MeshInstance3D.new()
					var rlm := BoxMesh.new()
					rlm.size = Vector3(1.12, 0.12, 0.03) if k % 2 == 0 else Vector3(0.03, 0.12, 1.12)
					rail.mesh = rlm
					rail.material_override = _mat(Color(0.4, 0.25, 0.14), 0.0)
					rail.position = Vector3(0, y + 0.17, 0) + Vector3([0, 0.55, 0, -0.55][k], 0, [0.55, 0, -0.55, 0][k])
					keep.add_child(rail)
			3:  # long banners down the front
				for side in [-0.3, 0.3]:
					var bn := MeshInstance3D.new()
					var bnm := BoxMesh.new()
					bnm.size = Vector3(0.16, 0.7, 0.02)
					bn.mesh = bnm
					bn.material_override = _mat(Color(0.6, 0.2, 0.17), 0.0)
					bn.position = Vector3(side, y + 0.5, 0.52)
					keep.add_child(bn)
			4:  # a gilded cornice
				var cor := MeshInstance3D.new()
				var com := BoxMesh.new()
				com.size = Vector3(1.08, 0.07, 1.08)
				cor.mesh = com
				cor.material_override = _mat(Color(0.9, 0.7, 0.3), 0.3)
				cor.position = Vector3(0, y + 0.95, 0)
				keep.add_child(cor)
		y += 1.0
	Models.stack(keep, "castle/tower-square-top-roof-high", y)
	var gate := Models.stack(keep, "castle/gate", 0.0)
	gate.position.z = 0.52
	gate.rotation.y = PI / 2.0
	var flag := Models.stack(keep, "castle/flag-banner-long", y + 1.25, 0.9)
	flag.position.x = 0.1
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var t := Node3D.new()
		t.position = Vector3(corner.x * 0.72, 0.3, corner.y * 0.72)
		t.scale = Vector3.ONE * 0.48
		c.add_child(t)
		Models.stack(t, "castle/tower-hexagon-base", 0.0)
		Models.stack(t, "castle/tower-hexagon-mid", 1.3)
		Models.stack(t, "castle/tower-hexagon-roof", 2.6)
		if tier >= 2:
			Models.stack(t, "castle/flag-pennant", 3.6, 1.4)
	Models.naturalize(c, Models.STONE)
	# Colour: terracotta roofs, a timber gate and red banners over the pale stone.
	for r in c.find_children("*", "Node3D", true, false):
		var f: String = r.scene_file_path
		if f.contains("roof"):
			Models.naturalize(r, Color(0.56, 0.32, 0.26), 0.3, 0.35)  # weathered terracotta
		elif f.contains("flag"):
			Models.tint(r, Color(0.66, 0.24, 0.2))
	Models.naturalize(gate, Models.WOOD, 0.35, 0.3)
	# Every edge tile is an intake: a dark opening in the plinth and a blue arrow pointing in,
	# so belts visibly run into the hall from all sides.
	for t in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		var sx := Vector2(-1, 0) if t.x == 0 else Vector2(1, 0)
		var sz := Vector2(0, -1) if t.y == 0 else Vector2(0, 1)
		_port_arrow(root, sx, true, t.y, t.x)
		_port_arrow(root, sz, true, t.y, t.x)
		var tile := Node3D.new()
		tile.position = Vector3(t.x, 0, t.y)
		root.add_child(tile)
		_add_intake_holes(tile, [0 if t.x == 1 else 2, 1 if t.y == 1 else 3], 0.48)
	# Life around the keep: torches on the corner towers, gold-and-red shields on the walls,
	# smoke from a chimney, steps up to the gate, flower beds, barrels and crates.
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		_lantern(c, Vector3(corner.x * 0.72, 1.25, corner.y * 0.72) + Vector3(corner.x, 0, corner.y) * 0.13)
	var shield_red := _mat(Color(0.75, 0.14, 0.1), 0.0)
	var shield_gold := _mat(Color(0.92, 0.72, 0.3), 0.0)
	for side in [-1.0, 1.0]:
		var sh := MeshInstance3D.new()
		var shm := CylinderMesh.new()
		shm.top_radius = 0.12
		shm.bottom_radius = 0.12
		shm.height = 0.02
		shm.radial_segments = 6
		sh.mesh = shm
		sh.material_override = shield_red
		sh.position = Vector3(side * 0.26, 1.0 + 0.3 * tier, 0.49)
		sh.rotation.x = PI / 2.0
		c.add_child(sh)
		var boss := MeshInstance3D.new()
		var bsm := SphereMesh.new()
		bsm.radius = 0.035
		bsm.height = 0.05
		boss.mesh = bsm
		boss.material_override = shield_gold
		boss.position = sh.position + Vector3(0, 0, 0.015)
		c.add_child(boss)
	var chim := MeshInstance3D.new()
	var chm := BoxMesh.new()
	chm.size = Vector3(0.14, 0.4, 0.14)
	chim.mesh = chm
	chim.material_override = _mat(Color(0.55, 0.4, 0.33), 0.0)
	chim.position = Vector3(0.25, 0.3 + y * 0.95 + 0.4, -0.25)
	c.add_child(chim)
	var smoke := GPUParticles3D.new()
	smoke.amount = 10
	smoke.lifetime = 2.4
	smoke.draw_pass_1 = _smoke_mesh
	smoke.process_material = _smoke_process
	smoke.position = chim.position + Vector3(0, 0.3, 0)
	c.add_child(smoke)
	for k in 3:  # steps up to the gate
		var step := MeshInstance3D.new()
		var stm := BoxMesh.new()
		stm.size = Vector3(0.4 - k * 0.06, 0.05, 0.12)
		step.mesh = stm
		step.material_override = _mat(Color(0.7, 0.67, 0.62), 0.0)
		step.position = Vector3(0, 0.33 + k * 0.05, 0.98 - k * 0.07)
		c.add_child(step)
	for fb in [Vector3(-0.55, 0.32, 0.9), Vector3(0.55, 0.32, 0.9)]:
		_flowers(c, fb)
	_barrel(c, Vector3(0.9, 0.3, 0.35))
	_barrel(c, Vector3(0.88, 0.3, 0.12))
	_crate(c, Vector3(-0.9, 0.3, 0.3))
	_crate(c, Vector3(-0.88, 0.42, 0.3), 0.1, 0.5)
	return root


## Small props for buildings: a banded barrel, a crate, a hanging lantern and a flower bed.
func _barrel(parent: Node3D, pos: Vector3, scale := 1.0) -> void:
	var b := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.07 * scale
	bm.bottom_radius = 0.07 * scale
	bm.height = 0.18 * scale
	bm.radial_segments = 10
	b.mesh = bm
	b.material_override = _mat(Color(0.5, 0.32, 0.17), 0.0)
	b.position = pos + Vector3(0, 0.09 * scale, 0)
	parent.add_child(b)
	for y in [-0.05, 0.05]:
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.068 * scale
		tm.outer_radius = 0.078 * scale
		tm.rings = 4
		tm.ring_segments = 14
		band.mesh = tm
		band.material_override = _mat(Color(0.25, 0.24, 0.26), 0.0)
		band.position = b.position + Vector3(0, y * scale, 0)
		parent.add_child(band)


func _crate(parent: Node3D, pos: Vector3, size := 0.12, yaw := 0.0) -> void:
	var cr := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3.ONE * size
	cr.mesh = cm
	cr.material_override = _mat(Color(0.62, 0.45, 0.26), 0.0)
	cr.position = pos + Vector3(0, size / 2.0, 0)
	cr.rotation.y = yaw
	parent.add_child(cr)
	for k in 2:  # dark planks crossing its faces
		var slat := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(size * 1.02, size * 0.18, size * 1.02) if k == 0 else Vector3(size * 0.18, size * 1.02, size * 1.02)
		slat.mesh = sm
		slat.material_override = _mat(Color(0.38, 0.25, 0.13), 0.0)
		slat.position = cr.position
		slat.rotation.y = yaw
		parent.add_child(slat)


func _lantern(parent: Node3D, pos: Vector3) -> void:
	var cage := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.07, 0.1, 0.07)
	cage.mesh = cm
	cage.material_override = _mat(Color(0.2, 0.18, 0.17), 0.0)
	cage.position = pos
	parent.add_child(cage)
	var flame := MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.035
	fm.height = 0.07
	flame.mesh = fm
	flame.material_override = _mat(Color(1.0, 0.7, 0.3), 3.0)
	flame.position = pos
	parent.add_child(flame)
	_spin(flame, Vector3.ZERO, 0.0, true)


func _flowers(parent: Node3D, pos: Vector3) -> void:
	var bed := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.26, 0.06, 0.12)
	bed.mesh = bm
	bed.material_override = _mat(Color(0.3, 0.2, 0.12), 0.0)
	bed.position = pos + Vector3(0, 0.03, 0)
	parent.add_child(bed)
	var cols := [Color(0.95, 0.35, 0.3), Color(1.0, 0.85, 0.3), Color(0.85, 0.5, 0.95)]
	for k in 5:
		var fl := MeshInstance3D.new()
		var flm := SphereMesh.new()
		flm.radius = 0.025
		flm.height = 0.05
		fl.mesh = flm
		fl.material_override = _mat(cols[k % 3], 0.2)
		fl.position = pos + Vector3(-0.1 + k * 0.05, 0.08, (k % 2) * 0.04 - 0.02)
		parent.add_child(fl)


var _constructing := {}  # rising model -> SimBuilding
var _wood_belt_meshes := {}  ## tier-1 (wooden) belt meshes per shape
var _stone_belt_meshes := {}  ## tier-2 (stone and wood) belt meshes per shape
const BELT_TIER_STRIPES := [Color(0.45, 0.33, 0.2), Color(0.55, 0.55, 0.52), Color(0.5, 0.47, 0.5)]  ## wood, stone, a barely-there aether mauve
var _preview_belt_tier := 1  ## set while drawing the icon / ghost of a tier-2 or tier-3 belt
var _moving_belts := {}  # belt surface MeshInstance3D -> SimBelt / SimSplitter it shows
var _global_scroll := 0.0  # shared scroll of all moving belts (cells)
var _last_tick := -1
var _last_tick_time := 0.0


## Belts scroll only while the game runs and their item is moving; a belt whose item is
## stuck at its end (nothing takes it) stands still.
func _scroll_belts() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	if _world.tick != _last_tick:
		_last_tick = _world.tick
		_last_tick_time = now
	var running := now - _last_tick_time < 0.12  # ticks are arriving: not paused or over
	var step := get_process_delta_time() * SimBelt.SPEED * SimWorld.TICK_RATE / float(SimWorld.UNIT)
	if running:
		_global_scroll = fmod(_global_scroll + step, 100.0)
	for mi in _moving_belts.keys():
		if not is_instance_valid(mi):
			_moving_belts.erase(mi)
			continue
		var b = _moving_belts[mi]
		var stuck: bool = b.item != SimBuilding.Item.NONE and b.progress >= SimWorld.UNIT
		if not stuck:
			# All belts of a tier share one scroll, so the stripes line up across pieces;
			# faster tiers scroll faster.
			var f: float = b.speed() / float(SimBelt.SPEED) if b is SimBelt else 1.0
			(mi as MeshInstance3D).set_instance_shader_parameter("scroll", _global_scroll * f)


## A building under construction: dark scaffolding with the building rising inside it.
func _under_construction(model: Node3D, b: SimBuilding) -> Node3D:
	var root := Node3D.new()
	var rising := Node3D.new()
	rising.add_child(model)
	rising.scale = Vector3(1.0, 0.04, 1.0)
	root.add_child(rising)
	_constructing[rising] = b
	var scaffold := Models.stack(root, "td/wood-structure-high", 0.0)
	scaffold.scale = Vector3(1.0, 1.1, 1.0)
	if b is SimTownHall:
		scaffold.scale = Vector3(2.0, 1.8, 2.0)
		scaffold.position = Vector3(0.5, 0, 0.5)
	elif (b is SimFactory and not (b is SimArmory) and not (b is SimSmelter) and b.footprint().size() == 2):  # the long Ammo Factory
		scaffold.scale = Vector3(2.0, 1.3, 1.0)
		scaffold.position = Vector3(0.5, 0, 0)
	elif b.footprint().size() == 4:  # 2×2 buildings: the scaffolding covers all four tiles
		scaffold.scale = Vector3(2.0, 1.5, 2.0)
		scaffold.position = Vector3(0.5, 0, 0.5)  # the middle of the footprint, in the building's frame
	elif b.footprint().size() == 6:  # the 3×2 Smelter
		scaffold.scale = Vector3(3.0, 1.6, 2.0)
		scaffold.position = Vector3(1.0, 0, 0.5)
	elif b is SimPipe:  # a pipe is low: a small, low trestle of scaffolding
		scaffold.scale = Vector3(0.7, 0.35, 0.7)
	Models.tint(scaffold, Color(0.32, 0.26, 0.2))
	# The scaffolding stands in world space, so undo the building's own rotation for it.
	if not (b is SimTower):
		scaffold.rotation.y = -dir_yaw(b.dir)
	return root


## Splitter: a belt piece with a small timber housing, a turning cog and three glowing
## arrows for its outputs (front, left, right). Local +X is the belt's direction.
func _make_splitter(sp: SimSplitter) -> Node3D:
	var root := Node3D.new()
	var inner := Node3D.new()  # world-aligned: undo the rotation sync() gives the node
	inner.rotation.y = -dir_yaw(sp.dir) if sp != null else 0.0
	root.add_child(inner)
	if _splitter_box == null:
		_splitter_box = BoxMesh.new()
		_splitter_box.size = Vector3(0.9, 0.34, 0.9)
		_splitter_box.material = _mat(Color(0.46, 0.3, 0.17), 0.0)
	# Preview: input at the back (local -X), outputs front, left and right.
	var wooden := _splitter_wooden(sp)
	var mask := splitter_mask(sp) if sp != null else (1 | (1 << 2) | (2 << 4) | (1 << 6))
	for d in 4:
		var kind := (mask >> (d * 2)) & 3  # 1 = output, 2 = input, 3 = output the player shut
		if kind == 3:  # a shut output: a red cross on that side
			var red := _mat(Color(0.95, 0.2, 0.15), 1.5)
			for k in [-1.0, 1.0]:
				var bar := MeshInstance3D.new()
				var xm := BoxMesh.new()
				xm.size = Vector3(0.05, 0.04, 0.3)
				bar.mesh = xm
				bar.material_override = red
				var xv := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
				bar.transform = Transform3D(Basis(Vector3.UP, k * PI / 4.0), xv * 0.5 + Vector3(0, 0.12, 0))
				inner.add_child(bar)
		if kind == 0 or kind == 3:
			# Closed side: a rail along the edge, like the sides of a belt.
			var rail := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.08, 0.14, 0.92)
			rail.mesh = rm
			rail.material_override = _hole()
			var rv := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
			rail.transform = Transform3D(Basis(Vector3.UP, dir_yaw(d)), rv * 0.46 + Vector3(0, 0.07, 0))
			inner.add_child(rail)
			continue
		if kind == 2:
			# Input: an arrow out on the incoming belt, pointing in.
			var ia := MeshInstance3D.new()
			ia.mesh = _arrow_mesh
			_ensure_port_mats()
			ia.material_override = _port_mats["in"]
			ia.transform = Transform3D(Basis(Vector3.UP, dir_yaw((d + 2) % 4)) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 1.1),
				Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y) * 0.72 + Vector3(0, 0.3, 0))
			inner.add_child(ia)
		# Half a belt from the centre to that edge, running outward for outputs, inward for inputs.
		var flow := d if kind == 1 else (d + 2) % 4
		var stub := MeshInstance3D.new()
		stub.mesh = _railless_belt(wooden)
		if sp != null:
			_moving_belts[stub] = sp
		var off := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y) * 0.25
		stub.transform = Transform3D(Basis(Vector3.UP, dir_yaw(flow)) * Basis.from_scale(Vector3(0.5, 1, 1)), off)
		inner.add_child(stub)
		if kind == 1:
			var a := MeshInstance3D.new()
			a.mesh = _arrow_mesh
			_ensure_port_mats()
			a.material_override = _port_mats.out
			a.transform = Transform3D(Basis(Vector3.UP, dir_yaw(d)) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 1.1),
				Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y) * 0.36 + Vector3(0, 0.49, 0))
			inner.add_child(a)
	var tunnel := MeshInstance3D.new()  # dark inside of the housing: items vanish into it
	var tm := BoxMesh.new()
	tm.size = Vector3(0.56, 0.2, 0.56)
	tunnel.mesh = tm
	tunnel.material_override = _mat(Color(0.3, 0.2, 0.11), 0.0) if wooden else _hole()
	tunnel.position.y = 0.22
	inner.add_child(tunnel)
	var box := MeshInstance3D.new()
	box.mesh = _splitter_box
	box.position.y = 0.48  # raised: items run in underneath and come out the other side
	inner.add_child(box)
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var post := MeshInstance3D.new()  # corner posts carry the housing over the belt
		var pm := BoxMesh.new()
		pm.size = Vector3(0.12, 0.36, 0.12)
		post.mesh = pm
		post.material_override = _splitter_box.material
		post.position = Vector3(corner.x * 0.39, 0.18, corner.y * 0.39)
		inner.add_child(post)
	# A sturdy wooden crate: dark timber edges, iron corner caps and a lid plate on top.
	var frame_mat := _mat(Color(0.24, 0.15, 0.08), 0.0)
	var cap_mat := _mat(Color(0.3, 0.3, 0.32), 0.0)
	cap_mat.metallic = 0.7
	var top_y := 0.65
	for k in 4:
		var e := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.94, 0.07, 0.08)
		e.mesh = em
		e.material_override = frame_mat
		e.transform = Transform3D(Basis(Vector3.UP, k * PI / 2.0), Vector3(SimBuilding.DIRS[k].x, 0, SimBuilding.DIRS[k].y) * 0.43 + Vector3(0, top_y, 0))
		inner.add_child(e)
	for corner in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var capm := MeshInstance3D.new()
		var cbm := BoxMesh.new()
		cbm.size = Vector3(0.14, 0.1, 0.14)
		capm.mesh = cbm
		capm.material_override = cap_mat
		capm.position = Vector3(corner.x * 0.43, top_y + 0.01, corner.y * 0.43)
		inner.add_child(capm)
	var lid := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.6, 0.03, 0.6)
	lid.mesh = lm
	lid.material_override = _mat(Color(0.5, 0.33, 0.18), 0.0)
	lid.position.y = top_y
	inner.add_child(lid)
	# Painted on the lid: a bright arrow toward every open output (it pulses while it works),
	# a red cross toward every output the player shut.
	var live := _mat(Color(1.0, 0.72, 0.25), 2.4)  # yellow: outputs (blue is for inputs)
	var shut := _mat(Color(0.95, 0.2, 0.15), 1.6)
	for d in 4:
		var kind := (mask >> (d * 2)) & 3
		var dv := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
		if kind == 1 and sp != null:  # only on a built splitter: the preview shows no outputs yet
			var ar := MeshInstance3D.new()
			ar.mesh = _arrow_mesh
			ar.material_override = live
			ar.transform = Transform3D(Basis(Vector3.UP, dir_yaw(d)) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 1.5),
				dv * 0.2 + Vector3(0, top_y + 0.03, 0))
			inner.add_child(ar)
			_spin(ar, Vector3.ZERO, 0.0, true)
		elif kind == 3:
			for k in [-1.0, 1.0]:
				var bar := MeshInstance3D.new()
				var xm := BoxMesh.new()
				xm.size = Vector3(0.04, 0.03, 0.2)
				bar.mesh = xm
				bar.material_override = shut
				bar.transform = Transform3D(Basis(Vector3.UP, k * PI / 4.0), dv * 0.2 + Vector3(0, top_y + 0.03, 0))
				inner.add_child(bar)
	return root


## Which sides of a splitter are connected: 2 bits per side (index in DIRS),
## 1 = output (something there takes items from it), 2 = input (something feeds it).
func splitter_mask(sp: SimSplitter) -> int:
	var mask := 0
	for d in 4:
		var n: SimBuilding = _world.building_at(sp.cell + SimBuilding.DIRS[d])
		var kind := 0
		if n != null and (n is SimMiner or (not (n is SimTower) and n.front() == sp.cell)):
			kind = 2
		elif sp.is_closed(d):
			kind = 3  # shut by the player: always shown, connected or not
		elif n != null and sp.linked(_world, d):
			kind = 1
		mask |= kind << (d * 2)
	return mask


var _belt_no_rails: ArrayMesh


## The straight belt without its side rails, so splitter stubs flow seamlessly into the
## belts next to them.
func _railless_belt(wood := false) -> ArrayMesh:
	if wood:
		if _wood_belt_no_rails == null:
			_wood_belt_no_rails = (_wood_belt_meshes[BeltShapes.STRAIGHT] as ArrayMesh).duplicate() as ArrayMesh
			_wood_belt_no_rails.surface_remove(2)
		return _wood_belt_no_rails
	if _belt_no_rails == null:
		_belt_no_rails = (_belt_meshes[BeltShapes.STRAIGHT] as ArrayMesh).duplicate() as ArrayMesh
		_belt_no_rails.surface_remove(2)  # surface 2 = the rails
	return _belt_no_rails


var _wood_belt_no_rails: ArrayMesh


## Is a splitter joined to wooden (Mk1) belts? Then its floor and belt stubs are wooden too.
func _splitter_wooden(sp: SimSplitter) -> bool:
	if sp == null:
		return true
	for d in 4:
		var n := _world.building_at(sp.cell + SimBuilding.DIRS[d])
		if n is SimBelt:
			return n.tier == 1
	return true


var _splitter_box: BoxMesh


## Harvester: a lumber camp – a chopping stump with a spinning saw blade and stacked logs.
func _make_harvester() -> Node3D:
	# A goblin lumber camp: a timber chopping machine – a post with a turning gear drives an
	# arm that brings an axe blade down onto a log on the chopping stump – a lean-to shed
	# with stacked logs behind it, and split firewood at the front.
	var outer := Node3D.new()
	var root := Node3D.new()
	root.scale = Vector3.ONE * 1.3
	outer.add_child(root)
	var wood := _mat(Color(0.47, 0.31, 0.17), 0.0)
	var dark := _mat(Color(0.3, 0.2, 0.11), 0.0)
	var steel := _mat(Color(0.7, 0.72, 0.75), 0.0)
	steel.metallic = 0.8
	steel.roughness = 0.3
	var bark := _mat(Color(0.42, 0.27, 0.15), 0.0)
	var cut := _mat(Color(0.86, 0.7, 0.45), 0.0)
	# Lean-to shed at the back with a pile of logs under it.
	for x in [-0.34, 0.34]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.06, 0.62, 0.06)
		post.mesh = pm
		post.material_override = dark
		post.position = Vector3(x, 0.31, -0.36)
		root.add_child(post)
	# The roof: a slope of overlapping wooden shingles in a few shades, on a ridge beam,
	# with moss on the old boards and a little lantern under the eave.
	var roof := Node3D.new()
	roof.position = Vector3(0, 0.6, -0.27)
	roof.rotation.x = 0.38
	root.add_child(roof)
	var shingle_cols := [Color(0.55, 0.36, 0.2), Color(0.48, 0.3, 0.17), Color(0.6, 0.4, 0.22)]
	for row in 4:
		for col in 5:
			var sh := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(0.18, 0.025, 0.13)
			sh.mesh = shm
			sh.material_override = _mat(shingle_cols[(row + col) % 3], 0.0)
			sh.position = Vector3(-0.36 + col * 0.18 + (row % 2) * 0.05, 0.012 * row, -0.15 + row * 0.1)
			sh.rotation.z = ((row * 5 + col) % 3 - 1) * 0.04
			roof.add_child(sh)
	var ridge := MeshInstance3D.new()
	var rgm := BoxMesh.new()
	rgm.size = Vector3(0.9, 0.05, 0.05)
	ridge.mesh = rgm
	ridge.material_override = dark
	ridge.position = Vector3(0, 0.03, -0.18)
	roof.add_child(ridge)
	var moss := MeshInstance3D.new()
	var mm := BoxMesh.new()
	mm.size = Vector3(0.2, 0.03, 0.12)
	moss.mesh = mm
	moss.material_override = _mat(Color(0.33, 0.22, 0.13), 0.0)  # a patched, darker board
	moss.position = Vector3(0.22, 0.03, -0.05)
	roof.add_child(moss)
	var lamp := MeshInstance3D.new()
	var lsm := SphereMesh.new()
	lsm.radius = 0.035
	lsm.height = 0.07
	lamp.mesh = lsm
	lamp.material_override = _mat(Color(1.0, 0.7, 0.3), 3.0)
	lamp.position = Vector3(0.3, 0.5, -0.12)
	root.add_child(lamp)
	_spin(lamp, Vector3.ZERO, 0.0, true)
	var logs := Models.stack(root, "nature/log_stack", 0.0, 0.62)
	logs.position += Vector3(0, 0, -0.3)
	# The chopping stump with a log standing on it, ready to be split.
	var stump := Models.stack(root, "nature/stump_old", 0.0, 0.9)
	stump.position += Vector3(0.14, 0, 0.12)
	var block := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.07
	bm.bottom_radius = 0.075
	bm.height = 0.16
	bm.material = bark
	block.mesh = bm
	block.position = Vector3(0.14, 0.33, 0.12)
	root.add_child(block)
	var top_cut := MeshInstance3D.new()
	var tcm := CylinderMesh.new()
	tcm.top_radius = 0.066
	tcm.bottom_radius = 0.066
	tcm.height = 0.005
	top_cut.mesh = tcm
	top_cut.material_override = cut
	top_cut.position = Vector3(0.14, 0.415, 0.12)
	root.add_child(top_cut)
	# The machine: a post with a gear and a pivoting arm carrying the blade.
	var mpost := MeshInstance3D.new()
	var mpm := BoxMesh.new()
	mpm.size = Vector3(0.09, 0.78, 0.09)
	mpost.mesh = mpm
	mpost.material_override = wood
	mpost.position = Vector3(-0.3, 0.39, 0.12)
	root.add_child(mpost)
	var gear := MeshInstance3D.new()
	gear.mesh = _gear_mesh
	gear.scale = Vector3.ONE * 0.8
	gear.position = Vector3(-0.3, 0.5, 0.2)
	gear.rotation.x = PI / 2.0
	root.add_child(gear)
	_spin(gear, Vector3.UP, 3.0)
	var arm := Node3D.new()
	arm.position = Vector3(-0.3, 0.74, 0.12)
	root.add_child(arm)
	var beam := MeshInstance3D.new()
	var bem := BoxMesh.new()
	bem.size = Vector3(0.5, 0.05, 0.05)
	beam.mesh = bem
	beam.material_override = dark
	beam.position = Vector3(0.22, 0, 0)
	arm.add_child(beam)
	var blade := MeshInstance3D.new()
	var blm := BoxMesh.new()
	blm.size = Vector3(0.05, 0.16, 0.17)
	blade.mesh = blm
	blade.material_override = steel
	blade.position = Vector3(0.44, -0.09, 0)
	arm.add_child(blade)
	_spin(arm, Vector3(0, 0, 0.42), 1.1, false, "swing")
	# Split firewood at the front, and chips flying off the block.
	for k in 4:
		var piece := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.2, 0.05, 0.06)
		piece.mesh = fm
		piece.material_override = cut if k % 2 == 0 else bark
		piece.position = Vector3(0.22 + (k % 2) * 0.03, 0.03 + (k / 2) * 0.05, 0.36 - (k % 2) * 0.07)
		piece.rotation.y = 0.4 + k * 0.2
		root.add_child(piece)
	var chips := GPUParticles3D.new()
	chips.amount = 6
	chips.lifetime = 0.7
	var cpm := ParticleProcessMaterial.new()
	cpm.direction = Vector3(0, 1, 0)
	cpm.spread = 70.0
	cpm.initial_velocity_min = 0.5
	cpm.initial_velocity_max = 1.0
	cpm.gravity = Vector3(0, -3, 0)
	chips.process_material = cpm
	var chip_mesh := BoxMesh.new()
	chip_mesh.size = Vector3(0.03, 0.012, 0.025)
	chip_mesh.material = cut
	chips.draw_pass_1 = chip_mesh
	chips.position = Vector3(0.14, 0.42, 0.12)
	root.add_child(chips)
	return outer


## Goblin factory: stone house with a smoking chimney and a furnace door glowing in the recipe's color.
func _make_factory(recipe: String) -> Node3D:
	var root := _make_simple([], -1.0)
	var house := Models.stack(root, "castle/tower-square-base", 0.0)
	house.scale = Vector3(0.85, 0.72, 0.85)
	Models.naturalize(house, Models.STONE)
	var roof := Models.stack(root, "castle/tower-square-top-roof", 0.72)
	roof.scale = Vector3(0.9, 0.45, 0.9)
	Models.naturalize(roof, Models.SLATE)  # dark slate, not toy blue
	var chimney := MeshInstance3D.new()
	chimney.mesh = _chimney_mesh
	chimney.scale = Vector3(1.5, 1.6, 1.5)  # a tall, fat stack
	chimney.position = Vector3(-0.25, 1.2, -0.25)
	root.add_child(chimney)
	var furnace := MeshInstance3D.new()
	furnace.mesh = _furnace_mesh
	furnace.material_override = _furnace_mats.get(recipe, _furnace_mats.arrows)
	furnace.position = Vector3(0.44, 0.22, 0)
	furnace.rotation.y = PI / 2.0
	root.add_child(furnace)
	var smoke := GPUParticles3D.new()
	smoke.amount = 24
	smoke.lifetime = 3.0
	smoke.draw_pass_1 = _smoke_mesh
	smoke.process_material = _smoke_process
	smoke.scale = Vector3.ONE * 1.4
	smoke.position = Vector3(-0.25, 1.7, -0.25)
	root.add_child(smoke)
	_factory_works(root, Vector3(-0.47, 0.4, 0.15), Vector3(0.3, 0.0, 0.46))
	# Moving parts: a big gear turning on the wall and a hammer pounding on the roof.
	var gear := MeshInstance3D.new()
	gear.mesh = _gear_mesh
	gear.position = Vector3(-0.1, 0.45, 0.46)
	gear.rotation.x = PI / 2.0
	root.add_child(gear)
	_spin(gear, Vector3.UP, 2.5)
	var hammer := MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.14, 0.12, 0.2)
	hammer.mesh = hbm
	hammer.material_override = _mat(Color(0.3, 0.3, 0.33), 0.0)
	hammer.position = Vector3(0.2, 0.95, 0.15)
	root.add_child(hammer)
	_spin(hammer, Vector3(0, 0.16, 0), 1.4, false, "bob")
	# Lit factory windows on both long sides and a skylight strip: it should read as a works.
	var win_mat := _mat(Color(1.0, 0.78, 0.4), 1.8)
	var wm := BoxMesh.new()
	wm.size = Vector3(0.16, 0.13, 0.02)
	for side in [-1.0, 1.0]:
		for x in [-0.18, 0.12]:
			var wi := MeshInstance3D.new()
			wi.mesh = wm
			wi.material_override = win_mat
			wi.position = Vector3(x, 0.42, side * 0.43)
			root.add_child(wi)
	# Output port (front, +X): a chute with a glowing arrow pointing out.
	_ensure_port_mats()
	var chute := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.22, 0.1, 0.42)
	chute.mesh = cm
	chute.material_override = _port_mats.chute
	chute.position = Vector3(0.47, 0.06, 0)
	root.add_child(chute)
	_port_arrow(root, Vector2(1, 0), false)
	# Inputs (back and sides): a hopper at the back and small blue arrows pointing in.
	var hopper := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.2
	hm.bottom_radius = 0.09
	hm.height = 0.22
	hopper.mesh = hm
	hopper.material_override = _port_mats.chute
	hopper.position = Vector3(-0.42, 0.5, 0)
	root.add_child(hopper)
	_add_intake_holes(root, [2], 0.44)  # local -X: the input at the back
	_port_arrow(root, Vector2(-1, 0), true)  # the single input port, at the back
	return root


var _port_mats := {}


func _ensure_port_mats() -> void:
	if _port_mats.is_empty():
		_port_mats["chute"] = _mat(Color(0.12, 0.11, 0.1), 0.0)
		_port_mats["out"] = _mat(Color(1.0, 0.7, 0.25), 2.0)
		_port_mats["in"] = _mat(Color(0.45, 0.75, 1.0), 1.4)
var _warn_labels := {}  # tower cell -> Label3D "!" shown while the tower is out of ammo


## A pulsing red "!" above a tower that has run out of ammo.
func _empty_warning(c: Vector2i, on: bool, height := 2.6) -> void:
	var l: Label3D = _warn_labels.get(c)
	if l == null:
		if not on:
			return
		l = Label3D.new()
		l.text = "!"
		l.font_size = 96
		l.outline_size = 18
		l.modulate = Color(1.0, 0.2, 0.15)
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.pixel_size = 0.006
		add_child(l)
		_warn_labels[c] = l
	l.position = cell_to_world(c) + Vector3(0, height, 0)
	l.visible = on
	if on:
		l.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() / 150.0))


## Pulsing "!" over towers without ammo and factories without a recipe; stale ones go away.
func _update_warnings() -> void:
	var want := {}
	for c in _tower_tops:
		var t: SimTower = _world.buildings.get(c)
		if t != null and not t.has_ammo() and not _world.infinite_ammo and t.construction <= 0:
			want[c] = 2.6
	for b in _world.buildings.values():
		if b is SimFactory and b.recipe == "" and b.construction <= 0:
			want[b.cell] = 1.7
	for c in _warn_labels.keys():
		if not want.has(c):
			_warn_labels[c].queue_free()
			_warn_labels.erase(c)
	for c in want:
		_empty_warning(c, true, want[c])

## Buildings that stand on a stone foundation.
const FOUNDATION_KINDS := [SimGrid.Cell.TOWER, SimGrid.Cell.FACTORY, SimGrid.Cell.STOREHOUSE,
	SimGrid.Cell.ARMORY, SimGrid.Cell.ACADEMY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.SMELTER, SimGrid.Cell.EATER]
var _foundation_mat: StandardMaterial3D


## A low stone slab under a building; tiles = 2 for the wide ones (second tile is local +Z).
func _foundation(tiles: int) -> MeshInstance3D:
	if _foundation_mat == null:
		_foundation_mat = _mat(Color(0.36, 0.35, 0.33), 0.0)
		_foundation_mat.roughness = 0.95
	var m := BoxMesh.new()
	var mi := MeshInstance3D.new()
	if tiles == -2:  # the two-tile Ammo Factory: its cell and the tile in front (+X)
		m.size = Vector3(1.98, 0.07, 0.98)
		mi.position = Vector3(0.5, 0.035, 0)
	elif tiles == 4:  # 2×2 (the Item Forger): its cell, local +Z and the two tiles in front (+X)
		m.size = Vector3(1.98, 0.07, 1.98)
		mi.position = Vector3(0.5, 0.035, 0.5)
	elif tiles == 6:  # 3×2 (the Smelter): three deep along +X, two wide along +Z
		m.size = Vector3(2.98, 0.07, 1.98)
		mi.position = Vector3(1.0, 0.035, 0.5)
	else:
		m.size = Vector3(0.98, 0.07, 0.98 + (tiles - 1))
		mi.position = Vector3(0, 0.035, (tiles - 1) * 0.5)
	mi.mesh = m
	mi.material_override = _foundation_mat
	return mi


func _hole() -> StandardMaterial3D:
	if _hole_mat == null:
		_hole_mat = StandardMaterial3D.new()
		_hole_mat.albedo_color = Color(0.02, 0.02, 0.02)
		_hole_mat.roughness = 1.0
	return _hole_mat


## Dark openings low on the given sides (DIRS indices), where belts deliver into a building.
func _add_intake_holes(node: Node3D, sides: Array, dist: float) -> void:
	var m := BoxMesh.new()
	m.size = Vector3(0.06, 0.24, 0.38)  # a clear dark opening the items disappear into
	for d in sides:
		var hole := MeshInstance3D.new()
		hole.mesh = m
		hole.material_override = _hole()
		var v := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
		hole.transform = Transform3D(Basis(Vector3.UP, dir_yaw(d)), v * dist + Vector3(0, 0.1, 0))
		node.add_child(hole)


## Armory: two dark stone halls side by side (the second tile is local +Z), a mineral-blue
## furnace glow, hoppers at the back of both tiles and the output chute at the front of the first.
## Moving parts for the ammo factories: a spoked flywheel turning on the back wall (at
## wheel_at, facing -X) and a piston pumping up and down in its frame (at piston_at).
func _factory_works(root: Node3D, wheel_at: Vector3, piston_at: Vector3) -> void:
	var iron := _mat(Color(0.25, 0.25, 0.28), 0.0)
	iron.metallic = 0.7
	iron.roughness = 0.4
	var brass := _mat(Color(0.8, 0.58, 0.3), 0.0)
	brass.metallic = 0.8
	var wheel := Node3D.new()
	wheel.position = wheel_at
	wheel.rotation.z = PI / 2.0  # its axle along X
	root.add_child(wheel)
	var rim := MeshInstance3D.new()
	var rmm := TorusMesh.new()
	rmm.inner_radius = 0.17
	rmm.outer_radius = 0.21
	rmm.rings = 24
	rmm.ring_segments = 6
	rim.mesh = rmm
	rim.material_override = iron
	wheel.add_child(rim)
	for k in 3:
		var spoke := MeshInstance3D.new()
		var spm2 := BoxMesh.new()
		spm2.size = Vector3(0.4, 0.03, 0.03)
		spoke.mesh = spm2
		spoke.material_override = iron
		spoke.rotation.y = k * PI / 3.0
		wheel.add_child(spoke)
	var hub := MeshInstance3D.new()
	var hbm2 := CylinderMesh.new()
	hbm2.top_radius = 0.05
	hbm2.bottom_radius = 0.05
	hbm2.height = 0.08
	hub.mesh = hbm2
	hub.material_override = brass
	wheel.add_child(hub)
	_spin(wheel, Vector3.UP, 1.6)
	# The piston: two posts and a cap, the rod pumping between them.
	for side in [-1.0, 1.0]:
		var post := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.05, 0.5, 0.05)
		post.mesh = pbm
		post.material_override = iron
		post.position = piston_at + Vector3(0, 0.25, side * 0.09)
		root.add_child(post)
	var top_bar := MeshInstance3D.new()
	var tbm := BoxMesh.new()
	tbm.size = Vector3(0.07, 0.05, 0.24)
	top_bar.mesh = tbm
	top_bar.material_override = iron
	top_bar.position = piston_at + Vector3(0, 0.52, 0)
	root.add_child(top_bar)
	var rod := Node3D.new()
	rod.position = piston_at + Vector3(0, 0.08, 0)
	root.add_child(rod)
	var rod_m := MeshInstance3D.new()
	var rdm := CylinderMesh.new()
	rdm.top_radius = 0.025
	rdm.bottom_radius = 0.025
	rdm.height = 0.36
	rod_m.mesh = rdm
	rod_m.material_override = brass
	rod_m.position.y = 0.18
	rod.add_child(rod_m)
	var head := MeshInstance3D.new()
	var hdm := CylinderMesh.new()
	hdm.top_radius = 0.07
	hdm.bottom_radius = 0.07
	hdm.height = 0.07
	head.mesh = hdm
	head.material_override = iron
	rod.add_child(head)
	_spin(rod, Vector3(0, 0.16, 0), 1.4, false, "bob")


## The Ammo Factory, two tiles long: the workshop house on the first tile (intake at its
## back), and on the second a big trip hammer under a timber frame that slams down on a
## glowing billet on the anvil, a large cog turning beside it, and the output beyond.
func _make_ammo_factory_long(recipe: String) -> Node3D:
	var root := _make_factory(recipe)
	for c in root.get_children():  # the house's own ports: replaced by the long factory's
		if c is MeshInstance3D and (c as MeshInstance3D).material_override in [_port_mats.get("in"), _port_mats.get("out")]:
			c.queue_free()
	_port_arrow(root, Vector2(-1, 0), true)
	_port_arrow(root, Vector2(1, 0), false, 0.0, 1.0)
	var timber := _mat(Color(0.45, 0.3, 0.17), 0.0)
	var iron := _mat(Color(0.26, 0.26, 0.29), 0.0)
	iron.metallic = 0.7
	iron.roughness = 0.4
	var yard := MeshInstance3D.new()
	var ydm := BoxMesh.new()
	ydm.size = Vector3(0.9, 0.06, 0.9)
	yard.mesh = ydm
	yard.material_override = _mat(Color(0.42, 0.4, 0.38), 0.0)
	yard.position = Vector3(1.0, 0.03, 0)
	root.add_child(yard)
	for z in [-0.34, 0.34]:  # the frame
		var post := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(0.1, 1.15, 0.1)
		post.mesh = pbm
		post.material_override = timber
		post.position = Vector3(0.78, 0.58, z)
		root.add_child(post)
	var top := MeshInstance3D.new()
	var tpm := BoxMesh.new()
	tpm.size = Vector3(0.14, 0.1, 0.82)
	top.mesh = tpm
	top.material_override = timber
	top.position = Vector3(0.78, 1.15, 0)
	root.add_child(top)
	var anvil := MeshInstance3D.new()
	var avm := BoxMesh.new()
	avm.size = Vector3(0.34, 0.24, 0.26)
	anvil.mesh = avm
	anvil.material_override = iron
	anvil.position = Vector3(1.3, 0.15, 0)
	root.add_child(anvil)
	var billet := MeshInstance3D.new()
	var blm := BoxMesh.new()
	blm.size = Vector3(0.2, 0.06, 0.12)
	billet.mesh = blm
	billet.material_override = _furnace_mats.get(recipe, _furnace_mats.arrows)
	billet.position = Vector3(1.3, 0.3, 0)
	root.add_child(billet)
	_spin(billet, Vector3.ZERO, 0.0, true)
	# The trip hammer: a long arm on an axle in the frame, a heavy head at its far end.
	var pivot := Node3D.new()
	pivot.position = Vector3(0.78, 0.98, 0)
	root.add_child(pivot)
	var arm := MeshInstance3D.new()
	var arm_m := BoxMesh.new()
	arm_m.size = Vector3(0.62, 0.08, 0.08)
	arm.mesh = arm_m
	arm.material_override = timber
	arm.position = Vector3(0.3, 0, 0)
	pivot.add_child(arm)
	var head := MeshInstance3D.new()
	var hdm := BoxMesh.new()
	hdm.size = Vector3(0.22, 0.34, 0.26)
	head.mesh = hdm
	head.material_override = iron
	head.position = Vector3(0.55, -0.12, 0)
	pivot.add_child(head)
	var weight := MeshInstance3D.new()
	var wtm := BoxMesh.new()
	wtm.size = Vector3(0.16, 0.16, 0.16)
	weight.mesh = wtm
	weight.material_override = iron
	weight.position = Vector3(-0.14, 0, 0)
	pivot.add_child(weight)
	pivot.rotation.z = -0.25
	_spin(pivot, Vector3(0, 0, 0.45), 0.9, false, "swing")  # up and slam down, over and over
	var cog := MeshInstance3D.new()
	cog.mesh = _gear_mesh
	cog.position = Vector3(0.78, 0.62, 0.42)
	cog.rotation.x = PI / 2.0
	cog.scale = Vector3.ONE * 2.2
	root.add_child(cog)
	_spin(cog, Vector3.UP, 1.4)
	return root


## The Resource Eater (2×2): a big stone beast squatting on a plinth in the middle of its
## four tiles. Every edge tile has a framed feeding hole with a stone lip and a lolling
## tongue-chute leading up into the beast, so what the belts bring vanishes into it. The
## beast has a heavy hinged jaw that chomps while it is fed, fangs, tusks, horns, glowing
## eyes, a gold nose ring, a moss belly band, and a caged red life-crystal on a post
## behind it that shows what its meals become. Local frame: cell (0, 0); the footprint
## reaches +X and +Z, so the middle is (0.5, 0.5).
func _make_eater() -> Node3D:
	var root := Node3D.new()
	var mid := Vector3(0.5, 0, 0.5)
	var stone := _mat(Color(0.52, 0.49, 0.46), 0.0)
	var dark_stone := _mat(Color(0.36, 0.34, 0.33), 0.0)
	var moss := _mat(Color(0.33, 0.48, 0.26), 0.0)
	var bone := _mat(Color(0.94, 0.91, 0.82), 0.0)
	var maw := _mat(Color(0.25, 0.05, 0.06), 0.0)
	var tongue_m := _mat(Color(0.55, 0.2, 0.22), 0.0)
	var eye := _mat(Color(1.0, 0.82, 0.25), 3.0)
	var timber := _mat(Color(0.45, 0.3, 0.17), 0.0)
	var gold := _mat(Color(0.9, 0.68, 0.3), 0.0)
	gold.metallic = 0.8
	gold.roughness = 0.3
	# Feeding holes at every edge tile (where belts deliver), framed in timber.
	for z in [0.0, 1.0]:
		_tunnel(root, -0.42, z, -1.0, timber)
		_tunnel(root, 1.42, z, 1.0, timber)
	for x in [0.0, 1.0]:
		for side in [-1.0, 1.0]:
			var pivot := Node3D.new()
			pivot.position = Vector3(x, 0, 1.0 if side > 0 else 0.0)
			pivot.rotation.y = PI / 2.0 if side > 0 else -PI / 2.0
			root.add_child(pivot)
			_tunnel(pivot, -0.42, 0.0, -1.0, timber)
	# A low stone ring wall round the beast, with the feeding holes cut through it.
	var ring := MeshInstance3D.new()
	var rm := TorusMesh.new()
	rm.inner_radius = 0.78
	rm.outer_radius = 0.9
	rm.rings = 32
	rm.ring_segments = 6
	ring.mesh = rm
	ring.material_override = dark_stone
	ring.scale = Vector3(1, 1.4, 1)
	ring.position = mid + Vector3(0, 0.08, 0)
	root.add_child(ring)
	# The beast's body: a fat round trunk with a moss band.
	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.6
	bm.bottom_radius = 0.7
	bm.height = 0.55
	bm.radial_segments = 24
	body.mesh = bm
	body.material_override = stone
	body.position = mid + Vector3(0, 0.3, 0)
	root.add_child(body)
	var band := MeshInstance3D.new()
	var bdm := TorusMesh.new()
	bdm.inner_radius = 0.64
	bdm.outer_radius = 0.72
	bdm.rings = 32
	bdm.ring_segments = 6
	band.mesh = bdm
	band.material_override = moss
	band.scale = Vector3(1, 0.7, 1)
	band.position = mid + Vector3(0, 0.2, 0)
	root.add_child(band)
	# The open gullet on top, ringed with lower teeth.
	var gullet := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.48
	gm.bottom_radius = 0.48
	gm.height = 0.02
	gullet.mesh = gm
	gullet.material_override = maw
	gullet.position = mid + Vector3(0, 0.58, 0)
	root.add_child(gullet)
	for k in 14:
		var a := TAU * k / 14.0
		var tooth := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.0
		tm.bottom_radius = 0.055
		tm.height = 0.14
		tooth.mesh = tm
		tooth.material_override = bone
		tooth.position = mid + Vector3(cos(a) * 0.47, 0.65, sin(a) * 0.47)
		root.add_child(tooth)
	# Tongue-chutes: from each side's holes up the body into the gullet, so food goes in.
	for d in 4:
		var dv := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
		var chute := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(0.24, 0.035, 0.5)
		chute.mesh = cm
		chute.material_override = tongue_m
		chute.position = mid + dv * 0.62 + Vector3(0, 0.36, 0)
		chute.rotation.y = atan2(dv.x, dv.z)
		chute.rotate_object_local(Vector3.RIGHT, -0.75)
		root.add_child(chute)
	# The upper jaw: a great dome hinged at the back, with fangs, eyes, horns and a nose ring.
	var hinge := Node3D.new()
	hinge.position = mid + Vector3(-0.5, 0.6, 0)
	root.add_child(hinge)
	var jaw := MeshInstance3D.new()
	var jm := SphereMesh.new()
	jm.radius = 0.55
	jm.height = 0.5
	jm.is_hemisphere = true
	jm.radial_segments = 24
	jm.rings = 8
	jaw.mesh = jm
	jaw.material_override = stone
	jaw.position = Vector3(0.5, 0.0, 0)
	hinge.add_child(jaw)
	var brow := MeshInstance3D.new()
	var brm := BoxMesh.new()
	brm.size = Vector3(0.14, 0.1, 0.62)
	brow.mesh = brm
	brow.material_override = dark_stone
	brow.position = Vector3(0.88, 0.3, 0)
	hinge.add_child(brow)
	for k in 9:
		var a := PI * (k + 0.5) / 9.0 - PI / 2.0
		var fang := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.05
		fm.bottom_radius = 0.0
		fm.height = 0.15
		fang.mesh = fm
		fang.material_override = bone
		fang.position = Vector3(0.5 + cos(a) * 0.48, -0.06, sin(a) * 0.48)
		hinge.add_child(fang)
	for side in [-1.0, 1.0]:
		var e := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.08
		em.height = 0.16
		e.mesh = em
		e.material_override = eye
		e.position = Vector3(0.86, 0.22, side * 0.2)
		hinge.add_child(e)
		var horn := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = 0.0
		hm.bottom_radius = 0.08
		hm.height = 0.36
		horn.mesh = hm
		horn.material_override = bone
		horn.position = Vector3(0.42, 0.48, side * 0.3)
		horn.rotation = Vector3(side * 0.6, 0, 0.3)
		hinge.add_child(horn)
		var tusk := MeshInstance3D.new()
		var tkm := CylinderMesh.new()
		tkm.top_radius = 0.0
		tkm.bottom_radius = 0.06
		tkm.height = 0.28
		tusk.mesh = tkm
		tusk.material_override = bone
		tusk.position = mid + Vector3(0.52, 0.62, side * 0.42)
		tusk.rotation = Vector3(side * 0.5, 0, -0.45)
		root.add_child(tusk)
	var nose := MeshInstance3D.new()
	var nm := TorusMesh.new()
	nm.inner_radius = 0.05
	nm.outer_radius = 0.08
	nm.rings = 16
	nose.mesh = nm
	nose.material_override = gold
	nose.position = Vector3(1.02, 0.1, 0)
	nose.rotation.z = PI / 2.0
	hinge.add_child(nose)
	hinge.rotation.z = 0.32
	_spin(hinge, Vector3(0, 0, 0.32), 2.0, false, "swing")  # chomp, chomp
	# Behind it: a post with an iron cage round a glowing red life-crystal.
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.08, 1.2, 0.08)
	post.mesh = pm
	post.material_override = timber
	post.position = Vector3(-0.3, 0.6, 1.3)
	root.add_child(post)
	var crystal := MeshInstance3D.new()
	crystal.mesh = Models.crystal_cluster_mesh(Color(1.0, 0.25, 0.3), 0.16, 2.2)
	crystal.position = Vector3(-0.3, 1.2, 1.3)
	root.add_child(crystal)
	_spin(crystal, Vector3.ZERO, 0.0, true)
	var cage := MeshInstance3D.new()
	var cgm := TorusMesh.new()
	cgm.inner_radius = 0.14
	cgm.outer_radius = 0.16
	cgm.rings = 16
	cage.mesh = cgm
	cage.material_override = dark_stone
	cage.position = Vector3(-0.3, 1.3, 1.3)
	cage.rotation.x = PI / 2.0
	root.add_child(cage)
	# A little pile of gnawed bones by the ring wall.
	for k in 3:
		var bn := MeshInstance3D.new()
		var bnm := CylinderMesh.new()
		bnm.top_radius = 0.025
		bnm.bottom_radius = 0.025
		bnm.height = 0.22
		bn.mesh = bnm
		bn.material_override = bone
		bn.position = Vector3(1.3 - k * 0.05, 0.05, -0.3 + k * 0.06)
		bn.rotation = Vector3(PI / 2.0, k * 0.9, 0)
		root.add_child(bn)
	return root


func _make_armory(recipe: String) -> Node3D:
	var root := _make_factory(recipe)  # first tile: a factory body with its ports
	for c in root.get_children():
		if c is MeshInstance3D and (c as MeshInstance3D).material_override == _port_mats.get("in"):
			if c.position.z != 0.0 or c.position.x > 0.0:
				c.queue_free()  # side inputs: the armory's inputs are at the back of both tiles
	var hall := Models.stack(root, "castle/tower-square-base", 0.0)
	hall.scale = Vector3(0.85, 0.85, 0.85)
	hall.position.z = 1.0
	var roof := Models.stack(root, "castle/tower-square-top-roof-high", 0.85)
	roof.scale = Vector3(0.9, 0.5, 0.9)
	roof.position.z = 1.0
	var bridge := MeshInstance3D.new()  # joins the two halls into one building
	var bm := BoxMesh.new()
	bm.size = Vector3(0.7, 0.55, 0.4)
	bridge.mesh = bm
	bridge.material_override = _port_mats.chute
	bridge.position = Vector3(0, 0.28, 0.5)
	root.add_child(bridge)
	var hopper := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.2
	hm.bottom_radius = 0.09
	hm.height = 0.22
	hopper.mesh = hm
	hopper.material_override = _port_mats.chute
	hopper.position = Vector3(-0.42, 0.5, 1.0)
	root.add_child(hopper)
	_port_arrow(root, Vector2(-1, 0), true, 1.0)
	var works := recipe == "item_works"  # the Item Forger: violet forge light, wooden roof
	var glow := _mat(Color(0.85, 0.55, 1.0) if works else Color(0.35, 0.7, 1.0), 2.5)
	for z in [0.0, 1.0]:
		var f := MeshInstance3D.new()
		f.mesh = _furnace_mesh
		f.material_override = glow
		f.position = Vector3(0.44, 0.22, z)
		f.rotation.y = PI / 2.0
		root.add_child(f)
	Models.naturalize(hall, Models.STONE)
	Models.naturalize(roof, Models.WOOD if works else PLUS_RED, 0.0 if works else 0.25, 0.25)
	if not works:  # both halls of the Plus under the same matte red
		for r in root.find_children("*", "Node3D", true, false):
			if (r as Node3D).scene_file_path.contains("roof"):
				Models.naturalize(r, PLUS_RED, 0.25, 0.25)
	return root


## The Arcane Ammo Factory's magic: a crystal floating over the roofs inside two turning
## rune rings, glowing runes on the walls, a rune circle at the output and sparks rising.
func _arcane_touch(root: Node3D) -> void:
	var arcane := Color(0.2, 0.6, 1.0)  # the minerals' light blue, like the magic ammo
	var rune := _mat(arcane, 1.4)
	var top := Vector3(0.5, 2.35, 0.5)
	var crystal := MeshInstance3D.new()
	crystal.mesh = Models.crystal_cluster_mesh(arcane, 0.28, 1.8)
	crystal.position = top
	root.add_child(crystal)
	_spin(crystal, Vector3.UP * 0.12, 0.35, false, "bob")
	_spin(crystal, Vector3.UP, 0.8)
	for k in 2:
		var ring := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.34 + 0.12 * k
		tm.outer_radius = 0.37 + 0.12 * k
		tm.rings = 32
		tm.ring_segments = 6
		ring.mesh = tm
		ring.material_override = rune
		ring.position = top + Vector3(0, 0.12, 0)
		ring.rotation = Vector3(0.5 if k == 0 else -0.4, 0, 0.3 if k == 0 else -0.5)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(ring)
		_spin(ring, Vector3.UP if k == 0 else Vector3(1, 1, 0), 1.2 if k == 0 else -0.9)
	# Glowing runes on the front walls of both halls.
	for z in [0.0, 1.0]:
		for i in 3:
			var r := MeshInstance3D.new()
			var rm := BoxMesh.new()
			rm.size = Vector3(0.02, 0.1 if i != 1 else 0.16, 0.05)
			r.mesh = rm
			r.material_override = rune
			r.position = Vector3(1.29, 0.75 + (0.04 if i == 1 else 0.0), z - 0.14 + 0.14 * i)
			r.rotation.x = [0.5, 0.0, -0.5][i]
			root.add_child(r)
			_spin(r, Vector3.ZERO, 0.0, true)
	# A rune circle glowing on the ground in front of the output.
	var circle := MeshInstance3D.new()
	var cm := TorusMesh.new()
	cm.inner_radius = 0.22
	cm.outer_radius = 0.25
	cm.rings = 32
	cm.ring_segments = 4
	circle.mesh = cm
	circle.material_override = rune
	circle.scale = Vector3(1, 0.15, 1)
	circle.position = Vector3(1.55, 0.02, 0.0)
	root.add_child(circle)
	_spin(circle, Vector3.UP, 0.6)
	# Little blue sparks drifting up from the crystal.
	var sparks := GPUParticles3D.new()
	sparks.amount = 24
	sparks.lifetime = 1.8
	var sm := SphereMesh.new()
	sm.radius = 0.025
	sm.height = 0.05
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = _mat(arcane, 2.5)
	sparks.draw_pass_1 = sm
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.35
	pm.direction = Vector3.UP
	pm.spread = 30.0
	pm.initial_velocity_min = 0.15
	pm.initial_velocity_max = 0.35
	pm.gravity = Vector3(0, 0.1, 0)
	pm.scale_min = 0.5
	pm.scale_max = 1.2
	sparks.process_material = pm
	sparks.position = top
	root.add_child(sparks)


## A 2×2 building made from an older, smaller model: the model is scaled up and moved to
## the middle of the four tiles, its own port arrows are dropped, and new ones mark the two
## intakes behind the back row and the output in front of the front row (local +X).
func _as_big(model: Node3D, scale: Vector3, offset: Vector3, has_output := true) -> Node3D:
	var root := Node3D.new()
	for ch in model.get_children():
		if ch is MeshInstance3D and (ch as MeshInstance3D).mesh == _arrow_mesh:
			ch.free()
	model.scale = scale
	model.position = offset
	root.add_child(model)
	_port_arrow(root, Vector2(-1, 0), true)
	_port_arrow(root, Vector2(-1, 0), true, 1.0)
	if has_output:
		_port_arrow(root, Vector2(1, 0), false, 0.0, 1.0)
	return root


var _lava: ShaderMaterial


var _lava_stream: ShaderMaterial


## Lava falling down a wall: ragged edges, flowing from the top of the quad to its bottom.
func _lava_stream_mat() -> ShaderMaterial:
	if _lava_stream == null:
		_lava_stream = ShaderMaterial.new()
		_lava_stream.shader = load("res://view/shaders/lava.gdshader")
		_lava_stream.set_shader_parameter("stream", true)
		_lava_stream.set_shader_parameter("flow_speed", 0.9)
	return _lava_stream


## Flowing lava (view/shaders/lava.gdshader), shared by every stream and pool.
func _lava_mat() -> ShaderMaterial:
	if _lava == null:
		_lava = ShaderMaterial.new()
		_lava.shader = load("res://view/shaders/lava.gdshader")
	return _lava


## A dark, framed hole low in a wall where a belt runs in (end -1, the back) or out (+1, the
## front), at local x (the wall) and z (the row), with a stub of belt running into it.
func _tunnel(root: Node3D, x: float, z: float, end: float, frame_mat: Material) -> void:
	var hole := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(0.06, 0.3, 0.5)
	hole.mesh = hm
	hole.material_override = _hole()
	hole.position = Vector3(x, 0.17, z)
	root.add_child(hole)
	for zz in [-0.29, 0.29]:
		var post := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.1, 0.4, 0.08)
		post.mesh = pm
		post.material_override = frame_mat
		post.position = Vector3(x + end * 0.02, 0.2, z + zz)
		root.add_child(post)
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(0.12, 0.08, 0.68)
	lintel.mesh = lm
	lintel.material_override = frame_mat
	lintel.position = Vector3(x + end * 0.02, 0.42, z)
	root.add_child(lintel)
	var stub := MeshInstance3D.new()
	stub.mesh = _railless_belt(true)
	stub.transform = Transform3D(Basis.from_scale(Vector3(0.3, 1, 1)), Vector3(x + end * 0.12, 0, z))
	root.add_child(stub)


## Ammo Factory (2×2): a goblin workshop. One line runs straight through it along its first
## row: the belt disappears into a dark, timber-framed hole at the back and the ammo comes
## out of another at the front. A forge glows in the recipe's colour, a chimney smokes, a
## big gear turns on the side wall and a hammer pounds on the anvil on the roof deck.
## Local frame: the cell is (0, 0); front is +X, the second column is +Z.
func _make_ammo_factory(recipe: String) -> Node3D:
	var root := Node3D.new()
	_ensure_port_mats()
	_port_arrow(root, Vector2(-1, 0), true)              # the single intake
	_port_arrow(root, Vector2(1, 0), false, 0.0, 1.0)    # the output
	var mid := Vector3(0.5, 0, 0.5)
	var timber := _mat(Color(0.42, 0.28, 0.16), 0.0)
	var dark_timber := _mat(Color(0.3, 0.2, 0.12), 0.0)
	var iron := _mat(Color(0.25, 0.24, 0.26), 0.0)
	iron.metallic = 0.6
	# The hall: a stone ground floor and a timber upper floor under a terracotta roof.
	var hall := Models.stack(root, "castle/tower-square-base", 0.0)
	hall.scale = Vector3(1.75, 0.62, 1.75)
	hall.position = mid
	Models.naturalize(hall, Color(0.72, 0.66, 0.56), 0.0, 0.7)
	var upper := MeshInstance3D.new()
	var um := BoxMesh.new()
	um.size = Vector3(1.6, 0.42, 1.6)
	upper.mesh = um
	upper.material_override = _mat(Color(0.85, 0.78, 0.62), 0.0)  # plaster between the beams
	upper.position = mid + Vector3(0, 0.83, 0)
	root.add_child(upper)
	for x in [-0.78, -0.26, 0.26, 0.78]:  # half-timbering on both long faces
		for z in [-0.81, 0.81]:
			var beam := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.07, 0.44, 0.03)
			beam.mesh = bm
			beam.material_override = timber
			beam.position = mid + Vector3(x, 0.83, z)
			root.add_child(beam)
			var side_beam := MeshInstance3D.new()
			side_beam.mesh = bm
			side_beam.material_override = timber
			side_beam.position = mid + Vector3(z, 0.83, x)
			side_beam.rotation.y = PI / 2.0
			root.add_child(side_beam)
	var roof := Models.stack(root, "castle/tower-square-top-roof", 1.04)
	roof.scale = Vector3(1.8, 0.5, 1.8)
	roof.position = mid + Vector3(0, 1.04, 0)
	Models.naturalize(roof, Color(0.52, 0.27, 0.18), 0.4, 0.5)
	# The tunnels: dark holes framed in timber, low on the back and front of the first row.
	for end in [-1.0, 1.0]:
		var x: float = 0.5 + end * 0.86
		var hole := MeshInstance3D.new()
		var hm := BoxMesh.new()
		hm.size = Vector3(0.06, 0.3, 0.5)
		hole.mesh = hm
		hole.material_override = _hole()
		hole.position = Vector3(x, 0.17, 0)
		root.add_child(hole)
		for zz in [-0.29, 0.29]:  # door posts
			var post := MeshInstance3D.new()
			var pm := BoxMesh.new()
			pm.size = Vector3(0.1, 0.4, 0.08)
			post.mesh = pm
			post.material_override = dark_timber
			post.position = Vector3(x + end * 0.02, 0.2, zz)
			root.add_child(post)
		var lintel := MeshInstance3D.new()
		var lm := BoxMesh.new()
		lm.size = Vector3(0.12, 0.08, 0.68)
		lintel.mesh = lm
		lintel.material_override = dark_timber
		lintel.position = Vector3(x + end * 0.02, 0.42, 0)
		root.add_child(lintel)
		var stub := MeshInstance3D.new()  # a bit of belt running into the hole
		stub.mesh = _railless_belt(true)
		stub.transform = Transform3D(Basis.from_scale(Vector3(0.3, 1, 1)), Vector3(x + end * 0.12, 0, 0))
		root.add_child(stub)
	# The forge: glowing doors on the second row, in the recipe's colour.
	for k in 2:
		var glow := MeshInstance3D.new()
		glow.mesh = _furnace_mesh
		glow.material_override = _furnace_mats.get(recipe, _furnace_mats.arrows)
		glow.position = Vector3(1.37, 0.24, 0.55 + k * 0.4)
		glow.rotation.y = PI / 2.0
		glow.scale = Vector3(0.7, 0.9, 1)
		root.add_child(glow)
		_spin(glow, Vector3.ZERO, 0.0, true)
	# Chimney with smoke.
	var chimney := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.34, 1.2, 0.34)
	chimney.mesh = cm
	chimney.material_override = _mat(Color(0.55, 0.4, 0.33), 0.0)
	chimney.position = Vector3(0.0, 1.7, 0.95)
	root.add_child(chimney)
	var cap_ring := MeshInstance3D.new()
	var crm := BoxMesh.new()
	crm.size = Vector3(0.42, 0.08, 0.42)
	cap_ring.mesh = crm
	cap_ring.material_override = _mat(Color(0.3, 0.26, 0.24), 0.0)
	cap_ring.position = Vector3(0.0, 2.3, 0.95)
	root.add_child(cap_ring)
	var smoke := GPUParticles3D.new()
	smoke.amount = 30
	smoke.lifetime = 3.2
	smoke.draw_pass_1 = _smoke_mesh
	smoke.process_material = _smoke_process
	smoke.scale = Vector3.ONE * 1.6
	smoke.position = Vector3(0.0, 2.4, 0.95)
	root.add_child(smoke)
	_factory_works(root, Vector3(-0.47, 0.42, 0.25), Vector3(1.47, 0.0, 0.95))
	# A big gear turning on the side wall.
	var gear := MeshInstance3D.new()
	gear.mesh = _gear_mesh
	gear.position = Vector3(0.75, 0.45, 1.39)
	gear.rotation.x = PI / 2.0
	gear.scale = Vector3.ONE * 1.6
	root.add_child(gear)
	_spin(gear, Vector3.UP, 2.0)
	_barrel(root, Vector3(1.25, 0, 1.25))
	_barrel(root, Vector3(1.05, 0, 1.32), 0.85)
	_crate(root, Vector3(-0.32, 0, 1.25), 0.14, 0.3)
	_lantern(root, Vector3(1.4, 0.55, 0.42))
	# An anvil on a roof deck at the front, and a hammer pounding it.
	var deck := MeshInstance3D.new()
	var dm := BoxMesh.new()
	dm.size = Vector3(0.5, 0.06, 0.5)
	deck.mesh = dm
	deck.material_override = timber
	deck.position = Vector3(1.2, 1.08, 0.5)
	root.add_child(deck)
	var anvil := MeshInstance3D.new()
	var am := BoxMesh.new()
	am.size = Vector3(0.2, 0.12, 0.12)
	anvil.mesh = am
	anvil.material_override = iron
	anvil.position = Vector3(1.2, 1.17, 0.5)
	root.add_child(anvil)
	var arm := Node3D.new()
	arm.position = Vector3(1.0, 1.42, 0.5)
	root.add_child(arm)
	var handle := MeshInstance3D.new()
	var hbm := BoxMesh.new()
	hbm.size = Vector3(0.3, 0.04, 0.04)
	handle.mesh = hbm
	handle.material_override = timber
	handle.position = Vector3(0.15, 0, 0)
	arm.add_child(handle)
	var head := MeshInstance3D.new()
	var hhm := BoxMesh.new()
	hhm.size = Vector3(0.1, 0.12, 0.16)
	head.mesh = hhm
	head.material_override = iron
	head.position = Vector3(0.3, -0.04, 0)
	arm.add_child(head)
	_spin(arm, Vector3(0, 0, 0.45), 1.6, false, "swing")
	return root


const PLUS_RED := Color(0.27, 0.2, 0.46)  ## Arcane Ammo Factory roofs: a deep arcane violet


## Smelter (3×2): a stone smelting hall under a steep roof, a round furnace tower at its front,
## a tall smoking chimney. Ore arrives through two intakes on the long side, one at each end.
## A crane beside the furnace lifts a ladle of molten iron and tips it,
## and the lava pours into a glowing casting pit at the front, next to the output hole.
## Fresh ingots cool on a rack. Local frame: the cell is (0, 0); front is +X (three tiles
## deep), the second row is +Z.
func _make_smelter() -> Node3D:
	var root := Node3D.new()
	_ensure_port_mats()
	_port_arrow(root, Vector2(0, 1), true, 1.0)
	_port_arrow(root, Vector2(0, 1), true, 1.0, 2.0)
	_port_arrow(root, Vector2(1, 0), false, 0.0, 2.0)
	var stone := _mat(Color(0.46, 0.43, 0.46), 0.0)
	var dark := _mat(Color(0.26, 0.24, 0.27), 0.0)
	var iron := _mat(Color(0.3, 0.3, 0.33), 0.0)
	iron.metallic = 0.7
	iron.roughness = 0.4
	var timber := _mat(Color(0.5, 0.3, 0.16), 0.0)
	var roof_wood := _mat(Color(0.72, 0.42, 0.2), 0.0)
	var lava := _lava_mat()
	var wall := _mat(Color(0.55, 0.5, 0.47), 0.0)
	var glow := _mat(Color(1.0, 0.55, 0.2), 2.2)
	# A cobbled work yard only at the front, where the iron is cast.
	var yard := MeshInstance3D.new()
	var ym := BoxMesh.new()
	ym.size = Vector3(1.05, 0.04, 1.9)
	yard.mesh = ym
	yard.material_override = stone
	yard.position = Vector3(1.98, 0.02, 0.5)
	root.add_child(yard)
	# The smelting hall over the back two rows: stone walls, timber corner posts, a steep
	# gable roof, glowing windows along both long sides and a door at the back.
	var hall := MeshInstance3D.new()
	var hlm := BoxMesh.new()
	hlm.size = Vector3(1.7, 0.72, 1.86)
	hall.mesh = hlm
	hall.material_override = wall
	hall.position = Vector3(0.4, 0.36, 0.5)
	root.add_child(hall)
	for cx in [-0.45, 1.25]:
		for cz in [-0.43, 1.43]:
			var cp := MeshInstance3D.new()
			var cpb := BoxMesh.new()
			cpb.size = Vector3(0.1, 0.76, 0.1)
			cp.mesh = cpb
			cp.material_override = timber
			cp.position = Vector3(cx, 0.38, cz)
			root.add_child(cp)
	var roof := MeshInstance3D.new()
	var rfm := PrismMesh.new()
	rfm.size = Vector3(2.04, 0.62, 1.86)
	roof.mesh = rfm
	roof.material_override = roof_wood
	roof.rotation.y = PI / 2.0
	roof.position = Vector3(0.4, 1.03, 0.5)
	root.add_child(roof)
	# Roof detail: rows of darker shingles down both slopes, a timber ridge beam, barge
	# boards along the gable ends and a little louvred vent on the ridge.
	var shingle := _mat(Color(0.58, 0.32, 0.16), 0.0)
	var slope := atan2(0.62, 1.02)
	for side in [-1.0, 1.0]:
		for k in 4:
			var t := (k + 0.35) / 4.0
			var sh := MeshInstance3D.new()
			var shm := BoxMesh.new()
			shm.size = Vector3(1.92, 0.025, 0.07)
			sh.mesh = shm
			sh.material_override = shingle
			sh.position = Vector3(0.4, 0.72 + 0.62 * t + 0.015, 0.5 + side * 1.02 * (1.0 - t))
			sh.rotation.x = side * slope
			root.add_child(sh)
		for gx in [-0.53, 1.33]:  # barge boards on the gable ends
			var bb := MeshInstance3D.new()
			var bbm2 := BoxMesh.new()
			bbm2.size = Vector3(0.06, 0.05, 1.22)
			bb.mesh = bbm2
			bb.material_override = timber
			bb.position = Vector3(gx, 1.04, 0.5 + side * 0.51)
			bb.rotation.x = side * slope
			root.add_child(bb)
	var ridge_beam := MeshInstance3D.new()
	var rbm := BoxMesh.new()
	rbm.size = Vector3(1.98, 0.08, 0.1)
	ridge_beam.mesh = rbm
	ridge_beam.material_override = timber
	ridge_beam.position = Vector3(0.4, 1.35, 0.5)
	root.add_child(ridge_beam)
	var vent := MeshInstance3D.new()
	var vm := BoxMesh.new()
	vm.size = Vector3(0.24, 0.18, 0.24)
	vent.mesh = vm
	vent.material_override = timber
	vent.position = Vector3(0.55, 1.45, 0.5)
	root.add_child(vent)
	var vent_glow := MeshInstance3D.new()
	var vgm := BoxMesh.new()
	vgm.size = Vector3(0.26, 0.05, 0.2)
	vent_glow.mesh = vgm
	vent_glow.material_override = glow
	vent_glow.position = Vector3(0.55, 1.45, 0.5)
	root.add_child(vent_glow)
	var vent_cap := MeshInstance3D.new()
	var vcm := PrismMesh.new()
	vcm.size = Vector3(0.36, 0.14, 0.34)
	vent_cap.mesh = vcm
	vent_cap.material_override = roof_wood
	vent_cap.rotation.y = PI / 2.0
	vent_cap.position = Vector3(0.55, 1.61, 0.5)
	root.add_child(vent_cap)
	for wz in [-0.44, 1.44]:
		for wx in [0.45, 0.9]:
			var win := MeshInstance3D.new()
			var wm := BoxMesh.new()
			wm.size = Vector3(0.2, 0.22, 0.04)
			win.mesh = wm
			win.material_override = glow
			win.position = Vector3(wx, 0.42, wz)
			root.add_child(win)
	var door := MeshInstance3D.new()
	var drm := BoxMesh.new()
	drm.size = Vector3(0.04, 0.42, 0.32)
	door.mesh = drm
	door.material_override = timber
	door.position = Vector3(-0.46, 0.21, 0.5)
	root.add_child(door)
	# The furnace: a fat round tower at the front of the hall, banded with iron, with a
	# dome and a glowing mouth facing the casting yard.
	var fx := 1.3
	var body := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 0.4
	bm.bottom_radius = 0.46
	bm.height = 1.5
	bm.radial_segments = 20
	body.mesh = bm
	body.material_override = dark
	body.position = Vector3(fx, 0.75, 0.5)
	root.add_child(body)
	for y in [0.35, 0.8, 1.25]:
		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42 + (1.5 - y) * 0.04
		tm.outer_radius = tm.inner_radius + 0.06
		tm.rings = 8
		tm.ring_segments = 28
		band.mesh = tm
		band.material_override = iron
		band.scale = Vector3(1, 0.5, 1)
		band.position = Vector3(fx, y, 0.5)
		root.add_child(band)
	var dome := MeshInstance3D.new()
	var dmm := SphereMesh.new()
	dmm.radius = 0.42
	dmm.height = 0.5
	dmm.radial_segments = 20
	dmm.rings = 8
	dome.mesh = dmm
	dome.material_override = stone
	dome.position = Vector3(fx, 1.5, 0.5)
	root.add_child(dome)
	var mouth := MeshInstance3D.new()
	var mm := CylinderMesh.new()
	mm.top_radius = 0.17
	mm.bottom_radius = 0.17
	mm.height = 0.04
	mouth.mesh = mm
	mouth.material_override = lava
	mouth.position = Vector3(fx + 0.45, 0.4, 0.5)
	mouth.rotation.z = PI / 2.0
	root.add_child(mouth)
	_spin(mouth, Vector3.ZERO, 0.0, true)
	# The chimney: tall and round, out of the back of the roof, smoking.
	var ch := MeshInstance3D.new()
	var chm := CylinderMesh.new()
	chm.top_radius = 0.13
	chm.bottom_radius = 0.17
	chm.height = 1.6
	ch.mesh = chm
	ch.material_override = dark
	ch.position = Vector3(-0.1, 1.3, 0.95)
	root.add_child(ch)
	var cap := MeshInstance3D.new()
	var cpm := CylinderMesh.new()
	cpm.top_radius = 0.17
	cpm.bottom_radius = 0.17
	cpm.height = 0.08
	cap.mesh = cpm
	cap.material_override = iron
	cap.position = Vector3(-0.1, 2.12, 0.95)
	root.add_child(cap)
	var smoke := GPUParticles3D.new()
	smoke.amount = 14
	smoke.lifetime = 2.6
	smoke.draw_pass_1 = _smoke_mesh
	smoke.process_material = _smoke_process
	smoke.position = Vector3(-0.1, 2.2, 0.95)
	root.add_child(smoke)
	# Intakes on the long side, one at each end: tunnels into the hall wall and the yard.
	for ix in [0.0, 2.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(ix, 0, 1)
		pivot.rotation.y = PI / 2.0  # the tunnel's outward -X faces the long side (+Z)
		root.add_child(pivot)
		_tunnel(pivot, -0.42, 0.0, -1.0, timber)
	# The casting pit at the front of the first row: a stone ring around glowing iron.
	var pit := MeshInstance3D.new()
	var ptm := TorusMesh.new()
	ptm.inner_radius = 0.2
	ptm.outer_radius = 0.32
	ptm.rings = 8
	ptm.ring_segments = 20
	pit.mesh = ptm
	pit.material_override = dark
	pit.scale = Vector3(1, 0.5, 1)
	pit.position = Vector3(2.0, 0.1, 0.05)
	root.add_child(pit)
	var pool := MeshInstance3D.new()
	var plm := CylinderMesh.new()
	plm.top_radius = 0.22
	plm.bottom_radius = 0.22
	plm.height = 0.02
	pool.mesh = plm
	pool.material_override = lava
	pool.position = Vector3(2.0, 0.1, 0.05)
	root.add_child(pool)
	_tunnel(root, 2.42, 0.0, 1.0, timber)
	# The crane: a post with a boom; the ladle swings up and tips, pouring into the pit.
	var mast := MeshInstance3D.new()
	var mstm := BoxMesh.new()
	mstm.size = Vector3(0.1, 1.3, 0.1)
	mast.mesh = mstm
	mast.material_override = timber
	mast.position = Vector3(2.3, 0.65, 0.55)
	root.add_child(mast)
	var boom := Node3D.new()
	boom.position = Vector3(2.3, 1.25, 0.55)
	root.add_child(boom)
	var beam := MeshInstance3D.new()
	var bbm := BoxMesh.new()
	bbm.size = Vector3(0.07, 0.07, 0.7)
	beam.mesh = bbm
	beam.material_override = timber
	beam.position = Vector3(0, 0, -0.3)
	boom.add_child(beam)
	var chain := MeshInstance3D.new()
	var chnm := BoxMesh.new()
	chnm.size = Vector3(0.02, 0.4, 0.02)
	chain.mesh = chnm
	chain.material_override = iron
	chain.position = Vector3(-0.3, -0.2, -0.55)
	boom.add_child(chain)
	var ladle := Node3D.new()
	ladle.position = Vector3(-0.3, -0.45, -0.55)
	boom.add_child(ladle)
	var bowl := MeshInstance3D.new()
	var blm := CylinderMesh.new()
	blm.top_radius = 0.16
	blm.bottom_radius = 0.1
	blm.height = 0.16
	bowl.mesh = blm
	bowl.material_override = iron
	ladle.add_child(bowl)
	var melt := MeshInstance3D.new()
	var mlm := CylinderMesh.new()
	mlm.top_radius = 0.14
	mlm.bottom_radius = 0.14
	mlm.height = 0.02
	melt.mesh = mlm
	melt.material_override = lava
	melt.position.y = 0.07
	ladle.add_child(melt)
	ladle.rotation.x = 0.5  # tipped toward the pit
	var pour := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.08, 0.62)
	pour.mesh = pq
	pour.material_override = _lava_stream_mat()
	pour.position = Vector3(2.0, 0.42, 0.06)
	pour.rotation.y = PI / 2.0
	root.add_child(pour)
	_spin(boom, Vector3(0, 0.25, 0), 0.25, false, "swing")  # the crane works slowly to and fro
	# Fresh ingots on a rack in the front of the second row, a barrel and a crate.
	var rack := MeshInstance3D.new()
	var rkm := BoxMesh.new()
	rkm.size = Vector3(0.5, 0.06, 0.4)
	rack.mesh = rkm
	rack.material_override = timber
	rack.position = Vector3(2.0, 0.1, 0.95)
	root.add_child(rack)
	var ingot := ItemView.ingot_mesh(ItemView.IRON_BAR)
	for k in 6:
		var bar := MeshInstance3D.new()
		bar.mesh = ingot
		bar.position = Vector3(1.88 + (k % 2) * 0.24, 0.16 + (k / 4) * 0.08, 0.82 + ((k / 2) % 2) * 0.26)
		root.add_child(bar)
	_barrel(root, Vector3(2.35, 0.08, -0.32), 0.9)
	return root


## The Item Forger: a 2×2 arcane forge, nothing like the ammo factories. A wide hexagon
## dais with a glowing rune ring, four rune pillars on its corners, a violet hexagon spire
## in the middle and a big crystal floating over it inside two tilted halos.
## Local frame: the cell is (0, 0); the footprint reaches +X (front) and +Z (right).
func _make_item_works() -> Node3D:
	var root := Node3D.new()
	_ensure_port_mats()
	_port_arrow(root, Vector2(-1, 0), true)  # inputs at the back of the back row; no output
	_port_arrow(root, Vector2(-1, 0), true, 1.0)
	var violet := Color(0.75, 0.45, 1.0)
	var glow := _mat(violet, 2.6)
	var stone := _mat(Color(0.22, 0.2, 0.26), 0.0)
	var dark := _mat(Color(0.3, 0.27, 0.35), 0.0)
	var mid_pt := Vector3(0.5, 0, 0.5)
	var dais := MeshInstance3D.new()
	var dm := CylinderMesh.new()
	dm.top_radius = 0.88
	dm.bottom_radius = 0.95
	dm.height = 0.16
	dm.radial_segments = 6
	dais.mesh = dm
	dais.material_override = stone
	dais.position = mid_pt + Vector3(0, 0.08, 0)
	root.add_child(dais)
	for r in [0.78, 0.55]:
		var ring := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = r - 0.04
		rm.outer_radius = r
		rm.rings = 6
		rm.ring_segments = 32
		ring.mesh = rm
		ring.material_override = glow
		ring.scale = Vector3(1, 0.25, 1)
		ring.position = mid_pt + Vector3(0, 0.17, 0)
		root.add_child(ring)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var off := Vector3(cos(a), 0, sin(a)) * 0.82
		var pil := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.14, 0.7, 0.14)
		pil.mesh = pm
		pil.material_override = dark
		pil.position = mid_pt + off + Vector3(0, 0.45, 0)
		root.add_child(pil)
		var cap := MeshInstance3D.new()
		var capm := BoxMesh.new()
		capm.size = Vector3(0.2, 0.06, 0.2)
		cap.mesh = capm
		cap.material_override = stone
		cap.position = pil.position + Vector3(0, 0.38, 0)
		root.add_child(cap)
		var tip := MeshInstance3D.new()
		tip.mesh = Models.crystal_cluster_mesh(violet, 0.22, 2.4)
		tip.position = cap.position + Vector3(0, 0.03, 0)
		root.add_child(tip)
	var base := Models.stack(root, "castle/tower-hexagon-base", 0.0)
	base.scale = Vector3(1.0, 0.9, 1.0)
	base.position = mid_pt + Vector3(0, 0.16, 0)
	var mid := Models.stack(root, "castle/tower-hexagon-mid", 0.9)
	mid.scale = Vector3(0.9, 0.7, 0.9)
	mid.position = mid_pt + Vector3(0, 1.06, 0)
	Models.naturalize(base, Color(0.32, 0.29, 0.38))
	Models.naturalize(mid, Color(0.32, 0.29, 0.38))
	var crystal := MeshInstance3D.new()
	var cm := SphereMesh.new()
	cm.radius = 0.3
	cm.height = 1.0
	cm.radial_segments = 6
	cm.rings = 2
	crystal.mesh = cm
	crystal.material_override = glow
	crystal.position = mid_pt + Vector3(0, 2.55, 0)
	root.add_child(crystal)
	for k in 2:
		var halo := MeshInstance3D.new()
		var hm := TorusMesh.new()
		hm.inner_radius = 0.44 + k * 0.12
		hm.outer_radius = 0.48 + k * 0.12
		halo.mesh = hm
		halo.material_override = glow
		halo.position = crystal.position
		halo.rotation = Vector3(0.4 - k * 0.8, k * 0.9, 0)
		root.add_child(halo)
		_spin(halo, Vector3(0, 1, 0), 0.8 + k * 0.5)
	_spin(crystal, Vector3.UP, 1.2)
	_crate(root, Vector3(1.35, 0, -0.35), 0.13, 0.5)
	_crate(root, Vector3(1.38, 0.13, -0.33), 0.1, 0.9)
	_barrel(root, Vector3(-0.38, 0, 1.38))
	# Lava wells up in a glowing bowl on the spire's top and pours down three of its faces,
	# flowing from the top to the bottom, into a molten ring on the dais.
	var lava := _lava_mat()
	var bowl := MeshInstance3D.new()
	var bwm := CylinderMesh.new()
	bwm.top_radius = 0.36
	bwm.bottom_radius = 0.3
	bwm.height = 0.04
	bowl.mesh = bwm
	bowl.material_override = lava
	bowl.position = mid_pt + Vector3(0, 1.72, 0)
	root.add_child(bowl)
	var stream_mat := _lava_stream_mat()
	for i in 3:
		var a := TAU * i / 3.0 + PI / 6.0
		var out := Vector3(cos(a), 0, sin(a))
		var stream := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.2, 1.56)
		stream.mesh = qm
		stream.material_override = stream_mat
		stream.position = mid_pt + out * 0.47 + Vector3(0, 0.96, 0)
		stream.rotation.y = atan2(out.x, out.z)  # facing out from the spire
		root.add_child(stream)
		var lip := MeshInstance3D.new()  # where it spills over the top edge
		var lpm := BoxMesh.new()
		lpm.size = Vector3(0.2, 0.05, 0.14)
		lip.mesh = lpm
		lip.material_override = lava
		lip.position = mid_pt + out * 0.42 + Vector3(0, 1.74, 0)
		lip.rotation.y = atan2(out.x, out.z)
		root.add_child(lip)
	# The lava moat round the spire: a channel of molten rock between an inner and an outer
	# kerb of cut stones, with a few cooling lumps of crust drifting in it.
	var moat := MeshInstance3D.new()
	var mtm := TorusMesh.new()
	mtm.inner_radius = 0.52
	mtm.outer_radius = 0.66
	mtm.rings = 8
	mtm.ring_segments = 36
	moat.mesh = mtm
	moat.material_override = lava
	moat.scale = Vector3(1, 0.08, 1)
	moat.position = mid_pt + Vector3(0, 0.17, 0)
	root.add_child(moat)
	var kerb := _mat(Color(0.3, 0.27, 0.3), 0.0)
	for ring_r in [0.5, 0.69]:
		var n := 14 if ring_r < 0.6 else 20
		for k in n:
			var a := TAU * k / n
			var block := MeshInstance3D.new()
			var kbm := BoxMesh.new()
			kbm.size = Vector3(0.12, 0.07, 0.07)
			block.mesh = kbm
			block.material_override = kerb
			block.position = mid_pt + Vector3(cos(a) * ring_r, 0.2, sin(a) * ring_r)
			block.rotation.y = -a + PI / 2.0
			root.add_child(block)
	var crust := _mat(Color(0.18, 0.1, 0.08), 0.0)
	for k in 6:
		var a := TAU * k / 6.0 + 0.4
		var lump := MeshInstance3D.new()
		var lmm := SphereMesh.new()
		lmm.radius = 0.04
		lmm.height = 0.04
		lump.mesh = lmm
		lump.material_override = crust
		lump.position = mid_pt + Vector3(cos(a) * 0.59, 0.19, sin(a) * 0.59)
		root.add_child(lump)
	# Two framed holes at the back where the belts deliver, and a copper water inlet on the
	# side (local -Z) of the first tile, with a blue sight glass: a pipe on the tile next to
	# it joins it, flange to flange. An arrow on the ground marks it as an input.
	_port_arrow(root, Vector2(0, -1), true)
	var frame_mat := _mat(Color(0.28, 0.25, 0.3), 0.0)
	_tunnel(root, -0.42, 0.0, -1.0, frame_mat)
	_tunnel(root, -0.42, 1.0, -1.0, frame_mat)
	var copper := _mat(Color(0.72, 0.45, 0.25), 0.0)
	copper.metallic = 0.75
	copper.roughness = 0.35
	var inlet := MeshInstance3D.new()
	var ilm := CylinderMesh.new()
	ilm.top_radius = 0.095
	ilm.bottom_radius = 0.095
	ilm.height = 0.3
	inlet.mesh = ilm
	inlet.material_override = copper
	inlet.position = Vector3(0.0, 0.24, -0.36)
	inlet.rotation.x = PI / 2.0
	root.add_child(inlet)
	for zz in [-0.48, -0.26]:
		var fl := MeshInstance3D.new()
		var flm := CylinderMesh.new()
		flm.top_radius = 0.125
		flm.bottom_radius = 0.125
		flm.height = 0.05
		fl.mesh = flm
		fl.material_override = copper
		fl.position = Vector3(0.0, 0.24, zz)
		fl.rotation.x = PI / 2.0
		root.add_child(fl)
	var sight := MeshInstance3D.new()
	var sgm := CylinderMesh.new()
	sgm.top_radius = 0.1
	sgm.bottom_radius = 0.1
	sgm.height = 0.07
	sight.mesh = sgm
	sight.material_override = _mat(Color(0.35, 0.7, 1.0), 1.4)
	sight.position = Vector3(0.0, 0.24, -0.37)
	sight.rotation.x = PI / 2.0
	root.add_child(sight)
	return root


## Which sides of a pipe join another pipe or a pump: bit d for direction d (E, S, W, N).
func _pipe_mask(c: Vector2i) -> int:
	var m := 0
	for d in 4:
		var n: SimBuilding = _world.building_at(c + SimBuilding.DIRS[d])
		if n is SimPipe or n is SimPump:
			m |= 1 << d
		elif n is SimWorkshop and c == n.cell + SimBuilding.DIRS[(n.dir + 3) % 4]:
			m |= 1 << d  # the Item Forger's water inlet: the pipe runs right into it
	return m


var _pipe_mat: StandardMaterial3D
var _water_mat: StandardMaterial3D


## A pipe: a joint in the middle and an arm to every connected side. A pipe with water
## shows a blue band at the joint.
func _make_pipe(mask: int, wet: bool) -> Node3D:
	# Copper pipes on little timber trestles: a compact joint with a sight glass that shows
	# blue when water runs through, arms to each joined side, flanges at the tile edges.
	if _pipe_mat == null:
		_pipe_mat = _mat(Color(0.72, 0.45, 0.25), 0.0)
		_pipe_mat.metallic = 0.75
		_pipe_mat.roughness = 1.0
		_water_mat = _mat(Color(0.35, 0.7, 1.0), 1.4)
	var flange_mat := _mat(Color(0.5, 0.3, 0.17), 0.0)
	flange_mat.metallic = 0.6
	var root := Node3D.new()
	var joint := MeshInstance3D.new()
	var jm := CylinderMesh.new()
	jm.top_radius = 0.14
	jm.bottom_radius = 0.14
	jm.height = 0.24
	joint.mesh = jm
	joint.material_override = _pipe_mat
	joint.position.y = 0.24
	root.add_child(joint)
	var glass := MeshInstance3D.new()
	var gm := CylinderMesh.new()
	gm.top_radius = 0.145
	gm.bottom_radius = 0.145
	gm.height = 0.07
	glass.mesh = gm
	glass.material_override = _water_mat if wet else _mat(Color(0.2, 0.22, 0.25), 0.0)
	glass.position.y = 0.24
	root.add_child(glass)
	var post := MeshInstance3D.new()
	var pm := BoxMesh.new()
	pm.size = Vector3(0.08, 0.12, 0.08)
	post.mesh = pm
	post.material_override = _mat(Color(0.42, 0.28, 0.16), 0.0)
	post.position.y = 0.06
	root.add_child(post)
	if mask == 0:
		mask = 0b0101  # a lone pipe lies east–west
	for d in 4:
		if mask & (1 << d) == 0:
			continue
		var dv := Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y)
		var rot := Vector3(PI / 2.0, 0, 0) if d % 2 == 1 else Vector3(0, 0, PI / 2.0)
		var arm := MeshInstance3D.new()
		var am := CylinderMesh.new()
		am.top_radius = 0.095
		am.bottom_radius = 0.095
		am.height = 0.5
		arm.mesh = am
		arm.material_override = _pipe_mat
		arm.position = dv * 0.25 + Vector3(0, 0.24, 0)
		arm.rotation = rot
		root.add_child(arm)
		var flange := MeshInstance3D.new()
		var flm := CylinderMesh.new()
		flm.top_radius = 0.125
		flm.bottom_radius = 0.125
		flm.height = 0.05
		flange.mesh = flm
		flange.material_override = flange_mat
		flange.position = dv * 0.46 + Vector3(0, 0.24, 0)
		flange.rotation = rot
		root.add_child(flange)
	return root


## Water pump: a timber mill race. A big wooden water wheel turns beside a stone pump
## house; water pours from a flume over the wheel and splashes into a trough below.
func _make_pump() -> Node3D:
	var outer := Node3D.new()
	var root := Node3D.new()
	root.scale = Vector3.ONE * 1.6  # a big mill race over its two tiles (the second is local +Z)
	root.position.z = 0.5
	outer.add_child(root)
	var wood := _mat(Color(0.5, 0.33, 0.18), 0.0)
	var dark := _mat(Color(0.32, 0.21, 0.12), 0.0)
	var water := _mat(Color(0.35, 0.7, 1.0), 1.2)
	water.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water.albedo_color = Color(0.4, 0.75, 1.0, 0.8)
	# The pump house: stone below, a timber gable roof.
	var house := Models.stack(root, "castle/tower-square-base", 0.0)
	house.scale = Vector3(0.5, 0.55, 0.5)
	house.position = Vector3(-0.18, 0, -0.15)
	Models.naturalize(house, Color(0.68, 0.64, 0.58), 0.0, 0.6)
	var roof := Models.stack(root, "castle/tower-square-top-roof", 0.55)
	roof.scale = Vector3(0.55, 0.4, 0.55)
	roof.position = Vector3(-0.18, 0.55, -0.15)
	Models.naturalize(roof, Color(0.55, 0.3, 0.2), 0.4, 0.4)
	# The flume: a wooden channel from the house out over the wheel, full of water.
	var flume := MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.12, 0.06, 0.5)
	flume.mesh = fm
	flume.material_override = wood
	flume.position = Vector3(0.22, 0.78, -0.05)
	root.add_child(flume)
	var flume_water := MeshInstance3D.new()
	var fwm := BoxMesh.new()
	fwm.size = Vector3(0.08, 0.02, 0.48)
	flume_water.mesh = fwm
	flume_water.material_override = water
	flume_water.position = Vector3(0.22, 0.82, -0.05)
	root.add_child(flume_water)
	# The water wheel: a rim, spokes and paddles, turning around the X axis.
	var wheel := Node3D.new()
	wheel.position = Vector3(0.22, 0.42, 0.22)
	root.add_child(wheel)
	for side in [-0.07, 0.07]:
		var rim := MeshInstance3D.new()
		var rm := TorusMesh.new()
		rm.inner_radius = 0.3
		rm.outer_radius = 0.35
		rm.rings = 16
		rm.ring_segments = 6
		rim.mesh = rm
		rim.material_override = dark
		rim.position.x = side
		rim.rotation.z = PI / 2.0
		wheel.add_child(rim)
	for k in 8:
		var a := TAU * k / 8.0
		var spoke := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.04, 0.62, 0.04)
		spoke.mesh = sm
		spoke.material_override = wood
		spoke.rotation.x = a
		wheel.add_child(spoke)
		var paddle := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(0.2, 0.03, 0.12)
		paddle.mesh = pm
		paddle.material_override = wood
		paddle.position = Vector3(0, cos(a) * 0.36, sin(a) * 0.36)
		paddle.rotation.x = a
		wheel.add_child(paddle)
	var axle := MeshInstance3D.new()
	var axm := CylinderMesh.new()
	axm.top_radius = 0.04
	axm.bottom_radius = 0.04
	axm.height = 0.36
	axle.mesh = axm
	axle.material_override = dark
	axle.rotation.z = PI / 2.0
	wheel.add_child(axle)
	_spin(wheel, Vector3(1, 0, 0), -2.2)
	# Water pouring off the flume onto the wheel, and the trough it splashes into.
	var fall := MeshInstance3D.new()
	var fam := BoxMesh.new()
	fam.size = Vector3(0.09, 0.42, 0.05)
	fall.mesh = fam
	fall.material_override = water
	fall.position = Vector3(0.22, 0.6, 0.2)
	root.add_child(fall)
	_spin(fall, Vector3.ZERO, 0.0, true)
	var trough := MeshInstance3D.new()
	var tm := BoxMesh.new()
	tm.size = Vector3(0.3, 0.1, 0.5)
	trough.mesh = tm
	trough.material_override = _mat(Color(0.55, 0.53, 0.5), 0.0)
	trough.position = Vector3(0.22, 0.05, 0.25)
	root.add_child(trough)
	var pool := MeshInstance3D.new()
	var plm := BoxMesh.new()
	plm.size = Vector3(0.24, 0.02, 0.44)
	pool.mesh = plm
	pool.material_override = water
	pool.position = Vector3(0.22, 0.1, 0.25)
	root.add_child(pool)
	var splash := GPUParticles3D.new()
	splash.amount = 10
	splash.lifetime = 0.6
	var spm := ParticleProcessMaterial.new()
	spm.direction = Vector3(0, 1, 0)
	spm.spread = 60.0
	spm.initial_velocity_min = 0.4
	spm.initial_velocity_max = 0.8
	spm.gravity = Vector3(0, -3, 0)
	splash.process_material = spm
	var drop := SphereMesh.new()
	drop.radius = 0.02
	drop.height = 0.04
	drop.material = water
	splash.draw_pass_1 = drop
	splash.position = Vector3(0.22, 0.12, 0.2)
	root.add_child(splash)
	# The one outlet: on the land side of the pump house, where the pipes join.
	_ensure_port_mats()
	_port_arrow(outer, Vector2(0, -1), false)
	var oc := _mat(Color(0.72, 0.45, 0.25), 0.0)
	oc.metallic = 0.75
	var spout := MeshInstance3D.new()
	var spo := CylinderMesh.new()
	spo.top_radius = 0.095
	spo.bottom_radius = 0.095
	spo.height = 0.24
	spout.mesh = spo
	spout.material_override = oc
	spout.position = Vector3(0, 0.24, -0.36)
	spout.rotation.x = PI / 2.0
	outer.add_child(spout)
	return outer

## War Academy: a war school over two tiles – a long lecture hall with windows and a door,
## a bell tower with a banner at one end, and a small training yard with archery targets.
func _make_academy() -> Node3D:
	var root := Node3D.new()
	var hall := Node3D.new()
	hall.position.z = 0.5  # centre of the two tiles (the second is local +Z)
	root.add_child(hall)
	for z in [-0.42, 0.0, 0.42]:
		var part := Models.stack(hall, "castle/tower-square-mid-windows", 0.0)
		part.scale = Vector3(0.7, 0.75, 0.46)
		part.position.z = z
	var door := Models.stack(hall, "castle/tower-square-mid-door", 0.0)
	door.scale = Vector3(0.72, 0.75, 0.3)
	var roof := Models.stack(hall, "castle/tower-square-top-roof", 0.75)
	roof.scale = Vector3(0.75, 0.55, 1.35)
	var bell := Node3D.new()
	bell.position = Vector3(-0.1, 0, 0.62)
	bell.scale = Vector3.ONE * 0.45
	hall.add_child(bell)
	Models.stack(bell, "castle/tower-square-base", 0.0)
	Models.stack(bell, "castle/tower-square-mid-windows", 1.0)
	Models.stack(bell, "castle/tower-square-mid-windows", 2.0)
	Models.stack(bell, "castle/tower-square-top-roof-high", 3.0)
	Models.stack(bell, "castle/flag-banner-long", 4.4, 1.3)
	Models.naturalize(hall, Models.STONE)
	Models.naturalize(roof, Color(0.5, 0.22, 0.19), 0.3, 0.35)  # a muted war-red roof
	Models.naturalize(bell, Models.STONE)
	for r in bell.find_children("*", "Node3D", true, false):
		var f: String = r.scene_file_path
		if f.contains("roof"):
			Models.naturalize(r, Color(0.5, 0.22, 0.19), 0.3, 0.35)
		elif f.contains("flag"):
			Models.tint(r, Color(0.6, 0.2, 0.17))
	# Long red war banners down the front, crossed spears, and training dummies.
	var red := _mat(Color(0.56, 0.18, 0.15), 0.0)
	var gold := _mat(Color(0.9, 0.7, 0.3), 0.0)
	for z in [-0.18, 0.18]:
		var banner := MeshInstance3D.new()
		var bnm := BoxMesh.new()
		bnm.size = Vector3(0.02, 0.5, 0.16)
		banner.mesh = bnm
		banner.material_override = red
		banner.position = Vector3(0.37, 0.5, z)
		hall.add_child(banner)
		var crest := MeshInstance3D.new()
		var crm := BoxMesh.new()
		crm.size = Vector3(0.025, 0.08, 0.08)
		crest.mesh = crm
		crest.material_override = gold
		crest.position = Vector3(0.38, 0.6, z)
		crest.rotation.x = PI / 4.0
		hall.add_child(crest)
	for k in [-1.0, 1.0]:
		var spear := MeshInstance3D.new()
		var spm := BoxMesh.new()
		spm.size = Vector3(0.02, 0.6, 0.02)
		spear.mesh = spm
		spear.material_override = _mat(Color(0.45, 0.3, 0.17), 0.0)
		spear.position = Vector3(0.46, 0.4, 1.15)
		spear.rotation.x = k * 0.5
		root.add_child(spear)
	_barrel(root, Vector3(0.45, 0, -0.38), 0.9)
	_crate(root, Vector3(0.45, 0, 1.4), 0.12, 0.3)
	_lantern(root, Vector3(0.42, 0.62, 0.5))
	var target_mat := _mat(Color(0.85, 0.25, 0.2), 0.3)
	for z in [-0.3, 1.3]:
		var t := MeshInstance3D.new()
		var tm := CylinderMesh.new()
		tm.top_radius = 0.1
		tm.bottom_radius = 0.1
		tm.height = 0.03
		t.mesh = tm
		t.material_override = target_mat
		t.position = Vector3(0.44, 0.2, z)
		t.rotation.z = PI / 2.0
		root.add_child(t)
	# Two intakes at the back (local -X), one per tile: a hopper, a dark opening and a blue
	# arrow pointing in, so it is clear that belts deliver here.
	_ensure_port_mats()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.17
	hm.bottom_radius = 0.08
	hm.height = 0.2
	for z: float in [0.0, 1.0]:
		var intake := Node3D.new()
		intake.position.z = z
		root.add_child(intake)
		_add_intake_holes(intake, [2], 0.38)
		var hopper := MeshInstance3D.new()
		hopper.mesh = hm
		hopper.material_override = _port_mats.chute
		hopper.position = Vector3(-0.4, 0.42, 0)
		intake.add_child(hopper)
		_port_arrow(intake, Vector2(-1, 0), true)
	return root


## Builds a node from [mesh, height] pairs plus a direction arrow at height arrow_y.
func _make_simple(parts: Array, arrow_y: float) -> Node3D:
	var root := Node3D.new()
	for p in parts:
		var m := MeshInstance3D.new()
		m.mesh = p[0]
		m.position.y = p[1]
		root.add_child(m)
	if arrow_y < 0.0:
		return root
	var arrow := MeshInstance3D.new()
	arrow.mesh = _arrow_mesh
	arrow.position = Vector3(0.1 if arrow_y < 0.2 else 0.0, arrow_y, 0)
	arrow.basis = ARROW_FLAT
	root.add_child(arrow)
	return root


## Palisade of three pointed logs.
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
	var cannon := type == "splash"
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
	_path_cells.clear()
	for i in path.size():  # cell -> direction the path runs there
		var to: Vector2i = path[mini(i + 1, path.size() - 1)] - path[i]
		if to == Vector2i.ZERO and i > 0:
			to = path[i] - path[i - 1]
		_path_cells[path[i]] = maxi(SimBuilding.DIRS.find(to), 0)
	_update_mask(path)
	var mm := _path_mm.multimesh
	mm.instance_count = path.size()
	for i in path.size():
		var nxt: Vector2i = path[mini(i + 1, path.size() - 1)]
		var d := SimBuilding.DIRS.find(nxt - path[i])
		var yaw := dir_yaw(d) if d >= 0 else 0.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 0.7),
			cell_to_world(path[i]) + Vector3(0, 0.06, 0)))


## The terrain mask: path in the red channel, mineral in green, stone in blue, wood in alpha.
func _update_mask(path: Array[Vector2i]) -> void:
	var g := _world.grid
	_mask_img.fill(Color(0, 0, 0, 0))
	for y in g.height:
		for x in g.width:
			var ore := g.get_resource(Vector2i(x, y))
			if ore == SimGrid.Ore.MINERAL:
				_mask_img.set_pixel(x, y, Color(0, 1, 0, 0))
			elif ore == SimGrid.Ore.STONE:
				_mask_img.set_pixel(x, y, Color(0, 0, 1, 0))
			elif ore == SimGrid.Ore.WOOD:
				_mask_img.set_pixel(x, y, Color(0, 0, 0, 1))
			# Natural terrain has its own mask so rock and water never blend into each other.
			var cell := g.get_cell(Vector2i(x, y))
			_terrain_img.set_pixel(x, y, Color(1.0 if cell == SimGrid.Cell.ROCK else 0.0,
				1.0 if cell == SimGrid.Cell.WATER else 0.0, 0, 1))
	for c in path:
		var px := _mask_img.get_pixelv(c)
		px.r = 1.0
		_mask_img.set_pixelv(c, px)
	_mask_tex.update(_mask_img)
	_terrain_tex.update(_terrain_img)


var _line_marks: Node3D
var _line_key := ""


## Yellow marks on the tiles of an older belt line that a click would upgrade.
func set_line_marks(cells: Array) -> void:
	var key := str(cells)
	if key == _line_key:
		return
	_line_key = key
	if _line_marks != null:
		_line_marks.queue_free()
		_line_marks = null
	if cells.is_empty():
		return
	_line_marks = Node3D.new()
	add_child(_line_marks)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.85, 0.3, 0.45)
	m.no_depth_test = true
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.94, 0.94)
	pm.material = m
	for c in cells:
		var mi := MeshInstance3D.new()
		mi.mesh = pm
		mi.position = cell_to_world(c) + Vector3(0, 0.2, 0)
		_line_marks.add_child(mi)
