class_name MonsterView
extends Node3D
## Ritar monstren med HP-mätare. Interpolerar mellan förra och nuvarande tick
## så att rörelsen ser mjuk ut fast simuleringen bara går i 30 Hz.

var _world: SimWorld
## Utseende per våg: färg, storlek (skala) och form. Bara visning, inte simulering.
const LOOKS := [
	{"color": Color(1.0, 0.35, 0.2),  "size": 0.75, "shape": "sphere"},   # Kryp
	{"color": Color(1.0, 0.85, 0.2),  "size": 0.7,  "shape": "prism"},    # Löpare
	{"color": Color(0.4, 0.9, 0.3),   "size": 0.95, "shape": "box"},      # Skal
	{"color": Color(1.0, 0.3, 0.8),   "size": 0.6,  "shape": "prism"},    # Svärm
	{"color": Color(0.9, 0.45, 0.15), "size": 1.15, "shape": "box"},      # Best
	{"color": Color(0.3, 0.8, 1.0),   "size": 0.9,  "shape": "prism"},    # Jägare
	{"color": Color(0.7, 0.4, 1.0),   "size": 1.35, "shape": "sphere"},   # Koloss
	{"color": Color(0.85, 0.95, 1.0), "size": 0.85, "shape": "capsule"},  # Spöke
	{"color": Color(1.0, 0.2, 0.2),   "size": 1.5,  "shape": "box"},      # Titan
	{"color": Color(1.0, 0.95, 0.5),  "size": 1.7,  "shape": "capsule"},  # Överherre
]

var _nodes := {}  # monster-id -> Node3D (barn: kropp, hp_bg, hp_fg)
var _meshes: Array[PrimitiveMesh] = []
var _bar_bg: QuadMesh
var _bar_fg: QuadMesh


func setup(world: SimWorld) -> void:
	_world = world
	for look in LOOKS:
		var mesh := _shape_mesh(look.shape)
		var mat := StandardMaterial3D.new()
		mat.albedo_color = look.color
		mat.emission_enabled = true
		mat.emission = look.color
		mat.emission_energy_multiplier = 0.15
		mesh.material = mat
		_meshes.append(mesh)
	_bar_bg = _bar_mesh(Color(0.05, 0.05, 0.05, 0.8), 0)
	_bar_fg = _bar_mesh(Color(0.3, 1.0, 0.4), 1)


func _bar_mesh(color: Color, priority: int) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.14)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = priority
	m.albedo_color = color
	q.material = m
	return q


## Alla former är ca 0,6 höga och 0,6 breda innan skalning.
func _shape_mesh(shape: String) -> PrimitiveMesh:
	match shape:
		"box":
			var b := BoxMesh.new()
			b.size = Vector3(0.55, 0.55, 0.55)
			return b
		"prism":
			var p := PrismMesh.new()
			p.size = Vector3(0.6, 0.6, 0.6)
			return p
		"capsule":
			var c := CapsuleMesh.new()
			c.radius = 0.24
			c.height = 0.7
			return c
		_:
			var s := SphereMesh.new()
			s.radius = 0.3
			s.height = 0.6
			return s


func _make_node(wave: int) -> Node3D:
	var look: Dictionary = LOOKS[wave % LOOKS.size()]
	var size: float = look.size
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _meshes[wave % _meshes.size()]
	body.scale = Vector3.ONE * size
	body.position.y = 0.3 * size
	root.add_child(body)
	for q in [_bar_bg, _bar_fg]:
		var bar := MeshInstance3D.new()
		bar.mesh = q
		bar.position.y = 0.6 * size + 0.25
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bar)
	return root


## alpha = hur långt vi kommit mot nästa tick (0..1).
func draw(alpha: float) -> void:
	var alive := {}
	for m in _world.monsters:
		alive[m.id] = true
		var node: Node3D = _nodes.get(m.id)
		if node == null:
			node = _make_node(m.wave)
			add_child(node)
			_nodes[m.id] = node
		var p := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
		node.position = Vector3(p.x, 0.0, p.y)
		var frac := clampf(float(m.hp) / m.max_hp, 0.0, 1.0)
		var bg: Node3D = node.get_child(1)
		var fg: Node3D = node.get_child(2)
		bg.visible = frac < 1.0
		fg.visible = frac < 1.0
		fg.scale.x = maxf(frac, 0.001)
	for id in _nodes.keys():
		if not alive.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
