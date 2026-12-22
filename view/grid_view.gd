class_name GridView
extends Node3D
## Draws the grid and what stands on it. Only reads from SimWorld.

const GROUND_SHADER := preload("res://view/shaders/ground.gdshader")
const GRASS_SHADER := preload("res://view/shaders/grass.gdshader")
const MARGIN := 14  ## terrain outside the playfield, so it doesn't float in empty space

## The prism's tip (local +Y) points toward +X, and it lies flat on the ground.
const ARROW_FLAT := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
## Forward direction of the weapon models relative to +Z (adjust if they point the wrong way).

var _world: SimWorld
var _cell_nodes := {}  # Vector2i -> MeshInstance3D
var _range_ring: MeshInstance3D
var _min_ring: MeshInstance3D
var _build_kind: int = SimGrid.Cell.FENCE
var _build_tower: String = "arrow"
var _gun_range: float
var demolish_mode := false   ## set by main: the building under the mouse turns red
var _red_node: Node3D        ## building currently tinted red for demolishing
var _red_mat: ShaderMaterial
var _build_dir: int = 0
var _arrow_mesh: PrismMesh
var _belt_meshes := {}  ## BeltShapes shape -> ArrayMesh
var _tower_empty_mat: StandardMaterial3D
var _rigs := {}  # Vector2i -> TowerRig: the weapon on each tower
var _ore_nodes := {}  # Vector2i -> Node3D, hidden when a mine stands on the node
var _decor := {}      # Vector2i -> Node3D, small props hidden when the cell is built on
var _hover: MeshInstance3D
var _hover_mat: StandardMaterial3D
var _path_mm: MultiMeshInstance3D
var _path_version := -1
var _terrain_mat: ShaderMaterial
var _ground_tex: Array[ImageTexture] = []  ## the two masks of ground.gdshader, one pixel per tile
var _building := false  ## has the player chosen something to build? Controls the grid and path dots.
var _ghost: Node3D        ## semi-transparent model of what is about to be built
var _ghost_key := ""
var _ghost_mat := ShaderMaterial.new()      ## pale: it may stand here
var _ghost_bad_mat := ShaderMaterial.new()  ## red: it may not
var _place_asked := []    ## the last question about a place to build: tile, kind, direction ...
var _place_ok := false    ## ... and its answer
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
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for i in 2:
		_ground_tex.append(ImageTexture.create_from_image(Image.create(g.width, g.height, false, Image.FORMAT_RGBA8)))
	_terrain_mat = _ground_material(GROUND_SHADER)
	ground.material_override = _terrain_mat
	add_child(ground)
	_add_grass()
	lamps = Lamps.new(Vector2i(g.width, g.height))
	add_child(lamps)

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

	# Belts of wood, of darker planks between stones, and of iron. Where the monsters' path runs
	# over them all of it is trodden in dust, so that nothing dark shows through the dirt.
	var surface := ShaderMaterial.new()
	surface.shader = preload("res://view/shaders/belt.gdshader")
	var wood_surface := surface.duplicate() as ShaderMaterial
	wood_surface.set_shader_parameter("wood", true)
	var dark_wood := wood_surface.duplicate() as ShaderMaterial
	dark_wood.set_shader_parameter("plank", Color(0.33, 0.26, 0.2))
	dark_wood.set_shader_parameter("alt_plank", Color(0.33, 0.26, 0.2))
	var dust_surface := _mat(Color(0.47, 0.4, 0.31), 0.0)
	dust_surface.roughness = 1.0
	for shape in [BeltShapes.STRAIGHT, BeltShapes.CURVE_A, BeltShapes.CURVE_B, BeltShapes.RAMP_UP, BeltShapes.RAMP_DOWN]:
		_wood_belt_meshes[shape] = BeltShapes.build_mesh(shape, wood_surface, BeltShapes.WOOD)
		_stone_belt_meshes[shape] = BeltShapes.build_mesh(shape, dark_wood, BeltShapes.STONE)
		_belt_meshes[shape] = BeltShapes.build_mesh(shape, surface, BeltShapes.IRON)
		if shape <= BeltShapes.CURVE_B:
			_dusty_belt_meshes[shape] = BeltShapes.build_mesh(shape, dust_surface, BeltShapes.DUST)
	_wood_belt_no_rails = BeltShapes.build_mesh(BeltShapes.STRAIGHT, wood_surface, BeltShapes.WOOD, false)
	_belt_no_rails = BeltShapes.build_mesh(BeltShapes.STRAIGHT, surface, BeltShapes.IRON, false)
	_belt_mats = [surface, wood_surface, dark_wood]


	_add_ore_crystals()
	_add_scenery()

	_ghost_mat.shader = preload("res://view/shaders/ghost.gdshader")
	_ghost_bad_mat.shader = _ghost_mat.shader
	_ghost_bad_mat.set_shader_parameter("color", Color(1.0, 0.12, 0.08))
	_ghost_bad_mat.set_shader_parameter("cover", 0.42)
	_selection = Node3D.new()
	for i in 4:
		_selection.add_child(Buildings.corner())
		_selection.get_child(i).rotation.y = -i * PI / 2.0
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

	_add_landmark(Buildings.rift(), world.spawn_cell, [Color(0.9, 0.09, 0.02), 2.2, 3.0, Vector2.ZERO, 0.5])
	_add_landmark(Buildings.gateway(), world.exit_cell, [Lamps.FIRE, 2.2, 3.4, Vector2.ZERO, 0.5])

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
				SimGrid.Ore.STONE: n = Models.rocks(h, Color(0.55, 0.54, 0.52))  # light, like the stone it gives
				SimGrid.Ore.AETHER: n = _mineral_node(h, AETHER_SHARD)
				SimGrid.Ore.IRON: n = Models.rocks(h, Color(0.38, 0.35, 0.34), Color(0.56, 0.27, 0.14))  # dark stone, rusty ore
				_: n = _mineral_node(h)
			n.position = cell_to_world(c)
			n.rotation.y = (h >> 4 & 255) / 40.0
			MeshBake.flatten(n)
			_ore_nodes[c] = n
			add_child(n)


