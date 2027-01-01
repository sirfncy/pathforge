class_name GridView
extends Node3D
## Draws the grid and what stands on it. Only reads from SimWorld.

const GROUND_SHADER := preload("res://view/shaders/ground.gdshader")
const GRASS_SHADER := preload("res://view/shaders/grass.gdshader")
const MARGIN := 24  ## forest round the land, in tiles; mist swallows it before it ends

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
var _lands: Array[ShaderMaterial] = []  ## that one, and the grass on it
var _ground_tex: Array[ImageTexture] = []  ## the two masks of ground.gdshader, one pixel per tile
var _building := false  ## has the player chosen something to build? Controls the grid and path dots.
var _ghost: Node3D        ## semi-transparent model of what is about to be built
var _ghost_key := ""
var _ghost_mat := ShaderMaterial.new()      ## pale: it may stand here
var _ghost_bad_mat := ShaderMaterial.new()  ## red: it may not
var _place_asked := []    ## the last question about a place to build: tile, kind, direction ...
var _place_ok := false    ## ... and its answer
var road_gain: Array[int] = []  ## tiles by which the road from every gate would grow with what is held over the map; [] = they stay
var _road_asked := []     ## what the arrows on the road were last laid for
var _selection: Node3D    ## ring around the selected building
var _selected: Variant = null


func setup(world: SimWorld) -> void:
	_world = world
	var g := world.grid
	RenderingServer.global_shader_parameter_set("map_size", Vector2(g.width, g.height))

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
	add_child(bonds)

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
	var dust_surface := ShaderMaterial.new()
	dust_surface.shader = preload("res://view/shaders/trodden.gdshader")
	dust_surface.set_shader_parameter("noise", MeshBake.soft_noise())
	dust_surface.set_shader_parameter("close_by", preload("res://assets/land.png"))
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
	add_child(_line_light)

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

	_add_rift(0, 1.0)
	if world.gates_known() > 1:
		_add_rift(1, world.second_gate())
	_add_landmark(Buildings.gateway(), world.exit_cell, [Lamps.FIRE, 2.2, 3.4, Vector2.ZERO, 0.5])
	village = Village.new()
	add_child(village)
	village.setup(world, lamps)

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
				SimGrid.Ore.AETHER: n = _mineral_node(h, Kit.AETHER)
				SimGrid.Ore.IRON: n = Models.rocks(h, Color(0.36, 0.33, 0.32), true)
				_: n = _mineral_node(h)
			n.position = cell_to_world(c)
			n.rotation.y = (h >> 4 & 255) / 40.0
			MeshBake.flatten(n)
			_ore_nodes[c] = n
			add_child(n)


## Preview models for the UI icons.
func mineral_preview() -> Node3D:
	return _mineral_node(7)


static func _mineral_node(h: int, crystals := Kit.MINERAL) -> Node3D:
	return Models.rocks(h, Color(0.33, 0.34, 0.38), false, crystals)


func stone_preview(color := Color(0.62, 0.61, 0.59)) -> Node3D:
	return Models.rocks(4, color)


## Wood node: a small copse of dark pines with a stump and cut logs.
func _wood_node(h: int) -> Node3D:
	var root := Node3D.new()
	for i in 2:
		var k := hash(Vector2i(h, i + 3))
		var t := Foliage.node_of("pine", k)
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


## Rocks, bushes and small things on the land, and the forest round it.
func _add_scenery() -> void:
	var g := _world.grid
	var batch := StaticBatch.new()  # for all that never changes
	for y in g.height:
		for x in g.width:
			var c := Vector2i(x, y)
			if g.get_cell(c) == SimGrid.Cell.ROCK:
				_batch_rock(batch, c)
			elif g.get_cell(c) == SimGrid.Cell.WATER:
				_batch_shore(batch, c)
			var h := hash(Vector3i(x, y, 3))
			# Sparse small props, hidden when something is built on the cell.
			if g.get_resource(c) != SimGrid.Ore.NONE or (h >> 16) % 100 > 4:
				continue
			var d: Node3D
			match (h >> 20) % 6:
				0: d = Models.mushrooms(h >> 9)
				1, 2: d = Models.pebbles(h >> 9)
				_: d = Foliage.node_of("shrub", h >> 9)
			d.position = cell_to_world(c) + Vector3(((h & 255) / 255.0 - 0.5) * 0.7, 0, (((h >> 8) & 255) / 255.0 - 0.5) * 0.7)
			d.rotation.y = (h >> 4 & 255) / 40.0
			d.scale = Vector3.ONE * (1.0 + (h >> 13 & 7) / 12.0)
			MeshBake.flatten(d)
			add_child(d)
			_decor[c] = d
	var grove := StaticBatch.new()
	_add_forest(batch, grove)
	batch.build(self)
	if _world.gates.size() > 1 and _world.gates_known() == 1:
		_grove = Node3D.new()
		grove.build(_grove)
		add_child(_grove)
	if _world.fog:
		_add_fog(g)


## Reeds stand along some stretches of a shore, and water lilies lie off others.
func _batch_shore(batch: StaticBatch, c: Vector2i) -> void:
	var land := Vector2.ZERO  # which way the shore is
	for n: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1)]:
		if _world.grid.in_bounds(c + n) and _world.grid.get_cell(c + n) != SimGrid.Cell.WATER:
			land += Vector2(n)
	if land == Vector2.ZERO:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector3i(c.x, c.y, 29))
	var stretch := 0.5 + 0.5 * sin(c.x * 0.9 + 1.3) * cos(c.y * 0.8 + 0.4)  # what grows here changes slowly along the shore
	var mid := Vector2(c) + Vector2(0.5, 0.5)
	if stretch > 0.55:
		for i in 3:
			var at := mid + land.normalized() * rng.randf_range(0.0, 0.22) + land.normalized().orthogonal() * (i - 1 + rng.randf_range(-0.3, 0.3)) * 0.36
			batch.add("reeds%d" % (rng.randi() % 3), _xform(Vector3(at.x, 0, at.y), rng.randf() * TAU, rng.randf_range(0.8, 1.15)), Color.WHITE)
	elif stretch < 0.42 and rng.randf() < 0.7:
		var at := mid - land.normalized() * rng.randf_range(0.05, 0.4)
		batch.add("lilies%d" % (rng.randi() % 3), _xform(Vector3(at.x, 0, at.y), rng.randf() * TAU, rng.randf_range(0.85, 1.2)), Color.WHITE)


var _grove: Node3D  ## the trees that stand where the second rift will open


