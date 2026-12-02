class_name ItemView
extends Node3D
## Draws items lying on belts. One MultiMesh per item type.

var _world: SimWorld
var _mm := {}  # SimBuilding.Item -> MultiMesh


func setup(world: SimWorld) -> void:
	_world = world
	var mineral := Models.crystal_cluster_mesh(Color(0.3, 0.9, 1.0), 0.25, 1.6)  # a crystal cluster, easy to see on a belt
	var arrow := _arrow_mesh(_glow(Color(0.72, 0.56, 0.36), 0.1), _glow(Color(0.7, 0.72, 0.75), 0.1))
	var wood := log_bundle_mesh(_glow(Color(0.66, 0.44, 0.24), 0.0), _glow(Color(1.0, 0.86, 0.6), 0.25))  # light bark, bright cut ends: they show on the brown wooden belts
	var stone := _rock_mesh(_glow(Color(0.55, 0.55, 0.53), 0.0))  # raw stone: angular chunks
	var boulder := SphereMesh.new()
	boulder.radius = 0.15
	boulder.height = 0.28
	boulder.radial_segments = 7
	boulder.rings = 4
	boulder.material = _glow(Color(0.45, 0.43, 0.4), 0.0)
	_add(SimBuilding.Item.MINERAL, mineral)
	_add(SimBuilding.Item.ARROW, arrow)
	_add(SimBuilding.Item.WOOD, wood)
	_add(SimBuilding.Item.STONE, stone)
	_add(SimBuilding.Item.BOULDER, boulder)
	# Magic ammo (made with minerals): the mineral's cyan-violet light, glowing strongly.
	var magic := _arrow_mesh(_glow(MAGIC_SHAFT, 2.0), _glow(MAGIC, 7.0))
	_add(SimBuilding.Item.FIRE_ARROW, magic)
	var heavy := boulder.duplicate() as SphereMesh
	heavy.material = _glow(MAGIC, 4.5)
	_add(SimBuilding.Item.HEAVY_BOULDER, heavy)
	_add(SimBuilding.Item.AETHER, Models.crystal_cluster_mesh(AETHER, 0.17, 2.4))  # raw aether: a small pink crystal cluster
	# Aether ammo: a pink-violet light, even brighter than magic.
	_add(SimBuilding.Item.AETHER_ARROW, _arrow_mesh(_glow(AETHER, 2.5), _glow(AETHER, 8.0)))
	var aeb := boulder.duplicate() as SphereMesh
	aeb.material = _glow(AETHER, 5.0)
	_add(SimBuilding.Item.AETHER_BOULDER, aeb)
	var ore := boulder.duplicate() as SphereMesh  # iron ore: a rusty lump
	ore.radial_segments = 5
	ore.rings = 3
	ore.material = _glow(IRON_ORE, 0.0)
	_add(SimBuilding.Item.IRON, ore)
	_add(SimBuilding.Item.IRON_BAR, ingot_mesh(IRON_BAR))
	_add(SimBuilding.Item.STEEL, steel_mesh())
	_add(SimBuilding.Item.AETHER_BOLT, aether_bolt_mesh())
	_add(SimBuilding.Item.AETHER_GLASS, powder_jar_mesh())
	_add(SimBuilding.Item.AETHER_ENERGY, energy_cell_mesh())


const ENERGY := Color(1.0, 0.3, 0.9)  ## aether energy: a hotter, whiter pink than the powder
const MAGIC := Color(0.45, 0.85, 1.0)        ## glow of magic arrows and boulders
const MAGIC_SHAFT := Color(0.35, 0.75, 1.0)  ## the magic arrow's shaft: the minerals' light blue
const AETHER := Color(1.0, 0.45, 0.95)       ## aether crystals and aether ammo
const IRON_ORE := Color(0.55, 0.32, 0.22)     ## rusty iron ore
const IRON_BAR := Color(0.7, 0.62, 0.54)      ## warm grey iron ingots
const STEEL := Color(0.62, 0.72, 0.86)        ## bright blue-silver steel bars


