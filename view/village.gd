class_name Village
extends Node3D
## The village beyond the gate, and what becomes of it. Every life lost is half a house: it burns,
## then it lies in ashes, and with the last life the chapel burns too. A life won back brings the
## carpenters. How it stands follows from the lives alone, so a loaded game is right at once; in
## play a house is struck when the monster that got through reaches it (see MonsterView).

signal struck(at: Vector3)  ## a monster has reached a house: a life is gone

enum Look {WHOLE, ALIGHT, ASHES, MENDING}
const HARM := [0, 1, 2, 1]  ## what each look counts for

const THATCH := [Color(0.54, 0.455, 0.3), 0.1, 0.95]
const CHARRED := [Color(0.12, 0.1, 0.09), 0.25, 0.95]
const ASH := [Color(0.36, 0.345, 0.33), 0.1, 1.0]
const SOOTY := [Color(0.27, 0.235, 0.21), 0.08, 0.95, 0.0, 0.0, 0.6]
const FIRELIT := [Color(1.0, 0.42, 0.1), 0.0, 1.0, 0.0, 1.4]
## The houses in the order they fall, the nearest first: place from the gate, turn, half the floor,
## height of the walls, walls, roof; where a monster runs to strike it, and the bend on its way.
const HOUSES := [
	[Vector2(2.0, -1.85), 0.1, Vector2(0.72, 0.5), 0.5, Kit.PLASTER, THATCH, Vector2(1.9, -1.15), Vector2(1.5, 0.1)],
	[Vector2(2.1, 1.85), -0.12, Vector2(0.7, 0.48), 0.48, Kit.SAND, THATCH, Vector2(2.0, 1.15), Vector2(1.5, -0.1)],
	[Vector2(4.2, -2.45), -0.08, Vector2(0.85, 0.55), 0.62, Kit.PLASTER, Kit.TILE, Vector2(4.1, -1.65), Vector2(4.0, -0.1)],
	[Vector2(4.4, 2.2), 0.1, Vector2(0.62, 0.5), 0.5, Kit.PLASTER, Kit.SHINGLE, Vector2(4.4, 1.45), Vector2(3.0, 0.1)],
	[Vector2(6.9, 1.35), PI / 2 + 0.15, Vector2(0.7, 0.5), 0.52, Kit.PLASTER, THATCH, Vector2(6.35, 0.6), Vector2(5.0, -1.4)],
]
const CHAPEL := [Vector2(6.5, -1.7), -0.1]

var fx: Fx:
	set(v):
		fx = v
		_works.fx = v

var _world: SimWorld
var _lamps: Lamps
var _gate := Vector2.ZERO           ## the middle of the exit tile, on the map
var _works := Machinery.new()       ## smoke and flames
var _nodes: Array[Node3D] = []      ## the houses, the chapel last
var _looks: Array[int] = []
var _due: Array[int] = harm(SimWorld.START_LIVES)  ## the harm done to each, with the blows on their way
var _coming := 0                    ## how many those are
var _lives := SimWorld.START_LIVES  ## as many as the village shows


## What so many lives left mean, house by house: 0 = whole, 1 = half lost, 2 = lost. The chapel last.
static func harm(lives: int) -> Array[int]:
	var blows := ceili((SimWorld.START_LIVES - lives) * HOUSES.size() * 2.0 / SimWorld.START_LIVES)
	var out: Array[int] = []
	for i in HOUSES.size():
		out.append(clampi(blows - i * 2, 0, 2))
	out.append(1 if lives <= 0 else 0)
	return out


func setup(world: SimWorld, lamps: Lamps) -> void:
	_world = world
	_lamps = lamps
	_gate = Vector2(world.exit_cell) + Vector2(0.5, 0.5)
	var green := Kit.show(Kit.kept("village", _green), self)
	green.position = Vector3(_gate.x, 0, _gate.y)
	for i in HOUSES.size() + 1:
		_nodes.append(null)
		_looks.append(-1)
		_turn_into(i, Look.WHOLE)
	_settle()


