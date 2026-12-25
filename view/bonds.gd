class_name Bonds
extends Node3D
## Shows which Twinstones belong together: a bow of aether light from one to the other, along which
## motes run the way the goods go, and a ring of light round both. They lie on top of everything, so
## that they are seen in the middle of a maze too, and are only there while the player asks for them.

const STEPS := 56     ## pieces in a bow
const FADE := 0.14    ## seconds it takes them to come and to go
const LIGHT := Color(0.95, 0.4, 0.9)
const WRONG := Color(1.0, 0.16, 0.1)  ## it cannot be, or it will be broken

class Bond:
	var bow: MeshInstance3D
	var rings: Array[MeshInstance3D] = [null, null]
	var ends: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
	var light := 0.0
	var goal := 0.0

var _bow := _strip()
var _ring := PlaneMesh.new()
var _all := {}  ## a name of its own -> Bond


func _init() -> void:
	_ring.size = Vector2.ONE * 2.6
	_ring.material = _skin(preload("res://view/shaders/bond_ring.gdshader"))
	_bow.surface_set_material(0, _skin(preload("res://view/shaders/bond.gdshader")))


static func _skin(shader: Shader) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = 8  # over all other glass and light
	return mat


## To be called in every frame for each that is to be seen. flow: 1 = goods go from a to b, -1 = the
## other way, 0 = none yet, 2 = both ways. ringed: which of the ends get a ring (1 = a, 2 = b, 3 = both).
func want(key: Variant, a: Vector3, b: Vector3, light: float, flow := 0, ringed := 3, color := LIGHT) -> void:
	var bond: Bond = _all.get(key)
	if bond == null:
		bond = Bond.new()
		_all[key] = bond
		bond.ends = [a, b]
	bond.goal = light
	bond.ends[0] = a
	bond.ends[1] = b if bond.light == 0.0 or bond.ends[1].distance_to(b) < 0.01 else bond.ends[1].lerp(b, 1.0 - exp(-get_process_delta_time() * 26.0))
	if a.distance_to(b) > 0.1:
		if bond.bow == null:
			bond.bow = _add(_bow)
		var arch := minf(0.7 + 0.15 * a.distance_to(bond.ends[1]), 5.0)
		bond.bow.set_instance_shader_parameter("head", bond.ends[0])
		bond.bow.set_instance_shader_parameter("tail", bond.ends[1])
		bond.bow.set_instance_shader_parameter("arch", arch)
		bond.bow.set_instance_shader_parameter("flow", float(flow))
		bond.bow.set_instance_shader_parameter("tint", color)
		bond.bow.custom_aabb = AABB(bond.ends[0], Vector3.ZERO).expand(bond.ends[1]).expand(bond.ends[1] + Vector3(0, arch, 0)).grow(0.5)
	for i in 2:
		if ringed & (1 << i) and bond.rings[i] == null:
			bond.rings[i] = _add(_ring)
		if bond.rings[i] != null:
			bond.rings[i].visible = ringed & (1 << i) != 0
			bond.rings[i].position = Vector3(roundf(bond.ends[i].x + 0.5) - 0.5, 0.05, roundf(bond.ends[i].z + 0.5) - 0.5)
			bond.rings[i].set_instance_shader_parameter("tint", color)
			bond.rings[i].set_instance_shader_parameter("calls", 1.0 if flow == 0 or flow == 2 or (flow == 1) == (i == 1) else 0.0)


func _add(mesh: Mesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Once a frame, after the last want(): the others fade away.
func draw(dt: float) -> void:
	for key: Variant in _all.keys():
		var bond: Bond = _all[key]
		bond.light = move_toward(bond.light, bond.goal, dt / FADE)
		for mi: MeshInstance3D in [bond.bow] + bond.rings:
			if mi == null:
				continue
			if bond.light <= 0.0:
				mi.queue_free()
			else:
				mi.set_instance_shader_parameter("light", bond.light)
		if bond.light <= 0.0:
			_all.erase(key)
		bond.goal = 0.0


static func _strip() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in STEPS + 1:
		for side: float in [0.0, 1.0]:
			st.set_uv(Vector2(side, i / float(STEPS)))
			st.add_vertex(Vector3(side, i, 0))
	return st.commit()
