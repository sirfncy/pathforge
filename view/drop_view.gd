class_name DropView
extends Node3D
## Relics lying on the ground: they hover, spin and glow, with a light beam so they are
## easy to spot. Clicking one picks it up (handled in main.gd via drop_at()).

var _world: SimWorld
var _nodes := {}  # drop id -> Node3D
var _beam_mesh: CylinderMesh


func setup(world: SimWorld) -> void:
	_world = world
	_beam_mesh = CylinderMesh.new()
	_beam_mesh.top_radius = 0.02
	_beam_mesh.bottom_radius = 0.12
	_beam_mesh.height = 2.2
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(1.0, 0.85, 0.45, 0.22)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_beam_mesh.material = m


func draw() -> void:
	var alive := {}
	var t := Time.get_ticks_msec() / 1000.0
	for d in _world.drops:
		alive[d.id] = true
		var node: Node3D = _nodes.get(d.id)
		if node == null:
			node = Node3D.new()
			var relic := Models.relic(d.kind)
			relic.scale = Vector3.ONE * 1.4
			node.add_child(relic)
			var beam := MeshInstance3D.new()
			beam.mesh = _beam_mesh
			beam.position.y = 1.1
			beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.add_child(beam)
			var light := OmniLight3D.new()
			light.light_color = Color(1.0, 0.8, 0.45)
			light.omni_range = 1.6
			light.light_energy = 1.2
			light.position.y = 0.5
			node.add_child(light)
			add_child(node)
			_nodes[d.id] = node
		var p := Vector2(d.pos) / SimWorld.UNIT
		node.position = Vector3(p.x, 0.15 + 0.08 * sin(t * 3.0 + d.id), p.y)
		node.get_child(0).rotation.y = t * 1.5
		# Blink during the last 10 seconds before it vanishes.
		var left: int = d.expires - _world.tick
		node.visible = left > 300 or int(t * 6.0) % 2 == 0
	for id in _nodes.keys():
		if not alive.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)


## The drop under a ground point, if any (within ~0.7 tiles).
func drop_at(ground: Vector3) -> Dictionary:
	var best := {}
	var best_d := 0.7
	for d in _world.drops:
		var p := Vector2(d.pos) / SimWorld.UNIT
		var dist := p.distance_to(Vector2(ground.x, ground.z))
		if dist < best_d:
			best_d = dist
			best = d
	return best