## Preview models for the UI icons.
func mineral_preview() -> Node3D:
	return _mineral_node(7)


func stone_preview(color := Color(0.62, 0.61, 0.59)) -> Node3D:
	return Models.rocks(4, color)


const AETHER_SHARD := Color(0.95, 0.28, 0.85)


func _mineral_node(h: int, shard_color := Color(0.3, 0.8, 0.95)) -> Node3D:
	var root := Models.rocks(h, Color(0.33, 0.34, 0.38), Color.TRANSPARENT, 3)
	for i in 2:  # crystals growing out between the rocks, like the ones that ride the belts
		var k := hash(Vector2i(h, i))
		var ang := (k & 255) / 40.0
		var cluster := MeshInstance3D.new()
		cluster.mesh = Models.crystal_cluster_mesh(shard_color, 0.5 if i == 0 else 0.32, 0.35)
		cluster.position = Vector3(cos(ang), 0, sin(ang)) * (0.06 if i == 0 else 0.3) + Vector3(0, 0.12 if i == 0 else 0.0, 0)
		cluster.rotation.y = ((k >> 8) & 255) / 40.0
		root.add_child(cluster)
	return root


## Wood node: a small copse of dark pines with a stump and cut logs.
func _wood_node(h: int) -> Node3D:
	var root := Node3D.new()
	for i in 2:
		var k := hash(Vector2i(h, i + 3))
		var shade := 0.8 + ((k >> 4) & 3) * 0.07
		var t := Models.pine(k, Color(Models.PINE_GREEN * shade, 1.0))
		var ang := i * PI + (k & 63) / 40.0
		t.position = Vector3(cos(ang) * 0.22, 0, sin(ang) * 0.22)
		t.scale = Vector3.ONE * (0.75 + ((k >> 8) & 7) / 25.0)
		t.rotation.y = ((k >> 12) & 255) / 40.0
		root.add_child(t)
	var extra := Models.felled(h >> 1)
	extra.position = Vector3(0.18, 0, -0.2)
	extra.scale = Vector3.ONE * 0.9
	root.add_child(extra)
	return root


## Forest and rocks around the map, and small details (bushes, stones) on empty cells inside it.
func _add_scenery() -> void:
	var g := _world.grid
	var trees := ["tree0", "tree1", "pine0", "tree2", "tree3", "pine1", "tree4", "pine2", "tree5", "pine3", "pine4"]
	# Everything outside the map (and the terrain rocks) never changes: draw it batched.
	var batch := StaticBatch.new()
	for y in range(-MARGIN, g.height + MARGIN):
		for x in range(-MARGIN, g.width + MARGIN):
			var c := Vector2i(x, y)
			var at := cell_to_world(c)
			var h := hash(Vector3i(x, y, 3))
			var jitter := Vector3(((h & 255) / 255.0 - 0.5) * 0.7, 0, (((h >> 8) & 255) / 255.0 - 0.5) * 0.7)
			var yaw := (h >> 4 & 255) / 40.0
			# Every patch of the map has its own few kinds, so few draw calls show many copies.
			var here := hash(StaticBatch.patch_of(at))
			if g.in_bounds(c):
				if g.get_cell(c) == SimGrid.Cell.ROCK:
					_batch_rock(batch, c)
				# Sparse small props, hidden when something is built on the cell.
				if g.get_resource(c) != SimGrid.Ore.NONE or (h >> 16) % 100 > 4:
					continue
				var d: Node3D
				match (h >> 20) % 6:
					0: d = Models.mushrooms(h >> 9)
					1, 2: d = Models.pebbles(h >> 9)
					_: d = Models.shrub(h >> 9)
				d.position = at + jitter
				d.rotation.y = yaw
				d.scale = Vector3.ONE * (1.0 + (h >> 13 & 7) / 12.0)
				MeshBake.flatten(d)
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
			# Further out they sink into the dark (their tops can rise above the edge fade).
			var shade := clampf(1.0 - (dist - 2) / 7.0, 0.12, 1.0)
			if (h >> 16) % 100 >= clampi((dist - 1) * 22, 0, 85):
				if (h >> 24) % 100 < 18:
					batch.add("shrub%d" % ((here + (h >> 20)) % 3), _xform(at + jitter, yaw, 1.1 + ((h >> 12) & 15) / 20.0), Color.WHITE * (0.4 + 0.5 * shade))
				continue
			if (h >> 24) % 100 < 10:
				batch.add("crag%d" % ((here + (h >> 20) % 2) % Models.CRAGS), _xform(at + jitter, yaw, 1.1 + ((h >> 12) & 15) / 25.0), Color.WHITE * (0.35 + 0.5 * shade))
				continue
			# Lively oaks and pines in several greens: deep, yellowish, bluish.
			var greens := [Color(0.9, 1.05, 0.95), Color(1.2, 1.1, 0.9), Color(0.72, 0.9, 1.15), Color(1.05, 0.98, 0.75)]
			batch.add(trees[(here + (h >> 20) % 4 * 3) % trees.size()], _xform(at + jitter, yaw, 1.5 + ((h >> 12) & 15) / 25.0),
				(greens[(h >> 28) & 3] as Color) * (0.12 + 0.88 * shade))
	batch.build(self)
	_add_edge_fade(g)
	if _world.fog:
		_add_fog(g)


var _fog: MeshInstance3D
var _fog_img: Image
var _fog_tex: ImageTexture
var _fog_version := -1


## Fog of war over the map: a plane above the treetops, see of fog_of_war.gdshader.
func _add_fog(g: SimGrid) -> void:
	_fog_img = Image.create(g.width, g.height, false, Image.FORMAT_L8)
	_fog_tex = ImageTexture.create_from_image(_fog_img)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/fog_of_war.gdshader")
	mat.set_shader_parameter("reveal", _fog_tex)
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	mat.set_shader_parameter("map_size", Vector2(g.width, g.height))
	mat.render_priority = 1
	_fog = MeshInstance3D.new()
	_fog.material_override = mat
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog.position.y = 2.9
	add_child(_fog)
	_update_fog()