## A clearing with bushes along the edge of the land, then trees, and further out old ones that
## stand wider apart. Those that the second rift will swallow go into grove.
func _add_forest(batch: StaticBatch, grove: StaticBatch) -> void:
	const TREES := ["tree0", "tree1", "pine0", "tree2", "tree3", "pine1", "tree4", "pine2", "tree5", "pine3", "pine4"]
	const GREENS := [Color(0.94, 1.0, 0.94), Color(1.03, 1.0, 0.9), Color(0.86, 0.95, 0.97), Color(1.05, 0.95, 0.88)]
	var g := _world.grid
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for zone: Array in [[0.6, 8.0, 1.5, 1.45, 2.05], [8.0, MARGIN - 3.0, 2.15, 2.1, 2.8]]:  # from, to, apart (tiles), smallest and largest
		var apart: float = zone[2]
		for j in range(floori(-zone[1] / apart), ceili((g.height + zone[1]) / apart)):
			for i in range(floori(-zone[1] / apart), ceili((g.width + zone[1]) / apart)):
				var at := (Vector2(i, j) + Vector2(rng.randf_range(0.1, 0.9), rng.randf_range(0.1, 0.9))) * apart
				var size := rng.randf_range(zone[3], zone[4])
				var luck := rng.randf()
				var pick := rng.randi()
				var out := (Vector2.ZERO.max(-at).max(at - Vector2(g.width, g.height))).length()
				if out < zone[0] or out >= zone[1] or _by_stream(at) or _by_road_end(at, size):
					continue
				if at.x > g.width or at.y > g.height:
					out -= 0.8  # between the land and the camera: they would stand in the way
				var into := grove if _by_second_rift(at, size) else batch
				# Every patch of the map has its own few kinds, so few draw calls show many copies.
				var where := Vector3(at.x, 0, at.y)
				var here := hash(StaticBatch.patch_of(where))
				var deep := Color.WHITE * lerpf(1.0, 0.62, smoothstep(1.0, 9.0, out))
				if luck > smoothstep(0.8, 3.2, out):
					if luck < 0.4:
						into.add("shrub%d" % ((here + pick % 3) % 3), _xform(where, luck * 50.0, size * 0.9), deep)
				elif pick % 100 < 7 and out < 9.0:
					into.add("crag%d" % ((here + pick % 2) % Models.CRAGS), _xform(where, luck * 50.0, size * 0.85), deep)
				else:
					into.add(TREES[(here + pick % 4 * 3) % TREES.size()], _xform(where, luck * 50.0, size), deep * (GREENS[pick % 7 % 4] as Color))


## Does a stream leave the land here? Nothing grows in it.
func _by_stream(at: Vector2) -> bool:
	var g := _world.grid
	for d: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
		if g.get_cell(Vector2i((at + d).clamp(Vector2.ZERO, Vector2(g.width - 1, g.height - 1)))) == SimGrid.Cell.WATER:
			return true
	return false


## Is this where the rift gapes or the village stands? Trees nearer to the camera would hide them.
func _by_road_end(at: Vector2, size: float) -> bool:
	var rift := at - Vector2(-1.7, _world.spawn_cell.y + 0.5)
	var village := at - Vector2(_world.grid.width + 3.6, _world.exit_cell.y + 0.5)
	return (rift * Vector2(0.85, 1.0)).length() < 3.0 + size * 0.5 \
		or village.length() < 4.4 or (village - Vector2(1.6, 1.6)).length() < 3.6 + size * 0.8


func _by_second_rift(at: Vector2, size: float) -> bool:
	return _world.gates.size() > 1 \
		and ((at - Vector2(_world.gates[1].x + 0.5, -1.7)) * Vector2(1.0, 0.85)).length() < 3.0 + size * 0.5


var _fog: MeshInstance3D
var _fog_tex: ImageTexture
var _fog_version := -1


## Fog of war over the map: a plane above the treetops, see of fog_of_war.gdshader.
func _add_fog(g: SimGrid) -> void:
	_fog_tex = ImageTexture.create_from_image(Image.create(g.width, g.height, false, Image.FORMAT_L8))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/fog_of_war.gdshader")
	mat.set_shader_parameter("reveal", _fog_tex)
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	mat.render_priority = 1
	_fog = MeshInstance3D.new()
	_fog.material_override = mat
	_fog.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fog.position.y = 2.9
	add_child(_fog)
	_update_fog()


func _update_fog() -> void:
	if _fog == null or _fog_version == _world.reveal_version:
		return
	_fog_version = _world.reveal_version
	var w := _world.grid.width
	var h := _world.grid.height
	# The picture: how much of each tile and the eight round it has been seen, which makes the edge
	# soft. The mesh: mist lies over the dark tiles and the three nearest ones round them. Both ask
	# about a square round each tile, so first its rows are counted and then those are added up.
	var near := PackedByteArray()  # seen tiles, one step to the left and right
	var dark := PackedByteArray()  # is there a dark one within three steps to the left or right?
	near.resize(w * h)
	dark.resize(w * h)
	for y in h:
		var last := -4  # the dark tile before this one
		for x in w:
			var i := y * w + x
			near[i] = _world.revealed[i - mini(x, 1)] + _world.revealed[i] + _world.revealed[i + mini(w - 1 - x, 1)]
			if _world.revealed[i] == 0:
				for to in range(maxi(last + 4, x - 3), mini(x + 4, w)):
					dark[y * w + to] = 1
				last = x
	var picture := PackedByteArray()
	picture.resize(w * h)
	var strips: Array[Rect2] = []
	for y in h:
		# Past the edge of the map the nearest tile decides.
		var top := y if y > 0 else -MARGIN
		var tall := (y + 1 if y < h - 1 else h + MARGIN) - top
		var from := -1  # where the strip of mist began that we are in
		for x in w:
			var i := y * w + x
			picture[i] = (near[i - w * mini(y, 1)] + near[i] + near[i + w * mini(h - 1 - y, 1)]) * 255 / 9
			var misty := false
			for row in range(maxi(y - 3, 0), mini(y + 4, h)):
				if dark[row * w + x] == 1:
					misty = true
					break
			if misty and from < 0:
				from = x
			elif not misty and from >= 0:
				strips.append(Rect2(from if from > 0 else -MARGIN, top, x - (from if from > 0 else -MARGIN), tall))
				from = -1
		if from >= 0:
			strips.append(Rect2(from if from > 0 else -MARGIN, top, w + MARGIN - (from if from > 0 else -MARGIN), tall))
	_fog_tex.update(Image.create_from_data(w, h, false, Image.FORMAT_L8, picture))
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


