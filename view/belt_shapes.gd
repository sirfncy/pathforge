class_name BeltShapes
extends RefCounted
## Visual shape of a belt: straight, or a curve when it is fed from one side.
## Purely visual – the simulation still moves items cell to cell.
##
## Local frame: the belt points along +X and its exit is the edge midpoint (0.5, 0).
## STRAIGHT enters at (-0.5, 0). CURVE_A enters from the local -Z edge, CURVE_B from +Z.
## World rotation for a belt with direction d is a yaw of -d·90° (see GridView.dir_yaw).

enum { STRAIGHT = 0, CURVE_A = 1, CURVE_B = 2, RAMP_UP = 3, RAMP_DOWN = 4 }
enum { WOOD, STONE, IRON, DUST }  ## what the frame is made of; DUST: trodden into the monsters' path

const BRIDGE_Y := 0.8      ## how high a raised belt (bridge) runs above a ground belt

const SAMPLES := 12        ## path samples for curves
const SURFACE_Y := 0.075   ## height of the moving surface
const HALF_WIDTH := 0.36   ## half width of the moving surface
const RAIL := 0.42         ## the rails' distance from the centre line


## Which shape a belt has, from what feeds into it.
## Fed from behind (or by nothing) -> straight; fed from exactly one side -> curve.
static func shape_of(world: SimWorld, belt: SimBelt) -> int:
	var d := belt.dir
	if belt.elevated:
		if _comes_onto(world, belt, 2):
			return STRAIGHT
		var from := [_comes_onto(world, belt, 3), _comes_onto(world, belt, 1)]
		return STRAIGHT if from[0] == from[1] else (CURVE_A if from[0] else CURVE_B)
	if not world.bridges.has(belt.cell):
		# Ramps: up onto a bridge in front, down from one behind.
		if world.bridges.has(belt.front()) and world.next_of(belt) == world.bridges[belt.front()]:
			return RAMP_UP
		var down: SimBelt = world.bridges.get(belt.back())
		if down != null and down.dir == d:
			return RAMP_DOWN
	var behind := belt.cell - SimBuilding.DIRS[d]
	var side_a := belt.cell + SimBuilding.DIRS[(d + 3) % 4]   # local -Z
	var side_b := belt.cell + SimBuilding.DIRS[(d + 1) % 4]   # local +Z
	var from_behind := _feeds(world, behind, belt.cell)
	var from_a := _feeds(world, side_a, belt.cell)
	var from_b := _feeds(world, side_b, belt.cell)
	if from_behind or from_a == from_b:
		return STRAIGHT
	return CURVE_A if from_a else CURVE_B


## Does a belt, raised or not, hand its goods to this raised one from that side? turn: quarter turns from the
## way it leads (2 = from behind).
static func _comes_onto(world: SimWorld, belt: SimBelt, turn: int) -> bool:
	var at := belt.cell + SimBuilding.DIRS[(belt.dir + turn) % 4]
	for b: SimBelt in [world.bridges.get(at), world.building_at(at) as SimBelt]:
		if b != null and world.next_of(b) == belt:
			return true
	return false


## Height of the belt surface above its normal level at t (ramps climb to a bridge).
static func lift(shape: int, t: float) -> float:
	match shape:
		RAMP_UP: return t * BRIDGE_Y
		RAMP_DOWN: return (1.0 - t) * BRIDGE_Y
	return 0.0


static func _feeds(world: SimWorld, from: Vector2i, into: Vector2i) -> bool:
	var up: SimBelt = world.bridges.get(from)
	if up != null and up.front() == into and world.next_of(up) == world.building_at(into):
		return true  # a raised belt comes down there
	var b: SimBuilding = world.building_at(from)
	if b is SimMiner:
		return true  # mines output to every side
	if b is SimTwinstone:
		return world.gives_out(b)
	if b is SimSplitter:
		var t: SimBuilding = world.building_at(into)
		return t != null and t.front() != from  # splitters feed every side that leads away
	return b != null and not (b is SimTower) and b.front() == into and not world.climbs(b)


## Point on the belt's centre line at t in 0..1 (local x, z).
static func point(shape: int, t: float) -> Vector2:
	match shape:
		CURVE_A:
			var a := PI - t * PI / 2.0
			return Vector2(0.5, -0.5) + Vector2(cos(a), sin(a)) * 0.5
		CURVE_B:
			var a := PI + t * PI / 2.0
			return Vector2(0.5, 0.5) + Vector2(cos(a), sin(a)) * 0.5
	return Vector2(-0.5 + t, 0.0)


## Direction of travel at t (local x, z), normalised.
static func tangent(shape: int, t: float) -> Vector2:
	var e := 0.01
	return (point(shape, minf(t + e, 1.0)) - point(shape, maxf(t - e, 0.0))).normalized()


## A place beside the belt's centre line: t along it, off to the right of travel, y above its level.
static func beside(shape: int, t: float, off: float, y: float) -> Vector3:
	var p := point(shape, t)
	var way := tangent(shape, t)
	return Vector3(p.x - way.y * off, y + lift(shape, t), p.y + way.x * off)