func _update_fog() -> void:
	if _fog_img == null or _fog_version == _world.reveal_version:
		return
	_fog_version = _world.reveal_version
	var w := _world.grid.width
	var h := _world.grid.height
	# Mist lies over the dark tiles and, with its soft edge, the three nearest ones round them.
	# Past the edge of the map the nearest tile decides.
	var misty := PackedByteArray()
	misty.resize(w * h)
	for y in h:
		for x in w:
			var seen := 0
			for ny in [maxi(y - 1, 0), y, mini(y + 1, h - 1)]:
				for nx in [maxi(x - 1, 0), x, mini(x + 1, w - 1)]:
					seen += _world.revealed[ny * w + nx]
			_fog_img.set_pixel(x, y, Color.from_hsv(0, 0, seen / 9.0))
			if _world.revealed[y * w + x] == 0:
				for ny in range(maxi(y - 3, 0), mini(y + 4, h)):
					for nx in range(maxi(x - 3, 0), mini(x + 4, w)):
						misty[ny * w + nx] = 1
	_fog_tex.update(_fog_img)
	var strips: Array[Rect2] = []
	for y in range(-MARGIN, h + MARGIN):
		var row := clampi(y, 0, h - 1) * w
		var from := -MARGIN
		for x in range(-MARGIN, w + MARGIN + 1):
			if x == w + MARGIN or misty[row + clampi(x, 0, w - 1)] == 0:
				if x > from:
					strips.append(Rect2(from, y, x - from, 1))
				from = x + 1
	_fog.mesh = _flat_mesh(strips)


## Level rectangles as one mesh; null if there are none.
static func _flat_mesh(rects: Array[Rect2]) -> ArrayMesh:
	if rects.is_empty():
		return null
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in rects:
		for c: Vector2 in [r.position, Vector2(r.end.x, r.position.y), r.end, r.position, r.end, Vector2(r.position.x, r.end.y)]:
			st.add_vertex(Vector3(c.x, 0, c.y))
	return st.commit()


## Dark mist over the forest outside the map, so the world has no hard edge: a frame round the
## land, nothing over it.
func _add_edge_fade(g: SimGrid) -> void:
	var pad := MARGIN + 12.0
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/edge_fade.gdshader")
	mat.set_shader_parameter("map_size", Vector2(g.width, g.height))
	mat.set_shader_parameter("fade_start", 0.5)
	mat.set_shader_parameter("fade_end", MARGIN - 6.0)
	mat.render_priority = 2
	var mi := MeshInstance3D.new()
	mi.mesh = _flat_mesh([Rect2(-pad, -pad, g.width + pad * 2.0, pad), Rect2(-pad, g.height, g.width + pad * 2.0, pad),
		Rect2(-pad, 0, pad, g.height), Rect2(g.width, 0, pad, g.height)])
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 3.2  # above the treetops
	add_child(mi)


static func _xform(pos: Vector3, yaw: float, scale: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * scale), pos)


## Portal at the entrance and exit: a stone pad with a glowing ring and rising sparks.
## What stands at an end of the monsters' path, with its lamp.
func _add_landmark(node: Node3D, c: Vector2i, lamp: Array) -> void:
	node.position = cell_to_world(c)
	add_child(node)
	machinery.add(node, null)
	lamps.hang(node, lamp)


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
		var cells: Array[Vector2i] = [c]
		if b != null:
			cells = b.footprint()
		var lo: Vector2i = cells[0]
		var hi: Vector2i = cells[0]
		for f in cells:
			lo = lo.min(f)
			hi = hi.max(f)
		var span := hi - lo + Vector2i.ONE
		_selection.position = Vector3((lo.x + hi.x + 1) / 2.0, 0.03, (lo.y + hi.y + 1) / 2.0)
		var out := 0.02 + 0.025 * sin(Time.get_ticks_msec() / 200.0)
		for i in 4:
			_selection.get_child(i).position = Vector3((span.x * 0.5 + out) * [-1, 1, 1, -1][i], 0, (span.y * 0.5 + out) * [-1, -1, 1, 1][i])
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
			for gi: GeometryInstance3D in _ghost.find_children("*", "GeometryInstance3D", true, false):
				gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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
			Models.overlay(_ghost, _ghost_mat if ok else _ghost_bad_mat)


static func dir_yaw(dir: int) -> float:
	return -dir * PI / 2.0  # 0 = +X (east), 1 = +Z (south), ...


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
	# Not building: only what can be clicked is marked, not the water and the rocks.
	_hover.visible = _building or not (_world.grid.get_cell(c) == SimGrid.Cell.EMPTY or _world.grid.is_terrain(c))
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
	if _build_kind == SimGrid.Cell.BRIDGE:  # on open ground, a belt or a pipe: the world decides
		empty = true
	# The check looks at the monsters' way over the whole map: not again in every frame.
	var asked := [c, _build_kind, _build_dir, _build_tower, _world.tick / 6, _seen]
	if asked != _place_asked:
		_place_asked = asked
		_place_ok = not empty or (_world.can_build(c, _build_kind, _build_dir) and _world.can_afford(_build_kind, _build_tower) \
			and not (_build_kind == SimGrid.Cell.BELT and _world.belt_faces_belt(c, _build_dir)))
	var ok := _place_ok
	_update_ghost(c, ok)
	_hover_mat.albedo_color = Color(1.0, 0.85, 0.3, 0.35) if ok else Color(1.0, 0.1, 0.1, 0.45)