static func _xform(pos: Vector3, yaw: float, scale: float) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, yaw) * Basis.from_scale(Vector3.ONE * scale), pos)


## What stands at an end of the monsters' path, with its lamps.
func _add_landmark(node: Node3D, c: Vector2i, lamp: Array) -> Callable:
	node.position = cell_to_world(c)
	add_child(node)
	machinery.add(node, null)
	return lamps.hang(node, lamp)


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
	Kit.show(Kit.kept("rank%d" % lv, func(k: Kit) -> void:  # a row of diamonds
		k.use([Color(1.0, 0.8, 0.35), 0.0, 0.9, 0.0, 1.2])
		for i in lv - 1:
			k.box(Vector3(0.08, 0.03, 0.08), Vector3((i - (lv - 2) / 2.0) * 0.13, 0.06, 0.5), Vector3(0, PI / 4.0, 0), 0.01)), node, "Rank")


func _update_selection() -> void:
	_light_line()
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
		or (_build_kind == SimGrid.Cell.BRIDGE and (_world.buildings.get(c) is SimPipe or _world.grid.get_cell(c) == SimGrid.Cell.FENCE)))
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
	_show_hover(c)
	_show_bonds(c)


func _show_hover(c: Variant) -> void:
	_update_demolish_highlight(c)
	_path_mm.visible = _building or demolish_mode
	if c == null or not _world.grid.in_bounds(c):
		_hover.visible = false
		_update_ghost(null, true)
		_foresee_road(Vector2i.ZERO, [])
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
	var cells: Array[Vector2i] = [c]
	if _building:  # large buildings: the marker covers their whole footprint
		match _build_kind:
			SimGrid.Cell.TOWN_HALL: cells = SimTownHall.footprint_at(c)
			SimGrid.Cell.ARMORY, SimGrid.Cell.ACADEMY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.LIFE_TREE:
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
	if _build_kind == SimGrid.Cell.BRIDGE or (_build_kind in [SimGrid.Cell.SPLITTER, SimGrid.Cell.FENCE, SimGrid.Cell.WALL_HOLE] \
			and _world.building_at(c) is SimBelt):  # what goes over or into a belt: the world decides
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
	if _building and ok and not _build_kind in [SimGrid.Cell.BELT, SimGrid.Cell.PIPE, SimGrid.Cell.BRIDGE, SimGrid.Cell.PORTAL] \
			and cells.any(func(f: Vector2i) -> bool: return _path_cells.has(f)):
		_foresee_road(c, cells)
	elif demolish_mode and not _bridge_nodes.has(c) and not _world.grid.is_walkable(c) and not _world.grid.is_terrain(c):
		_foresee_road(c, _world.building_at(c).footprint() if _world.building_at(c) != null else cells)
	else:
		_foresee_road(c, [])


## The arrows on the roads show the ways the monsters would take with what is held over these tiles
## built (or, demolishing, gone), and road_gain how much longer they are. No tiles: the roads as they are.
func _foresee_road(c: Vector2i, cells: Array[Vector2i]) -> void:
	var asked := [cells, _build_kind, _build_dir, demolish_mode, _seen]
	if asked == _road_asked:
		return
	_road_asked = asked
	road_gain = []
	if not cells.is_empty() and (demolish_mode or _world.can_build(c, _build_kind, _build_dir)):
		var roads := _world.roads_if(cells, not demolish_mode).slice(0, _roads.size())
		if roads.all(func(road: Array) -> bool: return not road.is_empty()):
			for gate in roads.size():
				road_gain.append(roads[gate].size() - _roads[gate].size())
			if not demolish_mode or road_gain.any(func(gain: int) -> bool: return gain != 0):
				_lay_arrows(roads)
				return
			road_gain = []
	_lay_arrows(_roads)


## Sync the view with the simulation state. Called after ticks. Looks only at the buildings and
## at tiles where something has changed: the whole map would take half a frame.
func sync() -> void:
	_open_second_rift()
	var seen := _signature()
	if seen == _seen:
		return
	_seen = seen
	var changed := _changed_tiles()
	for c: Vector2i in changed:
		var cell := _world.grid.get_cell(c)
		if cell == SimGrid.Cell.EMPTY and _cell_nodes.has(c):
			_collapse(_cell_nodes[c])  # demolished: it caves in before it disappears
			_cell_nodes.erase(c)
			_rigs.erase(c)
		if _decor.has(c):
			_decor[c].visible = cell == SimGrid.Cell.EMPTY and not _path_cells.has(c)
		if _ore_nodes.has(c):
			_ore_nodes[c].visible = cell != SimGrid.Cell.MINER and cell != SimGrid.Cell.HARVESTER
		_mark_ground(c)
	if _ground_now.is_empty():  # the first time the land is there at once
		_ground_now = _ground_goal.duplicate()
		_ground_moving.clear()
		_upload_ground()
	for b: SimBuilding in _world.buildings.values():
		if _show_building(b.cell, _world.grid.get_cell(b.cell), b):
			changed[b.cell] = true
	# A wall joins what stands beside it.
	var walls := {}
	for c: Vector2i in changed:
		for y in range(c.y - 1, c.y + 2):
			for x in range(c.x - 1, c.x + 2):
				if _world.grid.get_cell(Vector2i(x, y)) == SimGrid.Cell.FENCE:
					walls[Vector2i(x, y)] = true
	for c: Vector2i in walls:
		_show_building(c, SimGrid.Cell.FENCE, null)
	_sync_bridges()


var _cells_seen: PackedByteArray  ## what stood on every tile at the last sync


## The tiles that are built on in another way than at the last sync, or that the monsters' path
## has moved on to or away from.
func _changed_tiles() -> Dictionary:
	var changed := {}
	var g := _world.grid
	var version := _world.path_version * 4 + _gates_open()
	if _path_version != version:
		_path_version = version
		var before := _path_cells
		_rebuild_path()
		for c in before:
			if not _path_cells.has(c):
				changed[c] = true
		for c in _path_cells:
			if before.get(c) != _path_cells[c]:
				changed[c] = true
	var first := _cells_seen.is_empty()
	for i in g._cells.size():
		if first or g._cells[i] != _cells_seen[i]:
			changed[Vector2i(i % g.width, i / g.width)] = true
	_cells_seen = g._cells.duplicate()
	return changed


