class_name Machinery
extends RefCounted
## What moves on the buildings – wheels, hammers, jaws, ladles – and what comes off them: smoke,
## sparks, chips. Only a building that is at work does anything; an idle one coasts to a stop.
## The parts and places are noted on the models by Buildings.

class Machine:
	var root: Node3D
	var building: SimBuilding
	var parts: Array[Part] = []
	var breath: Array = []  ## [kind, place, seconds between two, when the next one comes]
	var pace := 0.0         ## 0 = at rest, 1 = at work

class Part:
	var node: Node3D
	var axis: Vector3
	var speed: float    ## turns, or strokes a second
	var mode: String    ## spin, bob, swing (to and fro), strike (lifted slowly, falls hard) or snap (shuts at once, opens slowly)
	var rest: Vector3   ## its angles or place at rest
	var time := 0.0     ## strokes since it was built
	var blow := []      ## [kind, place]: what flies when it strikes

const HOT := Color(1.0, 0.42, 0.1)
const COLD := Color(0.35, 0.6, 1.0)

var fx: Fx

var _machines: Array[Machine] = []
var _clock := 0.0


## Takes on a building that now stands on the map.
func add(root: Node3D, b: SimBuilding) -> void:
	var m := Machine.new()
	m.root = root
	m.building = b
	var start := randf()  # no two in step, but the parts of one always are
	for n: Node3D in root.find_children("*", "Node3D", true, false):
		if n.has_meta("anim"):
			var spec: Array = n.get_meta("anim")
			var p := Part.new()
			p.node = n
			p.axis = spec[0]
			p.speed = spec[1]
			p.mode = spec[2]
			p.rest = n.position if p.mode == "bob" else n.rotation
			p.time = start if p.mode == "bob" else 0.0
			p.blow = n.get_meta("blow", [])
			m.parts.append(p)
	for spec: Array in root.get_meta("breath", []):
		m.breath.append(spec + [0.0])
	if not m.parts.is_empty() or not m.breath.is_empty():
		_machines.append(m)


## Is a building doing its job right now? What is no building (null) never rests.
static func at_work(b: SimBuilding) -> bool:
	if b == null:
		return true
	if b.construction > 0:
		return false
	if b is SimMiner:
		return (b as SimMiner).buffer < SimMiner.BUFFER_MAX
	if b is SimWorkshop:
		return (b as SimWorkshop).progress > 0
	if b is SimFactory:
		return (b as SimFactory).recipe != "" and (b as SimFactory).progress > 0
	if b is SimAcademy:
		return (b as SimAcademy).target != ""
	if b is SimLifeTree:
		return (b as SimLifeTree).in_bloom()
	if b is SimPortal:
		return (b as SimPortal).open
	return true


## dt = game time since the last frame: nothing in a pause, more at double speed.
func run(dt: float, camera: Camera3D) -> void:
	_clock += dt
	if dt <= 0.0:
		return
	var screen := camera.get_viewport().get_visible_rect().grow(220.0) if camera != null else Rect2()
	for i in range(_machines.size() - 1, -1, -1):
		var m := _machines[i]
		if not is_instance_valid(m.root):
			_machines.remove_at(i)
			continue
		if not m.root.is_inside_tree() or (camera != null and not screen.has_point(camera.unproject_position(m.root.global_position))):
			continue
		var busy := at_work(m.building)
		m.pace = move_toward(m.pace, 1.0 if busy else 0.0, dt * 1.5)
		for p in m.parts:
			if p.mode == "grow":
				_grow(p.node, m.building as SimLifeTree, dt)
			else:
				_move(p, dt, busy, m.pace)
		if busy and fx != null:
			for b: Array in m.breath:
				if _clock >= b[3]:
					b[3] = _clock + b[2] * randf_range(0.75, 1.3)
					give_off(b[0], m.root.global_transform * (b[1] as Vector3))


## The Tree of Life: its crown fills out as it feeds and swells a little at each bite; near the end it
## breaks into blossom, and what hangs in it then is the life it will give.
static func _grow(part: Node3D, tree: SimLifeTree, dt: float) -> void:
	var full := tree.points / float(tree.need()) if tree != null else 0.0
	var size := 0.8 + 0.2 * full + (0.015 if tree != null and tree.drinks > 0 else 0.0)
	match part.name:
		&"blossom": size *= smoothstep(0.6, 1.0, full)
		&"fruit": size = 1.0 if tree != null and tree.in_bloom() else 0.0
	size = lerpf(part.scale.x, size, clampf(dt * 2.5, 0.0, 1.0))
	part.scale = Vector3.ONE * maxf(size, 0.001)
	part.visible = size > 0.02


