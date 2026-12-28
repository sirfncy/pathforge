class_name ItemView
extends Node3D
## Draws the goods lying on belts: one MultiMesh for every kind.

var _world: SimWorld
var _mm := {}  # SimBuilding.Item -> MultiMesh

const LIES := BeltShapes.SURFACE_Y + 0.004  ## the goods' height on a belt
const SIZE := 1.42  ## the goods on belts are larger than life: one sees from afar what they are


func setup(world: SimWorld) -> void:
	_world = world
	for item: int in GOODS:
		_add(item, mesh_of(item))


const AETHER := Color(1.0, 0.32, 0.9)   ## the light of aether


static func mesh_of(item: int) -> ArrayMesh:
	return Kit.kept("goods%d" % item, func(k: Kit) -> void: (GOODS[item] as Callable).call(k))


## What every kind of goods looks like, on a belt and in its icon: it lies along +X on the ground,
## in the paint of the buildings.
static var GOODS := {
	SimBuilding.Item.WOOD: func(k: Kit) -> void:
		for q in [Vector2(0.066, -0.068), Vector2(0.066, 0.068), Vector2(0.18, 0.0)]:
			k.use([Color(0.52, 0.42, 0.33), 0.1, 0.95]).rod(Vector3(-0.18, q.x, q.y), Vector3(0.18, q.x, q.y), 0.068, 0.064, 9)
			k.use(Kit.WOOD_END, 1.15).rod(Vector3(-0.187, q.x, q.y), Vector3(0.187, q.x, q.y), 0.055, 0.052, 9),
	SimBuilding.Item.STONE: func(k: Kit) -> void: _lumps(k, [Color(0.56, 0.55, 0.53), 0.12, 0.95]),
	SimBuilding.Item.IRON: func(k: Kit) -> void:
		_lumps(k, [Color(0.34, 0.29, 0.27), 0.1, 0.95])
		k.use([Color(0.6, 0.33, 0.2), 0.12, 0.6, 0.35])
		for q in [Vector3(-0.1, 0.15, 0.05), Vector3(0.02, 0.13, 0.08), Vector3(0.11, 0.12, -0.02), Vector3(-0.03, 0.17, -0.05)]:
			k.rock(q, Vector3(0.045, 0.04, 0.045)),
	SimBuilding.Item.MINERAL: func(k: Kit) -> void: k.use(Kit.MINERAL).cluster(Vector3.ZERO, 0.2, 5),
	SimBuilding.Item.AETHER: func(k: Kit) -> void: k.use(Kit.AETHER).cluster(Vector3.ZERO, 0.2, 5),
	SimBuilding.Item.ARROW: _sheaf.bind(0),
	SimBuilding.Item.FIRE_ARROW: _sheaf.bind(1),
	SimBuilding.Item.AETHER_ARROW: _sheaf.bind(2),
	SimBuilding.Item.BOULDER: _boulder.bind(0),
	SimBuilding.Item.HEAVY_BOULDER: _boulder.bind(1),
	SimBuilding.Item.AETHER_BOULDER: _boulder.bind(2),
	SimBuilding.Item.IRON_BAR: func(k: Kit) -> void:  # as it comes out of the mould: narrower at the top
		k.use([Color(0.5, 0.45, 0.42), 0.04, 0.45, 0.45]).turned([[0.115, 0], [0.085, 0.1], [0, 0.1]], 4, Vector3.ZERO, Vector3.ZERO, 0.02),
	SimBuilding.Item.STEEL: func(k: Kit) -> void:  # two long bars, bound together
		k.use([Color(0.55, 0.61, 0.7), 0.04, 0.3, 0.5])
		for z: float in [-0.055, 0.055]:
			k.box(Vector3(0.4, 0.075, 0.09), Vector3(0, 0.04, z), Vector3.ZERO, 0.016)
		k.use(Kit.LEATHER).box(Vector3(0.045, 0.09, 0.215), Vector3(0, 0.042, 0), Vector3.ZERO, 0.01),
	SimBuilding.Item.AETHER_BOLT: func(k: Kit) -> void:
		k.use(Kit.AETHER)
		for q in [Vector2(0.055, -0.05), Vector2(0.055, 0.055), Vector2(0.13, 0.0)]:
			k.crystal(Vector3(-0.17, q.x, q.y), Vector3(0.2, q.x, q.y), 0.05, true)
		k.use(Kit.LEATHER).box(Vector3(0.04, 0.17, 0.19), Vector3(-0.03, 0.09, 0), Vector3.ZERO, 0.05),
	SimBuilding.Item.AETHER_GLASS: func(k: Kit) -> void:  # powder in a jar with a lid of bronze
		k.use(Kit.POWDER).turned([[0.07, 0.0], [0.105, 0.04], [0.105, 0.12], [0.065, 0.165]])
		k.use(Kit.BRONZE).turned([[0.075, 0.16], [0.075, 0.195], [0, 0.205]])
		k.ball(Vector3(0, 0.215, 0), Vector3(0.022, 0.02, 0.022)),
	SimBuilding.Item.AETHER_ENERGY: func(k: Kit) -> void:  # a spark of aether, caged in bronze
		k.use(Kit.BRONZE).turned([[0.1, 0], [0.1, 0.03], [0.05, 0.05], [0, 0.05]])
		k.turned([[0, 0.235], [0.055, 0.235], [0.03, 0.265], [0, 0.3]])
		for i in 4:
			var d := TAU * i / 4.0
			k.tube([Kit.round_at(d, 0.085, 0.03), Kit.round_at(d, 0.1, 0.13), Kit.round_at(d, 0.045, 0.25)], 0.009, 5)
		k.use([Color(0.9, 0.36, 0.82), 0.0, 0.1, 0.0, 1.1]).crystal(Vector3(0, 0.05, 0), Vector3(0, 0.24, 0), 0.058, true),
}