## On the map.
func middle() -> Vector3:
	return Vector3(_gate.x + 4.0, 0, _gate.y)


## Is a monster that got through still on its way to a house?
func under_attack() -> bool:
	return _coming > 0


## The lives as the player sees them: one goes with every blow, when it falls.
func lives_shown() -> int:
	return _world.lives + _coming


## dt = seconds since the last frame, 0 in a pause.
func draw(dt: float) -> void:
	if _coming == 0 and _lives != _world.lives:
		_settle()
	_works.run(dt, get_viewport().get_camera_3d())


# --- Blows ----------------------------------------------------------------------------------------

## A monster got through and cost so many lives: the houses it now runs to, one for each blow.
func send(lives: int) -> Array[int]:
	var want := harm(_world.lives)
	var way: Array[int] = []
	for i in HOUSES.size():
		while _due[i] < want[i] and way.size() < lives:
			_due[i] += 1
			way.append(i)
	_coming += way.size()
	return way


## Where on the map one that set out from a place is when it has gone the share t of its way to a house.
func on_way(from: Vector2, house: int, t: float) -> Vector2:
	var bend: Vector2 = _gate + HOUSES[house][7]
	return from.lerp(bend, t).lerp(bend.lerp(_gate + HOUSES[house][6], t), t)


## It is there and strikes.
func strike(house: int) -> void:
	_coming -= 1
	_turn_into(house, Look.ASHES if HARM[_looks[house]] > 0 else Look.ALIGHT)
	struck.emit(_nodes[house].position + Vector3(0, 1.2, 0))


## Shows what the lives say, whatever has happened to them.
func _settle() -> void:
	_lives = _world.lives
	var want := harm(_lives)
	for i in want.size():
		if want[i] != HARM[_looks[i]]:
			_turn_into(i, [Look.WHOLE, Look.MENDING if want[i] < _due[i] else Look.ALIGHT, Look.ASHES][want[i]])
	_due = want


func _turn_into(i: int, look: Look) -> void:
	_looks[i] = look
	var old := _nodes[i]
	var chapel := i == HOUSES.size()
	var spec: Array = CHAPEL if chapel else HOUSES[i]
	var node := Node3D.new()
	node.transform = Transform3D(Basis(Vector3.UP, spec[1]), Vector3(_gate.x + spec[0].x, 0, _gate.y + spec[0].y))
	Kit.show(Kit.kept("village%d.%d" % [i, look], _chapel.bind(look) if chapel else _cottage.bind(spec, look)), node)
	add_child(node)
	_nodes[i] = node
	var top := Vector3(0.2, 1.05, -0.28) if chapel else Vector3(-0.1, spec[3] + 0.2, 0.16)
	match look:
		Look.WHOLE:
			if i in [1, 2]:
				node.set_meta("breath", [["smoke", Vector3(spec[2].x * 0.45, spec[3] + 0.85, -spec[2].y * 0.35), 0.45]])
			_lamps.hang(node, [Lamps.FIRE, 1.3, 2.4, Vector2(0, 0.9), 0.4])
		Look.ALIGHT:
			node.set_meta("breath", [["flames", top, 0.045], ["black smoke", top + Vector3(0, 0.45, 0), 0.09]])
			_lamps.hang(node, [Lamps.FIRE, 2.8, 4.4, Vector2(0, 0.4), 1.0])
			node.add_child(_soot(2.0))
		Look.ASHES:
			node.set_meta("breath", [["smoulder", Vector3(0, 0.3, 0), 0.4]])
			_lamps.hang(node, [Kit.EMBERS[0], 1.0, 1.9, Vector2.ZERO, 0.5])
			node.add_child(_soot(2.7))
	_works.add(node, null)
	if fx != null:
		_play(look, old, node, node.transform * top, Kit.SLATE[0] if chapel else spec[5][0])
	elif old != null:  # the game is being set up
		old.queue_free()