## Sync the view with the simulation state. Called after ticks.
func sync() -> void:
	var g := _world.grid
	var seen := _signature()
	if seen == _seen:
		return
	_seen = seen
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
				_rigs.erase(c)
				node = null
			if node == null and cell != SimGrid.Cell.EMPTY:
				node = _make_building(cell, c, b)
				if b != null and cell in ROOTED_KINDS:
					_add_tufts(node, _tiles(b), b.id % 4)
				MeshBake.flatten(node)
				if b != null and b.construction > 0:
					node = _under_construction(node, b)
				elif b != null:
					machinery.add(node, b)
				node.set_meta("key", key)
				node.position = cell_to_world(c)
				if b != null and not (b is SimTower) and not (b is SimPipe):
					node.rotation.y = dir_yaw(b.dir)
				add_child(node)
				_cell_nodes[c] = node
				if b == null or b.construction == 0:
					var lamp := Lamps.of(cell, b)
					if cell == SimGrid.Cell.FENCE and Models.has_bowl(_fence_mask(c)):
						lamp = Lamps.BOWL
					if not lamp.is_empty():
						lamps.hang(node, lamp)
	_sync_bridges()
	_update_mask()


var _seen := 0  ## what the map was made of at the last sync


## Everything the look of the buildings depends on, in one number: most ticks change nothing.
func _signature() -> int:
	var n := hash([_world.grid._cells, _world.path_version, _world.tier, _world.bridges.size()])
	for b: SimBuilding in _world.buildings.values():
		n = n * 31 + b.id * 8 + b.dir * 2 + int(b.construction > 0)
		if b is SimBelt:
			n = n * 31 + b.tier * 2 + int(b.walled)
		elif b is SimTower:
			n = n * 31 + b.type.hash()
		elif b is SimFactory:
			n = n * 31 + b.recipe.hash()
		elif b is SimPipe:
			n = n * 31 + int(_world.water.has(b.cell))
		elif b is SimStorehouse:
			n = n * 31 + _store_mask(b)
	for br: SimBelt in _world.bridges.values():
		n = n * 31 + br.id * 32 + br.tier * 8 + br.dir * 2 + int(br.construction > 0)
	return n


var lamps: Lamps
var machinery := Machinery.new()  ## the moving parts of the buildings and their smoke
var fx: Fx:  ## for the glitter and smoke of weapons and buildings (see CombatView)
	set(v):
		fx = v
		machinery.fx = v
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


## A demolished building shudders, sinks and leaves a cloud of dust and splinters.
func _collapse(node: Node3D) -> void:
	if node == _red_node:
		_red_node = null
	Models.overlay(node, null)
	var bounds := AABB(node.position, Vector3.ZERO)
	for mi: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		bounds = bounds.merge(mi.global_transform * mi.get_aabb())
	var base := node.position
	var tw := create_tween()
	for i in 4:  # a short shudder
		var j := Vector3(0.035 if i % 2 == 0 else -0.035, 0, 0.025 if i < 2 else -0.025)
		tw.tween_property(node, "position", base + j, 0.035)
	tw.tween_property(node, "position", base, 0.035)
	tw.set_parallel(true)
	tw.tween_property(node, "position:y", base.y - bounds.size.y - 0.1, 0.55).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(node, "rotation:z", node.rotation.z + 0.08, 0.55).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(node.queue_free)
	if fx == null:
		return
	var at := bounds.get_center() * Vector3(1, 0, 1)
	var wide := maxf(bounds.size.x, bounds.size.z)
	fx.later = 0.14
	for color: Color in [Color(0.33, 0.3, 0.27), Color(0.27, 0.19, 0.12)]:  # stone and timber
		for i in ceili(wide * 6.0):
			fx.chips(at + Vector3(randf_range(-0.4, 0.4) * wide, 0.35, randf_range(-0.4, 0.4) * wide), color, 1, 2.3, 0.085)
	fx.dust(at + Vector3(0, 0.12, 0), Color(0.4, 0.35, 0.28), ceili(wide * 11.0), wide * 0.95, 0.42, 0.5, 0.0, 1.3)
	fx.later = 0.0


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


func _make_bridge(br: SimBelt) -> Node3D:
	var root := Buildings.bridge()
	var mi := MeshInstance3D.new()
	var tier_n: int = br.tier if br != null else 1  # a bridge looks like the line it carries
	mi.mesh = _wood_belt_meshes[BeltShapes.STRAIGHT] if tier_n == 1 else (_stone_belt_meshes[BeltShapes.STRAIGHT] if tier_n == 2 else _belt_meshes[BeltShapes.STRAIGHT])
	mi.set_instance_shader_parameter("tier_stripe", BELT_TIER_STRIPES[tier_n - 1])
	mi.position.y = BeltShapes.BRIDGE_Y
	root.add_child(mi)
	if br != null:
		_moving_belts[mi] = br
	return root


func _show_min_ring(at: Vector3, min_u: int) -> void:
	_min_ring.visible = min_u > 0
	if min_u > 0:
		_min_ring.scale = Vector3.ONE * (min_u / float(SimWorld.UNIT)) / _gun_range
		_min_ring.position = at + Vector3(0, 0.035, 0)


## Where shot number n of an attack leaves a tower's weapon (null if the tower is not drawn).
func muzzle_point(cell: Vector2i, n := 0) -> Variant:
	var rig: TowerRig = _rigs.get(cell)
	return rig.muzzle(n) if rig != null and is_instance_valid(rig.weapon) and rig.weapon.is_inside_tree() else null


## A tower just fired: its weapon kicks.
func tower_fired(cell: Vector2i) -> void:
	var rig: TowerRig = _rigs.get(cell)
	var t := _world.buildings.get(cell) as SimTower
	if rig != null and t != null and is_instance_valid(rig.weapon):
		rig.fire(_clock, t.burst > 1 and t.burst_left == 0)


var _clock := 0.0      ## seconds of game time: stands still in a pause, runs faster at 2x and 3x
var _drawn_tick := -1
var _aims := {}        ## tower cell -> the monster its weapon points at