## An ingot: a bar, wider at the bottom, lying flat.
## An aether bolt: a slim, glowing pink-violet shard with a bright core, lying along the
## belt – the ammo of the Storm Towers (and the crystal on top of them).
static func aether_bolt_mesh() -> ArrayMesh:
	return Models.crystal_cluster_mesh(AETHER, 0.12, 3.0)


## Aether powder: a round, squat glass jar with a brass lid, glowing pink powder inside.
static func powder_jar_mesh(s := 1.0) -> ArrayMesh:
	var out := ArrayMesh.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.9, 1.0, 0.35)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.1
	glass.metallic_specular = 1.0
	var powder := StandardMaterial3D.new()
	powder.albedo_color = AETHER
	powder.emission_enabled = true
	powder.emission = AETHER
	powder.emission_energy_multiplier = 1.6
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.62, 0.3)
	brass.metallic = 0.8
	brass.roughness = 0.35
	var parts := [
		[_cyl(0.085, 0.085, 0.1), powder, 0.055],    # the powder, filling most of the jar
		[_sph(0.075, 0.03), powder, 0.105],          # a heaped top
		[_cyl(0.1, 0.095, 0.15), glass, 0.075],      # the glass
		[_cyl(0.07, 0.07, 0.035), brass, 0.165],     # the lid
		[_cyl(0.025, 0.025, 0.03), brass, 0.19],     # its knob
	]
	for p in parts:
		var arr: Array = (p[0] as Mesh).surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] = (verts[i] + Vector3(0, p[2], 0)) * s
		arr[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, p[1])
	return out


## Aether energy: a glass cell on a brass base, a bright crackling orb of aether inside.
static func energy_cell_mesh(s := 1.0) -> ArrayMesh:
	var out := ArrayMesh.new()
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.9, 0.85, 1.0, 0.12)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 1.0
	var orb := StandardMaterial3D.new()
	orb.albedo_color = ENERGY
	orb.emission_enabled = true
	orb.emission = ENERGY
	orb.emission_energy_multiplier = 2.5
	var brass := StandardMaterial3D.new()
	brass.albedo_color = Color(0.85, 0.62, 0.3)
	brass.metallic = 0.8
	brass.roughness = 0.35
	var ball := SphereMesh.new()
	ball.radius = 0.068
	ball.height = 0.136
	ball.radial_segments = 12
	ball.rings = 6
	var parts := [
		[_cyl(0.09, 0.1, 0.04), brass, 0.02],      # the base
		[ball, orb, 0.115],                        # the glowing orb
		[_cyl(0.008, 0.008, 0.16), orb, 0.12],     # a spark of light through the middle
		[_cyl(0.08, 0.08, 0.15), glass, 0.115],    # the glass cell
		[_cyl(0.085, 0.085, 0.015), brass, 0.115], # a band round its waist
		[_cyl(0.06, 0.09, 0.035), brass, 0.205],   # the cap
		[_cyl(0.012, 0.012, 0.05), brass, 0.245],  # its terminal
	]
	for p in parts:
		var arr: Array = (p[0] as Mesh).surface_get_arrays(0)
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			verts[i] = (verts[i] + Vector3(0, p[2], 0)) * s
		arr[Mesh.ARRAY_VERTEX] = verts
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		out.surface_set_material(out.get_surface_count() - 1, p[1])
	return out


static func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	c.radial_segments = 16
	c.rings = 1
	return c


static func _sph(r: float, h: float) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = r
	m.height = h * 2.0
	m.radial_segments = 16
	m.rings = 4
	m.is_hemisphere = true
	return m


## Steel: a long, flat, bright blue-silver bar with a faint sheen – unlike the stubby iron ingot.
static func steel_mesh() -> BoxMesh:
	var m := BoxMesh.new()
	m.size = Vector3(0.36, 0.07, 0.09)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = STEEL
	mat.metallic = 0.55
	mat.roughness = 0.25
	mat.emission_enabled = true  # a faint sheen, so it reads clearly on belts and in icons
	mat.emission = STEEL
	mat.emission_energy_multiplier = 0.25
	m.material = mat
	return m