## How a house turns into its new look; top = where it burns, thatch = the colour of its roof.
func _play(look: Look, old: Node3D, node: Node3D, top: Vector3, thatch: Color) -> void:
	var at := node.position + Vector3(0, 0.3, 0)
	match look:
		Look.ALIGHT:
			old.queue_free()
			_shudder(node, 0.05)
			fx.flash(at, Color(1.0, 0.62, 0.3), 1.1, 0.16)  # the blow: splinters, and dust out of every joint
			fx.dust(at - Vector3(0, 0.2, 0), Color(0.42, 0.37, 0.3), 14, 1.0, 0.34, 0.5, 0.0, 1.1)
			fx.chips(at, Kit.DARK_OAK[0] * 1.4, 16, 3.0, 0.085)
			fx.chips(top, thatch * 0.7, 22, 2.6, 0.1)
			for wave in 5:  # then it catches, and the fire runs along the roof
				fx.later = 0.12 + wave * 0.17
				var spot := top + node.basis * Vector3((wave - 2) * 0.24, 0.05, 0.0)
				fx.flash(spot, Color(1.0, 0.46, 0.13), 0.9 + wave * 0.16, 0.34)
				fx.sparks(spot, Machinery.HOT * 3.4, 12, 2.6, Vector3.UP * 1.3, 0.2, 0.022, 0.9)
				for i in 3:
					fx.grain(Fx.PUFF, spot + Fx.any_way() * 0.12, Vector3(randf_range(-0.2, 0.2), randf_range(0.8, 1.5), randf_range(-0.2, 0.2)),
						Color(0.09, 0.08, 0.075), randf_range(1.2, 1.9), Vector2(0.2, 0.75), 0.6, -0.25, 0.7)
			fx.later = 0.0
			for i in 12:
				_works.give_off("flames", top)
		Look.ASHES:  # the roof falls in, and the walls after it
			var tw := create_tween()
			for i in 4:  # it groans first
				tw.tween_property(old, "rotation:z", old.rotation.z + (0.03 if i % 2 == 0 else -0.02), 0.05)
			tw.tween_property(old, "scale", Vector3(1.02, 0.62, 1.0), 0.24).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
			tw.parallel().tween_property(old, "rotation:x", old.rotation.x + 0.07, 0.24)
			tw.tween_property(old, "scale", Vector3(1.1, 0.08, 1.08), 0.3).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
			tw.parallel().tween_property(old, "rotation:x", old.rotation.x + 0.15, 0.3)
			tw.tween_callback(old.queue_free)
			fx.chips(at + Vector3(0, 0.3, 0), thatch * 0.5, 12, 1.8, 0.09)
			fx.dust(at, Color(0.2, 0.18, 0.16), 6, 0.5, 0.26, 0.5, 0.0, 0.9)
			fx.later = 0.42
			fx.flash(at + Vector3(0, 0.3, 0), Color(1.0, 0.45, 0.14), 1.5, 0.35)
			fx.later = 0.7  # down: dust rolls out over the ground, and the embers go up
			fx.flash(at, Color(1.0, 0.4, 0.1), 2.0, 0.55)
			fx.dust(at - Vector3(0, 0.15, 0), Color(0.15, 0.14, 0.13), 26, 1.9, 0.5, 0.75, 0.0, 2.2)
			fx.ring(at, Color(0.22, 0.19, 0.16), 2.3, 0.7, 0.3, 0.45)
			fx.chips(at, CHARRED[0] * 1.5, 26, 3.6, 0.1)
			fx.chips(at, thatch * 0.45, 16, 3.0, 0.09)
			for i in 6:
				fx.later = 0.7 + i * 0.22
				fx.sparks(at, Machinery.HOT * (3.8 - i * 0.4), 16 - i * 2, 3.8 - i * 0.4, Vector3.UP * 1.6, 0.2, 0.022, 1.5)
				fx.grain(Fx.PUFF, at + Fx.any_way() * 0.3, Vector3(randf_range(-0.2, 0.2), randf_range(0.7, 1.2), randf_range(-0.2, 0.2)),
					Color(0.08, 0.075, 0.07), 2.4, Vector2(0.4, 1.3), 0.6, -0.2, 0.6)
			fx.later = 0.0
		_:  # built up again
			old.queue_free()
			fx.dust(at, Color(0.45, 0.4, 0.32), 9, 0.7, 0.3, 0.4, 0.0, 1.1)
			fx.chips(at + Vector3(0, 0.4, 0), Kit.PALE_OAK[0], 10, 2.0, 0.06)