## The mesh of a belt: what moves (surface 0), in the belts' own shader, and the frame it runs in
## (surface 1), in the paint of the buildings. Without sides it is only the bed under the belt.
static func build_mesh(shape: int, moving: Material, frame: int, sides := true) -> ArrayMesh:
	var n := SAMPLES if shape in [CURVE_A, CURVE_B] else 1
	var mesh := ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:  # UV.x across, UV.y along (0 at the entry, 1 at the exit)
		var t0 := i / float(n)
		var t1 := (i + 1) / float(n)
		var corners := [[t0, -1], [t1, 1], [t0, 1], [t0, -1], [t1, -1], [t1, 1]]
		for c in corners:
			st.set_uv(Vector2(0.5 + c[1] * 0.5, c[0]))
			st.add_vertex(beside(shape, c[0], c[1] * HALF_WIDTH, SURFACE_Y))
	st.generate_normals()
	st.set_material(moving)
	st.commit(mesh)
	var k := Kit.new(shape + frame * 8 + 3)
	_bed(k, shape, n, frame)
	if sides:
		_sides(k, shape, frame)
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, k.mesh().surface_get_arrays(0))
	mesh.surface_set_material(1, MeshBake.material())
	return mesh


static func _bed(k: Kit, shape: int, n: int, frame: int) -> void:
	var line := []
	for i in n + 1:
		line.append(beside(shape, i / float(n), 0.0, SURFACE_Y - 0.032))
	k.use([Color(0.36, 0.31, 0.25)] if frame == DUST else [Color(0.14, 0.115, 0.095)]).rail(line, 0.8, 0.04, 0.004)


static func _sides(k: Kit, shape: int, frame: int) -> void:
	var bent := shape in [CURVE_A, CURVE_B]
	for side: float in [-1.0, 1.0]:
		var line := func(y: float) -> Array:
			var out := []
			for i in (9 if bent else 2):
				out.append(beside(shape, i / (8.0 if bent else 1.0), side * RAIL, y))
			return out
		match frame:
			WOOD:
				k.use(Kit.OAK).rail(line.call(0.076), 0.068, 0.13, 0.02)
			DUST:
				k.use(Kit.OAK, 0.95).rail(line.call(0.045), 0.068, 0.12, 0.02)
			IRON:
				k.use(Kit.IRON).rail(line.call(0.072), 0.07, 0.125, 0.02)
				k.use(Kit.BRONZE).rail(line.call(0.138), 0.03, 0.014, 0.004)
			STONE:
				for i in 3:
					var t := (i + 0.5) / 3.0
					var way := beside(shape, t + 0.05, side * RAIL, 0) - beside(shape, t - 0.05, side * RAIL, 0)
					var length := beside(shape, i / 3.0, side * RAIL, 0).distance_to(beside(shape, (i + 1) / 3.0, side * RAIL, 0))
					k.use(Kit.FLINT, 1.15)
					var high := k.rng.randf_range(0.13, 0.15)
					var pos := beside(shape, t, side * RAIL, high * 0.5)
					k.beam(pos - way.normalized() * length * 0.485, pos + way.normalized() * length * 0.485, 0.1, high, 0.028)
		if frame in [WOOD, IRON]:  # the ends of the sleepers it lies on
			for t: float in [1.0 / 6.0, 0.5, 5.0 / 6.0]:
				var a := beside(shape, t, side * (RAIL - 0.02), 0.03)
				k.use(Kit.DARK_OAK if frame == WOOD else Kit.IRON).beam(a, beside(shape, t, side * (RAIL + 0.085), 0.03), 0.085, 0.055, 0.014)
				if frame == IRON:
					k.use(Kit.BRONZE).ball(beside(shape, t, side * (RAIL + 0.037), 0.09), Vector3(0.017, 0.017, 0.017), Vector3.ZERO, 6)
		if shape in [RAMP_UP, RAMP_DOWN]:  # what carries it up to the bridge
			var foot := func(t: float) -> Vector3: return beside(shape, t, side * (RAIL + 0.03), 0) * Vector3(1, 0, 1)
			k.use(Kit.DARK_OAK)
			for t: float in [0.3, 0.62, 0.94]:
				var u := t if shape == RAMP_UP else 1.0 - t
				k.beam(foot.call(u), beside(shape, u, side * RAIL, 0.02), 0.06, 0.06)
			k.use(Kit.OAK)
			var u0 := 0.62 if shape == RAMP_UP else 0.38
			var u1 := 0.94 if shape == RAMP_UP else 0.06
			k.beam(foot.call(u0) + Vector3(0, 0.05, 0), foot.call(u1) + Vector3(0, lift(shape, u1) - 0.12, 0), 0.034)
			k.beam(foot.call(u1) + Vector3(0, 0.05, 0), foot.call(u0) + Vector3(0, lift(shape, u0) - 0.08, 0), 0.034)
