class_name TowerItemView
extends Node3D
## Tower items: each tower that carries one has it floating over it (see Charms), and a ring of
## its light round its foot. Others lie on the ground.

var _world: SimWorld
var _nodes := {}  # "t:<cell>" / "g:<cell>" -> Node3D
var _keys := {}   # same key -> item id it shows
var _time := 0.0


func setup(world: SimWorld) -> void:
	_world = world


func _add_ring(root: Node3D, col: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = 0.5
	ring.outer_radius = 0.56
	ring.rings = 24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col * 1.3
	ring.material = mat
	var mi := Kit.show(ring, root, "", Vector3(0, 0.08, 0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3(1, 0.3, 1)


func _process(delta: float) -> void:
	if _world == null:
		return
	_time += delta
	var want := {}
	for t in _world.towers:
		if t.item != "":
			want["t:%s" % t.cell] = [t.item, t.cell, Towers.TOPS[t.type] + 0.25]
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
			var charm := Kit.show(Charms.mesh_of(item), root)
			charm.name = "Charm"
			charm.scale = Vector3.ONE * (1.25 if k.begins_with("t:") else 1.1)
			charm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if k.begins_with("t:"):
				_add_ring(root, Charms.COLORS[item])
			root.position = Vector3(c.x + 0.5, 0, c.y + 0.5)
			add_child(root)
			_nodes[k] = root
			_keys[k] = item
		var ch: Node3D = _nodes[k].get_node("Charm")
		var phase := float(c.x * 7 + c.y * 3)
		var bob := absf(sin(_time * 3.0 + phase)) * 0.35 if item == "bounce" else sin(_time * 2.0 + phase) * 0.08
		ch.position.y = want[k][2] + bob
		ch.rotation.y = _time * (4.0 if item == "haste" else 1.2) + phase