## A blow goes through the whole house.
func _shudder(node: Node3D, far: float) -> void:
	var stands := node.position
	var tw := create_tween()
	for i in 6:
		var way := Vector3(far if i % 2 == 0 else -far, 0, far * 0.6 * (1 if i % 3 == 0 else -1)) * (1.0 - i / 6.0)
		tw.tween_property(node, "position", stands + way, 0.035)
	tw.tween_property(node, "position", stands, 0.04)


var _soot_look: ShaderMaterial


## Black ground round a house that burns or has burnt.
func _soot(size: float) -> MeshInstance3D:
	if _soot_look == null:
		_soot_look = ShaderMaterial.new()
		_soot_look.shader = preload("res://view/shaders/soot.gdshader")
		_soot_look.set_shader_parameter("noise", MeshBake.soft_noise())
	var quad := PlaneMesh.new()
	quad.size = Vector2(size * 1.25, size)
	quad.material = _soot_look
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.position.y = 0.02
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


# --- How it is built ------------------------------------------------------------------------------

## What stands between the houses; the gate is the origin.
static func _green(k: Kit) -> void:
	k.at = Transform3D(Basis(), Vector3(4.25, 0, 0.05))  # the well
	k.use(Kit.FIELD).turned([[0.23, 0], [0.22, 0.2], [0.17, 0.2], [0.16, 0.05], [0, 0.05]], 0)
	for s: float in [1.0, -1.0]:
		k.use(Kit.DARK_OAK).beam(Vector3(s * 0.19, 0.1, 0), Vector3(s * 0.19, 0.58, 0), 0.05)
	k.rod(Vector3(-0.22, 0.42, 0), Vector3(0.22, 0.42, 0), 0.025)
	k.gable(Vector2(-0.24, -0.16), Vector2(0.24, 0.16), 0.56, 0.17, Kit.SHINGLE, Kit.OAK, true, 0.05, 2)
	k.at = Transform3D.IDENTITY
	for p: Vector3 in [Vector3(3.15, 0, -1.35), Vector3(3.35, 0, -1.55), Vector3(5.35, 0, 1.75)]:
		k.barrel(p, 0.1, 0.24)
	k.crate(Vector3(5.3, 0, -2.0), 0.24, 0.3)
	for p: Vector3 in [Vector3(1.0, 0, -2.9), Vector3(6.0, 0, 2.9), Vector3(3.2, 0, 2.9)]:  # hay
		k.use(Kit.STRAW, 0.62).turned([[0.27, 0], [0.29, 0.16], [0.1, 0.5], [0, 0.55]], 0, p)
		k.use(Kit.STRAW, 0.85).cone_roof(0.13, 0.33, 0.52, 6, p, 0.04, 0.11)
		k.use(Kit.DARK_OAK).rod(p + Vector3(0, 0.5, 0), p + Vector3(0.02, 0.78, 0), 0.018)
	for row: Array in [[Vector2(2.9, 1.2), Vector2(3.6, 1.35), 3], [Vector2(5.4, 0.95), Vector2(6.0, 0.75), 3], [Vector2(3.0, -1.0), Vector2(3.5, -1.15), 2]]:
		for i: int in row[2]:  # fences along the road
			var p: Vector2 = (row[0] as Vector2).lerp(row[1], i / float(row[2] - 1))
			k.use(Kit.PALE_OAK, 0.8).box(Vector3(0.05, 0.3, 0.05), Vector3(p.x, 0.13, p.y), Vector3.ZERO, 0.01)
		for y: float in [0.13, 0.23]:
			k.beam(Vector3(row[0].x, y, row[0].y), Vector3(row[1].x, y, row[1].y), 0.025, 0.035)


