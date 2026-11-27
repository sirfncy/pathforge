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
			_stone_base(body, 0.8)
			weapon = stack(body, "td/weapon-catapult", 1.1)
		"rockfall":
			_stone_base(body, 0.95)
			var top := stack(body, "castle/tower-square-mid", 0.95)
			top.scale = Vector3(0.85, 0.35, 0.85)
			weapon = stack(body, "td/weapon-catapult", 1.3, 1.15)
			tint(weapon, Color(0.55, 0.5, 0.5))
		"trebuchet":
			var base := stack(body, "castle/tower-square-base", 0.0)
			base.scale = Vector3(0.95, 0.4, 0.95)
			weapon = stack(body, "castle/siege-trebuchet", 0.4, 0.55)
		"sniper":
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-middle-b", 1.2)
			stack(body, "td/tower-round-top-b", 1.8)
			weapon = stack(body, "td/weapon-ballista", 2.3, 1.15)
			var flag := stack(body, "castle/flag-banner-short", 1.9, 0.8)
			flag.position += Vector3(0.38, 0, 0.38)
		"volley":
			stack(body, "td/tower-round-bottom-b", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-top-a", 1.2)
			weapon = stack(body, "td/weapon-turret", 1.7, 1.1)
		_:  # arrow
			stack(body, "td/tower-round-bottom-a", 0.0)
			stack(body, "td/tower-round-middle-a", 0.6)
			stack(body, "td/tower-round-top-a", 1.2)
			weapon = stack(body, "td/weapon-ballista", 1.7)
			var pennant := stack(body, "castle/flag-pennant", 1.55, 0.7)
			pennant.position += Vector3(0.36, 0, 0.36)
	root.set_meta("weapon", weapon)
	return root


static func _stone_base(body: Node3D, height: float) -> void:
	var base := stack(body, "castle/tower-square-base", 0.0)
	base.scale = Vector3(0.95, height, 0.95)
	var top := stack(body, "castle/tower-square-top", height)
	top.scale = Vector3(0.95, 1.0, 0.95)


## A relic lying on the ground or shown as an icon: a small glowing object per kind.
static func relic(kind: String) -> Node3D:
	var root := Node3D.new()
	var mi := MeshInstance3D.new()
	var col := Color(1, 1, 1)
	match kind:
		"whetstone":
			var m := BoxMesh.new()
			m.size = Vector3(0.36, 0.1, 0.16)
			mi.mesh = m
			col = Color(0.55, 0.75, 1.0)
		"oiled_gears":
			var m := TorusMesh.new()
			m.inner_radius = 0.08
			m.outer_radius = 0.17
			m.ring_segments = 6
			mi.mesh = m
			mi.rotation.x = PI / 2.0
			col = Color(1.0, 0.75, 0.3)
		"spyglass":
			var m := CylinderMesh.new()
			m.top_radius = 0.05
			m.bottom_radius = 0.08
			m.height = 0.4
			mi.mesh = m
			mi.rotation.z = PI / 2.0
			col = Color(0.85, 0.65, 0.35)
		_:
			var m := PrismMesh.new()
			m.size = Vector3(0.22, 0.34, 0.22)
			mi.mesh = m
			col = Color(0.8, 0.45, 1.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.6
	mi.material_override = mat
	mi.position.y = 0.2
	root.add_child(mi)
	return root


## Fence: wooden panels along the axes that have neighboring fences.
## mask: bit 0 = neighbor along x, bit 1 = neighbor along z.
static func fence(mask: int) -> Node3D:
	var root := Node3D.new()
	var along_x := mask & 1 != 0 or mask == 0
	var along_z := mask & 2 != 0
	if along_x:
		root.add_child(_fence_panel(0.0))
	if along_z:
		root.add_child(_fence_panel(PI / 2.0))
	return root


## Kenney's fence panel sits on the edge of its tile (z from -0.5 to -0.37), so it is
## shifted to the tile's centre line before scaling; otherwise the fence would appear on
## the neighbouring tile.
static func _fence_panel(yaw: float) -> Node3D:
	var pivot := Node3D.new()
	var panel := make("td/wood-structure-part")
	panel.position.z = 0.435
	tint(panel, Color(0.75, 0.6, 0.5))
	pivot.add_child(panel)
	pivot.scale = Vector3(1.0, 1.5, 2.5)
	pivot.rotation.y = yaw
	return pivot
