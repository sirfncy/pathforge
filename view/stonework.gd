class_name Stonework
extends RefCounted
## The walls of the maze: dry stone, built the way such walls are. Two faces of fitted stones stand
## against each other, and flat ones lie across the top. Joints slant, and none sits above another.

## The stones, cooler and darker than the sand of the path beside them. The last one is mossy.
const STONES := [Color(0.47, 0.445, 0.41), Color(0.42, 0.405, 0.385), Color(0.51, 0.475, 0.425), Color(0.39, 0.385, 0.38),
	Color(0.455, 0.42, 0.37), Color(0.5, 0.48, 0.45), Color(0.44, 0.415, 0.395), Color(0.4, 0.41, 0.33)]
const HALF := 0.215         ## half the wall's thickness
const COURSES := [[0.0, 0.25, 0.3], [0.245, 0.46, 0.25]]  ## from, to and how long a stone is, about
const TOP := 0.46           ## where the flat stones lie ...
const CAP := 0.12           ## ... and how thick they are
## How far the last joint of each course is off the edge of the tile, the flat stones first: two
## tiles in a row fit together, and nothing shows where one ends.
const BOND := [0.11, -0.08, 0.06, 0.13, -0.05]


## A tile of wall. mask: bit 0..3 = it goes on toward SimBuilding.DIRS[bit], 4..7 = toward the
## corner between two of them; the same bit + 8 = there it meets a tower, a rock or a shore, so it
## runs a little further. Corners and ends get a pier, ends a fire bowl. variant (0..3): the same
## wall out of other stones, so that a long one does not repeat itself.
static func wall(mask: int, variant := 0) -> Node3D:
	var root := Node3D.new()
	Kit.show(Kit.kept("wall%d.%d" % [mask, variant], _build.bind(mask, variant)), root)
	return root


## A wall that ends here, or stands alone, carries a fire bowl.
static func has_bowl(mask: int) -> bool:
	var m := mask & 255
	return m & (m - 1) == 0


static func _build(k: Kit, mask: int, variant: int) -> void:
	var ends: Array[Vector3] = []  # y = 1: another tile goes on from there
	for bit in 8:
		if mask & (1 << bit):
			var d := Vector2(SimBuilding.DIRS[bit % 4])
			if bit >= 4:
				d += Vector2(SimBuilding.DIRS[(bit + 1) % 4])
			d *= 0.5
			var meets := mask & (256 << bit) != 0
			if meets:
				d += d.normalized() * 0.17
			ends.append(Vector3(d.x, 0.0 if meets else 1.0, d.y))
	if ends.size() == 2 and Vector2(ends[0].x, ends[0].z).normalized().dot(Vector2(ends[1].x, ends[1].z).normalized()) < -0.99:
		_run(k, ends[0], ends[1])
		return
	for e in ends:
		_run(k, Vector3.ZERO, e)
	_pier(k)
	for i in 5:
		_tuft(k, Kit.round_at(i * 1.3 + k.rng.randf(), k.rng.randf_range(0.36, 0.42), 0))
	if has_bowl(mask):
		k.brazier(Vector3(0, TOP + CAP + 0.09, 0), 0.15)


## A stretch of wall between two points of the tile.
static func _run(k: Kit, a: Vector3, b: Vector3) -> void:
	var way := Vector3(b.x - a.x, 0, b.z - a.z)
	if way.x + way.z * 0.5 < 0.0:  # every tile counts the same way along a wall
		var swap := a
		a = b
		b = swap
		way = -way
	var length := way.length()
	var x := way / length
	k.at = Transform3D(Basis(x, Vector3.UP, x.cross(Vector3.UP)), Vector3(a.x, 0, a.z))
	var from := 0.05 * (1.0 - a.y)  # the dark inside does not show where the wall ends
	var to := length - 0.05 * (1.0 - b.y)
	k.use([Color(0.13, 0.115, 0.1), 0.0, 1.0]).box(Vector3(to - from, TOP, HALF * 1.5), Vector3((from + to) * 0.5, TOP * 0.5, 0), Vector3.ZERO, 0.01)
	var ends := func(bond: float) -> Vector2: return Vector2(bond * a.y, length + bond * b.y)
	var bonds := BOND.duplicate()
	_cap(k, ends.call(bonds[0]))
	for s in 2:
		for c in COURSES.size():
			_course(k, ends.call(bonds[1 + s * 2 + c]), COURSES[c], 1.0 if s == 0 else -1.0)
		for i in roundi(length * 4.0):  # what the scythe and the feet leave alone
			_tuft(k, Vector3(length * k.rng.randf(), 0, (HALF + k.rng.randf_range(0.03, 0.08)) * (1.0 if s == 0 else -1.0)))
	k.at = Transform3D.IDENTITY


## Grass at the foot of the wall, thick here and thin there, or a stone that fell.
static func _tuft(k: Kit, at: Vector3) -> void:
	if k.rng.randf() < 0.12:
		k.use([STONES[k.rng.randi() % STONES.size()], 0.08, 0.92, -2.0]).rock(at, Vector3.ONE * k.rng.randf_range(0.03, 0.06))
	else:
		k.use(Kit.GRASS).grass(at, k.rng.randf_range(0.09, 0.2), k.rng.randi_range(4, 8), 0.013, 0.6)


