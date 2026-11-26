class_name MonsterView
extends Node3D
## Ritar monstren med HP-mätare. Interpolerar mellan förra och nuvarande tick
## så att rörelsen ser mjuk ut fast simuleringen bara går i 30 Hz.

var _world: SimWorld
var _nodes := {}  # monster-id -> Node3D (barn: kropp, hp_bg, hp_fg)
var _mesh: SphereMesh
var _bar_bg: QuadMesh
var _bar_fg: QuadMesh


func setup(world: SimWorld) -> void:
	_world = world
	_mesh = SphereMesh.new()
	_mesh.radius = 0.3
	_mesh.height = 0.6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.9, 0.2, 0.15)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.25, 0.1)
	mat.emission_energy_multiplier = 2.0
	_mesh.material = mat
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


func _make_node() -> Node3D:
	var root := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _mesh
	root.add_child(body)
	for q in [_bar_bg, _bar_fg]:
		var bar := MeshInstance3D.new()
		bar.mesh = q
		bar.position.y = 0.65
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
			node = _make_node()
			add_child(node)
			_nodes[m.id] = node
		var p := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
		node.position = Vector3(p.x, 0.3, p.y)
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