## Make the model of what stands on a tile, unless the one that is there still fits.
func _show_building(c: Vector2i, cell: int, b: SimBuilding) -> bool:
	var key := _look_of(c, cell, b)
	var old: Node3D = _cell_nodes.get(c)
	if old != null:
		if old.get_meta("key") == key:
			return false
		old.queue_free()
		_rigs.erase(c)
	var node := _make_building(cell, c, b)
	var model := node
	if b is SimPortal and b.construction > 0:  # closed while it is built
		PortalRig.new(b, model, machinery.fx)
	elif b is SimTwinstone and b.construction > 0:
		TwinRig.new(model, false, machinery.fx)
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
		if cell == SimGrid.Cell.FENCE and Stonework.has_bowl(_fence_mask(c)):
			lamp = Lamps.BOWL
		if not lamp.is_empty():
			var glow := lamps.hang(node, lamp)
			if b is SimPortal:
				_portal = PortalRig.new(b, model, machinery.fx, glow)
			elif b is SimTwinstone:
				_twins[c] = TwinRig.new(model, _is_joined(b), machinery.fx, glow)
	return true


var _twins := {}  ## cell -> TwinRig, for every Twinstone that stands
var bonds := Bonds.new()
var linking: Variant = null  ## set by main: the Twinstone that is about to get another twin


## Has a Twinstone a twin, and are both finished?
func _is_joined(s: SimTwinstone) -> bool:
	var other := _world.buildings.get(s.twin) as SimTwinstone
	return other != null and s.construction <= 0 and other.construction <= 0


func _turn_twins(dt: float) -> void:
	for c: Vector2i in _twins.keys():
		var s := _world.buildings.get(c) as SimTwinstone
		if s == null or _twins[c].is_gone():
			_twins.erase(c)
		else:
			_twins[c].run(s, _is_joined(s), _world.gives_out(s), dt)


static func _eye_of(c: Vector2i) -> Vector3:
	return cell_to_world(c) + Buildings.TWIN_EYE


func _all_twinstones() -> Array[SimTwinstone]:
	var all: Array[SimTwinstone] = []
	for b in _world.buildings.values():
		if b is SimTwinstone:
			all.append(b)
	return all


func _show_bond(s: SimTwinstone, light: float, color := Bonds.LIGHT) -> void:
	if s != null and s.twin != SimTwinstone.NOWHERE:
		var first := s if s.cell < s.twin else _world.buildings[s.twin] as SimTwinstone  # the same bond, whichever is asked
		bonds.want(first.cell, _eye_of(first.cell), _eye_of(first.twin), light, _world.flow_from(first), 3, color)


## Which Twinstones belong together, while the player points at one, has chosen one, holds one to be
## built or picks a twin for one. c = the tile under the mouse.
func _show_bonds(c: Variant) -> void:
	var under: SimTwinstone = null
	if c != null:
		under = _world.buildings.get(c) as SimTwinstone
	var chosen: SimTwinstone = null
	if _selected != null:
		chosen = _world.buildings.get(_selected) as SimTwinstone
	if linking != null and _world.buildings.get(linking) is SimTwinstone:
		var one: SimTwinstone = _world.buildings[linking]
		var new := under != null and under != one and under.cell != one.twin
		for s in _all_twinstones():  # those it can have, and what will be broken for the one under the mouse
			if s != one:
				bonds.want([s.cell], _eye_of(s.cell), _eye_of(s.cell), 0.55, 0, 1)
		_show_bond(one, 0.5 if new else 1.0, Bonds.WRONG if new else Bonds.LIGHT)
		if new:
			_show_bond(under, 0.5, Bonds.WRONG)
		if c != null and (new or under == null):
			bonds.want("new", _eye_of(linking), _eye_of(c) if new else cell_to_world(c) + Vector3(0, 0.1, 0), 1.0 if new else 0.6, 0, 3 if new else 1)
	elif _building and _build_kind == SimGrid.Cell.TWINSTONE:
		for s in _all_twinstones():
			_show_bond(s, 0.4)
		var lone := _world.lone_twinstone()
		if lone != null and c != null and _ghost != null and _ghost.visible:
			bonds.want("new", _eye_of(lone.cell), _eye_of(c), 1.0, 0, 3, Bonds.LIGHT if _place_ok else Bonds.WRONG)
	else:
		if chosen != null:
			_show_bond(chosen, 1.0 if under == null or under == chosen or under.cell == chosen.twin else 0.4)
		if not _building:
			_show_bond(under, 1.0, Bonds.WRONG if demolish_mode else Bonds.LIGHT)
	bonds.draw(get_process_delta_time())


var _portal: PortalRig  ## opens and closes the game's one Portal
var _portal_fed := [0, -INF]  ## its energy as last seen, and when that changed


## Does the Portal wait for energy that no belt brings?
func _starves(p: SimPortal) -> bool:
	if p.energy != _portal_fed[0]:
		_portal_fed = [p.energy, _clock]
	return p.energy < SimPortal.ENERGY_MAX and not _world.infinite_ammo and _clock - _portal_fed[1] > 10.0


## Everything the model of a building depends on. The id: a new building gets a new model even if
## it is of the same type.
func _look_of(c: Vector2i, cell: int, b: SimBuilding) -> Array:
	if b == null:
		return [_fence_mask(c)]
	var look := [b.id, cell, b.construction > 0]
	if b is SimBelt:
		look.append_array([b.dir, BeltShapes.shape_of(_world, b), _path_cells.has(c), b.tier, b.walled])
	elif b is SimTower:
		look.append(b.type)  # an upgrade turns it into another tower
	elif b is SimPipe:
		look.append_array([_pipe_mask(c), _world.water.has(c)])  # joins its neighbours
	elif b is SimSplitter:
		look.append_array([splitter_mask(b), _splitter_wooden(b)])  # shows the belts it is joined to
	elif b is SimFactory:
		look.append_array([b.recipe, b.dir])  # the recipe's colour, the side it gives from
	elif b is SimStorehouse:
		look.append(_store_mask(b))  # what it has in store
	elif b is SimTownHall:
		look.append(_world.tier)  # it grows
	return look


var _seen := 0  ## what the map was made of at the last sync


func seen() -> int:
	return _seen


## Everything the look of the buildings depends on, in one number: most ticks change nothing.
func _signature() -> int:
	var n := hash([_world.grid._cells, _world.path_version, _gates_open(), _world.tier, _world.bridges.size()])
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
		elif b is SimTwinstone:  # belts and splitters beside it show whether goods come out of it
			n = n * 31 + int(_world.gives_out(b))
		elif b is SimStorehouse:
			n = n * 31 + _store_mask(b)
	for br: SimBelt in _world.bridges.values():
		n = n * 31 + br.id * 32 + br.tier * 8 + br.dir * 2 + int(br.construction > 0)
	return n


