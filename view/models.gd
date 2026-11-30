class_name Models
extends RefCounted
## Builds view nodes from Kenney's model packs (CC0): Tower Defense Kit, Nature Kit and
## Castle Kit under assets/. Names are given as "pack/model", e.g. "td/tower-round-base".
## The TD models are 1x1 cell with the bottom at y=0 and the center at the origin.

const DIRS := {"td": "res://assets/kenney_td/", "nature": "res://assets/kenney_nature/",
	"castle": "res://assets/kenney_castle/"}

static var _cache := {}


static func scene(name: String) -> PackedScene:
	if not _cache.has(name):
		var parts := name.split("/")
		_cache[name] = load(DIRS[parts[0]] + parts[1] + ".glb")
	return _cache[name]


## Release the cached scenes (called when the game exits, so nothing leaks).
static func clear_cache() -> void:
	_cache.clear()
	_natural_cache.clear()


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
static func tint(node: Node, color: Color, glow: float = 0.0) -> void:
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			if src is StandardMaterial3D:
				var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				mat.albedo_color = color
				if glow > 0.0:
					mat.emission_enabled = true
					mat.emission = color
					mat.emission_energy_multiplier = glow
				m.set_surface_override_material(i, mat)


## Natural colours for buildings (see view/shaders/natural.gdshader).
const WOOD := Color(0.5, 0.4, 0.31)
const STONE := Color(0.66, 0.65, 0.63)
const SLATE := Color(0.36, 0.36, 0.38)
const BRICK := Color(0.56, 0.45, 0.36)  ## brown brick for walls and splash towers
static var _natural_shader: Shader
static var _natural_cache := {}


## Re-colours a model with its own shading but natural colours: desaturated, then tinted.
static func naturalize(node: Node, tone: Color, saturation := 0.0, variation := 0.0) -> void:
	if _natural_shader == null:
		_natural_shader = load("res://view/shaders/natural.gdshader")
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.mesh.surface_get_material(i)
			if not (src is StandardMaterial3D):
				continue
			var key := "%d|%s|%s|%s" % [src.get_instance_id(), tone, saturation, variation]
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


## Tower: a stack of tower pieces with a weapon on top. The weapon is stored in meta "weapon"
## so the view can turn it toward its target.
static func tower(type: String) -> Node3D:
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
		"rockfall":  # a craggy rock outcrop with a siege catapult on top and boulders piled at its foot
			var crag := Node3D.new()
			body.add_child(crag)
			for r in [["nature/rock_largeA", Vector3(-0.12, 0, 0.08), 0.0, 0.95], ["nature/rock_largeC", Vector3(0.15, 0, -0.1), 2.1, 0.9],
					["nature/rock_tallA", Vector3(-0.22, 0, -0.2), 4.0, 0.75], ["nature/rock_largeE", Vector3(0.2, 0, 0.22), 1.0, 0.7]]:
				var rock := stack(crag, r[0], 0.0, r[3])
				rock.position += r[1]
				rock.rotation.y = r[2]
			naturalize(crag, Color(0.42, 0.4, 0.38), 0.0, 0.6)
			var ledge := stack(body, "castle/tower-square-mid", 0.55)  # a flat stone ledge on the rocks
			ledge.scale = Vector3(0.7, 0.18, 0.7)
			naturalize(ledge, STONE, 0.0, 0.5)
			weapon = stack(body, "castle/siege-catapult", 0.75, 0.6)
			naturalize(weapon, Color(0.32, 0.24, 0.18), 0.2, 0.3)
			for bp in [Vector3(0.38, 0.05, 0.3), Vector3(0.3, 0.05, 0.42), Vector3(0.36, 0.17, 0.36)]:
				var bould := stack(body, "td/weapon-ammo-boulder", 0.0, 0.9)
				bould.position += bp
				naturalize(bould, STONE, 0.0, 0.4)  # grey stone, not the kit's orange
		"trebuchet":
			var base := stack(body, "castle/tower-square-base", 0.0)
			base.scale = Vector3(0.95, 0.4, 0.95)
			weapon = stack(body, "castle/siege-trebuchet", 0.4, 0.55)
		"sniper":
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-middle-b", 1.2)
			stack(body, "td/tower-round-top-b", 1.8)
			weapon = stack(body, "td/weapon-cannon", 2.3, 1.15)  # a long-barrelled gun: far, heavy shots
			tint(weapon, Color(0.35, 0.33, 0.32))
			var flag := stack(body, "castle/flag-banner-short", 1.9, 0.8)
			flag.position += Vector3(0.38, 0, 0.38)
		"volley":  # a square stone keep with a bronze repeating turret and two banners
			var keep := stack(body, "castle/tower-square-base", 0.0)
			keep.scale = Vector3(0.9, 0.7, 0.9)
			var mid := stack(body, "castle/tower-square-mid", 0.7)
			mid.scale = Vector3(0.85, 0.55, 0.85)
			naturalize(body, STONE, 0.0, 0.75)
			weapon = stack(body, "td/weapon-turret", 1.25, 1.2)
			tint(weapon, Color(0.85, 0.6, 0.3))
			for corner in [Vector3(0.36, 0, 0.36), Vector3(-0.36, 0, -0.36)]:
				var ban := stack(body, "castle/flag-banner-short", 1.15, 0.75)
				ban.position += corner
		"slow":  # a squat stone tower holding a big, softly glowing frost-blue crystal
			stack(body, "td/tower-round-bottom-b", 0.0)
			stack(body, "td/tower-round-top-a", 0.6)
			naturalize(body, STONE, 0.0, 0.7)
			var cluster := MeshInstance3D.new()  # a big frost-blue crystal cluster
			cluster.mesh = crystal_cluster_mesh(Color(0.45, 0.95, 1.0), 0.42, 1.3)
			cluster.position.y = 1.4
			body.add_child(cluster)
			weapon = cluster
		"storm":  # a dark spire with a copper rod and a crackling crystal on top
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-b", 0.6)
			stack(body, "td/tower-round-top-b", 1.2)
			naturalize(body, STONE, 0.0, 0.45)
			var rod := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.04
			cyl.bottom_radius = 0.07
			cyl.height = 0.7
			var copper := StandardMaterial3D.new()
			copper.albedo_color = Color(0.75, 0.45, 0.25)
			copper.metallic = 0.8
			copper.roughness = 0.35
			cyl.material = copper
			rod.mesh = cyl
			rod.position = Vector3(0, 2.0, 0)
			body.add_child(rod)
			weapon = _crystal(body, Color(0.55, 0.85, 1.0), 2.45, 0.22, 0.5)
		_:  # arrow: a timber watchtower
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-top-a", 1.2)
			var frame := stack(body, "td/wood-structure-high", 0.0)
			frame.scale = Vector3(1.05, 1.2, 1.05)
			naturalize(body, WOOD, 0.15)  # a timber watchtower
			weapon = stack(body, "td/weapon-ballista", 1.7)
			var pennant := stack(body, "castle/flag-pennant", 1.55, 0.7)
			pennant.position += Vector3(0.36, 0, 0.36)
	if type in ["trebuchet"]:
		naturalize(body, BRICK, 0.1, 1.0)  # brick with varied shades
	root.set_meta("weapon", weapon)
	return root


