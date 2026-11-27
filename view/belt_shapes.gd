class_name BeltShapes
extends RefCounted
## Visual shape of a belt: straight, or a curve when it is fed from one side.
## Purely visual – the simulation still moves items cell to cell.
##
## Local frame: the belt points along +X and its exit is the edge midpoint (0.5, 0).
## STRAIGHT enters at (-0.5, 0). CURVE_A enters from the local -Z edge, CURVE_B from +Z.
## World rotation for a belt with direction d is a yaw of -d·90° (see GridView.dir_yaw).

enum { STRAIGHT = 0, CURVE_A = 1, CURVE_B = 2 }

const SAMPLES := 12        ## path samples for curves
const SURFACE_Y := 0.075   ## height of the moving surface
const HALF_WIDTH := 0.36   ## half width of the moving surface
const RAIL_IN := 0.38      ## rails sit between these offsets from the centre line
const RAIL_OUT := 0.46
const RAIL_TOP := 0.14


## Which shape a belt has, from what feeds into it.
## Fed from behind (or by nothing) -> straight; fed from exactly one side -> curve.
static func shape_of(world: SimWorld, belt: SimBelt) -> int:
	var d := belt.dir
	var behind := belt.cell - SimBuilding.DIRS[d]
	var side_a := belt.cell + SimBuilding.DIRS[(d + 3) % 4]   # local -Z
	var side_b := belt.cell + SimBuilding.DIRS[(d + 1) % 4]   # local +Z
	var from_behind := _feeds(world, behind, belt.cell)
	var from_a := _feeds(world, side_a, belt.cell)
	var from_b := _feeds(world, side_b, belt.cell)
	if from_behind or from_a == from_b:
		return STRAIGHT
	return CURVE_A if from_a else CURVE_B


static func _feeds(world: SimWorld, from: Vector2i, into: Vector2i) -> bool:
	var b: SimBuilding = world.buildings.get(from)
	if b is SimMiner:
		return true  # mines output to every side
	if b is SimSplitter:
		var t: SimBuilding = world.buildings.get(into)
		return t != null and t.front() != from  # splitters feed every side that leads away
	return b != null and not (b is SimTower) and b.front() == into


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


## Builds the belt geometry for a shape: moving surface (surface 0), base (surface 1), rails (surface 2).
static func build_mesh(shape: int, surface_mat: Material, base_mat: Material, rail_mat: Material) -> ArrayMesh:
	var n := 1 if shape == STRAIGHT else SAMPLES
	var pts: Array[Vector2] = []
	var nrm: Array[Vector2] = []
	for i in n + 1:
		var t := i / float(n)
		pts.append(point(shape, t))
		var tg := tangent(shape, t)
		nrm.append(Vector2(-tg.y, tg.x))  # to the right of travel, in the xz plane

	var mesh := ArrayMesh.new()
	# Surface 0: the moving belt, UV.x across, UV.y along (0 at entry, 1 at exit).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		_quad(st,
			_v(pts[i] - nrm[i] * HALF_WIDTH, SURFACE_Y), _v(pts[i] + nrm[i] * HALF_WIDTH, SURFACE_Y),
			_v(pts[i + 1] + nrm[i + 1] * HALF_WIDTH, SURFACE_Y), _v(pts[i + 1] - nrm[i + 1] * HALF_WIDTH, SURFACE_Y),
			Vector2(0, i / float(n)), Vector2(1, i / float(n)), Vector2(1, (i + 1) / float(n)), Vector2(0, (i + 1) / float(n)))
	st.generate_normals()
	st.set_material(surface_mat)
	st.commit(mesh)

	# Surface 1: dark base under the belt, slightly wider than the surface.
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n:
		_quad(st,
			_v(pts[i] - nrm[i] * RAIL_IN, SURFACE_Y - 0.01), _v(pts[i] + nrm[i] * RAIL_IN, SURFACE_Y - 0.01),
			_v(pts[i + 1] + nrm[i + 1] * RAIL_IN, SURFACE_Y - 0.01), _v(pts[i + 1] - nrm[i + 1] * RAIL_IN, SURFACE_Y - 0.01))
	st.generate_normals()
	st.set_material(base_mat)
	st.commit(mesh)

	# Surface 2: rails on both sides (outer wall, inner wall and top cap).
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		for i in n:
			var a_in: Vector2 = pts[i] + nrm[i] * RAIL_IN * side
			var b_in: Vector2 = pts[i + 1] + nrm[i + 1] * RAIL_IN * side
			var a_out: Vector2 = pts[i] + nrm[i] * RAIL_OUT * side
			var b_out: Vector2 = pts[i + 1] + nrm[i + 1] * RAIL_OUT * side
			# Top cap.
			_quad(st, _v(a_in, RAIL_TOP), _v(a_out, RAIL_TOP), _v(b_out, RAIL_TOP), _v(b_in, RAIL_TOP), Vector2(), Vector2(), Vector2(), Vector2(), side > 0)
			# Outer and inner walls.
			_quad(st, _v(a_out, 0.0), _v(b_out, 0.0), _v(b_out, RAIL_TOP), _v(a_out, RAIL_TOP), Vector2(), Vector2(), Vector2(), Vector2(), side > 0)
			_quad(st, _v(b_in, 0.0), _v(a_in, 0.0), _v(a_in, RAIL_TOP), _v(b_in, RAIL_TOP), Vector2(), Vector2(), Vector2(), Vector2(), side > 0)
	st.generate_normals()
	st.set_material(rail_mat)
	st.commit(mesh)
	return mesh


static func _v(p: Vector2, y: float) -> Vector3:
	return Vector3(p.x, y, p.y)


## Two triangles a-b-c, a-c-d, wound so the face points up/outward (flip to reverse).
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		ua := Vector2(), ub := Vector2(), uc := Vector2(), ud := Vector2(), flip := false) -> void:
	var tris := [[a, ua], [c, uc], [b, ub], [a, ua], [d, ud], [c, uc]]
	if flip:
		tris = [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]
	for v in tris:
		st.set_uv(v[1])
		st.add_vertex(v[0])