## A house of the table above; its ridge lies along X and its door is on the side of +Z.
static func _cottage(k: Kit, spec: Array, look: Look) -> void:
	var half: Vector2 = spec[2]
	var high: float = spec[3]
	var peak := half.y * 1.05
	match look:
		Look.ASHES:
			_ruin(k, half, high, spec[4], spec[5])
			return
		Look.MENDING:
			_mended(k, half, high, spec[4], spec[5])
			return
	var alight := look == Look.ALIGHT
	k.use(Kit.FIELD, 0.7 if alight else 1.0).walls(-half - Vector2(0.03, 0.03), half + Vector2(0.03, 0.03), -0.05, 0.12, 0.0)
	k.use(spec[4], 0.6 if alight else 1.0).walls(-half, half, 0.1, high, 0.01)
	k.use(CHARRED if alight else Kit.DARK_OAK).frame(-half * 0.99, half * 0.99, 0.12, high, 0.05)
	k.gable(-half, half, high, peak, spec[5], CHARRED if alight else Kit.OAK, true, 0.1, 5, Vector4(0.42, 0.42, 0.26, 0.42) if alight else Vector4.ZERO)
	k.door(Vector3(-0.08, 0.02, half.y), Buildings.SOUTH, 0.22, 0.36)
	var pane := FIRELIT if alight else Kit.LIT
	k.window(Vector3(half.x * 0.6, high * 0.58, half.y), Buildings.SOUTH, 0.17, 0.15, pane)
	k.window(Vector3(-half.x * 0.66, high * 0.58, half.y), Buildings.SOUTH, 0.17, 0.15, pane)
	k.window(Vector3(half.x, high * 0.58, 0.02), Buildings.EAST, 0.2, 0.16, pane)
	k.window(Vector3(0, high * 0.58, -half.y), Buildings.NORTH, 0.17, 0.15, pane)
	_chimney(k, half, high + peak + 0.22, SOOTY if alight else Kit.CLAY)
	if alight:  # what shows where the roof has gone: rafters, and the loft on fire
		k.use(Kit.EMBERS).box(Vector3(half.x * 1.9, 0.02, half.y * 1.9), Vector3(0, high + 0.012, 0))
		_rafters(k, half, high, peak, CHARRED, 7)


static func _chimney(k: Kit, half: Vector2, top: float, stuff: Array) -> void:
	k.chimney(Vector3(half.x * 0.45, 0, -half.y * 0.35), 0.095, top, stuff)


static func _rafters(k: Kit, half: Vector2, high: float, peak: float, stuff: Array, count: int) -> void:
	k.use(stuff)
	for i in count:
		var x := lerpf(-half.x, half.x, i / float(count - 1)) * 0.96
		for s: float in [1.0, -1.0]:
			k.beam(Vector3(x, high + peak - 0.05, 0), Vector3(x, high - 0.03, s * half.y), 0.035, 0.05)