## A cluster of six-sided crystals with pointed tips, leaning out from a common root, like a
## real mineral vein. Fits in about `size` (radius) and is made as one mesh with one material.
static func crystal_cluster_mesh(color: Color, size: float, glow := 1.4) -> ArrayMesh:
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


## A glowing crystal (a stretched four-sided spike) standing at height y.
static func _crystal(body: Node3D, color: Color, y: float, radius: float, height: float) -> Node3D:
	var mi := MeshInstance3D.new()
	var m := SphereMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = 4
	m.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = 1.2
	m.material = mat
	mi.mesh = m
	mi.position = Vector3(0, y + height * 0.5, 0)
	body.add_child(mi)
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
## A stone wall tile. mask: bit d set when the neighbour in SimBuilding.DIRS[d] is a wall.
## A straight run is one long wall; a wall's end gets a tall square tower, and corners and
## junctions a pillar, so the ends of every wall line are easy to see.
static func fence(mask: int) -> Node3D:
	var root := Node3D.new()
	var count := 0
	for d in 4:
		if mask & (1 << d):
			count += 1
	var straight := mask == 0b0101 or mask == 0b1010
	if straight:
		root.add_child(_wall_segment(PI / 2.0 if mask == 0b0101 else 0.0, 1.0, 0.0))
	else:
		for d in 4:
			if mask & (1 << d):
				# Half a wall from the centre to that side.
				var yaw := -d * PI / 2.0 + PI / 2.0
				root.add_child(_wall_segment(yaw, 0.5, 0.25))
	naturalize(root, BRICK, 0.1, 1.0)  # the wall runs: varied brick
	if count <= 1:
		# The end of a line (or a lone wall): a pale stone tower with a pennant.
		var t := make("castle/tower-square-base")
		t.scale = Vector3(0.62, 1.45, 0.62)
		root.add_child(t)
		var top := make("castle/tower-square-top")
		top.scale = Vector3(0.7, 0.6, 0.7)
		top.position.y = 1.45
		root.add_child(top)
		naturalize(t, BRICK, 0.1, 1.0)  # the same brick as the wall runs
		naturalize(top, BRICK, 0.1, 1.0)
		var pennant := make("castle/flag-pennant")
		pennant.scale = Vector3.ONE * 0.55
		pennant.position = Vector3(0.18, 1.75, 0.18)
		root.add_child(pennant)
	elif not straight:
		var pillar := make("castle/wall-pillar")
		pillar.scale = Vector3(0.5, 1.05, 0.5)
		root.add_child(pillar)
		naturalize(pillar, BRICK, 0.1, 1.0)  # the same brick as the wall runs
	root.scale = Vector3(1.0, 0.8, 1.0)
	return root


## Kenney's narrow wall covers x -0.5..0 along z; centre it on the tile, then turn it.
## length scales it along its run, shift moves it out from the centre (for half walls).
static func _wall_segment(yaw: float, length: float, shift: float) -> Node3D:
	var pivot := Node3D.new()
	var seg := make("castle/wall-narrow")
	seg.position = Vector3(0.25, 0, 0)
	var holder := Node3D.new()
	holder.scale = Vector3(1, 1, length)
	holder.position.z = shift
	holder.add_child(seg)
	pivot.add_child(holder)
	pivot.rotation.y = yaw
	return pivot