## Three rough stones, as they were broken loose.
static func _lumps(k: Kit, stuff: Array) -> void:
	k.use(stuff)
	k.rock(Vector3(-0.05, 0.075, 0.0), Vector3(0.12, 0.09, 0.11))
	k.rock(Vector3(0.1, 0.05, 0.05), Vector3(0.085, 0.065, 0.075))
	k.rock(Vector3(0.07, 0.045, -0.09), Vector3(0.065, 0.055, 0.06))


## Three arrows tied together. kind: 0 plain, 1 magic, 2 aether.
static func _sheaf(k: Kit, kind: int) -> void:
	var light: Color = [Color.WHITE, Color(0.25, 0.68, 0.95), Color(0.95, 0.3, 0.85)][kind]
	k.at = Transform3D(Basis.from_scale(Vector3.ONE * 1.2))
	for q in [Vector3(0.04, 0.025, -0.055), Vector3(-0.02, 0.025, 0.055), Vector3(0.01, 0.06, 0.0)]:
		k.use([Color(0.8, 0.7, 0.54), 0.08]).rod(q + Vector3(-0.17, 0, 0), q + Vector3(0.13, 0, 0), 0.014, -1.0, 5)
		k.use(Kit.STEEL if kind == 0 else [light, 0.0, 0.5, 0.0, 1.1]).rod(q + Vector3(0.12, 0, 0), q + Vector3(0.21, 0, 0), 0.034, 0.0, 6)
		k.use(Kit.CREAM if kind == 0 else [light, 0.0, 0.8, 0.0, 0.35])
		for turn: float in [0.7, -0.7]:
			k.box(Vector3(0.09, 0.056, 0.008), q + Vector3(-0.13, 0, 0), Vector3(turn, 0, 0), 0.002)
	k.use(Kit.LEATHER).box(Vector3(0.035, 0.075, 0.15), Vector3(0.0, 0.04, 0), Vector3.ZERO, 0.025)


## A stone worked round; magic ones are set with shards that glow.
static func _boulder(k: Kit, kind: int) -> void:
	k.at.origin.y = 0.14
	k.use([Color(0.47, 0.45, 0.42), 0.05, 0.9] if kind == 0 else [Color(0.3, 0.29, 0.31), 0.05, 0.9])
	k.ball(Vector3.ZERO, Vector3(0.145, 0.14, 0.145), Vector3.ZERO, 14)
	if kind > 0:
		shards(k, kind)


## Shards of crystal that stand out of a ball. kind: 1 mineral, 2 aether.
static func shards(k: Kit, kind: int) -> void:
	k.use(Kit.MINERAL if kind == 1 else Kit.AETHER)
	for d in [Vector3(0.2, 1, 0.1), Vector3(1, 0.5, 0.4), Vector3(-0.7, 0.6, 0.7), Vector3(-0.8, 0.4, -0.6), Vector3(0.5, 0.45, -0.9), Vector3(0.25, 0.15, 1), Vector3(-0.2, -1, 0.1)]:
		var out: Vector3 = d.normalized()
		k.crystal(out * 0.1, out * 0.2, 0.04)


## A plain colour that shines with strength e.
static func glow(c: Color, e: float) -> StandardMaterial3D:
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


## Do the goods come into a splitter from above on that side: does a raised belt end there?
static func falls_into(world: SimWorld, sp: SimSplitter, side: int) -> bool:
	var belt: SimBelt = world.bridges.get(sp.cell + SimBuilding.DIRS[side])
	return belt != null and belt.front() == sp.cell


