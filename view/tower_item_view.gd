class_name TowerItemView
extends Node3D
## Tower items: a glowing charm floating over each tower that carries one, with a ring of
## its light around the tower's foot, and items lying on the ground. Each item has its own
## colour and shape, so a tower's item can be told at a glance.

const COLORS := {
	"wisdom": Color(0.6, 0.45, 1.0), "haste": Color(0.35, 1.0, 0.55), "multishot": Color(1.0, 0.55, 0.25),
	"power": Color(1.0, 0.22, 0.2), "range": Color(1.0, 0.85, 0.3), "crit": Color(0.85, 0.1, 0.35),
	"bounce": Color(1.0, 0.65, 0.15), "storm": Color(0.45, 0.85, 1.0),
}
## How high a charm floats over each kind of tower (above its weapon).
const TOP := {"arrow": 2.55, "volley": 2.55, "sniper": 3.25, "splash": 2.15, "trebuchet": 2.3,
	"rockfall": 2.35, "slow": 2.45, "storm": 3.35, "tower": 2.0}

var _world: SimWorld
var _nodes := {}  # "t:<cell>" / "g:<cell>" -> Node3D
var _keys := {}   # same key -> item id it shows
var _time := 0.0


func setup(world: SimWorld) -> void:
	_world = world


static func color_of(item: String) -> Color:
	return COLORS.get(item, Color.WHITE)


## The charm for an item: a shape of its own in its own colour (also used for the icons).
static func make_charm(item: String) -> Node3D:
	var root := Node3D.new()
	var col := color_of(item)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	match item:
		"wisdom":  # an orb with three motes circling it
			root.add_child(_mesh(_sphere(0.2, 12), mat))
			for i in 3:
				var mote := _mesh(_sphere(0.06, 6), mat)
				mote.position = Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0)) * 0.34
				root.add_child(mote)
		"haste":  # a small gem inside two spinning rings
			root.add_child(_mesh(_gem(0.12, 0.3), mat))
			for i in 2:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.26
				ring.outer_radius = 0.3
				var r := _mesh(ring, mat)
				r.rotation = Vector3(PI / 2.0 if i == 0 else PI / 3.0, 0, i * 0.8)
				root.add_child(r)
		"multishot":  # three fangs in a triangle
			for i in 3:
				var f := _mesh(_gem(0.08, 0.36), mat)
				f.position = Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0)) * 0.17
				root.add_child(f)
		"power":  # a big heart-red crystal
			root.add_child(_mesh(_gem(0.2, 0.5), mat))
		"range":  # a tall golden spire with a ring round its middle
			root.add_child(_mesh(_gem(0.09, 0.62), mat))
			var halo := TorusMesh.new()
			halo.inner_radius = 0.2
			halo.outer_radius = 0.23
			root.add_child(_mesh(halo, mat))
		"crit":  # a crossed pair of crimson blades
			for i in 2:
				var blade := BoxMesh.new()
				blade.size = Vector3(0.05, 0.5, 0.12)
				var b := _mesh(blade, mat)
				b.rotation = Vector3(0, i * PI / 2.0, (0.5 if i == 0 else -0.5))
				root.add_child(b)
		"bounce":  # a glowing ball (it bounces, see _process)
			root.add_child(_mesh(_sphere(0.17, 10), mat))
		"storm":  # an electric-blue crystal with sparks around it
			root.add_child(_mesh(_gem(0.14, 0.44), mat))
			for i in 4:
				var spark := BoxMesh.new()
				spark.size = Vector3(0.03, 0.18, 0.03)
				var sp := _mesh(spark, mat)
				sp.position = Vector3(cos(i * TAU / 4.0), 0.05, sin(i * TAU / 4.0)) * 0.26
				sp.rotation.z = 0.6 if i % 2 == 0 else -0.6
				root.add_child(sp)
		_:
			root.add_child(_mesh(_gem(0.15, 0.4), mat))
	return root


static func _mesh(m: Mesh, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _sphere(r: float, segs: int) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = r * 2.0
	m.radial_segments = segs
	m.rings = maxi(segs / 2, 2)
	return m


## A stretched four-sided spike: the crystal shape.
static func _gem(r: float, h: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h
	m.radial_segments = 4
	m.rings = 2
	return m


func _ring(col: Color) -> MeshInstance3D:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.56
	ring.rings = 24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col * 1.3
	var mi := _mesh(ring, mat)
	mi.scale = Vector3(1, 0.3, 1)
	mi.position.y = 0.08
	return mi


func _process(delta: float) -> void:
	if _world == null:
		return
	_time += delta
	var want := {}
	for t in _world.towers:
		if t.item != "":
			want["t:%s" % t.cell] = [t.item, t.cell, TOP.get(t.type, 2.4)]
	for c in _world.ground_items:
		want["g:%s" % c] = [_world.ground_items[c], c, 0.35]
	for k in _nodes.keys():
		if not want.has(k) or _keys[k] != want[k][0]:
			_nodes[k].queue_free()
			_nodes.erase(k)
			_keys.erase(k)
	for k in want:
		var item: String = want[k][0]
		var c: Vector2i = want[k][1]
		if not _nodes.has(k):
			var root := Node3D.new()
			var charm := make_charm(item)
			charm.name = "Charm"
			root.add_child(charm)
			if k.begins_with("t:"):
				root.add_child(_ring(color_of(item)))  # the tower's foot glows in the item's colour
				charm.scale = Vector3.ONE * 2.4
			else:
				charm.scale = Vector3.ONE * 1.3
			root.position = Vector3(c.x + 0.5, 0, c.y + 0.5)
			add_child(root)
			_nodes[k] = root
			_keys[k] = item
		var ch: Node3D = _nodes[k].get_node("Charm")
		var phase := float(c.x * 7 + c.y * 3)
		var bob := absf(sin(_time * 3.0 + phase)) * 0.35 if item == "bounce" else sin(_time * 2.0 + phase) * 0.08
		ch.position.y = want[k][2] + bob
		ch.rotation.y = _time * (4.0 if item == "haste" else 1.2) + phase
		if item == "storm":  # electric flicker
			ch.visible = fmod(_time * 13.0 + phase, 1.0) > 0.12
