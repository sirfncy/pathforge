class_name Models
extends RefCounted
## Builds view nodes from Kenney's model packs (CC0): Tower Defense Kit, Nature Kit and
## Castle Kit under assets/. Names are given as "pack/model", e.g. "td/tower-round-base".
## The TD models are 1x1 cell with the bottom at y=0 and the center at the origin.

const DIRS := {"td": "res://assets/kenney_td/", "nature": "res://assets/kenney_nature/",
	"castle": "res://assets/kenney_castle/"}

const SOFT := "res://assets/soft/"  ## rounded shapes made by tools/soften_models.gd

static var _cache := {}


static func scene(name: String) -> PackedScene:
	if not _cache.has(name):
		var parts := name.split("/")
		_cache[name] = _softened(load(DIRS[parts[0]] + parts[1] + ".glb"), parts[0], parts[1])
	return _cache[name]


## The model with its soft shapes and its own materials.
static func _softened(original: PackedScene, pack: String, model: String) -> PackedScene:
	var root := original.instantiate()
	var i := 0
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var file := "%s%s-%s-%d.res" % [SOFT, pack, model, i]
		i += 1
		if not ResourceLoader.exists(file):
			continue
		var soft: ArrayMesh = load(file)
		var hard: Mesh = (mi as MeshInstance3D).mesh
		for s in soft.get_surface_count():
			soft.surface_set_material(s, hard.surface_get_material(s))
		soft.set_meta("nature", pack == "nature")
		soft.set_meta("rock", model.begins_with("rock") or model.begins_with("stone"))
		soft.set_meta("round", model.contains("round") or model.contains("hexagon"))
		(mi as MeshInstance3D).mesh = soft
	var out := PackedScene.new()
	out.pack(root)
	root.free()
	return out


## Release the cached scenes (called when the game exits, so nothing leaks).
static func clear_cache() -> void:
	_cache.clear()
	_natural_cache.clear()
	_tint_cache.clear()
	_crystals.clear()
	_scenery.clear()
	_boulders.clear()
	for made in _towers.values() + _walls.values():
		(made as Node).free()
	_towers.clear()
	_walls.clear()
	MeshBake.clear_cache()


static func make(name: String) -> Node3D:
	return scene(name).instantiate()


## Add a model as a child at the given height. Returns it.
static func stack(parent: Node3D, name: String, y: float, scale: float = 1.0) -> Node3D:
	var n := make(name)
	n.position.y = y
	n.scale = Vector3.ONE * scale
	parent.add_child(n)
	return n


## Recolor a model (multiplies the texture) by swapping the material on all surfaces.
## leaves_only: recolour just the green (foliage) surfaces, so trunks stay brown.
static func tint(node: Node, color: Color, glow: float = 0.0, leaves_only := false) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i) as StandardMaterial3D
			if src == null:
				continue
			var c := color
			if leaves_only and not is_leaf(src):
				if not is_woody(src):
					continue
				c = BARK  # trunks and stems
			m.set_surface_override_material(i, tinted(src, c, glow if c == color else 0.0))


const BARK := Color(0.36, 0.23, 0.13)
static var _tint_cache := {}


static func is_leaf(mat: StandardMaterial3D) -> bool:
	return mat.albedo_color.g > mat.albedo_color.r * 1.15


static func is_woody(mat: StandardMaterial3D) -> bool:
	var c := mat.albedo_color
	return c.r > c.g * 1.1 and c.g > c.b * 1.1 and c.g > c.r * 0.45


## A recoloured copy of a material, shared by everything in that colour.
static func tinted(src: StandardMaterial3D, color: Color, glow := 0.0) -> StandardMaterial3D:
	var key := [src, color, glow]
	if not _tint_cache.has(key):
		var mat := src.duplicate() as StandardMaterial3D
		mat.albedo_color = color
		if glow > 0.0:
			mat.emission_enabled = true
			mat.emission = color
			mat.emission_energy_multiplier = glow
		_tint_cache[key] = mat
	return _tint_cache[key]


## Natural colours for buildings (see view/shaders/natural.gdshader).
const WOOD := Color(0.5, 0.4, 0.31)
const STONE := Color(0.66, 0.65, 0.63)
const SLATE := Color(0.36, 0.36, 0.38)
const BRICK := Color(0.56, 0.45, 0.36)  ## brown brick for splash towers
const WALL_BRICK := Color(0.47, 0.42, 0.38)  ## muted, greyer brick for the walls
static var _natural_shader: Shader
static var _natural_cache := {}


static func is_natural(mat: ShaderMaterial) -> bool:
	return _natural_shader != null and mat.shader == _natural_shader


## Re-colours a model with its own shading but natural colours: desaturated, then tinted.
static func naturalize(node: Node, tone: Color, saturation := 0.0, variation := 0.0) -> void:
	if _natural_shader == null:
		_natural_shader = load("res://view/shaders/natural.gdshader")
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			if not (src is StandardMaterial3D):
				continue
			var key := [src, tone, saturation, variation]
			if not _natural_cache.has(key):
				var sm := src as StandardMaterial3D
				var mat := ShaderMaterial.new()
				mat.shader = _natural_shader
				mat.set_shader_parameter("base", sm.albedo_color)
				mat.set_shader_parameter("has_tex", sm.albedo_texture != null)
				mat.set_shader_parameter("tex", sm.albedo_texture)
				mat.set_shader_parameter("tint", tone)
				mat.set_shader_parameter("saturation", saturation)
				mat.set_shader_parameter("variation", variation)
				_natural_cache[key] = mat
			m.set_surface_override_material(i, _natural_cache[key])


## Apply an overlay (e.g. a dark tint) over all surfaces, or remove it with null.
static func overlay(node: Node, mat: Material) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as GeometryInstance3D).material_overlay = mat


static var _towers := {}  ## type -> finished tower, copied for every new one


## Tower: a stack of tower pieces with a weapon on top. The weapon is stored in meta "weapon"
## so the view can turn it toward its target.
static func tower(type: String) -> Node3D:
	if not _towers.has(type):
		var made := _build_tower(type)
		var w: Node3D = made.get_meta("weapon")
		var way: Array[int] = []  # how to find the weapon again in a copy
		MeshBake.flatten(made, {w: true})
		while w != made:
			way.push_front(w.get_index())
			w = w.get_parent_node_3d()
		made.set_meta("weapon", way)
		_towers[type] = made
	var copy: Node3D = _towers[type].duplicate()
	var weapon: Node3D = copy
	for i in copy.get_meta("weapon"):
		weapon = weapon.get_child(i)
	copy.set_meta("weapon", weapon)
	return copy