## Updated every frame: things that change without the building being replaced.
## alpha = how far it is to the next tick (0..1); pace = game speed, 0 when paused.
func draw(alpha: float, pace: float) -> void:
	var delta := get_process_delta_time()
	_clock += delta * pace
	_ease_ground(delta)
	_update_selection()
	_scroll_belts(alpha)
	for model in _constructing.keys():
		var b: SimBuilding = _constructing[model]
		if not is_instance_valid(model) or b.construction <= 0:
			_constructing.erase(model)
			continue
		var p := 1.0 - b.construction / float(maxi(b.construction_total, 1))
		model.scale = Vector3(1.0, maxf(p, 0.04), 1.0)
	machinery.run(delta * pace, get_viewport().get_camera_3d())
	_update_fog()
	if _world.tick != _drawn_tick:
		_drawn_tick = _world.tick
		_aim_towers()
		_update_warnings()
	for l: Label3D in _warn_labels.values():
		l.scale = Vector3.ONE * (1.0 + 0.15 * sin(Time.get_ticks_msec() / 150.0))
	_move_weapons(alpha, delta * pace)


## Every weapon that can be seen turns toward its target, loads and kicks.
func _move_weapons(alpha: float, dt: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var screen := get_viewport().get_visible_rect().grow(160.0)
	for c: Vector2i in _rigs.keys():
		var t := _world.buildings.get(c) as SimTower
		var rig: TowerRig = _rigs[c]
		if t == null or not is_instance_valid(rig.weapon):
			_rigs.erase(c)
			continue
		if t.construction > 0 or (camera != null and not screen.has_point(camera.unproject_position(cell_to_world(c)))):
			continue
		var target: SimMonster = _aims.get(c)
		if target != null and rig.turns():  # smoothly, whatever the frame rate
			var dir := Vector2(target.prev_pos).lerp(Vector2(target.pos), alpha) - Vector2(SimWorld.cell_center(c))
			rig.weapon.rotation.y = lerp_angle(rig.weapon.rotation.y, atan2(dir.x, dir.y), 1.0 - exp(-7.0 * dt))
		var wait := maxf(t.cooldown - alpha, 0.0)  # ticks until it can fire
		var alone := t.burst_left > 0
		var f := 1.0 - clampf(wait / maxi(t.cooldown_ticks, 1), 0.0, 1.0)
		if rig.empty:
			f = minf(f, 0.12)  # nothing to load
		rig.pose(f, _clock - rig.fired, wait / SimWorld.TICK_RATE, target != null, _clock, alone)
		if fx != null and dt > 0.0:
			rig.breathe(fx, f, _clock - rig.fired, target != null, _clock)


## Once per tick: what every tower points at (display only), its rank and if it is out of ammo.
func _aim_towers() -> void:
	_aims.clear()
	for c in _rigs:
		var t := _world.buildings.get(c) as SimTower
		var rig: TowerRig = _rigs[c]
		if t == null or not is_instance_valid(rig.weapon):
			continue
		_update_rank(c, t)
		var loaded := t.has_ammo() or _world.infinite_ammo or t.cooldown > 0
		var empty := not loaded and t.construction <= 0
		if rig.empty != empty:
			rig.empty = empty
			Models.overlay(rig.weapon, _tower_empty_mat if empty else null)
		if not loaded or t.is_aura():
			continue
		var picked := _world._targets_in_range(SimWorld.cell_center(c), t.range_units, 1, t.aim, t.min_range)
		if not picked.is_empty():
			_aims[c] = picked[0]


## Which way a wall goes on, as Models.fence() wants it: into walls and towers beside it, and
## slantwise where no tile between links them already. Where a line ends at a rock, a shore or
## the forest it runs on into that, so what looks closed is closed.
func _fence_mask(c: Vector2i) -> int:
	var g := _world.grid
	var mask := 0
	for d in 4:
		var n: Vector2i = c + SimBuilding.DIRS[d]
		match g.get_cell(n):
			SimGrid.Cell.FENCE:
				mask |= 1 << d
			SimGrid.Cell.TOWER:
				mask |= 0b100000001 << d
			SimGrid.Cell.WALL_HOLE:  # joins walls that meet its wall (across its belt)
				if _world.building_at(n) is SimBelt and (_world.building_at(n) as SimBelt).dir % 2 != d % 2:
					mask |= 1 << d
	for k in 4:
		if mask & (1 << k) or mask & (1 << (k + 1) % 4):
			continue
		match g.get_cell(c + SimBuilding.DIRS[k] + SimBuilding.DIRS[(k + 1) % 4]):
			SimGrid.Cell.FENCE:
				mask |= 0b10000 << k
			SimGrid.Cell.TOWER:
				mask |= 0b1000000010000 << k
	for d in 4:  # a straight line that ends here: straight on first, then to the sides
		if mask & 255 == 1 << d:
			for turn in [2, 1, 3]:
				var to: int = (d + turn) % 4
				var n: Vector2i = c + SimBuilding.DIRS[to]
				if not g.in_bounds(n) or g.is_terrain(n):
					return mask | 0b100000001 << to
	return mask


## Standalone model of a catalog entry (for icons and the ghost model while building).
func make_preview(id: String, dir: int = 0, for_icon := false) -> Node3D:
	var e := BuildCatalog.by_id(id)
	if e.is_empty():
		return Node3D.new()
	var fake: SimBuilding = null
	_preview_belt_tier = int(e.tower.substr(1)) if e.kind == SimGrid.Cell.BELT and e.tower.begins_with("t") else 1
	match e.kind:
		SimGrid.Cell.TOWER:
			fake = SimTower.new(0, Vector2i.ZERO, 0, e.tower)
		SimGrid.Cell.FACTORY:
			fake = SimFactory.new(0, Vector2i.ZERO, dir)
	var n := _make_building(e.kind, Vector2i(-1000, -1000), fake, true)
	if for_icon and n.has_node("marks"):
		n.get_node("marks").free()
	MeshBake.flatten(n)
	if e.kind != SimGrid.Cell.TOWER and e.kind != SimGrid.Cell.TOWN_HALL:  # the hall never turns
		n.rotation.y = dir_yaw(dir)
	return n


## The model of what stands on a cell. Larger buildings are drawn by their first tile: the
## others know no building (b) and stay empty.
func _make_building(kind: int, c: Vector2i, b: SimBuilding, preview := false) -> Node3D:
	if b == null and not preview and kind in BIG_KINDS:
		return Node3D.new()
	match kind:
		SimGrid.Cell.FENCE:
			if preview:
				return Models.fence(0b0011)  # a corner with its pillar
			return Models.fence(_fence_mask(c), hash(Vector3i(c.x, c.y, 17)) % 4)
		SimGrid.Cell.TOWER:
			var type: String = b.type if b is SimTower else "arrow"
			var t := Towers.make(type)
			if not preview:
				_rigs[c] = TowerRig.new(type, t.get_node("weapon"))
			return t
		SimGrid.Cell.WALL_HOLE:  # the belt, with a stretch of wall over it and a framed opening
			var hole := _make_building(SimGrid.Cell.BELT, c, b, preview)
			hole.add_child(Buildings.wall_hole())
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
		SimGrid.Cell.PIPE:
			var pipe := Buildings.pipe(0b0101 if preview else _pipe_mask(c), not preview and _world.water.has(c))
			if b != null and not preview and _path_cells.has(c):
				pipe.add_child(_path_gravel(c, _path_cells[c], 0))  # the monsters' path runs over it
			return pipe
		SimGrid.Cell.BRIDGE: return _make_bridge(null)
		SimGrid.Cell.SPLITTER: return _make_splitter(b as SimSplitter)
		SimGrid.Cell.MINER: return Buildings.miner(b.item if b is SimMiner else SimBuilding.Item.MINERAL)
		SimGrid.Cell.HARVESTER: return Buildings.harvester()
		SimGrid.Cell.STOREHOUSE: return Buildings.storehouse(_store_mask(b) if b is SimStorehouse else 0b11)
		SimGrid.Cell.FACTORY: return Buildings.factory(b.recipe if b is SimFactory else "")
		SimGrid.Cell.ARMORY: return Buildings.armory()
		SimGrid.Cell.WORKSHOP: return Buildings.workshop()
		SimGrid.Cell.SMELTER: return Buildings.smelter()
		SimGrid.Cell.PUMP: return Buildings.pump()
		SimGrid.Cell.ACADEMY: return Buildings.academy()
		SimGrid.Cell.EATER: return Buildings.eater()
		SimGrid.Cell.TOWN_HALL: return Buildings.town_hall(1 if preview else _world.tier)
	return Node3D.new()  # rocks are drawn by the static batch, water by the ground


## What takes up more than one tile.
const BIG_KINDS := [SimGrid.Cell.FACTORY, SimGrid.Cell.ARMORY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.SMELTER,
	SimGrid.Cell.PUMP, SimGrid.Cell.ACADEMY, SimGrid.Cell.EATER, SimGrid.Cell.TOWN_HALL]


## How many tiles a building covers in its own frame: forward and to its right.
static func _tiles(b: SimBuilding) -> Vector2i:
	var size := Vector2i.ONE
	for c in b.footprint():
		var d := Vector2(c - b.cell)
		size = size.max(Vector2i(roundi(d.dot(SimBuilding.DIRS[b.dir])), roundi(d.dot(SimBuilding.DIRS[(b.dir + 1) % 4]))) + Vector2i.ONE)
	return size


## A few bushes and pebbles round a building's foot, so that it grows out of the ground. There
## are four ways to strew them: equal buildings still share a mesh and are drawn together.
func _add_tufts(node: Node3D, size: Vector2i, way: int) -> void:
	for k in 3:
		var h := hash(Vector3i(way, k, 17))
		var side := (h % 4 + k) % 4
		var along := (((h >> 4) & 255) / 255.0 * 0.84 + 0.08) * (size.y if side < 2 else size.x) - 0.5
		var tuft := Models.pebbles(h >> 9) if k == 0 else Models.shrub(h >> 9)
		tuft.position = Vector3([-0.49, size.x - 0.51][side % 2], 0, along) if side < 2 else Vector3(along, 0, [-0.49, size.y - 0.51][side % 2])
		tuft.scale = Vector3.ONE * (0.55 + ((h >> 12) & 7) / 18.0)
		tuft.rotation.y = (h >> 16 & 255) / 40.0
		node.add_child(tuft)


## Terrain rock on a cell, added to the static batch (rocks never change during a game): big
## crags that run together into ridges, clearly not something to mine.
func _batch_rock(batch: StaticBatch, c: Vector2i) -> void:
	var h := hash(Vector3i(c.x, c.y, 91))
	batch.add("crag%d" % (h % Models.CRAGS), _xform(cell_to_world(c), ((h >> 16) & 255) / 40.0,
		1.12 + ((h >> 12) & 7) / 22.0), Color.WHITE * (0.88 + ((h >> 8) & 7) * 0.035))


## Bit per kind of goods (SimStorehouse.ACCEPTS order) that the storehouse holds.
func _store_mask(sh: SimStorehouse) -> int:
	var m := 0
	for i in SimStorehouse.ACCEPTS.size():
		if sh.stock(SimStorehouse.ACCEPTS[i]) > 0:
			m |= 1 << i
	return m


var _constructing := {}  # rising model -> SimBuilding
var _wood_belt_meshes := {}  ## tier-1 (wooden) belt meshes per shape
var _stone_belt_meshes := {}  ## tier-2 (stone and wood) belt meshes per shape
const BELT_TIER_STRIPES := [Color(0.45, 0.33, 0.2), Color(0.55, 0.55, 0.52), Color(0.5, 0.47, 0.5)]  ## wood, stone, a barely-there aether mauve
var _preview_belt_tier := 1  ## set while drawing the icon / ghost of a tier-2 or tier-3 belt


var _moving_belts := {}   ## belt mesh -> its SimBelt or SimSplitter
var _belt_mats: Array[ShaderMaterial] = []
var _belt_no_rails: ArrayMesh       ## for the splitters, where belts run into each other
var _wood_belt_no_rails: ArrayMesh


## The belts' surfaces follow the goods on them: one scroll for all, a rate per belt tier. A
## blocked belt holds still where it is.
func _scroll_belts(alpha: float) -> void:
	var scroll := fmod((_world.tick + alpha) * SimBelt.SPEED / float(SimWorld.UNIT), 100.0)
	for mat in _belt_mats:
		mat.set_shader_parameter("scroll", scroll)
	for mi in _moving_belts.keys():
		if not is_instance_valid(mi):
			_moving_belts.erase(mi)
			continue
		var b = _moving_belts[mi]
		var rate: float = b.speed() / float(SimBelt.SPEED) if b is SimBelt else 1.0
		var stuck: bool = b.item != SimBuilding.Item.NONE and b.progress >= SimWorld.UNIT
		var state := -1.0 if stuck else rate
		if mi.get_meta("belt", 0.0) != state:
			mi.set_meta("belt", state)
			mi.set_instance_shader_parameter("rate", 0.0 if stuck else rate)
			mi.set_instance_shader_parameter("hold", scroll * rate if stuck else 0.0)


## A building that is going up: it grows inside its scaffolding.
func _under_construction(model: Node3D, b: SimBuilding) -> Node3D:
	var root := Node3D.new()
	var rising := Node3D.new()
	rising.add_child(model)
	rising.scale = Vector3(1.0, 0.04, 1.0)
	root.add_child(rising)
	_constructing[rising] = b
	var top := 0.0
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		top = maxf(top, (mi.transform * mi.get_aabb()).end.y)
	var size := _tiles(b)
	var scaffold := Buildings.scaffold(size.x, size.y, clampf(snappedf(top * 0.85, 0.2), 0.4, 2.2))
	MeshBake.flatten(scaffold)
	root.add_child(scaffold)
	return root


## A splitter: its house stands over half a belt from every side that something runs on.
func _make_splitter(sp: SimSplitter) -> Node3D:
	var root := Node3D.new()
	var inner := Node3D.new()  # in the map's directions: undo the rotation sync() gives the node
	inner.rotation.y = -dir_yaw(sp.dir) if sp != null else 0.0
	root.add_child(inner)
	# The ghost is open on all sides, without arrows: nobody knows yet what it will feed.
	var mask := splitter_mask(sp) if sp != null else 0b10101010
	inner.add_child(Buildings.splitter(mask))
	for d in 4:
		var kind := (mask >> (d * 2)) & 3
		if kind == 0 or kind == 3:
			continue
		# From the middle to that edge, running outward for outputs, inward for inputs.
		var stub := MeshInstance3D.new()
		stub.mesh = _wood_belt_no_rails if _splitter_wooden(sp) else _belt_no_rails
		if sp != null:
			_moving_belts[stub] = sp
		stub.transform = Transform3D(Basis(Vector3.UP, dir_yaw(d if kind == 1 else (d + 2) % 4)) * Basis.from_scale(Vector3(0.5, 1, 1)),
			Vector3(SimBuilding.DIRS[d].x, 0, SimBuilding.DIRS[d].y) * 0.25)
		inner.add_child(stub)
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


## Is a splitter joined to wooden (Mk1) belts? Then its floor and belt stubs are wooden too.
func _splitter_wooden(sp: SimSplitter) -> bool:
	if sp == null:
		return true
	for d in 4:
		var n := _world.building_at(sp.cell + SimBuilding.DIRS[d])
		if n is SimBelt:
			return n.tier == 1
	return true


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


## Pulsing "!" over towers without ammo and factories without a recipe; stale ones go away.
func _update_warnings() -> void:
	var want := {}
	for c in _rigs:
		var t := _world.buildings.get(c) as SimTower
		if t != null and not t.has_ammo() and not _world.infinite_ammo and t.construction <= 0:
			want[c] = Towers.TOPS[t.type] + 0.45
	for b in _world.buildings.values():
		if b is SimFactory and b.recipe == "" and b.construction <= 0:
			want[b.cell] = 1.7
	for c in _warn_labels.keys():
		if not want.has(c):
			_warn_labels[c].queue_free()
			_warn_labels.erase(c)
	for c in want:
		_empty_warning(c, true, want[c])

## Buildings with bushes and pebbles round their foot.
const ROOTED_KINDS := [SimGrid.Cell.TOWER, SimGrid.Cell.FACTORY, SimGrid.Cell.STOREHOUSE, SimGrid.Cell.TOWN_HALL,
	SimGrid.Cell.ARMORY, SimGrid.Cell.ACADEMY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.SMELTER, SimGrid.Cell.EATER]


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


func _rebuild_path() -> void:
	var path := _world.flow.path_from(_world.spawn_cell)
	_path_cells.clear()
	for i in path.size():  # cell -> direction the path runs there
		var to: Vector2i = path[mini(i + 1, path.size() - 1)] - path[i]
		if to == Vector2i.ZERO and i > 0:
			to = path[i] - path[i - 1]
		_path_cells[path[i]] = maxi(SimBuilding.DIRS.find(to), 0)
	var mm := _path_mm.multimesh
	mm.instance_count = path.size()
	for i in path.size():
		var nxt: Vector2i = path[mini(i + 1, path.size() - 1)]
		var d := SimBuilding.DIRS.find(nxt - path[i])
		var yaw := dir_yaw(d) if d >= 0 else 0.0
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 0.7),
			cell_to_world(path[i]) + Vector3(0, 0.06, 0)))