var lamps: Lamps
var village: Village
var rifts: Array[Rift] = [] ## what the monsters climb out of: one for every gate that has begun to open
signal shaken(strength: float)  ## a blow in the ground under one of them
var machinery := Machinery.new()  ## the moving parts of the buildings and their smoke
var fx: Fx:  ## for the glitter and smoke of weapons and buildings (see CombatView)
	set(v):
		fx = v
		machinery.fx = v
		village.fx = v
var _bridge_nodes := {}  ## cell -> Node3D for each raised belt
var _dusty_belt_meshes := {}  ## belt shape -> mesh trodden down in the sand (on the path)
var _roads: Array = []   ## the road from every gate that has begun to open, tile by tile
var _path_cells := {}    ## the tiles they run over -> is it trodden (or will it be, once the second gate is open)?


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
		if br == null or node.get_meta("key") != _bridge_key(br):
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
		node.set_meta("key", _bridge_key(br))
		node.position = cell_to_world(c)
		node.rotation.y = dir_yaw(br.dir)
		if br.construction > 0:
			for gi in node.find_children("*", "GeometryInstance3D", true, false):
				(gi as GeometryInstance3D).transparency = 0.5
		add_child(node)
		_bridge_nodes[c] = node


## What a raised belt looks like depends on this.
func _bridge_key(br: SimBelt) -> String:
	return "%d:%s:%d:%d:%d:%s" % [br.id, br.construction > 0, br.tier, br.dir, BeltShapes.shape_of(_world, br), ItemView.has_chute(_world, br)]


func _make_bridge(br: SimBelt) -> Node3D:
	var root := Buildings.bridge()
	if br != null and ItemView.has_chute(_world, br):
		root.add_child(Buildings.chute())
	var mi := MeshInstance3D.new()
	var tier_n: int = br.tier if br != null else 1  # a bridge looks like the line it carries
	var shape := BeltShapes.shape_of(_world, br) if br != null else BeltShapes.STRAIGHT
	mi.mesh = (_wood_belt_meshes if tier_n == 1 else (_stone_belt_meshes if tier_n == 2 else _belt_meshes))[shape]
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
	if _portal != null:
		var p := _world.buildings.get(_portal.cell) as SimPortal
		if p != null and p.construction <= 0:
			_portal.run(p, delta * pace)
		else:
			_portal = null
	_turn_twins(delta * pace)
	_update_fog()
	if _world.tick != _drawn_tick:
		_drawn_tick = _world.tick
		_aim_towers()
		_update_warnings()
	for c: Vector2i in _warn_labels:
		_warn_labels[c].scale = Vector3.ONE * (0.8 if _went_hungry.has(c) else 1.0 + 0.15 * sin(Time.get_ticks_msec() / 150.0))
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
			var haste := 7.0 if t.wash == 0 or _clock - rig.fired > TowerRig.POURS else 25.0  # a jet shows where it points
			rig.weapon.rotation.y = lerp_angle(rig.weapon.rotation.y, atan2(dir.x, dir.y), 1.0 - exp(-haste * dt))
		var wait := maxf(t.cooldown - alpha, 0.0)  # ticks until it can fire
		var alone := t.burst_left > 0
		var f := 1.0 - clampf(wait / maxi(t.cooldown_ticks, 1), 0.0, 1.0)
		if rig.empty:
			f = minf(f, 0.12)  # nothing to load
		rig.pose(f, _clock - rig.fired, wait / SimWorld.TICK_RATE, target != null, _clock, alone)
		if fx != null and dt > 0.0:
			rig.breathe(fx, f, _clock - rig.fired, target != null, _clock)


## Turns a tower to that monster: the nozzle follows the one its jet strikes, not another it takes along.
func aim_at(c: Vector2i, m: SimMonster) -> void:
	_aims[c] = m


## Once per tick: what every tower points at (display only), its rank and if it is out of ammo.
func _aim_towers() -> void:
	var turn := _world.tick
	for c in _rigs:
		var t := _world.buildings.get(c) as SimTower
		var rig: TowerRig = _rigs[c]
		if t == null or not is_instance_valid(rig.weapon):
			continue
		_update_rank(c, t)
		var loaded := t.has_ammo() or _world.infinite_ammo or t.cooldown > 0
		var empty := t.construction <= 0 and (not loaded or t.silent > 0)  # a boss's roar silences it too
		if rig.empty != empty:
			rig.empty = empty
			Models.overlay(rig.weapon, _tower_empty_mat if empty else null)
		if not loaded or t.silent > 0 or t.is_aura():
			_aims.erase(c)
			continue
		# A third of them look for a target in each tick; the others keep theirs while it lives.
		turn += 1
		var target: SimMonster = _aims.get(c)
		if turn % 3 != 0 and (target == null or target.hp > 0):
			continue
		if t.wash > 0:  # it keeps to the one it washes away, and then to the next it can take
			if target != null and target.wash > 0 and target.hp > 0:
				continue
			target = _world.wash_target(t)
			if target != null:
				_aims[c] = target
				continue
		var picked := _world._targets_in_range(SimWorld.cell_center(c), t.range_units, 1, t.aim, t.min_range)
		if picked.is_empty() and t.wash > 0:  # it waits for the one that comes
			picked = _world._targets_in_range(SimWorld.cell_center(c), t.range_units + 2 * SimWorld.UNIT, 1, "nearest", 0)
		if picked.is_empty():
			_aims.erase(c)
		else:
			_aims[c] = picked[0]