## What the fire has left: its stone foot, stumps of walls, a gable's rafters, the chimney, and
## in the middle of it all what fell in.
static func _ruin(k: Kit, half: Vector2, high: float, wall: Array, roof: Array) -> void:
	k.use(Kit.FIELD, 0.5).walls(-half - Vector2(0.03, 0.03), half + Vector2(0.03, 0.03), -0.05, 0.1, 0.0)
	k.use(CHARRED, 0.8).box(Vector3(half.x * 1.94, 0.03, half.y * 1.94), Vector3(0, 0.1, 0))
	var corners := [Vector2(-half.x, -half.y), Vector2(half.x, -half.y), half, Vector2(-half.x, half.y)]
	for i in 4:
		var p: Vector2 = corners[i]
		var q: Vector2 = corners[(i + 1) % 4]
		var heights: Array[float] = []
		var count := maxi(roundi(p.distance_to(q) / 0.07), 6)
		for j in count:  # the walls stand highest at the corners
			var to_corner := absf(j / float(count - 1) - 0.5) * 2.0
			heights.append(high * clampf(pow(to_corner, 1.8) * 0.95 + k.rng.randf_range(-0.12, 0.12), 0.05, 0.95))
		k.use(wall, 0.72).stump(Vector3(p.x, 0.09, p.y), Vector3(q.x, 0.09, q.y), heights)
		k.use(CHARRED).beam(Vector3(p.x, 0.1, p.y), Vector3(p.x * 0.97, high * k.rng.randf_range(0.75, 1.15), p.y * 0.97), 0.06)
	var peak := half.y * 1.05
	k.use(CHARRED)  # one pair of rafters still stands
	k.beam(Vector3(-half.x * 0.97, high, -half.y), Vector3(-half.x * 0.93, high + peak * 0.95, 0.03), 0.045, 0.06)
	k.beam(Vector3(-half.x * 0.97, high * 0.95, half.y), Vector3(-half.x * 0.94, high + peak * 0.7, half.y * 0.27), 0.045, 0.06)
	for i in 7:  # the others fell in
		var s := 1.0 if i % 2 == 0 else -1.0
		var x := lerpf(-half.x * 0.7, half.x * 0.8, i / 6.0)
		k.beam(Vector3(x + k.rng.randf_range(-0.12, 0.12), high * k.rng.randf_range(0.45, 0.8), s * half.y * 0.97),
			Vector3(x + k.rng.randf_range(-0.25, 0.25), 0.13, -s * half.y * k.rng.randf_range(0.1, 0.6)), 0.045, 0.055)
	for i in 5:  # heaps of ash
		k.use(ASH, k.rng.randf_range(0.7, 1.2)).rock(Vector3(k.rng.randf_range(-0.75, 0.75) * half.x, 0.1, k.rng.randf_range(-0.7, 0.7) * half.y), Vector3(0.34, 0.07, 0.26) * k.rng.randf_range(0.7, 1.2))
	for i in 9:
		var at := Vector3(k.rng.randf_range(-0.8, 0.8) * half.x, 0.13, k.rng.randf_range(-0.75, 0.75) * half.y)
		k.use(CHARRED, 0.8).rock(at, Vector3(0.13, 0.07, 0.11) * k.rng.randf_range(0.7, 1.3))
		if i % 2 == 0:
			k.use(Kit.EMBERS).rock(at + Vector3(0.07, 0.02, 0.05), Vector3(0.05, 0.035, 0.05))
	for i in 14:  # shingles that flew off
		var way := Vector2.RIGHT.rotated(k.rng.randf() * TAU)
		var at := way * (half + Vector2.ONE * k.rng.randf_range(0.1, 0.34))
		k.use(roof, k.rng.randf_range(0.25, 0.7)).box(Vector3(0.11, 0.02, 0.09), Vector3(at.x, 0.02, at.y), Vector3(k.rng.randf_range(-0.2, 0.2), k.rng.randf() * TAU, 0.1), 0.008)
	_chimney(k, half, high + peak + 0.14, SOOTY)