var _ground_now := PackedByteArray()   ## both masks after each other, as they look right now
var _ground_goal := PackedByteArray()  ## ... and as they should become
var _ground_moving: PackedInt32Array = []


func _ground_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("mask", _ground_tex[0])
	mat.set_shader_parameter("terrain_mask", _ground_tex[1])
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	mat.set_shader_parameter("map_size", Vector2(_world.grid.width, _world.grid.height))
	return mat


## What the ground should look like: path, mineral, stone and wood in the first mask; rock,
## water, built on and iron in the second. The picture eases over to it (see _ease_ground).
func _update_mask() -> void:
	var g := _world.grid
	var second := g.width * g.height * 4
	_ground_goal.resize(second * 2)
	_ground_goal.fill(0)
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			var i := (y * g.width + x) * 4
			match g.get_resource(c):
				SimGrid.Ore.MINERAL: _ground_goal[i + 1] = 255
				SimGrid.Ore.STONE: _ground_goal[i + 2] = 255
				SimGrid.Ore.WOOD: _ground_goal[i + 3] = 255
				SimGrid.Ore.IRON: _ground_goal[second + i + 3] = 255
				SimGrid.Ore.AETHER:  # marked as mineral and iron at once
					_ground_goal[i + 1] = 255
					_ground_goal[second + i + 3] = 255
			match g.get_cell(c):
				SimGrid.Cell.EMPTY: pass
				SimGrid.Cell.ROCK: _ground_goal[second + i] = 255
				SimGrid.Cell.WATER: _ground_goal[second + i + 1] = 255
				SimGrid.Cell.FENCE, SimGrid.Cell.BELT, SimGrid.Cell.PIPE: _ground_goal[second + i + 2] = 130
				_: _ground_goal[second + i + 2] = 255
			if _path_cells.has(c):
				_ground_goal[i] = 255
	var first := _ground_now.is_empty()
	if first:
		_ground_now = _ground_goal.duplicate()
	_ground_moving = []
	for i in _ground_goal.size():
		if _ground_goal[i] != _ground_now[i]:
			_ground_moving.append(i)
	if first:
		_upload_ground()