static func ingot_mesh(color: Color) -> PrismMesh:
	var m := PrismMesh.new()
	m.size = Vector3(0.3, 0.1, 0.14)
	m.left_to_right = 0.5
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.85
	mat.roughness = 0.35
	m.material = mat
	return m


## Aether: a pink-violet crystal, a stretched four-sided spike standing up.
static func aether_mesh() -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = 0.1
	m.height = 0.34
	m.radial_segments = 4
	m.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = AETHER
	mat.emission_enabled = true
	mat.emission = AETHER
	mat.emission_energy_multiplier = 2.5
	m.material = mat
	return m


## Harvested wood: a bundle of three logs (two below, one on top) lying along Y, with pale
## cut ends. On a belt the item is turned so that local -X points up.
static func log_bundle_mesh(bark: Material, cut: Material) -> ArrayMesh:
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	var ends := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	ends.begin(Mesh.PRIMITIVE_TRIANGLES)
	for spot in [Vector3(0.0, 0, -0.065), Vector3(0.0, 0, 0.065), Vector3(-0.1, 0.02, 0.0)]:
		var log := CylinderMesh.new()
		log.top_radius = 0.06
		log.bottom_radius = 0.065
		log.height = 0.34
		log.radial_segments = 8
		log.rings = 1
		log.cap_top = false
		log.cap_bottom = false
		st.append_from(log, 0, Transform3D(Basis(), spot))
		for y in [-0.17, 0.17]:  # the sawn ends
			var cap := CylinderMesh.new()
			cap.top_radius = 0.058
			cap.bottom_radius = 0.058
			cap.height = 0.01
			cap.radial_segments = 8
			cap.rings = 1
			ends.append_from(cap, 0, Transform3D(Basis(), spot + Vector3(0, y, 0)))
	st.generate_normals()
	st.set_material(bark)
	st.commit(mesh)
	ends.set_material(cut)
	ends.commit(mesh)
	return mesh


## An arrow lying along Y: wooden shaft, metal head (tip_mat) and feathers.
func _arrow_mesh(shaft_mat: Material, tip_mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	var mesh := ArrayMesh.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.018
	shaft.bottom_radius = 0.018
	shaft.height = 0.34
	shaft.radial_segments = 6
	st.append_from(shaft, 0, Transform3D(Basis(), Vector3(0, -0.02, 0)))
	var fl := BoxMesh.new()
	fl.size = Vector3(0.09, 0.08, 0.01)
	st.append_from(fl, 0, Transform3D(Basis(), Vector3(0, -0.15, 0)))
	st.append_from(fl, 0, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, -0.15, 0)))
	st.set_material(shaft_mat)
	st.commit(mesh)
	st = SurfaceTool.new()
	var head := CylinderMesh.new()
	head.top_radius = 0.0
	head.bottom_radius = 0.05
	head.height = 0.09
	head.radial_segments = 6
	st.append_from(head, 0, Transform3D(Basis(), Vector3(0, 0.19, 0)))
	st.set_material(tip_mat)
	st.commit(mesh)
	return mesh