## Which way a wall goes on, as Stonework.wall() wants it: into walls and towers beside it, and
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
			SimGrid.Cell.TOWER, SimGrid.Cell.TWINSTONE:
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
			SimGrid.Cell.TOWER, SimGrid.Cell.TWINSTONE:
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
	if not e.kind in [SimGrid.Cell.TOWER, SimGrid.Cell.TOWN_HALL, SimGrid.Cell.PORTAL, SimGrid.Cell.TWINSTONE]:  # these never turn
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
				return Stonework.wall(0b0011)  # a corner with its pillar
			return Stonework.wall(_fence_mask(c), hash(Vector3i(c.x, c.y, 17)) % 4)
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
				mi.mesh = _dusty_belt_meshes.get(shape, mi.mesh)  # the monsters' path runs over it
			if b != null and not preview:
				_moving_belts[mi] = b
			var tier_n: int = b.tier if b is SimBelt else (3 if preview and _preview_belt_tier == 3 else (2 if preview and _preview_belt_tier == 2 else 1))
			mi.set_instance_shader_parameter("tier_stripe", BELT_TIER_STRIPES[tier_n - 1])
			return belt
		SimGrid.Cell.PIPE:
			return Buildings.pipe(0b0101 if preview else _pipe_mask(c), not preview and _world.water.has(c))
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
		SimGrid.Cell.LIFE_TREE: return Buildings.life_tree()
		SimGrid.Cell.PORTAL: return Buildings.portal()
		SimGrid.Cell.TWINSTONE: return Buildings.twinstone()
		SimGrid.Cell.TOWN_HALL: return Buildings.town_hall(1 if preview else _world.tier)
	return Node3D.new()  # rocks are drawn by the static batch, water by the ground


## What takes up more than one tile.
const BIG_KINDS := [SimGrid.Cell.FACTORY, SimGrid.Cell.ARMORY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.SMELTER,
	SimGrid.Cell.PUMP, SimGrid.Cell.ACADEMY, SimGrid.Cell.LIFE_TREE, SimGrid.Cell.TOWN_HALL]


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
		var tuft := Models.pebbles(h >> 9) if k == 0 else Foliage.node_of("shrub", h >> 9)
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
		var rate: float = (b.speed() if b is SimBelt else b.pace) / float(SimBelt.SPEED)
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
## 1 = output (something there takes items from it), 2 = input (something feeds it). From bit 8 on,
## one bit per side: a raised belt ends there, and its goods come in from above.
func splitter_mask(sp: SimSplitter) -> int:
	var mask := 0
	for d in 4:
		var n: SimBuilding = _world.building_at(sp.cell + SimBuilding.DIRS[d])
		var kind := 0
		if _feeds(n, sp.cell) or (n is SimSplitter and _splitters_before(n) < _splitters_before(sp)):
			kind = 2
		elif sp.is_closed(d):
			kind = 3  # shut by the player: always shown, connected or not
		elif n != null and sp.linked(_world, d):
			kind = 1
		mask |= kind << (d * 2)
		if ItemView.falls_into(_world, sp, d):
			mask |= 256 << d
	return mask


## Does it hand goods to that tile? (Of splitters side by side it takes more to tell: see below.)
func _feeds(b: SimBuilding, into: Vector2i) -> bool:
	return b is SimMiner or (b is SimTwinstone and _world.gives_out(b)) \
		or (b != null and not (b is SimTower) and not (b is SimSplitter) and b.front() == into)


## Goods never go back to the splitter they came from: how many splitters they pass, at least, before
## they get to this one.
func _splitters_before(sp: SimSplitter) -> int:
	var passed := {sp: 0}
	var todo: Array[SimSplitter] = [sp]
	while not todo.is_empty():
		var s: SimSplitter = todo.pop_front()
		for d in 4:
			var c := s.cell + SimBuilding.DIRS[d]
			var n := _world.building_at(c)
			var up: SimBelt = _world.bridges.get(c)
			if _feeds(n, s.cell) or (up != null and up.front() == s.cell):
				return passed[s]
			if n is SimSplitter and not passed.has(n):
				passed[n] = passed[s] + 1
				todo.append(n)
	return passed.size()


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
const DRY_TICKS := 45  ## a tower without ammo for so long is told of: the next round may be on its way
var _dry_since := {}  # tower cell -> the tick since which it has been out of ammo
var _went_hungry := {}  # tower cell -> true: it has ammo now, but lacked it in the last wave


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


## Pulsing "!" over towers without ammo, factories without a recipe, a Portal that gets no energy and a
## Twinstone without a twin; stale ones go away. Between two waves a still one over towers that lacked ammo in the last
## and are not loaded again.
func _update_warnings() -> void:
	var want := {}
	_went_hungry.clear()
	for t in _world.hungry_towers():
		if t.wash == 0 and t.ammo + t.special_ammo + t.aether_ammo >= SimTower.AMMO_MAX:
			continue
		want[t.cell] = Towers.TOPS[t.type] + 0.45
		_went_hungry[t.cell] = true
	for c in _rigs:
		var t := _world.buildings.get(c) as SimTower
		if t == null or not t.out_of_ammo() or _world.infinite_ammo:
			_dry_since.erase(c)
		elif _world.tick - int(_dry_since.get_or_add(c, _world.tick)) >= DRY_TICKS:
			want[c] = Towers.TOPS[t.type] + 0.45
			_went_hungry.erase(c)
	for b in _world.buildings.values():
		if b is SimFactory and b.recipe == "" and b.construction <= 0:
			want[b.cell] = 1.7
		elif b is SimPortal and b.construction <= 0 and _starves(b):
			want[b.cell] = 1.4
		elif b is SimTwinstone and b.construction <= 0 and b.twin == SimTwinstone.NOWHERE:
			want[b.cell] = 1.3
	for c in _warn_labels.keys():
		if not want.has(c):
			_warn_labels[c].queue_free()
			_warn_labels.erase(c)
	for c in want:
		_empty_warning(c, true, want[c])

## Buildings with bushes and pebbles round their foot.
const ROOTED_KINDS := [SimGrid.Cell.TOWER, SimGrid.Cell.FACTORY, SimGrid.Cell.STOREHOUSE, SimGrid.Cell.TOWN_HALL,
	SimGrid.Cell.ARMORY, SimGrid.Cell.ACADEMY, SimGrid.Cell.WORKSHOP, SimGrid.Cell.SMELTER, SimGrid.Cell.LIFE_TREE]


## Which sides of a pipe join another pipe or a pump: bit d for direction d (E, S, W, N).
func _pipe_mask(c: Vector2i) -> int:
	var m := 0
	for d in 4:
		var n: SimBuilding = _world.building_at(c + SimBuilding.DIRS[d])
		if n is SimPipe or n is SimPump:
			m |= 1 << d
		elif n is SimWorkshop and c == n.cell + SimBuilding.DIRS[(n.dir + 3) % 4]:
			m |= 1 << d  # the Item Forger's water inlet: the pipe runs right into it
		elif n is SimTower and (n as SimTower).wash > 0:
			m |= 1 << d
	return m


## How far the gates have come: 1 = the second one sleeps, 2 = it opens, 3 = monsters come out of it.
func _gates_open() -> int:
	return _world.gates_known() + int(_world.second_gate() >= 1.0)