## Grass grows back and a new path wears in over about a second.
func _ease_ground(delta: float) -> void:
	if _ground_moving.is_empty():
		return
	var step := maxi(int(delta * 300.0), 1)
	var left: PackedInt32Array = []
	for i in _ground_moving:
		var to := _ground_goal[i]
		var now := _ground_now[i]
		_ground_now[i] = mini(now + step, to) if to > now else maxi(now - step, to)
		if _ground_now[i] != to:
			left.append(i)
	_ground_moving = left
	_upload_ground()


func _upload_ground() -> void:
	var g := _world.grid
	var half := _ground_now.size() / 2
	for i in 2:
		_ground_tex[i].update(Image.create_from_data(g.width, g.height, false, Image.FORMAT_RGBA8, _ground_now.slice(half * i, half * (i + 1))))


## Tufts of grass and small flowers all over the meadow, in patches of the map.
func _add_grass() -> void:
	const PATCH := 8
	const PER_TILE := 9
	var g := _world.grid
	var mesh := _grass_mesh()
	mesh.surface_set_material(0, _ground_material(GRASS_SHADER))
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var clumps := MeshBake.soft_noise().get_image()
	for py in range(-PATCH / 2, g.height + PATCH / 2, PATCH):
		for px in range(-PATCH / 2, g.width + PATCH / 2, PATCH):
			var at := PackedVector2Array()
			for i in PATCH * PATCH * PER_TILE:
				var p := Vector2(px + rng.randf() * PATCH, py + rng.randf() * PATCH)
				# Thick in some places, thin in others.
				if clumps.get_pixelv(Vector2i((p * 0.09).posmod(1.0) * 255.0)).r * 1.5 - 0.25 > rng.randf():
					at.append(p)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = at.size()
			for i in at.size():
				var size := rng.randf_range(0.65, 1.25)
				mm.set_instance_transform(i, _xform(Vector3(at[i].x, 0, at[i].y), rng.randf() * TAU, size))
				var flower: Color = [Color(0.95, 0.93, 0.85), Color(0.95, 0.75, 0.2), Color(0.75, 0.55, 0.9)][rng.randi() % 3]
				flower.a = 1.0 if rng.randf() < 0.05 else 0.0
				mm.set_instance_custom_data(i, flower)
			var mi := MultiMeshInstance3D.new()
			mi.multimesh = mm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			mi.add_to_group("fine_detail")  # hidden in low quality
			add_child(mi)