static func _build_tower(type: String) -> Node3D:
	var root := Node3D.new()
	var body := Node3D.new()
	root.add_child(body)
	var weapon: Node3D
	match type:
		"splash":
			# Brick base with a pale stone crown, a timber catapult and a red banner.
			var crown := _stone_base(body, 0.8)
			naturalize(body, BRICK, 0.1, 1.0)
			naturalize(crown, STONE, 0.0, 0.6)
			weapon = stack(body, "td/weapon-catapult", 1.1)
			naturalize(weapon, WOOD, 0.45, 0.4)
			var banner := stack(body, "castle/flag-banner-short", 0.85, 0.7)
			banner.position += Vector3(0.36, 0, 0.36)
		"rockfall":  # Cannon Tower: a squat round stone fort with a big black cannon on a turntable
			var fort := stack(body, "td/tower-round-base", 0.0, 1.15)
			naturalize(fort, Color(0.5, 0.46, 0.52), 0.0, 0.5)  # cool grey-violet stone
			var ring := stack(body, "td/tower-round-bottom-b", 0.22, 1.05)
			naturalize(ring, Color(0.44, 0.4, 0.46), 0.0, 0.5)
			var iron := _flat_mat(Color(0.16, 0.16, 0.18))
			iron.metallic = 0.6
			iron.roughness = 0.4
			var brass := _flat_mat(Color(0.85, 0.6, 0.28))
			brass.metallic = 0.8
			brass.roughness = 0.3
			weapon = Node3D.new()  # turns toward the monsters; the barrel points along +Z
			weapon.position.y = 0.88
			body.add_child(weapon)
			_part(weapon, _box(Vector3(0.5, 0.12, 0.42)), _flat_mat(Color(0.42, 0.28, 0.17)), Vector3(0, 0.0, 0))  # carriage
			var barrel := CylinderMesh.new()
			barrel.top_radius = 0.13
			barrel.bottom_radius = 0.17
			barrel.height = 0.62
			barrel.radial_segments = 14
			_part(weapon, barrel, iron, Vector3(0, 0.17, 0.12)).rotation.x = PI / 2.0 - 0.25
			var muzzle := TorusMesh.new()
			muzzle.inner_radius = 0.1
			muzzle.outer_radius = 0.16
			_part(weapon, muzzle, iron, Vector3(0, 0.25, 0.42)).rotation.x = PI / 2.0 - 0.25
			var glow := _flat_mat(Color(1.0, 0.45, 0.15))
			glow.emission_enabled = true
			glow.emission = Color(1.0, 0.4, 0.1)
			glow.emission_energy_multiplier = 2.2
			_part(weapon, _sphere_mesh(0.08), glow, Vector3(0, 0.25, 0.43))  # a glowing charge in the mouth
			for k in [-1.0, 1.0]:
				_part(weapon, _box(Vector3(0.05, 0.05, 0.5)), brass, Vector3(k * 0.15, 0.17, 0.1)).rotation.x = -0.25  # brass bands
			weapon.scale = Vector3.ONE * 1.4  # a big gun: the ball sits in its mouth
		"trebuchet":
			var base := stack(body, "castle/tower-square-base", 0.0)
			base.scale = Vector3(1.0, 0.55, 1.0)
			weapon = Node3D.new()  # turns toward the monsters (+Z); the engine inside throws along +Z
			weapon.position.y = 0.55
			body.add_child(weapon)
			var engine := stack(weapon, "castle/siege-trebuchet", 0.0, 0.85)
			engine.rotation.y = -PI / 2.0
		"sniper":  # a tall lookout tower with a hooded marksman and a long rifle on top
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-middle-b", 1.2)
			stack(body, "td/tower-round-top-b", 1.8)
			naturalize(body, STONE, 0.0, 0.6)
			weapon = _marksman(body, 2.22, 1.25, false)
			var flag := stack(body, "castle/flag-banner-short", 1.9, 0.8)
			flag.position += Vector3(0.38, 0, 0.38)
		"deadeye":  # a hexagonal stone spire; the marksman has a huge gilded rifle
			stack(body, "castle/tower-hexagon-base", 0.0, 0.8)
			stack(body, "castle/tower-hexagon-mid", 0.8, 0.8)
			stack(body, "castle/tower-hexagon-mid", 1.6, 0.8)
			stack(body, "castle/tower-hexagon-top", 2.4, 0.8)
			naturalize(body, Color(0.44, 0.4, 0.47), 0.0, 0.4)  # dusky violet-grey stone
			weapon = _marksman(body, 2.72, 1.35, true)
		"bombard":  # Splitshot: a round iron-grey tower with one big ballista that looses three bolts at once
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-top-a", 1.2)
			naturalize(body, Color(0.48, 0.47, 0.5), 0.0, 0.5)  # iron-grey stone (tier 4)
			weapon = Node3D.new()
			weapon.position.y = 1.62
			body.add_child(weapon)
			_part(weapon, CylinderMesh.new(), _flat_mat(Color(0.3, 0.3, 0.33)), Vector3(0, 0.02, 0)).scale = Vector3(0.8, 0.06, 0.8)
			# A big repeating ballista built here: an oak stock, a wide iron bow with glowing
			# mineral tips, a taut string, three mineral bolts fanned out on the rail and a
			# mineral crystal mounted at the back that powers it.
			var oak := _flat_mat(Color(0.36, 0.24, 0.16))
			var steel := _flat_mat(Color(0.28, 0.29, 0.32))
			steel.metallic = 0.7
			steel.roughness = 0.35
			var mineral := _glow_mat(Color(0.3, 0.8, 1.0), 0.7)  # cyan, not blown out to white
			var cord := _flat_mat(Color(0.85, 0.82, 0.72))
			_part(weapon, _box(Vector3(0.16, 0.1, 0.86)), oak, Vector3(0, 0.12, 0.05))  # stock
			_part(weapon, _box(Vector3(0.24, 0.06, 0.14)), steel, Vector3(0, 0.12, 0.42))  # bow mount
			for side in [-1.0, 1.0]:
				var arm := _part(weapon, _box(Vector3(0.46, 0.07, 0.07)), steel, Vector3(side * 0.27, 0.13, 0.34))
				arm.rotation.y = side * 0.38  # swept back
				var tipg := _part(weapon, _sphere_mesh(0.045), mineral, Vector3(side * 0.49, 0.13, 0.25))
				tipg.scale = Vector3(1, 1.3, 1)
				var string := _part(weapon, _box(Vector3(0.018, 0.018, 1.0)), cord, Vector3.ZERO)
				string.name = "string_l" if side < 0 else "string_r"
				var sh := _part(weapon, _box(Vector3(0.05, 0.24, 0.26)), steel, Vector3(side * 0.42, 0.2, -0.12))
				sh.rotation.y = side * 0.3
				_part(weapon, _sphere_mesh(0.03), mineral, Vector3(side * 0.445, 0.24, -0.12))
			var bolt_head := _flat_mat(Color(0.75, 0.78, 0.82))
			bolt_head.metallic = 0.8
			for k in [-1, 0, 1]:
				var bolt := Node3D.new()
				bolt.name = "arrow" if k == 0 else ("arrow_l" if k < 0 else "arrow_r")
				bolt.position = Vector3(0, 0.2, 0.12)
				bolt.rotation.y = k * 0.22
				weapon.add_child(bolt)
				var shaft := CylinderMesh.new()
				shaft.top_radius = 0.018
				shaft.bottom_radius = 0.018
				shaft.height = 0.62
				_part(bolt, shaft, mineral, Vector3(0, 0, 0.12)).rotation.x = PI / 2.0
				var head := CylinderMesh.new()
				head.top_radius = 0.0
				head.bottom_radius = 0.045
				head.height = 0.12
				_part(bolt, head, bolt_head, Vector3(0, 0, 0.48)).rotation.x = PI / 2.0
			var crystal := MeshInstance3D.new()
			crystal.mesh = crystal_cluster_mesh(Color(0.3, 0.8, 1.0), 0.2, 0.8)
			crystal.position = Vector3(0, 0.17, -0.34)
			weapon.add_child(crystal)
			_part(weapon, _box(Vector3(0.3, 0.05, 0.2)), steel, Vector3(0, 0.16, -0.34))
			weapon.scale = Vector3.ONE * 1.45  # a big siege piece that fills the top of the tower
			ballista_draw(weapon, 1.0)  # drawn back and loaded
			var sb := stack(body, "castle/flag-banner-long", 1.25, 0.6)
			sb.position += Vector3(-0.38, 0, 0.38)
			tint(sb, Color(0.3, 0.32, 0.4))
		"ranger":  # a tall square timber tower with a big siege ballista and a green banner
			stack(body, "td/tower-square-bottom-a", 0.0)
			stack(body, "td/tower-square-middle-a", 0.6)
			stack(body, "td/tower-square-top-a", 1.2)
			naturalize(body, BRICK, 0.1, 1.0)  # the Arrow Tower's brown brick
			weapon = Node3D.new()  # turns toward its target; the siege ballista itself points along +X
			weapon.position.y = 1.65
			body.add_child(weapon)
			var siege := stack(weapon, "castle/siege-ballista", 0.0, 0.82)
			siege.rotation.y = -PI / 2.0  # its bolt now points along the weapon's +Z, at the monster
			naturalize(siege, Color(0.4, 0.28, 0.18), 0.2, 0.3)
			# Detail: iron shields either side, a quiver of spare bolts and a green pennant.
			var rsteel := _flat_mat(Color(0.3, 0.31, 0.34))
			rsteel.metallic = 0.7
			rsteel.roughness = 0.4
			var rbrass := _flat_mat(Color(0.85, 0.6, 0.28))
			rbrass.metallic = 0.8
			for side in [-1.0, 1.0]:
				var rsh := _part(weapon, _box(Vector3(0.05, 0.3, 0.34)), rsteel, Vector3(side * 0.46, 0.3, 0.05))
				rsh.rotation.y = side * 0.25
				_part(weapon, _sphere_mesh(0.035), rbrass, Vector3(side * 0.49, 0.36, 0.05))
				_part(weapon, _box(Vector3(0.06, 0.03, 0.3)), rbrass, Vector3(side * 0.485, 0.2, 0.05))
			var quiver := _part(weapon, CylinderMesh.new(), _flat_mat(Color(0.35, 0.22, 0.13)), Vector3(0.3, 0.3, -0.42))
			quiver.scale = Vector3(0.1, 0.18, 0.1)
			for q in 4:
				var spare := CylinderMesh.new()
				spare.top_radius = 0.012
				spare.bottom_radius = 0.012
				spare.height = 0.3
				var sp := _part(weapon, spare, _flat_mat(Color(0.55, 0.4, 0.25)), Vector3(0.27 + (q % 2) * 0.05, 0.5, -0.44 + (q / 2) * 0.05))
				sp.rotation.z = 0.1 * (q - 1.5)
			_part(weapon, _box(Vector3(0.025, 0.6, 0.025)), rsteel, Vector3(-0.3, 0.55, -0.4))
			_part(weapon, _box(Vector3(0.01, 0.14, 0.24)), _flat_mat(Color(0.25, 0.5, 0.25)), Vector3(-0.3, 0.76, -0.53))
			var gb := stack(body, "castle/flag-banner-short", 1.3, 0.75)
			gb.position += Vector3(0.38, 0, -0.38)
			tint(gb, Color(0.25, 0.5, 0.25))
		"frost":  # a tall icy spire ringed with crystals and a huge frost cluster on top
			stack(body, "td/tower-round-bottom-b", 0.0)
			stack(body, "td/tower-round-middle-b", 0.6)
			stack(body, "td/tower-round-crystals", 1.2)
			naturalize(body, Color(0.5, 0.58, 0.66), 0.0, 0.6)  # the Slow Tower's blue-grey stone
			var ice := MeshInstance3D.new()
			ice.mesh = crystal_cluster_mesh(Color(0.6, 0.9, 1.0), 0.5, 1.8)
			ice.position.y = 1.75
			body.add_child(ice)
			weapon = ice
		"tremor":  # a dark stone monolith, a light-blue mineral heart, and broken rocks orbiting it
			stack(body, "td/tower-square-bottom-a", 0.0, 1.25)
			stack(body, "td/tower-square-top-a", 0.72, 1.1)
			naturalize(body, Color(0.5, 0.58, 0.66), 0.0, 0.6)  # the Slow Tower's blue-grey stone
			var heart := MeshInstance3D.new()
			heart.mesh = crystal_cluster_mesh(Color(0.45, 0.95, 1.0), 0.6, 1.8)
			heart.position.y = 1.25
			body.add_child(heart)
			weapon = heart
			var orbit := Node3D.new()  # rock shards circling the crystal
			orbit.position.y = 1.55
			body.add_child(orbit)
			orbit.set_meta("anim", [Vector3.UP, 1.4, "spin"])
			for i in 5:
				var a := TAU * i / 5.0
				var rk := _part(orbit, boulder_mesh(i, 3), _flat_mat(Color(0.42, 0.4, 0.42)), Vector3(cos(a) * 0.5, sin(i * 1.7) * 0.08, sin(a) * 0.5))
				rk.rotation = Vector3(i, i * 2, 0)
				rk.scale = Vector3(0.1, 0.075, 0.085)
		"tempest":  # a violet spire with three aether crystals held far apart, power arcing between them
			stack(body, "td/tower-square-bottom-a", 0.0)
			stack(body, "td/tower-square-middle-a", 0.6)
			stack(body, "td/tower-square-top-a", 1.2)
			naturalize(body, Color(0.36, 0.3, 0.46), 0.0, 0.4)  # aether violet stone
			var cu := _flat_mat(Color(0.75, 0.45, 0.25))
			cu.metallic = 0.8
			var orbit := Node3D.new()
			orbit.position.y = 2.15
			body.add_child(orbit)
			orbit.set_meta("anim", [Vector3.UP, 0.8, "spin"])
			var beam_mat := _flat_mat(Color(1.0, 0.25, 0.68))  # the colour of its laser
			beam_mat.emission_enabled = true
			beam_mat.emission = Color(1.0, 0.25, 0.68)
			beam_mat.emission_energy_multiplier = 3.0
			var pts := []
			for i in 3:
				var p := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0)) * 0.55
				pts.append(p)
				var cr := MeshInstance3D.new()
				cr.mesh = crystal_cluster_mesh(Color(1.0, 0.45, 0.95), 0.22, 2.6)
				cr.position = p
				orbit.add_child(cr)
				_part(orbit, CylinderMesh.new(), cu, p + Vector3(0, -0.12, 0)).scale = Vector3(0.12, 0.1, 0.12)
			for i in 3:  # the arcs between the crystals
				var a: Vector3 = pts[i]
				var b: Vector3 = pts[(i + 1) % 3]
				var beam := MeshInstance3D.new()
				var bm := CylinderMesh.new()
				bm.top_radius = 0.02
				bm.bottom_radius = 0.02
				bm.height = a.distance_to(b)
				beam.mesh = bm
				beam.material_override = beam_mat
				beam.position = (a + b) / 2.0 + Vector3(0, 0.12, 0)
				beam.look_at_from_position(beam.position, b + Vector3(0, 0.12, 0), Vector3.UP)
				beam.rotate_object_local(Vector3.RIGHT, PI / 2.0)
				orbit.add_child(beam)
				beam.set_meta("anim", [Vector3.ZERO, 0.0, "flicker"])
			# More pink rays: from a glowing core in the middle out to each crystal, and one
			# straight up into the sky.
			var core := _part(orbit, _sphere_mesh(0.1), beam_mat, Vector3(0, 0.12, 0))
			core.set_meta("anim", [Vector3.ZERO, 0.0, "flicker"])
			for i in 3:
				var tip: Vector3 = pts[i] + Vector3(0, 0.12, 0)
				var ray := MeshInstance3D.new()
				var rm := CylinderMesh.new()
				rm.top_radius = 0.015
				rm.bottom_radius = 0.015
				rm.height = tip.length() - 0.12 + 0.12
				ray.mesh = rm
				ray.material_override = beam_mat
				ray.position = Vector3(0, 0.12, 0) + (tip - Vector3(0, 0.12, 0)) / 2.0
				ray.look_at_from_position(ray.position, tip, Vector3.UP)
				ray.rotate_object_local(Vector3.RIGHT, PI / 2.0)
				orbit.add_child(ray)
			var up_ray := CylinderMesh.new()
			up_ray.top_radius = 0.004
			up_ray.bottom_radius = 0.03
			up_ray.height = 1.1
			_part(orbit, up_ray, beam_mat, Vector3(0, 0.7, 0)).set_meta("anim", [Vector3.ZERO, 0.0, "flicker"])
			weapon = orbit
		"thunder":  # a tall violet hexagonal spire, a copper rod and a long orb crackling with current
			stack(body, "castle/tower-hexagon-base", 0.0, 0.8)
			stack(body, "castle/tower-hexagon-mid", 0.8, 0.8)
			stack(body, "castle/tower-hexagon-top", 1.6, 0.8)
			naturalize(body, Color(0.3, 0.26, 0.38), 0.0, 0.4)
			var tcu := _flat_mat(Color(0.75, 0.45, 0.25))
			tcu.metallic = 0.8
			var trod := CylinderMesh.new()
			trod.top_radius = 0.05
			trod.bottom_radius = 0.1
			trod.height = 0.6
			_part(body, trod, tcu, Vector3(0, 2.3, 0))
			var orb_root := Node3D.new()
			orb_root.position.y = 2.95
			body.add_child(orb_root)
			var glass := _flat_mat(Color(0.95, 0.75, 1.0))
			glass.emission_enabled = true
			glass.emission = Color(1.0, 0.45, 0.95)
			glass.emission_energy_multiplier = 2.2
			var orb := _part(orb_root, _sphere_mesh(0.22), glass, Vector3.ZERO)
			orb.scale = Vector3(1.0, 1.7, 1.0)  # long, egg-like
			orb.set_meta("anim", [Vector3.ZERO, 0.0, "flicker"])
			var spark := _flat_mat(Color(1.0, 0.85, 1.0))
			spark.emission_enabled = true
			spark.emission = Color(1.0, 0.8, 1.0)
			spark.emission_energy_multiplier = 4.0
			for k in 3:  # rings of current running round the orb
				var ring := Node3D.new()
				ring.rotation = Vector3(0.6 * k, k * 1.2, 0.3)
				orb_root.add_child(ring)
				var tm := TorusMesh.new()
				tm.inner_radius = 0.27 + k * 0.03
				tm.outer_radius = 0.29 + k * 0.03
				tm.rings = 24
				tm.ring_segments = 4
				_part(ring, tm, spark, Vector3.ZERO).scale = Vector3(1.0, 1.0, 1.0)
				ring.set_meta("anim", [Vector3(0, 1, 0), 2.5 + k, "spin"])
			# Pulsing current: arcs leap between the rod's coils and the orb.
			var arcs := CrackleArcs.new()
			arcs.color = Color(0.85, 0.55, 1.0)
			for k in 4:
				var a := TAU * k / 4.0
				arcs.anchors.append(Vector3(cos(a) * 0.13, 2.2 + k * 0.15, sin(a) * 0.13))
			for k in 5:
				var a := TAU * k / 5.0 + 0.4
				arcs.anchors.append(Vector3(cos(a) * 0.2, 2.95 + sin(a * 2.0) * 0.25, sin(a) * 0.2))
			body.add_child(arcs)
			weapon = orb_root
		"volley":  # a square stone keep with a bronze repeating turret and two banners
			var keep := stack(body, "castle/tower-square-base", 0.0)
			keep.scale = Vector3(0.9, 0.7, 0.9)
			var mid := stack(body, "castle/tower-square-mid", 0.7)
			mid.scale = Vector3(0.85, 0.55, 0.85)
			naturalize(body, BRICK, 0.1, 1.0)  # the Arrow Tower's brown brick
			weapon = stack(body, "td/weapon-turret", 1.25, 1.2)
			tint(weapon, Color(0.85, 0.6, 0.3))
			for corner in [Vector3(0.36, 0, 0.36), Vector3(-0.36, 0, -0.36)]:
				var ban := stack(body, "castle/flag-banner-short", 1.15, 0.75)
				ban.position += corner
		"slow":  # a squat stone tower holding a big, softly glowing frost-blue crystal
			stack(body, "td/tower-round-bottom-b", 0.0)
			stack(body, "td/tower-round-top-a", 0.6)
			naturalize(body, Color(0.5, 0.58, 0.66), 0.0, 0.6)  # blue-grey stone
			var cluster := MeshInstance3D.new()  # a big frost-blue crystal cluster
			cluster.mesh = crystal_cluster_mesh(Color(0.45, 0.95, 1.0), 0.42, 1.3)
			cluster.position.y = 1.4
			body.add_child(cluster)
			weapon = cluster
		"aura":  # a pale obelisk on a round dais, a golden ring and a gem floating above it
			stack(body, "td/tower-round-base", 0.0, 1.1)
			stack(body, "castle/tower-hexagon-mid", 0.25, 0.7)
			stack(body, "castle/tower-hexagon-top", 0.95, 0.7)
			naturalize(body, Color(0.88, 0.85, 0.78), 0.0, 0.3)
			var gold := _flat_mat(Color(0.95, 0.75, 0.3))
			gold.metallic = 0.9
			gold.roughness = 0.25
			gold.emission_enabled = true
			gold.emission = Color(1.0, 0.75, 0.3)
			gold.emission_energy_multiplier = 0.6
			var orbit := Node3D.new()
			orbit.position.y = 1.85
			body.add_child(orbit)
			var halo := TorusMesh.new()
			halo.inner_radius = 0.36
			halo.outer_radius = 0.42
			var hr := _part(orbit, halo, gold, Vector3.ZERO)
			hr.rotation.x = 0.35
			var gem := MeshInstance3D.new()
			gem.mesh = crystal_cluster_mesh(Color(1.0, 0.85, 0.4), 0.3, 2.2)
			gem.position.y = -0.15
			orbit.add_child(gem)
			weapon = orbit
		"storm":  # a round violet tower; an aether crystal held in a copper claw, slowly turning
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-b", 0.6)
			stack(body, "td/tower-round-top-b", 1.2)
			naturalize(body, Color(0.36, 0.3, 0.44), 0.0, 0.45)  # aether violet stone
			var copper := _flat_mat(Color(0.75, 0.45, 0.25))
			copper.metallic = 0.8
			copper.roughness = 0.35
			for k in 3:  # the claw's three prongs
				var a := TAU * k / 3.0
				var prong := _part(body, _box(Vector3(0.05, 0.5, 0.05)), copper, Vector3(cos(a) * 0.2, 2.05, sin(a) * 0.2))
				prong.rotation = Vector3(sin(a) * 0.35, 0, -cos(a) * 0.35)
			var heart := Node3D.new()
			heart.position.y = 2.15
			body.add_child(heart)
			var cr := MeshInstance3D.new()
			cr.mesh = crystal_cluster_mesh(Color(1.0, 0.45, 0.95), 0.36, 2.6)
			heart.add_child(cr)
			heart.set_meta("anim", [Vector3.UP, 0.9, "spin"])
			weapon = heart
		_:  # arrow: a goblin watchtower – stone footing, timber storey, a ballista on the deck
			var footing := stack(body, "td/tower-round-bottom-a", 0.0)
			naturalize(footing, STONE, 0.0, 0.6)
			var storey := stack(body, "td/tower-round-middle-a", 0.6)
			naturalize(storey, WOOD, 0.25, 0.5)
			var deck := stack(body, "td/tower-round-top-a", 1.2)
			naturalize(deck, Color(0.42, 0.28, 0.16), 0.25, 0.4)
			weapon = stack(body, "td/weapon-ballista", 1.7)
			naturalize(weapon, Color(0.55, 0.38, 0.22), 0.3, 0.3)
			var banner := stack(body, "castle/flag-banner-long", 1.25, 0.62)
			banner.position += Vector3(-0.36, 0, 0.36)
			tint(banner, Color(0.8, 0.22, 0.16))
			var pennant := stack(body, "castle/flag-pennant", 1.6, 0.7)
			pennant.position += Vector3(0.36, 0, -0.36)
			tint(pennant, Color(0.95, 0.75, 0.25))
			# A ladder up the side.
			var rung_mat := _flat_mat(Color(0.5, 0.33, 0.18))
			for side in [-0.09, 0.09]:
				_part(body, _box(Vector3(0.03, 1.25, 0.03)), rung_mat, Vector3(0.42, 0.62, side)).rotation.z = -0.08
			for k in 6:
				_part(body, _box(Vector3(0.03, 0.025, 0.2)), rung_mat, Vector3(0.4 + k * 0.008, 0.12 + k * 0.2, 0))
	if type in ["trebuchet"]:
		naturalize(body, BRICK, 0.1, 1.0)  # brick with varied shades
		tint(weapon, Color(0.45, 0.32, 0.2))  # dark oak engine
	_dress(type, body)
	root.set_meta("weapon", weapon)
	return root