func _move(p: Part, dt: float, busy: bool, pace: float) -> void:
	if p.mode == "spin":
		if pace > 0.0:
			p.node.rotate_object_local(p.axis, p.speed * pace * dt)
		return
	var was := p.time
	if busy:
		p.time += p.speed * dt
	elif p.time != ceilf(p.time):  # it ends the stroke it has begun
		p.time = minf(p.time + p.speed * dt, ceilf(p.time))
	else:
		return
	match p.mode:
		"bob":
			p.node.position = p.rest + p.axis * sin(p.time * TAU)
		"swing":
			p.node.rotation = p.rest + p.axis * sin(p.time * TAU)
		"snap":
			var t := fposmod(p.time, 1.0)
			var shut := pow(t / 0.13, 2.0) if t < 0.13 else 1.0 - smoothstep(0.34, 0.9, t)
			p.node.rotation = p.rest + p.axis * shut
		"strike":
			const FALL := 0.8  # the part of the stroke when it lands
			var t := fposmod(p.time, 1.0)
			var up := smoothstep(0.08, 0.62, t)
			if t > 0.68:
				up = maxf(1.0 - pow((t - 0.68) / (FALL - 0.68), 2.0), 0.0)
			if t > FALL:  # and springs back a little
				up = 0.1 * sin((t - FALL) / (1.0 - FALL) * PI)
			p.node.rotation = p.rest - p.axis * up
			if not p.blow.is_empty() and fx != null and fposmod(was, 1.0) < FALL and (t >= FALL or t < fposmod(was, 1.0)):
				give_off(p.blow[0], (p.node.get_parent() as Node3D).global_transform * (p.blow[1] as Vector3))