## One tuft: a few bent blades and a flower head (see grass.gdshader for the colours).
static func _grass_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := i * 2.4
		var dir := Vector3(sin(a), 0, cos(a))
		var side := Vector3(dir.z, 0, -dir.x) * 0.024
		var foot := dir * (0.02 + 0.055 * (i % 3) / 2.0)
		var tall := 0.16 + 0.08 * ((i * 7) % 5) / 4.0
		var knee := foot + dir * 0.03 + Vector3(0, tall * 0.6, 0)
		var tip := foot + dir * 0.09 + Vector3(0, tall, 0)
		for v in [[foot - side, 0.0], [foot + side, 0.0], [knee + side * 0.8, 0.6], [foot - side, 0.0], [knee + side * 0.8, 0.6], [knee - side * 0.8, 0.6],
				[knee - side * 0.8, 0.6], [knee + side * 0.8, 0.6], [tip, 1.0]]:
			st.set_color(Color(v[1], 0, 0))
			st.add_vertex(v[0])
	for i in 5:  # the flower: a small round head
		for v in [Vector3(0, 0.2, 0), Vector3(sin(i * TAU / 5.0), 0, cos(i * TAU / 5.0)) * 0.035 + Vector3(0, 0.185, 0),
				Vector3(sin((i + 1) * TAU / 5.0), 0, cos((i + 1) * TAU / 5.0)) * 0.035 + Vector3(0, 0.185, 0)]:
			st.set_color(Color(1, 1, 0))
			st.add_vertex(v)
	return st.commit()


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