## Where the joints of a course go between two ends: stones of about the given length.
static func _joints(k: Kit, ends: Vector2, about: float) -> PackedFloat32Array:
	var count := maxi(roundi((ends.y - ends.x) / about), 1)
	var out := PackedFloat32Array([ends.x])
	var sum := 0.0
	var lengths := PackedFloat32Array()
	for i in count:
		lengths.append(k.rng.randf_range(0.65, 1.35))
		sum += lengths[i]
	for l in lengths:
		out.append(out[-1] + l / sum * (ends.y - ends.x))
	return out


## One course of one face, s = the side it looks to.
static func _course(k: Kit, ends: Vector2, course: Array, s: float) -> void:
	const GAP := 0.007
	var joints := _joints(k, ends, course[2])
	var last := joints.size() - 1
	var slant := PackedFloat32Array()
	var tops := PackedFloat32Array()
	for i in joints.size():
		slant.append(0.0 if i in [0, last] else k.rng.randf_range(-0.03, 0.03))
		tops.append(course[1] + k.rng.randf_range(-0.018, 0.018))
	for i in last:
		var out: float = HALF * (1.06 - course[0] * 0.22) + k.rng.randf_range(-0.014, 0.02)
		var p := PackedVector3Array()
		for z: float in [0.02 * s, out * s]:
			for y in 2:
				var tilt := 1.0 if y == 1 else -1.0
				p.append(Vector3(joints[i] + slant[i] * tilt + GAP, tops[i] - GAP if y == 1 else course[0], z))
				p.append(Vector3(joints[i + 1] + slant[i + 1] * tilt - GAP, tops[i + 1] - GAP if y == 1 else course[0], z))
		_stone(k, p, 0.045)


## The flat stones on top: most reach across, some lie two and two.
static func _cap(k: Kit, ends: Vector2) -> void:
	const GAP := 0.006
	var joints := _joints(k, ends, 0.33)
	var last := joints.size() - 1
	var slant := PackedFloat32Array()
	for i in joints.size():
		slant.append(0.0 if i in [0, last] else k.rng.randf_range(-0.055, 0.055))
	for i in last:
		var split := k.rng.randf_range(-0.06, 0.06) if k.rng.randf() < 0.3 else INF
		var sides: Array = [[-1.0, 1.0]] if split == INF else [[-1.0, split], [split, 1.0]]
		for side: Array in sides:
			var y := TOP + CAP + k.rng.randf_range(-0.022, 0.018)
			var z: Array[float] = []
			for edge: float in side:
				z.append(edge * (HALF + 0.045 + k.rng.randf_range(-0.02, 0.022)) if absf(edge) == 1.0 else edge)
			var p := PackedVector3Array()
			for j in 2:
				for up in 2:
					for e in 2:
						var skew: float = slant[i + e] * z[j] / HALF
						var gap := GAP if e == 0 else -GAP
						p.append(Vector3(joints[i + e] + skew + gap, y + k.rng.randf_range(-0.012, 0.012) if up == 1 else TOP - 0.01, z[j] + (GAP if j == 0 else -GAP)))
			_stone(k, p, 0.05)


## A corner, a crossing or an end: two stones across, then two along, and a broad one on top.
static func _pier(k: Kit) -> void:
	var y := 0.0
	for layer in 3:
		var high: float = [0.24, 0.21, 0.17][layer]
		var half := 0.28 - layer * 0.012
		k.at = Transform3D(Basis(Vector3.UP, (layer % 2) * PI / 2.0 + k.rng.randf_range(-0.05, 0.05)), Vector3.ZERO)
		var joint := k.rng.randf_range(-0.05, 0.05)
		for side: Array in [[-half, joint - 0.006], [joint + 0.006, half]]:
			var p := PackedVector3Array()
			for z in [-half, half]:
				for up: float in [y, y + high - 0.008]:
					for x: float in side:
						p.append(Vector3(x + k.rng.randf_range(-0.012, 0.012), up, z + k.rng.randf_range(-0.012, 0.012)))
			_stone(k, p, 0.055)
		y += high
	k.at = Transform3D(Basis(Vector3.UP, k.rng.randf_range(-0.12, 0.12)), Vector3.ZERO)
	var broad := PackedVector3Array()
	for z in [-0.32, 0.32]:
		for up: float in [y, y + 0.11]:
			for x in [-0.32, 0.32]:
				broad.append(Vector3(x + k.rng.randf_range(-0.03, 0.03), up + (k.rng.randf_range(-0.012, 0.012) if up > y else 0.0), z + k.rng.randf_range(-0.03, 0.03)))
	_stone(k, broad, 0.06)
	k.at = Transform3D.IDENTITY


## One stone by its eight corners (x first, then y, then z), its edges worn round.
static func _stone(k: Kit, corners: PackedVector3Array, edge: float) -> void:
	k.use([STONES[k.rng.randi() % STONES.size()], 0.05, 0.92, -2.0 if k.rng.randf() < 0.55 else -1.0])  # moss on every other one
	k.block(corners, edge)