func give_off(kind: String, at: Vector3) -> void:
	match kind:
		"smoke":  # out of a chimney, drifting off with the wind
			var grey := randf_range(0.2, 0.3)
			fx.grain(Fx.PUFF, at + Fx.any_way() * 0.03, Vector3(randf_range(0.1, 0.24), randf_range(0.42, 0.58), randf_range(-0.04, 0.1)),
				Color(grey, grey * 0.97, grey * 0.94), randf_range(2.0, 2.8), Vector2(0.1, randf_range(0.36, 0.5)), 0.75, 0.0, 0.35, 0.0, 0.0, randf() * TAU)
		"flames":  # out of a burning roof; they end as black smoke
			fx.grain(Fx.PUFF, at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.05, 0.08), randf_range(-0.12, 0.12)), Vector3(randf_range(0.0, 0.25), randf_range(0.9, 1.5), randf_range(-0.05, 0.1)),
				Color(0.06, 0.055, 0.05), randf_range(0.9, 1.4), Vector2(0.15, 0.24), 0.6, -0.2, 0.7, 0.0, randf_range(0.45, 0.75), randf() * TAU)
			if randf() < 0.35:
				fx.grain(Fx.SPARK, at + Fx.any_way() * 0.15, Vector3(randf_range(-0.1, 0.5), randf_range(0.9, 1.7), randf_range(-0.25, 0.25)), HOT * 4.0, randf_range(0.7, 1.5), Vector2(0.014, 0.005), 0.2, -0.2, 0.5, 0.02)
			if randf() < 0.3:
				fx.grain(Fx.GLOW, at, Vector3.ZERO, HOT * randf_range(0.12, 0.25), 0.2, Vector2(0.7, 0.9))
		"black smoke":  # it rises high and drifts off
			fx.grain(Fx.PUFF, at + Fx.any_way() * 0.12, Vector3(randf_range(0.3, 0.55), randf_range(0.95, 1.25), randf_range(0.0, 0.2)),
				Color(0.045, 0.042, 0.04) * randf_range(0.7, 1.6), randf_range(3.6, 5.0), Vector2(0.24, randf_range(0.9, 1.3)), 0.9, 0.0, 0.2, 0.0, 0.0, randf() * TAU)
		"smoulder":  # out of ashes
			fx.grain(Fx.PUFF, at + Vector3(randf_range(-0.45, 0.45), 0, randf_range(-0.3, 0.3)), Vector3(randf_range(0.12, 0.26), randf_range(0.3, 0.45), randf_range(-0.03, 0.12)),
				Color(0.13, 0.125, 0.12) * randf_range(0.8, 1.3), randf_range(2.2, 3.2), Vector2(0.08, randf_range(0.3, 0.45)), 0.5, 0.0, 0.3, 0.0, 0.0, randf() * TAU)
			if randf() < 0.25:
				fx.grain(Fx.SPARK, at + Vector3(randf_range(-0.4, 0.4), -0.1, randf_range(-0.25, 0.25)), Vector3(randf_range(-0.05, 0.2), randf_range(0.3, 0.6), 0.0), HOT * 2.5, 1.2, Vector2(0.011, 0.004), 0.2, -0.1, 0.4, 0.02)
		"grit":  # out of a shaft
			fx.chips(at + Fx.any_way() * 0.1, Color(0.3, 0.28, 0.25), 1, 1.1, 0.032)
			fx.grain(Fx.PUFF, at + Fx.any_way() * 0.12, Vector3(randf_range(-0.12, 0.12), 0.3, randf_range(-0.12, 0.12)), Color(0.27, 0.23, 0.18), 1.1, Vector2(0.08, 0.24), 0.3, 0.0, 1.0, 0.0, 0.0, randf() * TAU)
		"petals":  # off a tree in bloom
			fx.grain(Fx.CHIP, at + Vector3(randf_range(-0.7, 0.7), randf_range(-0.3, 0.3), randf_range(-0.7, 0.7)), Vector3(randf_range(0.05, 0.25), -0.1, randf_range(-0.1, 0.1)),
				Color(0.8, 0.62, 0.6), randf_range(2.0, 3.2), Vector2(0.026, 0.02), 0.9, 0.14, 0.6)
		"splinters":  # where an axe hits
			fx.chips(at, Color(0.5, 0.38, 0.22), 5, 1.5, 0.035)
		"sparks", "cold sparks":  # where a hammer hits hot metal
			var color := HOT if kind == "sparks" else COLD
			fx.sparks(at, color * 5.0, 9, 1.9, Vector3.UP, 0.2, 0.016, 0.38)
			fx.grain(Fx.GLOW, at, Vector3.ZERO, color * 0.55, 0.16, Vector2(0.26, 0.3), 0.0)
		"embers":  # over a fire
			fx.grain(Fx.SPARK, at + Vector3(randf_range(-0.22, 0.22), 0, randf_range(-0.22, 0.22)), Vector3(randf_range(-0.12, 0.12), randf_range(0.4, 0.75), randf_range(-0.12, 0.12)),
				HOT * 3.0, randf_range(0.8, 1.4), Vector2(0.013, 0.004), 0.2, -0.1, 0.4, 0.02)
		"motes":  # magic that is drawn toward a crystal
			var from := Fx.any_way() * 0.5
			fx.grain(Fx.SPARK, at + from, -from * 1.5 + from.cross(Vector3.UP) * 0.8, COLD * 2.2, 0.6, Vector2(0.006, 0.014), 0.15, 0.0, 0.2, 0.03)
		"aether":  # it rises out of the Portal's whirl, turning with it
			var a := randf() * TAU
			var out := Vector3(sin(a), 0, cos(a))
			fx.grain(Fx.SPARK, at + out * randf_range(0.1, 0.33), out.cross(Vector3.UP) * 0.5 + Vector3(0, randf_range(0.35, 0.8), 0), ItemView.AETHER * randf_range(0.7, 1.5),
				randf_range(0.6, 1.1), Vector2(0.013, 0.004), 0.2, -0.1, 0.5, 0.03)
		"splash":  # off the paddles of a wheel
			fx.grain(Fx.CHIP, at + Vector3(randf_range(-0.14, 0.14), 0, randf_range(-0.1, 0.1)), Vector3(randf_range(-0.3, 0.3), randf_range(0.5, 1.1), randf_range(-0.1, 0.5)),
				Color(0.45, 0.72, 0.8), 0.5, Vector2(0.022, 0.012), 0.8, 4.0)