func _rebuild_path() -> void:
	_roads = []
	_path_cells = {}
	for gate in _world.gates_known():
		var road := _world.road(gate)
		_roads.append(road)
		for c in road:
			if not _path_cells.has(c):
				_path_cells[c] = gate == 0 or _world.second_gate() >= 1.0
	_road_asked = []
	_lay_arrows(_roads)


func _lay_arrows(roads: Array) -> void:
	var at := {}  # tile -> its arrow; where the roads run together one is enough
	for road: Array in roads:
		for i in road.size():
			if at.has(road[i]):
				break
			var d := SimBuilding.DIRS.find(road[mini(i + 1, road.size() - 1)] - road[i])
			at[road[i]] = Transform3D(Basis(Vector3.UP, dir_yaw(d) if d >= 0 else 0.0) * ARROW_FLAT * Basis.from_scale(Vector3.ONE * 0.7),
				cell_to_world(road[i]) + Vector3(0, 0.06, 0))
	var mm := _path_mm.multimesh
	mm.instance_count = at.size()
	var arrows := at.values()
	for i in arrows.size():
		mm.set_instance_transform(i, arrows[i])


# --- The rifts --------------------------------------------------------------------------------

func _add_rift(gate: int, open: float) -> void:
	var stones := Buildings.rift(1 if gate == 0 else -1)
	stones.rotation.y = 0.0 if gate == 0 else -PI / 2.0
	var lamp := _add_landmark(stones, _world.gates[gate], Rift.GLOW)
	var rift := Rift.new(_world.gates[gate], Vector2.RIGHT if gate == 0 else Vector2.DOWN, _lands,
		"rift_heat" if gate == 0 else "second_heat", lamp, stones, open)
	rift.fx = fx
	rift.shaken.connect(shaken.emit)
	rifts.append(rift)
	if gate == 0:
		return
	for c: Vector2i in _decor.keys():  # nothing grows in the ash
		if (Vector2(c) + Vector2(0.5, 0.5)).distance_to(rift.start + rift.way * Rift.MID.x) < 4.5:
			_decor[c].queue_free()
			_decor.erase(c)


## The second one opens a little more for every wave that is beaten; the trees that stood there sink
## into the ground.
func _open_second_rift() -> void:
	if _world.gates_known() < 2:
		return
	if rifts.size() < 2:
		_add_rift(1, 0.0)
		var tw := create_tween()
		tw.tween_property(_grove, "position:y", -6.0, 3.2).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_callback(_grove.queue_free)
	rifts[1].gape(_world.second_gate())


var _ground_now := PackedByteArray()   ## both masks after each other, as they look right now
var _ground_goal := PackedByteArray()  ## ... and as they should become
var _ground_moving := {}               ## the places in them where the two still differ


