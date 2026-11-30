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
	"rockfall": 2.35, "ranger": 2.7, "deadeye": 3.9, "bombard": 2.2, "frost": 3.0, "tremor": 2.2, "tempest": 3.5, "thunder": 3.9, "slow": 2.45, "storm": 3.35, "tower": 2.0}

var _world: SimWorld
var _nodes := {}  # "t:<cell>" / "g:<cell>" -> Node3D
var _keys := {}   # same key -> item id it shows
var _time := 0.0


func setup(world: SimWorld) -> void:
	_world = world


static func color_of(item: String) -> Color:
	return COLORS.get(item, Color.WHITE)


## The charm for an item: a jewel of its own in its own colour, set in gold (also used for
## the icons). Each one says what it does: Eagle Eye is an eye, Titan's Heart a heart, ...
static func make_charm(item: String) -> Node3D:
	var root := Node3D.new()
	var col := color_of(item)
	var mat := StandardMaterial3D.new()  # the glowing jewel
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	mat.emission_energy_multiplier = 1.8
	mat.roughness = 0.15
	mat.metallic_specular = 1.0
	var gold := StandardMaterial3D.new()  # the setting
	gold.albedo_color = Color(1.0, 0.76, 0.32)
	gold.metallic = 1.0
	gold.roughness = 0.28
	gold.emission_enabled = true
	gold.emission = Color(0.55, 0.36, 0.1)
	gold.emission_energy_multiplier = 0.6
	var white := StandardMaterial3D.new()
	white.albedo_color = Color(0.95, 0.93, 0.88)
	white.emission_enabled = true
	white.emission = Color(0.9, 0.88, 0.8)
	white.emission_energy_multiplier = 0.5
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.04, 0.03, 0.03)
	match item:
		"wisdom":  # an orb inside a crossed golden cage, motes circling it
			root.add_child(_mesh(_sphere(0.18, 16), mat))
			for i in 2:
				var r := _mesh(_torus(0.23, 0.026), gold)
				r.rotation = Vector3(PI / 2.0, i * PI / 2.0, 0)
				root.add_child(r)
			for i in 3:
				var mote := _mesh(_sphere(0.05, 6), mat)
				mote.position = Vector3(cos(i * TAU / 3.0), 0.05, sin(i * TAU / 3.0)) * 0.36
				root.add_child(mote)
		"haste":  # a winged gem
			root.add_child(_mesh(_gem(0.12, 0.34), mat))
			for side in [-1, 1]:
				for k in 3:
					var feather := BoxMesh.new()
					feather.size = Vector3(0.3 - k * 0.07, 0.035, 0.07)
					var f := _mesh(feather, gold if k == 0 else mat)
					f.position = Vector3(side * (0.2 + k * 0.03), 0.06 - k * 0.07, 0)
					f.rotation.z = side * (0.5 - k * 0.25)
					root.add_child(f)
		"multishot":  # three fangs rising from a golden disc
			var disc := CylinderMesh.new()
			disc.top_radius = 0.24
			disc.bottom_radius = 0.2
			disc.height = 0.05
			var d := _mesh(disc, gold)
			d.position.y = -0.16
			root.add_child(d)
			for i in 3:
				var f := _mesh(_cone(0.07, 0.4), mat)
				f.position = Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0)) * 0.13 + Vector3(0, 0.05, 0)
				f.rotation = Vector3(sin(i * TAU / 3.0), 0, -cos(i * TAU / 3.0)) * 0.3
				root.add_child(f)
		"power":  # a heart: two lobes and a point, with a golden band
			for side in [-1, 1]:
				var lobe := _mesh(_sphere(0.15, 14), mat)
				lobe.position = Vector3(side * 0.11, 0.08, 0)
				root.add_child(lobe)
			var tip := _mesh(_cone(0.22, 0.32), mat)
			tip.rotation.z = PI
			tip.position.y = -0.1
			tip.scale = Vector3(1.0, 1.0, 0.65)
			root.add_child(tip)
			var band := _mesh(_torus(0.2, 0.025), gold)
			band.rotation.x = PI / 2.0
			band.position.y = 0.0
			band.scale = Vector3(1.2, 1, 0.7)
			root.add_child(band)
		"range":  # an eye: white ball, golden iris, black pupil, in a golden almond frame
			var ball := _mesh(_sphere(0.19, 16), white)
			ball.scale = Vector3(1.3, 0.85, 0.85)
			root.add_child(ball)
			var iris := _mesh(_sphere(0.1, 12), mat)
			iris.position = Vector3(0, 0, 0.12)
			iris.scale = Vector3(1, 1, 0.5)
			root.add_child(iris)
			var pupil := _mesh(_sphere(0.045, 8), dark)
			pupil.position = Vector3(0, 0, 0.165)
			root.add_child(pupil)
			var frame := _mesh(_torus(0.25, 0.025), gold)
			frame.rotation.x = PI / 2.0
			frame.scale = Vector3(1.15, 1, 0.75)
			frame.rotation = Vector3(0, 0, 0)
			frame.rotation_degrees = Vector3(90, 0, 0)
			root.add_child(frame)
		"crit":  # two crossed daggers with golden guards
			for i in 2:
				var dag := Node3D.new()
				var blade := _mesh(_gem(0.06, 0.5), mat)
				blade.scale = Vector3(1, 1, 0.35)
				blade.position.y = 0.08
				dag.add_child(blade)
				var guard := BoxMesh.new()
				guard.size = Vector3(0.18, 0.035, 0.05)
				var g := _mesh(guard, gold)
				g.position.y = -0.17
				dag.add_child(g)
				var grip := _mesh(_sphere(0.035, 6), gold)
				grip.position.y = -0.26
				dag.add_child(grip)
				dag.rotation.z = 0.55 if i == 0 else -0.55
				root.add_child(dag)
		"bounce":  # a glowing ball with a tilted golden ring, like a little planet
			root.add_child(_mesh(_sphere(0.16, 14), mat))
			var ring := _mesh(_torus(0.26, 0.022), gold)
			ring.rotation = Vector3(PI / 2.0 - 0.45, 0, 0.3)
			root.add_child(ring)
		"storm":  # a jagged lightning crystal with sparks around it
			for k in 3:
				var shard := _mesh(_gem(0.09 - k * 0.015, 0.3), mat)
				shard.position = Vector3((k % 2) * 0.07 - 0.035, 0.12 - k * 0.14, 0)
				shard.rotation.z = 0.45 if k % 2 == 0 else -0.45
				root.add_child(shard)
			for i in 4:
				var spark := BoxMesh.new()
				spark.size = Vector3(0.025, 0.14, 0.025)
				var sp := _mesh(spark, mat)
				sp.position = Vector3(cos(i * TAU / 4.0), 0.05, sin(i * TAU / 4.0)) * 0.28
				sp.rotation.z = 0.6 if i % 2 == 0 else -0.6
				root.add_child(sp)
		_:
			root.add_child(_mesh(_gem(0.15, 0.4), mat))
	return root


static func _torus(r: float, thick: float) -> TorusMesh:
	var t := TorusMesh.new()
	t.inner_radius = r - thick
	t.outer_radius = r + thick
	t.rings = 24
	t.ring_segments = 8
	return t


static func _cone(r: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = 0.0
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	return c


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
