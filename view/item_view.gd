class_name ItemView
extends Node3D
## Draws items lying on belts. One MultiMesh per item type.

var _world: SimWorld
var _mm := {}  # SimBuilding.Item -> MultiMesh


func setup(world: SimWorld) -> void:
	_world = world
	var mineral := BoxMesh.new()
	mineral.size = Vector3(0.22, 0.22, 0.22)
	mineral.material = _glow(Color(0.3, 0.9, 1.0), 1.5)
	var ammo := CapsuleMesh.new()
	ammo.radius = 0.08
	ammo.height = 0.3
	ammo.material = _glow(Color(1.0, 0.6, 0.15), 2.0)
	var metal := BoxMesh.new()
	metal.size = Vector3(0.26, 0.14, 0.18)
	metal.material = _glow(Color(0.95, 0.55, 0.25), 1.2)
	var shell := SphereMesh.new()
	shell.radius = 0.13
	shell.height = 0.26
	shell.material = _glow(Color(1.0, 0.25, 0.15), 2.0)
	_add(SimBuilding.Item.MINERAL, mineral)
	_add(SimBuilding.Item.AMMO, ammo)
	_add(SimBuilding.Item.METAL, metal)
	_add(SimBuilding.Item.SHELL, shell)


func _glow(c: Color, e: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = e
	return m


func _add(item: int, mesh: Mesh) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	var inst := MultiMeshInstance3D.new()
	inst.multimesh = mm
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(inst)
	_mm[item] = mm


## alpha = how far we've progressed toward the next tick (0..1), for smooth motion.
func draw(alpha: float) -> void:
	var per_item := {}
	for item in _mm:
		per_item[item] = []
	for b in _world.buildings.values():
		if b is SimBelt and b.item != SimBuilding.Item.NONE and per_item.has(b.item):
			# Follow the belt's visual path (straight or curved), rotated into world space.
			var prog := minf(b.progress + alpha * SimBelt.SPEED, SimWorld.UNIT) / SimWorld.UNIT
			var shape := BeltShapes.shape_of(_world, b)
			var yaw := GridView.dir_yaw(b.dir)
			var local := BeltShapes.point(shape, prog)
			var tg := BeltShapes.tangent(shape, prog)
			var world_off := Vector3(local.x, 0, local.y).rotated(Vector3.UP, yaw)
			var heading := atan2(-tg.y, tg.x) + yaw  # yaw that turns local +X into the travel direction
			var p := Vector3(b.cell.x + 0.5, 0.17, b.cell.y + 0.5) + world_off
			var basis := Basis(Vector3.UP, heading) * Basis(Vector3.FORWARD, PI / 2.0)
			per_item[b.item].append(Transform3D(basis, p))
	for item in _mm:
		var mm: MultiMesh = _mm[item]
		var list: Array = per_item[item]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