## A cluster of six-sided crystals with pointed tips, leaning out from a common root, like a
## real mineral vein. Fits in about `size` (radius) and is made as one mesh with one material.
static func crystal_cluster_mesh(color: Color, size: float, glow := 1.4) -> ArrayMesh:
	var key := [color, size, glow]
	if not _crystals.has(key):
		_crystals[key] = _crystal_cluster(color, size, glow)
	return _crystals[key]


static var _crystals := {}


static func _crystal_cluster(color: Color, size: float, glow: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# [x, z, lean x, lean z, height, radius] for each crystal, the tallest in the middle.
	var shards := [[0.0, 0.0, 0.0, 0.0, 1.0, 0.24], [0.22, 0.08, 0.5, 0.15, 0.7, 0.17],
		[-0.2, 0.12, -0.45, 0.25, 0.62, 0.16], [0.05, -0.22, 0.1, -0.5, 0.55, 0.15],
		[-0.12, -0.15, -0.3, -0.35, 0.42, 0.12]]
	for sh in shards:
		var h: float = sh[4] * size * 1.6
		var r: float = sh[5] * size
		var prism := CylinderMesh.new()
		prism.top_radius = r
		prism.bottom_radius = r * 0.85
		prism.height = h * 0.72
		prism.radial_segments = 6
		prism.rings = 1
		var tip := CylinderMesh.new()
		tip.top_radius = 0.0
		tip.bottom_radius = r
		tip.height = h * 0.28
		tip.radial_segments = 6
		tip.rings = 1
		var lean := Basis(Vector3(sh[3], 0, -sh[2]).normalized() if absf(sh[2]) + absf(sh[3]) > 0 else Vector3.RIGHT,
			Vector2(sh[2], sh[3]).length() * 0.9)
		var base := Vector3(sh[0], 0, sh[1]) * size
		st.append_from(prism, 0, Transform3D(lean, base + lean * Vector3(0, h * 0.36, 0)))
		st.append_from(tip, 0, Transform3D(lean, base + lean * Vector3(0, h * 0.86, 0)))
	st.generate_normals()
	var mesh := st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = glow
	mat.roughness = 0.12
	mat.metallic_specular = 1.0
	mesh.surface_set_material(0, mat)
	return mesh


## A hooded marksman standing at height y, aiming a long rifle along +Z (the way weapons
## face when aimed). Built from simple shapes; `gilded` gives a bigger, golden rifle.
static func _marksman(body: Node3D, y: float, size: float, gilded: bool) -> Node3D:
	# A kneeling marksman built from rounded parts: boots, a hooded cloak over a tunic with a
	# belt and pouches, a scarf, a face under the hood, and a long rifle held to his cheek.
	# He faces +Z (the weapon turns toward the monsters).
	var root := Node3D.new()
	root.position.y = y
	root.scale = Vector3.ONE * size
	body.add_child(root)
	var cloak := _flat_mat(Color(0.22, 0.32, 0.2) if not gilded else Color(0.07, 0.06, 0.08))
	var tunic := _flat_mat(Color(0.5, 0.38, 0.24) if not gilded else Color(0.3, 0.06, 0.06))
	var leather := _flat_mat(Color(0.3, 0.19, 0.11))
	var skin := _flat_mat(Color(0.9, 0.7, 0.55))
	var dark := _flat_mat(Color(0.08, 0.07, 0.07))
	var scarf := _flat_mat(Color(0.75, 0.2, 0.15) if not gilded else Color(0.45, 0.03, 0.03))
	var metal := _flat_mat(Color(0.2, 0.2, 0.23))
	metal.metallic = 0.7
	metal.roughness = 0.35
	var wood := _flat_mat(Color(0.45, 0.27, 0.14))
	var gold := _flat_mat(Color(0.2, 0.18, 0.2))  # the Deadeye's rifle: blackened steel
	gold.metallic = 0.9
	gold.roughness = 0.3
	# Legs: the left knee down on the deck, the right foot planted forward.
	_cap(root, leather, 0.045, 0.2, Vector3(-0.07, 0.06, -0.06), Vector3(PI / 2.0 - 0.2, 0, 0))  # left shin, flat behind
	_cap(root, tunic, 0.05, 0.2, Vector3(-0.07, 0.13, 0.02), Vector3(0.5, 0, 0))                  # left thigh, down to the knee
	_cap(root, tunic, 0.05, 0.2, Vector3(0.07, 0.17, 0.07), Vector3(PI / 2.0, 0, 0))              # right thigh, forward
	_cap(root, leather, 0.045, 0.2, Vector3(0.07, 0.08, 0.15), Vector3(0, 0, 0))                  # right shin, upright
	_part(root, _box(Vector3(0.08, 0.05, 0.12)), dark, Vector3(0.07, 0.02, 0.18))                 # boot
	# Body: tunic, belt with pouches, cloak over the back and shoulders.
	_cap(root, tunic, 0.1, 0.3, Vector3(0, 0.33, 0.02), Vector3(0.15, 0, 0))
	_part(root, _box(Vector3(0.21, 0.04, 0.16)), leather, Vector3(0, 0.24, 0.02))
	for k in [-1.0, 1.0]:
		_part(root, _box(Vector3(0.05, 0.06, 0.04)), leather, Vector3(k * 0.08, 0.22, 0.09))
	var back := _cap(root, cloak, 0.12, 0.34, Vector3(0, 0.34, -0.05), Vector3(0.1, 0, 0))
	back.scale = Vector3(1.15, 1.0, 0.7)
	_part(root, _sphere_mesh(0.07), scarf, Vector3(0, 0.47, 0.03)).scale = Vector3(1.3, 0.6, 1.2)
	# Head: face, eyes and a deep hood.
	_part(root, _sphere_mesh(0.07), skin, Vector3(0, 0.55, 0.03))
	for k in [-1.0, 1.0]:
		_part(root, _sphere_mesh(0.011), dark, Vector3(k * 0.025, 0.56, 0.095))
	var hood := _part(root, _sphere_mesh(0.09), cloak, Vector3(0, 0.58, -0.005))
	hood.scale = Vector3(1.0, 1.05, 1.1)
	var peak := CylinderMesh.new()
	peak.top_radius = 0.0
	peak.bottom_radius = 0.06
	peak.height = 0.1
	peak.radial_segments = 8
	_part(root, peak, cloak, Vector3(0, 0.67, -0.04)).rotation.x = -0.5
	# Arms reaching to the rifle: the right hand at the grip, the left under the barrel.
	_cap(root, cloak, 0.035, 0.2, Vector3(0.09, 0.44, 0.08), Vector3(PI / 2.0 - 0.3, -0.2, 0))
	_cap(root, cloak, 0.035, 0.24, Vector3(-0.07, 0.43, 0.13), Vector3(PI / 2.0 - 0.1, 0.35, 0))
	_part(root, _sphere_mesh(0.03), skin, Vector3(0.05, 0.47, 0.17))
	_part(root, _sphere_mesh(0.03), skin, Vector3(0.0, 0.46, 0.27))
	# The rifle at the cheek.
	var gun := Node3D.new()
	gun.position = Vector3(0.04, 0.5, 0.06)
	root.add_child(gun)
	var length := 1.0 if gilded else 0.78
	var barrel := CylinderMesh.new()
	barrel.top_radius = 0.016 if not gilded else 0.024
	barrel.bottom_radius = barrel.top_radius
	barrel.height = length
	barrel.radial_segments = 8
	_part(gun, barrel, gold if gilded else metal, Vector3(0, 0, length * 0.5)).rotation.x = PI / 2.0
	var muzzle := Node3D.new()  # shots leave from the end of the barrel (see GridView.muzzle_point)
	muzzle.name = "barrel"
	muzzle.position = Vector3(0, 0, length - 0.2)
	gun.add_child(muzzle)
	_part(gun, _box(Vector3(0.045, 0.07, 0.3)), wood, Vector3(0, -0.025, 0.02))  # stock and fore-end
	var scope := CylinderMesh.new()
	scope.top_radius = 0.022
	scope.bottom_radius = 0.026
	scope.height = 0.2
	scope.radial_segments = 8
	_part(gun, scope, metal, Vector3(0, 0.05, 0.16)).rotation.x = PI / 2.0
	var lens_col := Color(1.0, 0.15, 0.1) if gilded else Color(0.5, 0.8, 1.0)  # an evil red eye
	var lens := _flat_mat(lens_col)
	lens.emission_enabled = true
	lens.emission = lens_col
	lens.emission_energy_multiplier = 2.5 if gilded else 1.0
	_part(gun, _sphere_mesh(0.02), lens, Vector3(0, 0.05, 0.26))
	if gilded:
		_part(gun, _box(Vector3(0.07, 0.03, 0.06)), gold, Vector3(0, -0.04, length * 0.55))
		_part(gun, _sphere_mesh(0.025), gold, Vector3(0, 0, length))  # a gold muzzle
	return root


## A capsule (a rounded limb) of radius r and height h, placed and turned.
static func _cap(parent: Node3D, mat: Material, r: float, h: float, pos: Vector3, rot: Vector3) -> MeshInstance3D:
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = maxf(h, r * 2.0)
	c.radial_segments = 10
	c.rings = 4
	var mi := _part(parent, c, mat, pos)
	mi.rotation = rot
	return mi


## Small finishing details for each tower type: trim, torches, ammo piles, runes.
static func _dress(type: String, body: Node3D) -> void:
	var gold := _flat_mat(Color(0.9, 0.7, 0.3))
	gold.metallic = 0.85
	gold.roughness = 0.3
	var copper := _flat_mat(Color(0.75, 0.45, 0.25))
	copper.metallic = 0.8
	copper.roughness = 0.35
	var iron := _flat_mat(Color(0.2, 0.2, 0.22))
	iron.metallic = 0.6
	var oak := _flat_mat(Color(0.36, 0.25, 0.16))
	match type:
		"arrow":
			_torch(body, Vector3(-0.4, 1.1, 0.4))
			_pile(body, "td/weapon-ammo-arrow", [Vector3(0.4, 0.0, -0.36), Vector3(0.34, 0.0, -0.42)], 0.9)
		"volley":
			_ring(body, 1.18, 0.42, 0.03, gold)
			_torch(body, Vector3(-0.42, 0.8, 0.42))
			_torch(body, Vector3(0.42, 0.8, -0.42))
			_pile(body, "td/weapon-ammo-arrow", [Vector3(0.42, 0.0, 0.3), Vector3(0.36, 0.0, 0.42), Vector3(0.44, 0.0, 0.4)], 0.9)
		"ranger":
			var lb := stack(body, "castle/flag-banner-long", 1.25, 0.6)
			lb.position += Vector3(-0.4, 0, 0.4)
			tint(lb, Color(0.25, 0.5, 0.25))
			_torch(body, Vector3(0.42, 1.0, 0.42))
			_pile(body, "td/weapon-ammo-arrow", [Vector3(-0.4, 0.0, -0.36), Vector3(-0.34, 0.0, -0.42)], 0.9)
		"splash":
			_pile(body, "td/weapon-ammo-boulder", [Vector3(-0.38, 0.0, 0.36), Vector3(-0.3, 0.0, 0.42), Vector3(-0.36, 0.12, 0.4)], 0.8)
			_torch(body, Vector3(0.42, 0.7, -0.42))
		"trebuchet":
			_pile(body, "td/weapon-ammo-boulder", [Vector3(0.4, 0.0, 0.4), Vector3(0.32, 0.0, 0.46), Vector3(0.46, 0.0, 0.3), Vector3(0.4, 0.13, 0.4)], 1.0)
			for corner in [Vector3(-0.47, 0, -0.47), Vector3(0.47, 0, -0.47), Vector3(-0.47, 0, 0.47)]:
				_part(body, _box(Vector3(0.1, 0.7, 0.1)), oak, corner + Vector3(0, 0.35, 0))  # timber posts
				_torch(body, corner + Vector3(0, 0.62, 0))
		"rockfall":
			_torch(body, Vector3(-0.42, 0.55, 0.42))
			_torch(body, Vector3(0.42, 0.55, -0.42))
		"sniper":
			var rb := stack(body, "castle/flag-banner-long", 1.6, 0.6)
			rb.position += Vector3(-0.38, 0, -0.38)
			tint(rb, Color(0.6, 0.15, 0.12))
			_ring(body, 0.6, 0.47, 0.025, iron)
			_ring(body, 1.2, 0.45, 0.025, iron)
		"deadeye":
			for y in [0.8, 1.6, 2.4]:
				_ring(body, y, 0.5, 0.035, _glow_mat(Color(0.25, 0.75, 1.0), 0.6))  # bands of glowing mineral
			for corner in [Vector3(0.42, 0, 0.42), Vector3(-0.42, 0, -0.42)]:
				var db := stack(body, "castle/flag-banner-long", 2.3, 0.6)
				db.position += corner
				tint(db, Color(0.3, 0.04, 0.05))
		"bombard":
			_ring(body, 0.3, 0.52, 0.04, copper)
			_ring(body, 0.82, 0.5, 0.04, copper)
			var barrel := CylinderMesh.new()
			barrel.top_radius = 0.1
			barrel.bottom_radius = 0.1
			barrel.height = 0.26
			_part(body, barrel, oak, Vector3(-0.38, 0.13, 0.38))  # a powder keg
			_ring(body, 0.13, 0.105, 0.015, iron).position += Vector3(-0.38, 0, 0.38)
			_torch(body, Vector3(-0.42, 0.75, -0.42))
		"slow":
			_rune_ring(body, 0.04, 0.5, Color(0.45, 0.95, 1.0))
			_ring(body, 1.2, 0.3, 0.03, gold)
		"frost":
			_rune_ring(body, 0.04, 0.52, Color(0.6, 0.9, 1.0))
			var ice := _glow_mat(Color(0.7, 0.92, 1.0), 0.6)
			for i in 8:  # icicles hanging from the crystal crown
				var a := TAU * i / 8.0
				var cone := CylinderMesh.new()
				cone.top_radius = 0.035
				cone.bottom_radius = 0.0
				cone.height = 0.22 + 0.08 * (i % 3)
				_part(body, cone, ice, Vector3(cos(a) * 0.36, 1.16 - cone.height * 0.5, sin(a) * 0.36))
			for sp in [Vector3(0.4, 0, 0.3), Vector3(-0.36, 0, 0.4), Vector3(0.3, 0, -0.42)]:
				var shard := MeshInstance3D.new()
				shard.mesh = crystal_cluster_mesh(Color(0.6, 0.9, 1.0), 0.16, 1.2)
				shard.position = sp
				body.add_child(shard)
		"tremor":
			var lava := _glow_mat(Color(0.45, 0.9, 1.0), 2.2)  # cracks glowing mineral-blue
			for i in 4:  # glowing cracks running down the monolith
				var a := TAU * (i + 0.5) / 4.0
				var crack := _part(body, _box(Vector3(0.04, 0.6, 0.02)), lava, Vector3(cos(a) * 0.4, 0.45, sin(a) * 0.4))
				crack.rotation.y = -a
				crack.rotation.z = 0.25
			_rune_ring(body, 0.04, 0.58, Color(0.45, 0.9, 1.0))
		"storm":
			var halo := TorusMesh.new()
			halo.inner_radius = 0.3
			halo.outer_radius = 0.34
			var h := _part(body, halo, _glow_mat(Color(1.0, 0.5, 0.95), 1.6), Vector3(0, 2.15, 0))
			h.rotation.x = 0.5
			_ring(body, 1.8, 0.4, 0.03, copper)
		"tempest":
			for corner in [Vector3(0.4, 0, 0.4), Vector3(-0.4, 0, 0.4), Vector3(0.4, 0, -0.4), Vector3(-0.4, 0, -0.4)]:
				var rod := CylinderMesh.new()
				rod.top_radius = 0.02
				rod.bottom_radius = 0.04
				rod.height = 0.5
				_part(body, rod, copper, corner + Vector3(0, 1.95, 0))
				_part(body, _sphere_mesh(0.05), _glow_mat(Color(1.0, 0.5, 0.95), 2.0), corner + Vector3(0, 2.22, 0))
		"thunder":
			for k in 4:  # copper coils up the lightning rod
				_ring(body, 2.15 + k * 0.17, 0.13 - k * 0.015, 0.025, copper)
			_rune_ring(body, 0.04, 0.55, Color(1.0, 0.5, 0.95))


## A flat torus band around the tower at height y.
static func _ring(body: Node3D, y: float, radius: float, thick: float, mat: Material) -> MeshInstance3D:
	var t := TorusMesh.new()
	t.inner_radius = radius - thick
	t.outer_radius = radius + thick
	t.rings = 32  # smooth, not a hexagon
	t.ring_segments = 6
	var mi := _part(body, t, mat, Vector3(0, y, 0))
	mi.scale = Vector3(1, 0.6, 1)
	return mi


## A glowing rune circle on the ground around the tower.
static func _rune_ring(body: Node3D, y: float, radius: float, c: Color) -> void:
	_ring(body, y, radius, 0.025, _glow_mat(c, 2.0))


## A wall torch: an iron bracket with a flame-coloured glow (no real light, for speed).
static func _torch(body: Node3D, pos: Vector3) -> void:
	_part(body, _box(Vector3(0.05, 0.14, 0.05)), _flat_mat(Color(0.18, 0.16, 0.15)), pos)
	_part(body, _sphere_mesh(0.055), _glow_mat(Color(1.0, 0.6, 0.2), 3.0), pos + Vector3(0, 0.1, 0))


## A small pile of ammo models at the tower's foot.
static func _pile(body: Node3D, model: String, spots: Array, scale: float) -> void:
	for i in spots.size():
		var m := stack(body, model, 0.0, scale)
		m.position += spots[i]
		m.rotation.y = i * 1.7


## Splitshot's bow: draw 1 = the string pulled back to the nock with the bolts on it,
## 0 = released, the string straight across the bow. Places the strings and the bolts.
static func ballista_draw(weapon: Node3D, draw: float) -> void:
	var nock_z := lerpf(0.25, -0.2, draw)
	for side in [-1.0, 1.0]:
		var st := weapon.get_node_or_null("string_l" if side < 0 else "string_r") as Node3D
		if st == null:
			continue
		var tip := Vector3(side * 0.49, 0.13, 0.25)
		var nock := Vector3(0, 0.13, nock_z)
		var d := nock - tip
		st.position = (tip + nock) * 0.5
		st.rotation = Vector3(0, atan2(d.x, d.z), 0)
		st.scale = Vector3(1, 1, maxf(d.length(), 0.01))
	for bn in ["arrow", "arrow_l", "arrow_r"]:
		var b := weapon.get_node_or_null(bn) as Node3D
		if b != null:
			b.position.z = nock_z + 0.32  # the bolts ride the string


static func _glow_mat(c: Color, energy: float) -> StandardMaterial3D:
	var m := _flat_mat(c)
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	return m


static func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	return m


static func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b


static func _rod(top: float, bottom: float, height: float) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	return m


static func _sphere_mesh(r: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = 10
	m.rings = 5
	return m


static func _part(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi


## Square stone body; returns the crenellated top.
static func _stone_base(body: Node3D, height: float) -> Node3D:
	var base := stack(body, "castle/tower-square-base", 0.0)
	base.scale = Vector3(0.95, height, 0.95)
	var top := stack(body, "castle/tower-square-top", height)
	top.scale = Vector3(0.95, 1.0, 0.95)
	return top


## Fence: wooden panels along the axes that have neighboring fences.
## mask: bit 0 = neighbor along x, bit 1 = neighbor along z.
static var _scenery := {}


## A tree, rock or bush of the landscape as one mesh, in the game's own greens and greys.
static func scenery(model: String) -> Mesh:
	if not _scenery.has(model):
		var n: Node3D
		if model.begins_with("shrub"):
			n = shrub(model.to_int())
		elif model.begins_with("tree"):
			n = tree(model.to_int())
		elif model.begins_with("pine"):
			n = pine(model.to_int())
		else:
			n = crag(model.to_int())
		MeshBake.flatten(n)
		_scenery[model] = (n.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D).mesh
		n.free()
	return _scenery[model]


const LEAF_GREENS := [Color(0.37, 0.57, 0.22), Color(0.3, 0.5, 0.2), Color(0.44, 0.61, 0.24)]


## A round little bush: a few soft balls of leaves. kind picks one of a handful of shapes.
static func shrub(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % 6 + 11
	var leaf := _flat_mat(LEAF_GREENS[kind % 3])
	leaf.roughness = 1.0
	for i in 5:
		var r := rng.randf_range(0.09, 0.15) * (1.25 if i == 0 else 1.0)
		var ball := _sphere_mesh(r)
		ball.radial_segments = 12
		ball.set_meta("leafy", 0.5)
		var a := i * 1.7 + rng.randf()
		var out := 0.0 if i == 0 else rng.randf_range(0.1, 0.16)
		_part(root, ball, leaf, Vector3(sin(a) * out, r * (0.95 if i == 0 else 0.6), cos(a) * out)).scale = Vector3(1, 0.88, 1)
	return root


static var _globes := {}  ## detail -> [points, triangles]


## A ball of even triangles (a cube blown up): its points, one unit from the middle, and triangles.
static func _globe(detail: int) -> Array:
	if not _globes.has(detail):
		var points := PackedVector3Array()
		var idx := PackedInt32Array()
		for face in 6:
			var ax := face % 3
			for j in detail + 1:
				for i in detail + 1:
					var u := Vector3.ZERO
					u[ax] = 1.0 if face < 3 else -1.0
					u[(ax + 1) % 3] = tan((i * 2.0 / detail - 1.0) * PI / 4.0)
					u[(ax + 2) % 3] = tan((j * 2.0 / detail - 1.0) * PI / 4.0)
					points.append(u.normalized())
					if i > 0 and j > 0:
						var k := points.size() - 1
						MeshBake.quad(idx, points, points, k, k - 1, k - detail - 2, k - detail - 1)
		_globes[detail] = [points, idx]
	return _globes[detail]


static func _mesh_of(v: PackedVector3Array, n: PackedVector3Array, idx: PackedInt32Array, cols = null) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


const TREES := 6  ## different leafy trees
const PINES := 5  ## different firs
const PINE_GREEN := Color(0.2, 0.41, 0.19)


## A leafy tree: a crown of overlapping balls of leaves on a short, leaning trunk.
static func tree(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % TREES + 211
	var height := rng.randf_range(0.4, 0.62)
	var top := Vector3(rng.randf_range(-0.09, 0.09), height, rng.randf_range(-0.09, 0.09))
	var trunk := _part(root, _rod(0.045, 0.08, height + 0.12), _flat_mat(BARK), top * 0.5)
	trunk.basis = Basis(Quaternion(Vector3.UP, top.normalized()))
	var wide := rng.randf_range(0.3, 0.37)
	var tall := rng.randf_range(0.7, 1.15)  # round crowns and high ones
	var balls: Array[Vector4] = [Vector4(top.x, height + wide * 0.8, top.z, wide)]
	var around := 5 + kind % 2
	var a := rng.randf() * TAU
	for i in around:
		a += TAU / around * rng.randf_range(0.85, 1.15)
		var out := wide * rng.randf_range(0.62, 0.88)
		balls.append(Vector4(top.x + cos(a) * out, height + wide * rng.randf_range(0.2, 0.75) * tall, top.z + sin(a) * out,
			wide * rng.randf_range(0.52, 0.72)))
	balls.append(Vector4(top.x + cos(a) * wide * 0.25, height + wide * (0.8 + tall * 0.75), top.z + sin(a) * wide * 0.25, wide * 0.66))
	var leaf := _flat_mat([Color(0.32, 0.51, 0.19), Color(0.27, 0.46, 0.18), Color(0.38, 0.54, 0.2)][kind % 3])
	leaf.roughness = 1.0
	_part(root, _crown_mesh(balls, kind), leaf, Vector3.ZERO)
	return root


## Balls of leaves (middle and radius) as one crown: what lies inside another ball is left out,
## it is dark in the folds between them, and the light falls on the crown as a whole.
static func _crown_mesh(balls: Array[Vector4], kind: int) -> ArrayMesh:
	var mid := Vector3.ZERO
	var low := INF
	var high := -INF
	for b in balls:
		mid += Vector3(b.x, b.y, b.z) / balls.size()
		low = minf(low, b.y - b.w)
		high = maxf(high, b.y + b.w)
	var globe := _globe(4)
	var points: PackedVector3Array = globe[0]
	var tris: PackedInt32Array = globe[1]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for b in balls:
		var first := v.size()
		var out := PackedByteArray()  # which points of this ball lie outside the others
		for u in points:
			var bump := 1.0 + 0.09 * sin(u.x * 7.0 + kind + b.x * 9.0) * sin(u.y * 6.0 + kind * 2.0) * sin(u.z * 7.0 + b.z * 9.0)
			var p := Vector3(b.x, b.y, b.z) + u * b.w * bump
			var free := 9.0  # how far out of the nearest other ball, in its radii
			for o in balls:
				if o != b:
					free = minf(free, p.distance_to(Vector3(o.x, o.y, o.z)) / o.w - 1.0)
			out.append(1 if free > -0.04 else 0)
			var up := (p.y - low) / (high - low)
			v.append(p)
			n.append(u.lerp((p - mid).normalized(), 0.5).normalized())
			cols.append(Color(0.8 * lerpf(0.66, 1.16, up) * lerpf(0.62, 1.0, smoothstep(-0.1, 0.3, free)), 1.0, lerpf(0.25, 0.75, up)))
		for t in range(0, tris.size(), 3):
			if out[tris[t]] + out[tris[t + 1]] + out[tris[t + 2]] > 0:
				idx.append_array([first + tris[t], first + tris[t + 1], first + tris[t + 2]])
	var mesh := _mesh_of(v, n, idx, cols)
	mesh.set_meta("nature", true)
	return mesh


## A fir: skirts of drooping branches with ragged rims, each a little smaller than the one below.
static func pine(kind: int, green := PINE_GREEN) -> Node3D:
	const AROUND := 20
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % PINES + 307
	_part(root, _rod(0.04, 0.065, 0.36), _flat_mat(BARK), Vector3(0, 0.14, 0))
	var tiers := 4 + kind % 2
	var tall := rng.randf_range(1.2, 1.6)
	var wide := rng.randf_range(0.31, 0.38)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for t in tiers:
		var f := float(t) / tiers
		var r := wide * (1.0 - f * 0.74)
		var rim := 0.2 + (tall - 0.2) * f * 0.88
		var top := minf(rim + (tall - 0.2) / tiers * 1.6, tall)
		var turn := rng.randf() * TAU
		var branches := 4 + rng.randi() % 2
		var under := 0.62 if t < tiers - 1 else 1.0  # in the shade of the skirt above
		# from the tip out over the rim and in under the skirt: [width, height, ragged, shade]
		for ring in [[0.0, 1.0, 0.0, under], [0.38, 0.58, 0.0, under], [0.76, 0.22, 0.5, 0.98], [1.0, 0.0, 1.0, 1.16], [0.84, 0.0, 1.0, 0.5]]:
			for i in AROUND + 1:
				var a := TAU * i / AROUND
				var tuft := sin(a * branches + turn)
				var out: float = r * ring[0] * (1.0 + 0.13 * tuft * ring[2])
				v.append(Vector3(cos(a) * out, lerpf(rim, top, ring[1]) - 0.035 * tuft * ring[2], sin(a) * out))
				n.append(Vector3(cos(a), 0.75, sin(a)).normalized())
				cols.append(Color(0.8 * ring[3] * lerpf(0.82, 1.12, f), 1.0, lerpf(0.15, 0.7, f)))
				var k := v.size() - 1
				if ring[1] < 1.0 and i > 0:
					MeshBake.quad(idx, v, n, k, k - 1, k - AROUND - 2, k - AROUND - 1)
	var mesh := _mesh_of(v, n, idx, cols)
	mesh.set_meta("nature", true)
	var needles := _flat_mat(green)
	needles.roughness = 1.0
	_part(root, mesh, needles, Vector3.ZERO)
	return root


static var _boulders := {}  ## (kind, detail) -> mesh


## A rounded rock about one unit in radius: a ball cut by fourteen planes that melt softly into
## each other where they meet. kind picks one of eight shapes; the finer ones grow moss on top.
static func boulder_mesh(kind: int, detail := 4) -> ArrayMesh:
	var key := Vector2i(kind % 8, detail)
	if _boulders.has(key):
		return _boulders[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = key.x + 401
	var planes := PackedVector3Array()  # each normal, divided by the plane's distance from the middle
	for i in 14:
		var up := 1.0 - (i + 0.5) / 7.0
		var way := Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * sqrt(1.0 - up * up) + Vector3(0, up, 0)
		way += Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * 0.6
		planes.append(way.normalized() / rng.randf_range(0.76, 1.0))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for u: Vector3 in _globe(detail)[0]:
		var sum := 0.0
		var slope := Vector3.ZERO
		for p in planes:
			var d := maxf(u.dot(p), 0.0)
			var e := pow(d, 8.0)
			slope += p * e
			sum += e * d
		v.append(u * pow(sum, -1.0 / 9.0))
		n.append(slope.normalized())
	var mesh := _mesh_of(v, n, _globe(detail)[1])
	mesh.set_meta("rock", detail > 4)
	_boulders[key] = mesh
	return mesh


static func _boulder(root: Node3D, rng: RandomNumberGenerator, detail: int, color: Color, at: Vector3, size: Vector3) -> void:
	var tone := 1.0 + (rng.randi() % 3 - 1) * 0.07
	var b := _part(root, boulder_mesh(rng.randi(), detail), _flat_mat(Color(color.r * tone, color.g * tone, color.b * tone)), at)
	b.basis = Basis.from_euler(Vector3(rng.randf_range(-0.25, 0.25), rng.randf() * TAU, rng.randf_range(-0.25, 0.25))) * Basis.from_scale(size)


## A crag that fills a tile: a few big rounded rocks leaning on each other.
static func crag(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % CRAGS + 57
	var color: Color = [Color(0.47, 0.45, 0.42), Color(0.43, 0.42, 0.42), Color(0.46, 0.42, 0.37)][kind % 3]
	var tall := rng.randf_range(0.42, 0.72) if kind % 4 else 0.95
	_boulder(root, rng, 6, color, Vector3(0, tall * 0.55, 0), Vector3(0.42, tall, 0.38))
	var a := rng.randf() * TAU
	for i in 3:
		a += rng.randf_range(1.7, 2.4)
		var r := rng.randf_range(0.2, 0.32)
		_boulder(root, rng, 5, color, Vector3(cos(a) * 0.36, r * 0.5, sin(a) * 0.36), Vector3(r, r * rng.randf_range(0.8, 1.4), r))
	return root


const CRAGS := 8  ## different crags


## Boulders lying together on a tile (the ore nodes, the rim of a mine), with knobs of ore
## bulging out of them if a colour for it is given.
static func rocks(kind: int, color: Color, ore := Color.TRANSPARENT, count := 4) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % 6 + 91
	for i in count:
		var r := rng.randf_range(0.27, 0.34) if i == 0 else rng.randf_range(0.17, 0.24)
		var a := i * 2.1 + rng.randf()
		var at := Vector3(cos(a), 0, sin(a)) * (0.04 if i == 0 else rng.randf_range(0.28, 0.36)) + Vector3(0, r * 0.45, 0)
		_boulder(root, rng, 4, color, at, Vector3(r, r * rng.randf_range(0.85, 1.15), r))
		if ore.a > 0.0:
			for k in 2:
				var way := Vector3(rng.randf_range(-0.8, 0.8), 0.8, rng.randf_range(-0.8, 0.8)).normalized()
				_boulder(root, rng, 3, ore, at + way * r * 0.82, Vector3.ONE * r * 0.36)
	return root


## Two or three rounded stones lying together.
static func pebbles(kind: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = kind % 6 + 23
	for i in 3:
		var stone := _sphere_mesh(rng.randf_range(0.05, 0.09) * (1.3 if i == 0 else 0.8))
		stone.radial_segments = 8
		var g := rng.randf_range(0.42, 0.56)
		var a := i * 2.3 + rng.randf()
		var s := _part(root, stone, _flat_mat(Color(g, g * 0.97, g * 0.91)), Vector3(sin(a), 0, cos(a)) * (0.0 if i == 0 else 0.12) + Vector3(0, 0.02, 0))
		s.scale = Vector3(1.15, 0.7, 0.95)
		s.rotation.y = rng.randf() * TAU
	return root


static var _walls := {}  ## mask -> finished wall, copied for every tile
const WALL_STONES := [Color(0.56, 0.49, 0.4), Color(0.49, 0.445, 0.39), Color(0.61, 0.54, 0.44), Color(0.47, 0.44, 0.41),
	Color(0.53, 0.46, 0.36), Color(0.58, 0.53, 0.46), Color(0.52, 0.48, 0.42), Color(0.47, 0.47, 0.33)]  ## the last one is mossy


## A tile of dry stone wall. mask: bit 0..3 = the wall goes on toward SimBuilding.DIRS[bit],
## 4..7 = toward the corner between two of them; the same bit + 8 = there it meets a tower, a
## rock or a shore, so it runs a little further. Corners and ends get a pier, ends a fire bowl.
## variant (0..3): the same wall out of other stones, so that a long one does not repeat itself.
static func fence(mask: int, variant := 0) -> Node3D:
	var key := Vector2i(mask, variant)
	if not _walls.has(key):
		_walls[key] = _build_wall(mask, variant)
		MeshBake.flatten(_walls[key])
	return _walls[key].duplicate()


static func _build_wall(mask: int, variant: int) -> Node3D:
	var root := Node3D.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = mask + 3 + variant * 100003
	var ends: Array[Vector3] = []
	for bit in 8:
		if mask & (1 << bit):
			var d := Vector2(SimBuilding.DIRS[bit % 4])
			if bit >= 4:
				d += Vector2(SimBuilding.DIRS[(bit + 1) % 4])
			d *= 0.5
			if mask & (256 << bit):
				d += d.normalized() * 0.17
			ends.append(Vector3(d.x, 0, d.y))
	if ends.size() == 2 and ends[0].normalized().dot(ends[1].normalized()) < -0.99:
		_wall_run(root, ends[0], ends[1], rng)
		return root
	for e in ends:
		_wall_run(root, Vector3.ZERO, e, rng)
	for layer in 3:  # the pier: two stones across, then two along, a little narrower each time
		var wide := 0.5 - layer * 0.035
		for side in [-0.25, 0.25]:
			var at := Vector3(side * wide, [0.13, 0.38, 0.59][layer], 0)
			_stone(root, Vector3(wide * 0.5, [0.27, 0.25, 0.2][layer], wide), at if layer % 2 == 0 else Vector3(0, at.y, at.x),
				0.0 if layer % 2 == 0 else PI / 2.0, rng)
	_stone(root, Vector3(0.52, 0.1, 0.52), Vector3(0, 0.73, 0), 0.0, rng)
	if ends.size() <= 1:
		_brazier(root, Vector3(0, 0.78, 0))
	return root


## Three courses of field stones, the last one flat; dark in the joints.
static func _wall_run(root: Node3D, from: Vector3, to: Vector3, rng: RandomNumberGenerator) -> void:
	var way := to - from
	var length := way.length()
	var dir := way / length
	var yaw := atan2(-dir.z, dir.x)
	var core := _part(root, _box(Vector3(length, 0.48, 0.24)), _flat_mat(Color(0.2, 0.175, 0.15)), (from + to) * 0.5 + Vector3(0, 0.24, 0))
	core.rotation.y = yaw
	for course in 3:
		var n := maxi(roundi(length / [0.29, 0.25, 0.32][course]), 1)
		var x := 0.0
		for i in n:
			var w := length - x if i == n - 1 else length / n * rng.randf_range(0.72, 1.28)
			if course == 1 and i == 0 and n > 1:
				w *= 0.55  # joints never on top of each other
			var size := Vector3(w * 1.14, [0.32, 0.28, 0.2][course], [0.47, 0.42, 0.49][course] * rng.randf_range(0.88, 1.08))
			_field_stone(root, size, from + dir * (x + w * 0.5) + Vector3(0, [0.12, 0.34, 0.51][course] + rng.randf_range(-0.02, 0.02), 0), yaw, rng)
			x += w


## A rounded stone as it was picked up from the field; no two lie quite the same way.
static func _field_stone(root: Node3D, size: Vector3, at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var s := _part(root, boulder_mesh(rng.randi(), 3), _flat_mat(WALL_STONES[rng.randi() % WALL_STONES.size()]), at)
	s.basis = Basis.from_euler(Vector3(rng.randf_range(-0.08, 0.08), yaw + rng.randf_range(-0.12, 0.12), rng.randf_range(-0.06, 0.06))) \
		* Basis.from_scale(size * 0.56) * Basis(Vector3.UP, (rng.randi() % 4) * PI / 2.0)


## A hewn stone, for piers and their caps.
static func _stone(root: Node3D, size: Vector3, at: Vector3, yaw: float, rng: RandomNumberGenerator) -> void:
	var box := _box(size.snappedf(0.01))
	box.set_meta("edge", 0.075)
	var s := _part(root, box, _flat_mat(WALL_STONES[rng.randi() % WALL_STONES.size()]), at)
	s.rotation = Vector3(rng.randf_range(-0.05, 0.05), yaw + rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.03))


## An iron bowl with a small fire in it.
static func _brazier(root: Node3D, at: Vector3) -> void:
	var iron := _flat_mat(Color(0.16, 0.145, 0.14))
	_part(root, _rod(0.05, 0.08, 0.05), iron, at + Vector3(0, 0.025, 0))
	_part(root, _rod(0.13, 0.07, 0.07), iron, at + Vector3(0, 0.08, 0))
	for flame in [[0.095, 0.05, Color(1.0, 0.3, 0.06), Vector3(0, 0.12, 0)], [0.07, 0.17, Color(1.0, 0.42, 0.08), Vector3(0.015, 0.17, 0)],
			[0.04, 0.12, Color(1.0, 0.72, 0.25), Vector3(-0.02, 0.2, 0.03)]]:
		var fire := _flat_mat(flame[2])
		fire.emission_enabled = true
		fire.emission = flame[2]
		fire.emission_energy_multiplier = 2.4
		_part(root, _rod(0.0, flame[0], flame[1]), fire, at + flame[3])


## Wall hole: a stone arch across the tile (the wall runs along local Z) over a belt running
## along local X – slim piers at the sides, voussoirs round a wide round-topped opening,
## filled corners up to the wall's coping, and a timber arch lining the opening.
static func wall_hole() -> Node3D:
	var root := Node3D.new()
	var brick := _flat_mat(WALL_BRICK.darkened(0.12))  # matches the textured brick of the walls
	var dark := _flat_mat(WALL_BRICK.darkened(0.25))
	var oak := _flat_mat(Color(0.45, 0.3, 0.17))
	var spring := 0.34  # where the arch springs from the piers
	var r := 0.4        # the opening's half width
	var depth := 0.3    # the wall's thickness (along X)
	for side in [-1.0, 1.0]:
		_part(root, _box(Vector3(depth, spring, 0.1)), brick, Vector3(0, spring / 2.0, side * 0.45))  # piers
		_part(root, _box(Vector3(depth, 0.26, 0.16)), brick, Vector3(0, 0.71, side * 0.42))  # filled corners
	for k in 9:  # voussoirs round the arch
		var a := PI * (k + 0.5) / 9.0
		var v := _part(root, _box(Vector3(depth + 0.02, 0.1, 0.15)), brick if k % 2 == 0 else dark,
			Vector3(0, spring + sin(a) * (r + 0.05), cos(a) * (r + 0.05)))
		v.rotation.x = -(a - PI / 2.0)
	_part(root, _box(Vector3(depth + 0.04, 0.06, 1.02)), dark, Vector3(0, 0.86, 0))  # coping
	for k in 7:  # the timber lining just inside the stone
		var a := PI * (k + 0.5) / 7.0
		var w := _part(root, _box(Vector3(depth + 0.04, 0.04, 0.17)), oak,
			Vector3(0, spring + sin(a) * (r - 0.02), cos(a) * (r - 0.02)))
		w.rotation.x = -(a - PI / 2.0)
	for side in [-1.0, 1.0]:
		_part(root, _box(Vector3(depth + 0.04, spring, 0.05)), oak, Vector3(0, spring / 2.0, side * (r - 0.02)))  # posts
	return root