## Raw stone: a lumpy, faceted chunk – a low-poly ball pushed in and out at every corner,
## squashed and with a flat underside, so it lies on the belt like a broken rock.
func _rock_mesh(mat: Material) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = 0.13
	sphere.height = 0.26
	sphere.radial_segments = 7
	sphere.rings = 4
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		# The same corner (seam duplicates too) always moves the same way.
		var k := hash(Vector3i(roundi(v.x * 1000.0), roundi(v.y * 1000.0), roundi(v.z * 1000.0)))
		var f := 0.72 + (k & 255) / 255.0 * 0.5
		v = Vector3(v.x * f * 1.15, v.y * f * 0.62, v.z * f * 0.9)
		v.y = maxf(v.y, -0.05)  # flat underside
		verts[i] = v + Vector3(0, -0.04, 0)  # rests on the belt surface
	arrays[Mesh.ARRAY_VERTEX] = verts
	var st := SurfaceTool.new()
	var src := ArrayMesh.new()
	arrays[Mesh.ARRAY_NORMAL] = null
	arrays[Mesh.ARRAY_TANGENT] = null
	src.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	st.create_from(src, 0)
	st.deindex()
	st.set_smooth_group(-1)  # faceted
	st.generate_normals()
	st.set_material(mat)
	return st.commit()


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
	var all: Array = _world.buildings.values()
	all.append_array(_world.bridges.values())
	for b in all:
		if b is SimSplitter and b.item != SimBuilding.Item.NONE and per_item.has(b.item):
			# In from the input edge to the centre, then out toward the side it will leave by.
			var t := minf(b.progress + alpha * SimBelt.SPEED, SimWorld.UNIT) / float(SimWorld.UNIT)
			var side: int = b.from_side if t < 0.5 else b.predicted_out(_world)
			var edge := Vector2(SimBuilding.DIRS[side]) * 0.5
			var off := edge * (1.0 - t * 2.0) if t < 0.5 else edge * (t * 2.0 - 1.0)
			var heading := GridView.dir_yaw((side + 2) % 4 if t < 0.5 else side)
			var flat: bool = b.item in [SimBuilding.Item.STONE, SimBuilding.Item.AETHER, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON, SimBuilding.Item.IRON_BAR, SimBuilding.Item.STEEL]
			var sb := Basis(Vector3.UP, heading) if flat \
				else Basis(Vector3.UP, heading) * Basis(Vector3.FORWARD, PI / 2.0)
			per_item[b.item].append(Transform3D(sb,
				Vector3(b.cell.x + 0.5 + off.x, 0.17, b.cell.y + 0.5 + off.y)))
			continue
		if b is SimBelt and b.item != SimBuilding.Item.NONE and per_item.has(b.item):
			# Follow the belt's visual path (straight or curved), rotated into world space.
			var prog := minf(b.progress + alpha * b.speed(), SimWorld.UNIT) / SimWorld.UNIT
			var shape := BeltShapes.shape_of(_world, b)
			var yaw := GridView.dir_yaw(b.dir)
			var local := BeltShapes.point(shape, prog)
			var tg := BeltShapes.tangent(shape, prog)
			var world_off := Vector3(local.x, 0, local.y).rotated(Vector3.UP, yaw)
			var heading := atan2(-tg.y, tg.x) + yaw  # yaw that turns local +X into the travel direction
			var y := 0.17 + BeltShapes.lift(shape, prog) + (BeltShapes.BRIDGE_Y if b.elevated else 0.0)
			var p := Vector3(b.cell.x + 0.5, y, b.cell.y + 0.5) + world_off
			var basis := Basis(Vector3.UP, heading) * Basis(Vector3.FORWARD, PI / 2.0)
			# Rocks, ore, crystals and bars lie flat along the belt. (No per-belt twist: a rock
			# would jump round each time it moved on to the next belt.)
			if b.item in [SimBuilding.Item.STONE, SimBuilding.Item.IRON, SimBuilding.Item.IRON_BAR, SimBuilding.Item.STEEL,
					SimBuilding.Item.AETHER_BOLT, SimBuilding.Item.AETHER_GLASS, SimBuilding.Item.AETHER_ENERGY]:
				basis = Basis(Vector3.UP, heading)
			elif b.item == SimBuilding.Item.MINERAL:  # the crystal cluster stands upright
				basis = Basis(Vector3.UP, heading)
				p.y -= 0.1
			elif b.item == SimBuilding.Item.AETHER:  # the crystal stands upright
				basis = Basis(Vector3.UP, heading)
				p.y += 0.05
			per_item[b.item].append(Transform3D(basis, p))
	for item in _mm:
		var mm: MultiMesh = _mm[item]
		var list: Array = per_item[item]
		mm.instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