## Does a raised belt end at a building with openings at its foot? There it has a chute.
static func has_chute(world: SimWorld, belt: SimBelt) -> bool:
	var into := world.building_at(belt.front())
	return belt.elevated and into != null and not world.bridges.has(belt.front()) \
		and not (into is SimBelt or into is SimSplitter or into is SimPipe)


## What goes into a Twinstone is drawn up into the whirl and shrinks to nothing; out of the other it
## comes the same way back, to the side where something takes it. On the sides behind the stone it hops
## over its head.
func _through(s: SimTwinstone, alpha: float, per_item: Dictionary) -> void:
	var middle := Vector3(s.cell.x + 0.5, 0, s.cell.y + 0.5)
	for goes_in in [true, false]:
		var item := s.going if goes_in else s.coming
		var ticks := s.sunk if goes_in else s.risen
		if item == SimBuilding.Item.NONE or (goes_in and ticks >= SimTwinstone.SINK):
			continue
		var t := minf(ticks + alpha, SimTwinstone.SINK) / SimTwinstone.SINK
		var side := s.from_side if goes_in else s.way_out(_world)
		var near := t * t if goes_in else (1.0 - t) * (1.0 - t)  # to the whirl: 0 = at the edge of the tile
		var behind := side >= 2
		var edge := middle + Vector3(SimBuilding.DIRS[side].x * 0.5, LIES, SimBuilding.DIRS[side].y * 0.5)
		var at := edge.lerp(middle + Buildings.TWIN_EYE, smoothstep(0.35, 1.0, near) if behind else near)
		at.y = lerpf(LIES, Buildings.TWIN_EYE.y, near) + (0.62 if behind else 0.16) * sin(near * PI)
		var heading := GridView.dir_yaw((side + 2) % 4 if goes_in else side)
		var size := SIZE * lerpf(1.0, 0.12, smoothstep(0.35, 1.0, near) if behind else near)
		per_item[item].append(Transform3D(Basis(Vector3.UP, heading + near * 2.5).scaled(Vector3.ONE * size), at))


## alpha = how far we've progressed toward the next tick (0..1), for smooth motion.
func draw(alpha: float) -> void:
	var per_item := {}
	for item in _mm:
		per_item[item] = []
	var all: Array = _world.buildings.values()
	all.append_array(_world.bridges.values())
	for b in all:
		if b is SimTwinstone:
			_through(b, alpha, per_item)
			continue
		if b is SimSplitter and b.item != SimBuilding.Item.NONE and per_item.has(b.item):
			# In from the input edge to the centre, then out toward the side it will leave by.
			var t := minf(b.progress + alpha * b.pace, SimWorld.UNIT) / float(SimWorld.UNIT)
			var side: int = b.from_side if t < 0.5 else b.predicted_out(_world)
			var edge := Vector2(SimBuilding.DIRS[side]) * 0.5
			var off := edge * (1.0 - t * 2.0) if t < 0.5 else edge * (t * 2.0 - 1.0)
			var heading := GridView.dir_yaw((side + 2) % 4 if t < 0.5 else side)
			var high := LIES
			if t < 0.5 and falls_into(_world, b, side):  # down the slide into the hatch, and it is gone
				high = lerpf(LIES + BeltShapes.BRIDGE_Y, 0.58, minf(t * 2.9, 1.0)) - maxf(t - 0.34, 0.0) * 3.0
			per_item[b.item].append(Transform3D(Basis(Vector3.UP, heading).scaled(Vector3.ONE * SIZE), Vector3(b.cell.x + 0.5 + off.x, high, b.cell.y + 0.5 + off.y)))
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
			var y := LIES + BeltShapes.lift(shape, prog) + (BeltShapes.BRIDGE_Y if b.elevated else 0.0)
			if prog > 0.74 and has_chute(_world, b):  # it falls through the hatch
				y -= (prog - 0.74) * 2.2
			var p := Vector3(b.cell.x + 0.5, y, b.cell.y + 0.5) + world_off
			per_item[b.item].append(Transform3D(Basis(Vector3.UP, heading).scaled(Vector3.ONE * SIZE), p))
	for item in _mm:
		var mm: MultiMesh = _mm[item]
		var list: Array = per_item[item]
		if list.size() > mm.instance_count:  # room to grow: a new buffer now and then, not every frame
			mm.instance_count = list.size() * 3 / 2 + 8
		mm.visible_instance_count = list.size()
		for i in list.size():
			mm.set_instance_transform(i, list[i])
