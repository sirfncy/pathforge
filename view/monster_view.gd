class_name MonsterView
extends Node3D
## Ritar monstren. Interpolerar mellan förra och nuvarande tick så att
## rörelsen ser mjuk ut fast simuleringen bara går i 30 Hz.

var _world: SimWorld
var _nodes := {}  # monster-id -> MeshInstance3D
var _mesh: SphereMesh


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


## alpha = hur långt vi kommit mot nästa tick (0..1).
func draw(alpha: float) -> void:
	var alive := {}
	for m in _world.monsters:
		alive[m.id] = true
		var node: MeshInstance3D = _nodes.get(m.id)
		if node == null:
			node = MeshInstance3D.new()
			node.mesh = _mesh
			add_child(node)
			_nodes[m.id] = node
		var p := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
		node.position = Vector3(p.x, 0.3, p.y)
	for id in _nodes.keys():
		if not alive.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)