func _ground_material(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("mask", _ground_tex[0])
	mat.set_shader_parameter("terrain_mask", _ground_tex[1])
	mat.set_shader_parameter("noise", MeshBake.soft_noise())
	mat.set_shader_parameter("close_by", preload("res://assets/land.png"))
	mat.set_shader_parameter("waves", preload("res://assets/water.png"))
	_lands.append(mat)
	return mat


## What the ground of a tile should look like: path, mineral, stone and wood in the first mask;
## rock, water, built on and iron in the second. The picture eases over to it (see _ease_ground).
func _mark_ground(c: Vector2i) -> void:
	var g := _world.grid
	var second := g.width * g.height * 4
	if _ground_goal.is_empty():
		_ground_goal.resize(second * 2)
	var marks := [0, 0, 0, 0, 0, 0, 0, 0]
	if _path_cells.has(c):
		marks[0] = 255 if _path_cells[c] else 120  # a faint track before anyone has walked there
	match g.get_resource(c):
		SimGrid.Ore.MINERAL: marks[1] = 255
		SimGrid.Ore.STONE: marks[2] = 255
		SimGrid.Ore.WOOD: marks[3] = 255
		SimGrid.Ore.IRON: marks[7] = 255
		SimGrid.Ore.AETHER:  # marked as mineral and iron at once
			marks[1] = 255
			marks[7] = 255
	match g.get_cell(c):
		SimGrid.Cell.EMPTY: pass
		SimGrid.Cell.ROCK: marks[4] = 255
		SimGrid.Cell.WATER: marks[5] = 255
		SimGrid.Cell.FENCE, SimGrid.Cell.BELT, SimGrid.Cell.PIPE, SimGrid.Cell.PORTAL: marks[6] = 130
		_: marks[6] = 255
	var first := (c.y * g.width + c.x) * 4
	for k in 8:
		var i := first + k if k < 4 else second + first + k - 4
		_ground_goal[i] = marks[k]
		if not _ground_now.is_empty() and _ground_now[i] != marks[k]:
			_ground_moving[i] = true


## Grass grows back and a new path wears in over about a second.
func _ease_ground(delta: float) -> void:
	if _ground_moving.is_empty():
		return
	var step := maxi(int(delta * 300.0), 1)
	for i: int in _ground_moving.keys():
		var to := _ground_goal[i]
		var now := _ground_now[i]
		_ground_now[i] = mini(now + step, to) if to > now else maxi(now - step, to)
		if _ground_now[i] == to:
			_ground_moving.erase(i)
	_upload_ground()


func _upload_ground() -> void:
	var g := _world.grid
	var half := _ground_now.size() / 2
	for i in 2:
		_ground_tex[i].update(Image.create_from_data(g.width, g.height, false, Image.FORMAT_RGBA8, _ground_now.slice(half * i, half * (i + 1))))


## Tufts of grass and small flowers all over the meadow, in patches of the map. Ferns stand in the
## beds of moss, and grass that has run to seed where it is dry (see meadow() in ground.gdshaderinc).
func _add_grass() -> void:
	const PATCH := 8
	const PER_TILE := 9
	var g := _world.grid
	var mat := _ground_material(GRASS_SHADER)
	var meshes: Array[ArrayMesh] = [_grass_mesh(), _flower_mesh(), _fern_mesh(), _seed_mesh()]
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var clumps := MeshBake.soft_noise().get_image()
	const FLOWERS := [Color(0.8, 0.77, 0.66), Color(0.74, 0.56, 0.2), Color(0.5, 0.42, 0.68)]  # daisies, buttercups, bellflowers
	const FERN := Color(0.085, 0.185, 0.062)
	const STRAW := Color(0.36, 0.3, 0.17)
	var cloud := func(at: Vector2) -> float: return clumps.get_pixelv(Vector2i(at.posmod(1.0) * 255.0)).r
	var ferns := {}  # there are few of them: one batch for four patches
	var seeds := {}
	for py in range(-PATCH / 2, g.height + PATCH / 2, PATCH):
		for px in range(-PATCH / 2, g.width + PATCH / 2, PATCH):
			var field := Vector2i(px, py) / (PATCH * 2)
			var at: Array[PackedVector2Array] = [[], []]  # grass, flowers
			for i in PATCH * PATCH * PER_TILE:
				var p := Vector2(px + rng.randf() * PATCH, py + rng.randf() * PATCH)
				# Thick in some places, thin in others.
				if clumps.get_pixelv(Vector2i((p * 0.09).posmod(1.0) * 255.0)).r * 1.5 - 0.25 > rng.randf():
					at[0].append(p)
					# Flowers stand together in drifts, each of one kind.
					if smoothstep(0.69, 0.78, clumps.get_pixelv(Vector2i((p * 0.083 + Vector2(0.3, 0.7)).posmod(1.0) * 255.0)).r) > rng.randf():
						at[1].append(p)
				if i % 5 == 0 and smoothstep(0.5, 0.64, cloud.call(p * 0.13 + Vector2(0.21, 0.21))) * 0.8 > rng.randf():
					ferns.get_or_add(field, []).append(p)
				elif i % 3 == 0 and smoothstep(0.56, 0.72, cloud.call(p * 0.071 + Vector2(0.37, 0.37))) * 0.75 > rng.randf():
					seeds.get_or_add(field, []).append(p)
			for k in 2:
				_sow(meshes[k], mat, at[k], rng, func(p: Vector2) -> Color: return FLOWERS[int(cloud.call(p * 0.013) * 11.0) % 3])
	for field: Vector2i in ferns:
		_sow(meshes[2], mat, ferns[field], rng, func(_p: Vector2) -> Color: return FERN)
	for field: Vector2i in seeds:
		_sow(meshes[3], mat, seeds[field], rng, func(_p: Vector2) -> Color: return STRAW)


## Plants of one kind, turned and sized at random.
func _sow(mesh: ArrayMesh, mat: ShaderMaterial, at: PackedVector2Array, rng: RandomNumberGenerator, color: Callable) -> void:
	if at.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = at.size()
	for i in at.size():
		mm.set_instance_transform(i, _xform(Vector3(at[i].x, 0, at[i].y), rng.randf() * TAU, rng.randf_range(0.65, 1.25)))
		mm.set_instance_custom_data(i, color.call(at[i]))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.add_to_group("fine_detail")  # hidden in low quality
	add_child(mi)


## One tuft: a few bent blades (see grass.gdshader for the colours).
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
	return st.commit()


## A fern: fronds that arch out from the middle, broad at the foot and pointed at the end.
static func _fern_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 7:
		var a := i * TAU / 7.0 + 0.3 * (i % 2)
		var out := Vector3(sin(a), 0, cos(a))
		var side := Vector3(out.z, 0, -out.x)
		var long := 0.2 + 0.05 * (i % 3)
		for j in 5:  # leaflets on both sides of the rib, smaller and smaller
			var t := 0.18 + 0.165 * j
			var rib := out * long * t + Vector3(0, 0.15 * sin(t * 2.5), 0)
			var on := out * long * (t + 0.17) + Vector3(0, 0.15 * sin((t + 0.17) * 2.5), 0)
			var wide := 0.062 * (1.05 - t)
			for way: float in [-1.0, 1.0]:
				for v in [[rib, 0.35 + 0.3 * t], [on, 0.5 + 0.4 * t], [rib + side * way * wide + out * 0.03 - Vector3(0, 0.012, 0), 0.75 + 0.25 * t]]:
					st.set_color(Color(v[1], 0.55, 0))
					st.add_vertex(v[0])
	return st.commit()


## Long thin stalks with pale ears, higher than the grass.
static func _seed_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 5:
		var a := i * 2.4 + 0.5
		var out := Vector3(sin(a), 0, cos(a))
		var side := Vector3(out.z, 0, -out.x)
		var foot := out * 0.03
		var neck := out * 0.07 + Vector3(0, 0.2 + 0.025 * (i * 3 % 4), 0)
		var tip := neck + out * 0.045 + Vector3(0, 0.065, 0)
		var mid := (neck + tip) * 0.5
		for v in [[foot - side * 0.007, 0.1, 0.2], [foot + side * 0.007, 0.1, 0.2], [neck, 0.8, 0.7],
				[neck, 0.85, 1.0], [mid + side * 0.015, 0.95, 1.0], [tip, 1.0, 1.0], [neck, 0.85, 1.0], [tip, 1.0, 1.0], [mid - side * 0.015, 0.95, 1.0]]:
			st.set_color(Color(v[1], v[2], 0))
			st.add_vertex(v[0])
	return st.commit()


## Four small round heads that show over the grass.
static func _flower_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for stem: Vector3 in [Vector3(0, 0.21, 0), Vector3(0.1, 0.16, 0.05), Vector3(-0.07, 0.18, 0.1), Vector3(-0.04, 0.14, -0.11)]:
		for i in 5:
			for v in [stem, stem + Vector3(sin(i * TAU / 5.0) * 0.027, -0.014, cos(i * TAU / 5.0) * 0.027),
					stem + Vector3(sin((i + 1) * TAU / 5.0) * 0.027, -0.014, cos((i + 1) * TAU / 5.0) * 0.027)]:
				st.set_color(Color(1.0 if v == stem else 0.8, 1, 0))
				st.add_vertex(v)
	return st.commit()


var _line_light := LineLight.new()
var _upgrading: Array = []


## The older belts that a click would upgrade: they light up.
func set_line_marks(cells: Array) -> void:
	_upgrading = cells


## Lights up the line of belts to be upgraded, or the one that the chosen building belongs to.
func _light_line() -> void:
	if not _upgrading.is_empty():
		_line_light.show_line(_world, [_upgrading, _seen], func() -> Dictionary:
			return {"ways": _upgrading.map(func(c: Vector2i) -> SimBuilding: return _world.buildings.get(c)), "ends": []})
		return
	var b: SimBuilding = null
	if _selected != null:
		b = _world.building_at(_selected)
		if b == null:
			b = _world.bridges.get(_selected)
	if b == null or b is SimPipe or b is SimPump:
		_line_light.show_line(_world, [], Callable())
	else:
		_line_light.show_line(_world, [b.id, _seen], SimSupply.line.bind(_world, b))