## Carpenters are at it: new timber, plaster half way up, the roof laid from the eaves.
static func _mended(k: Kit, half: Vector2, high: float, wall: Array, roof: Array) -> void:
	var peak := half.y * 1.05
	k.use(Kit.FIELD).walls(-half - Vector2(0.03, 0.03), half + Vector2(0.03, 0.03), -0.05, 0.12, 0.0)
	k.use(wall).walls(-half, half, 0.1, high * 0.6, 0.01)
	k.use(Kit.PALE_OAK, 0.8).box(Vector3(half.x * 1.9, 0.02, half.y * 1.9), Vector3(0, high * 0.6 + 0.012, 0))
	k.use(Kit.PALE_OAK).frame(-half * 0.99, half * 0.99, 0.12, high, 0.05)
	k.beam(Vector3(-half.x - 0.06, high + peak, 0), Vector3(half.x + 0.06, high + peak, 0), 0.06)
	_rafters(k, half, high, peak, Kit.PALE_OAK, 6)
	k.use(roof)
	for s: float in [1.0, -1.0]:
		var laid := 0.55 if s > 0.0 else 0.2  # how much of the slope is still bare
		var x := half.x + 0.1
		k.slope_roof(Vector3(-x, high + peak * (1.0 - laid), s * half.y * laid), Vector3(x * 0.55, high + peak * (1.0 - laid), s * half.y * laid),
			Vector3(-x, high - 0.1, s * (half.y + 0.1)), Vector3(x, high - 0.1, s * (half.y + 0.1)), 3)
	_chimney(k, half, high + peak + 0.22, Kit.CLAY)
	k.use(Kit.PALE_OAK)
	for s: float in [0.09, -0.09]:  # a ladder to the eaves
		k.rod(Vector3(half.x * 0.5 + s, 0, half.y + 0.42), Vector3(half.x * 0.5 + s, high + 0.12, half.y + 0.06), 0.018, -1.0, 6)
	for i in 5:
		var t := (i + 0.7) / 5.5
		k.rod(Vector3(half.x * 0.5 - 0.09, (high + 0.12) * t, half.y + 0.42 - 0.36 * t), Vector3(half.x * 0.5 + 0.09, (high + 0.12) * t, half.y + 0.42 - 0.36 * t), 0.012, -1.0, 5)
	for i in 6:  # timber on the ground
		var y := 0.03 + 0.055 * (i / 3)
		k.beam(Vector3(half.x + 0.24 + 0.085 * (i % 3), y, -half.y * 0.8), Vector3(half.x + 0.26 + 0.085 * (i % 3), y, half.y * 0.8), 0.07, 0.045)


## Its tower stands toward the road, with a bell under a pointed roof.
static func _chapel(k: Kit, look: Look) -> void:
	var alight := look != Look.WHOLE
	var stone := 0.6 if alight else 1.0
	var pane := FIRELIT if alight else Kit.LIT
	k.use(Kit.PALE, stone).walls(Vector2(-0.45, -0.95), Vector2(0.45, 0.4), -0.05, 0.72, 0.03)
	k.gable(Vector2(-0.45, -0.95), Vector2(0.45, 0.4), 0.72, 0.56, Kit.SLATE, CHARRED if alight else Kit.OAK, false, 0.08, 5, Vector4(0.5, 0.42, 0.26, 0.42) if alight else Vector4.ZERO)
	for z: float in [-0.6, -0.1]:
		k.window(Vector3(0.45, 0.4, z), Buildings.EAST, 0.13, 0.32, pane)
	k.use(Kit.PALE, stone).walls(Vector2(-0.3, 0.3), Vector2(0.3, 0.88), -0.05, 1.5, 0.04)
	k.door(Vector3(0, 0, 0.88), Buildings.SOUTH, 0.24, 0.4)
	k.window(Vector3(0, 0.8, 0.865), Buildings.SOUTH, 0.12, 0.2, pane)
	k.use(CHARRED if alight else Kit.DARK_OAK)
	for x: float in [-0.21, 0.21]:
		for z: float in [0.38, 0.8]:
			k.beam(Vector3(x, 1.48, z), Vector3(x, 1.86, z), 0.055)
	k.use(Kit.BRONZE).turned([[0.13, 1.56], [0.1, 1.62], [0.075, 1.74], [0, 1.78]], 0, Vector3(0, 0, 0.59))
	k.hip(Vector2(-0.27, 0.32), Vector2(0.27, 0.86), 1.85, 0.72, Kit.SLATE, 0.09, 5)
	if alight:
		k.use(Kit.EMBERS).box(Vector3(0.84, 0.02, 1.25), Vector3(0, 0.732, -0.28))
		k.use(CHARRED)
		for i in 6:
			for s: float in [1.0, -1.0]:
				k.beam(Vector3(0, 1.23, -0.9 + i * 0.22), Vector3(s * 0.45, 0.69, -0.9 + i * 0.22), 0.035, 0.05)
