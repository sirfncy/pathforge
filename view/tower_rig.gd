class_name TowerRig
extends RefCounted
## Moves the weapon on top of a tower (built in Towers): it loads while the tower reloads, stands
## ready when it is loaded, and kicks when it fires. Where every part is follows from how far the
## loading has come and how long ago the last shot was, so a pause or a faster game just works.

## Weapons that turn toward their target; the rest strike all round them.
const TURNS := ["arrow", "volley", "ranger", "splash", "trebuchet", "rockfall", "sniper", "deadeye", "bombard", "tempest", "water", "steam", "tide"]
## Weapons that never stand quite still.
const ALIVE := ["slow", "frost", "storm", "tempest", "thunder", "aura"]

const ARM_DOWN := -1.42    ## the catapult's arm, cocked ...
const ARM_THROWS := -0.3   ## ... when it lets the stone go ...
const ARM_UP := 0.12       ## ... and against its bar
const LONG_DOWN := -2.2    ## the same for the trebuchet
const LONG_THROWS := -0.14
const BARREL_UP := -0.13   ## the cannon looks up a little
const NOZZLE_UP := -0.16   ## and so does the Water Cannon
const POURS := 0.95        ## seconds that its jet lasts

const COLD := Color(0.35, 0.75, 1.0)
const HOT := Color(1.0, 0.45, 0.12)
const PINK := Color(1.0, 0.22, 0.6)
const VIOLET := Color(0.55, 0.36, 1.0)
const WET := Color(0.5, 0.72, 0.8)

var type: String
var weapon: Node3D
var fired := -99.0      ## when it last fired, in seconds of game time
var second := false     ## Volley: the right-hand bow was the last to fire
var empty := false      ## out of ammo: shown in grey

var _parts := {}        ## name -> Node3D
var _rest := {}         ## name -> where that part belongs
var _height: float
var _from := 0.0        ## the arm's angle when the shot went off
var _still := false     ## loaded, and nothing moves
var _next := 0.0        ## when the next glitter or smoke is due


func _init(tower_type: String, w: Node3D) -> void:
	type = tower_type
	weapon = w
	_height = w.position.y
	for n: Node3D in w.find_children("*", "Node3D", true, false):
		if n.has_meta("moves"):
			_parts[String(n.name)] = n
			_rest[String(n.name)] = n.get_meta("rest", n.position)


func turns() -> bool:
	return type in TURNS


## The tower fires now.
func fire(clock: float, right_hand: bool) -> void:
	fired = clock
	second = right_hand
	_still = false
	if _parts.has("arm"):
		_from = _parts.arm.rotation.x


## f: how far the loading has come, 0..1. since: seconds since the last shot. left: seconds until it
## can fire again. ready: it has a target, so a shot is coming. alone: Volley's right-hand bow is
## still loaded, its left one just fired.
func pose(f: float, since: float, left: float, ready: bool, clock := 0.0, alone := false) -> void:
	var calm := f >= 1.0 and since > 2.0 and not type in ALIVE
	if calm and _still:
		return
	_still = calm
	match type:
		"arrow": _shoot_bow(f, since, clock, 0.05, 6)
		"ranger": _shoot_bow(f, since, clock, 0.075, 9)
		"bombard":
			_shoot_bow(f, since, clock, 0.08, 7)
			var full := smoothstep(0.35, 1.0, f)
			_parts.crystal.scale = Vector3.ONE * (0.8 + 0.25 * full + 0.3 * exp(-since * 9.0))
		"volley": _pair(f, since, clock, alone)
		"splash": _catapult(f, since, left, ready, clock)
		"trebuchet": _trebuchet(f, since, left, ready)
		"rockfall": _cannon(f, since, ready, clock)
		"water", "steam", "tide": _nozzle(f, since, ready, clock)
		"sniper": _rifle(f, since, clock, 0.09, 0.3)
		"deadeye": _rifle(f, since, clock, 0.24, 0.16)
		"slow", "frost": _ice(f, since, clock)
		"tremor": _hammer(f, since, left, ready)
		"storm": _claws(f, since, clock)
		"tempest": _laser(f, since, clock)
		"thunder": _orb(f, since, clock)
		"aura":
			_parts.ring.rotation = Vector3(0.16 * sin(clock * 0.7), clock * 0.5, 0.16 * cos(clock * 0.7))
			_parts.crystal.rotation.y = -clock * 0.8
			_parts.crystal.position.y = _rest.crystal.y + 0.025 * sin(clock * 1.7)


## Where shot number n of an attack leaves the weapon.
func muzzle(n := 0) -> Vector3:
	match type:
		"volley": return _parts["l_arrow" if not second else "r_arrow"].global_position
		"bombard": return _parts[["arrow", "arrow_l", "arrow_r"][n % 3]].global_position
		"splash": return weapon.global_transform * (_rest.arm + Basis(Vector3.RIGHT, ARM_THROWS) * Vector3(0, 0.51, 0.11))
		"trebuchet": return weapon.global_transform * (_rest.arm + Basis(Vector3.RIGHT, LONG_THROWS) * Vector3(0, 1.05, 0))
		"rockfall": return _parts.barrel.global_transform * Vector3(0, 0, 0.58)
		"water", "steam", "tide": return _parts.barrel.global_transform * Vector3(0, 0, 0.7)
		"sniper": return _parts.gun.global_transform * Vector3(0, 0.03, 0.9)
		"deadeye": return _parts.gun.global_transform * Vector3(0, 0.03, 1.34)
		"tempest": return _parts.barrel.global_transform * Vector3(0, 0, 0.56)
		"thunder": return _parts.orb.global_position
		"tremor": return weapon.global_position
	if _parts.has("arrow"):
		return _parts.arrow.global_position
	return _parts.crystal.global_position if _parts.has("crystal") else weapon.global_position


# --- Parts of the motion -----------------------------------------------------------------------

## Fast there, slowly back: 0 before the shot, 1 just after it.
static func _blow(since: float, back: float) -> float:
	return minf(since / 0.03, 1.0) * exp(-since * back)


## Hauled in jerks, like a winch with a pawl.
static func _ratchet(t: float, clicks: int) -> float:
	if t <= 0.0 or t >= 1.0:
		return clampf(t, 0.0, 1.0)
	var c := t * clicks
	return (floorf(c) + smoothstep(0.0, 0.7, fposmod(c, 1.0))) / clicks


func _kick(since: float, far: float, back := 7.0, tilt := 1.6) -> void:
	var k := _blow(since, back) * cos(since * 9.0) * far
	var ahead := Vector3(sin(weapon.rotation.y), 0, cos(weapon.rotation.y))
	weapon.position = Vector3(0, _height, 0) - ahead * k
	weapon.rotation.x = -k * tilt


## Lays a string (one long, along +Z) from a to b.
static func _span(n: Node3D, a: Vector3, b: Vector3) -> void:
	var long := maxf(a.distance_to(b), 0.001)
	var z := (b - a) / long
	var x := Vector3.UP.cross(z).normalized() if absf(z.y) < 0.99 else Vector3.RIGHT
	n.transform = Transform3D(Basis(x, z.cross(x), z * long), a)


## draw 0..1: how far back the string is; laid 0..1: how far the arrow is on its way into place.
func _draw(b: Dictionary, draw: float, laid: float, since: float, shiver: float) -> void:
	var hum := exp(-since * 13.0) * sin(since * 85.0) * 0.05 * (1.0 - draw) + shiver
	var root: Vector3 = b.root
	var end: Vector3 = b.tip
	var nock := Vector3(b.x, root.y, lerpf(b.rest, b.drawn, draw) + hum)
	var flex: float = b.flex * draw - hum * 3.0
	for side: float in [-1.0, 1.0]:
		var way: String = "l" if side < 0.0 else "r"
		(_parts[b.tag + "limb_" + way] as Node3D).rotation.y = side * flex
		var tip := Vector3(b.x + side * root.x, root.y, root.z) + Basis(Vector3.UP, side * flex) * Vector3(side * end.x, end.y, end.z)
		_span(_parts[b.tag + "string_" + way], tip, nock)
	for a: String in b.arrows:
		var n: Node3D = _parts[a]
		n.visible = laid > 0.02
		if n.visible:
			var lift := 1.0 - laid
			n.position = Vector3(b.x, _rest[a].y + 0.2 * lift, nock.z - 0.12 * lift) + n.basis.z.normalized() * float(b.ahead)


func _shoot_bow(f: float, since: float, clock: float, kick: float, clicks: int) -> void:
	_kick(since, kick)
	var draw := _ratchet(smoothstep(0.2, 0.84, f), clicks)
	var shiver := sin(clock * 70.0) * 0.0035 if f > 0.86 and f < 1.0 else 0.0
	_draw(weapon.get_meta("bows")[0], draw, smoothstep(0.24, 0.42, f), since, shiver)
	_parts.winch.rotation.x = draw * 9.0 + 3.0 * exp(-since * 5.0)


## Two bows that take turns: the left one is loaded first.
func _pair(f: float, since: float, clock: float, alone: bool) -> void:
	_kick(since, 0.045, 9.0)
	var bows: Array = weapon.get_meta("bows")
	var draws := [0.0, 1.0] if alone else [smoothstep(0.04, 0.55, f), smoothstep(0.38, 0.92, f)]
	var laid := [0.0, 1.0] if alone else [smoothstep(0.1, 0.3, f), smoothstep(0.45, 0.65, f)]
	for i in 2:
		var mine := since if (i == 1) == second else since + 0.17
		_draw(bows[i], draws[i], laid[i], mine, sin(clock * 80.0) * 0.003 if f > 0.8 and f < 1.0 else 0.0)
		_parts["l_lever" if i == 0 else "r_lever"].rotation.x = 1.15 * sin(clampf(draws[i], 0.0, 1.0) * PI) - 0.25


func _catapult(f: float, since: float, left: float, ready: bool, clock: float) -> void:
	var arm: Node3D = _parts.arm
	var down := _ratchet(smoothstep(0.2, 0.64, f), 9)
	var angle := lerpf(ARM_UP - 0.4 * exp(-since * 6.0) * absf(sin(since * 15.0)), ARM_DOWN, down)
	if since < 0.05 and f < 0.2:
		angle = lerpf(_from, ARM_UP, since / 0.05)
	var goes := clampf(1.0 - left / 0.1, 0.0, 1.0) if ready else 0.0
	if f > 0.7:
		angle = lerpf(angle, ARM_THROWS, goes * goes)
		if goes == 0.0 and f > 0.85 and f < 1.0:
			angle += sin(clock * 55.0) * 0.006
	arm.rotation.x = angle
	_kick(maxf(since - 0.04, 0.0), -0.05, 6.0, -1.8)
	_parts.winch.rotation.x = down * 14.0
	var stone: Node3D = _parts.load
	var laid := smoothstep(0.66, 0.78, f)
	stone.visible = laid > 0.0
	stone.position = _rest.load + Vector3(0, 0, 0.3 * (1.0 - laid) + 0.05 * absf(sin(clampf((f - 0.78) / 0.06, 0.0, 1.0) * PI)))
	stone.scale = Vector3.ONE * lerpf(0.4, 1.0, laid)
	var rope: Node3D = _parts.rope
	rope.visible = down > 0.0 and goes == 0.0
	if rope.visible:
		_span(rope, _rest.winch, arm.transform * Vector3(0, 0.33, -0.03))


func _trebuchet(f: float, since: float, left: float, ready: bool) -> void:
	var arm: Node3D = _parts.arm
	var down := _ratchet(smoothstep(0.3, 0.8, f), 14)
	var angle := lerpf(0.85 * exp(-since * 1.4) * sin(since * 5.6 - 0.17), LONG_DOWN, down)
	var goes := clampf(1.0 - left / 0.26, 0.0, 1.0) if ready and f > 0.85 else 0.0
	angle = lerpf(angle, LONG_THROWS, pow(goes, 2.2))
	if since < 0.12 and f < 0.2:
		angle = lerpf(_from, angle, since / 0.12)
	arm.rotation.x = angle
	_parts.box.rotation.x = -angle + 0.5 * exp(-since * 2.2) * sin(since * 8.0)
	var sling: Node3D = _parts.sling
	sling.rotation.x = lerpf(-angle, PI, pow(goes, 1.4)) if goes > 0.0 else lerpf(TAU - angle, PI, exp(-since * 6.0))
	_kick(since, -0.04, 4.0, -1.0)
	_parts.winch.rotation.x = -down * 20.0
	var stone: Node3D = _parts.load
	var laid := smoothstep(0.8, 0.88, f)
	stone.visible = laid > 0.0
	stone.scale = Vector3.ONE * lerpf(0.3, 1.0, laid)


func _cannon(f: float, since: float, ready: bool, clock: float) -> void:
	var blow := _blow(since, 4.6)
	_parts.carriage.position.z = -0.19 * blow
	weapon.position = Vector3(0, _height, 0)
	weapon.rotation.x = -0.1 * _blow(since, 9.0)
	var barrel: Node3D = _parts.barrel
	var swell := smoothstep(0.78, 1.0, f) if ready and since > 0.2 else 0.0  # it squats before it fires
	barrel.rotation.x = BARREL_UP - 0.24 * _blow(since, 7.0) + 0.05 * swell
	var long := 1.0 - 0.07 * swell + 0.1 * exp(-since * 13.0)
	barrel.scale = Vector3(1.0 + 0.06 * swell, 1.0 + 0.06 * swell, long)
	var ember: Node3D = _parts.ember
	var heat := maxf(exp(-since * 3.2), swell * (0.75 + 0.2 * sin(clock * 41.0)))
	ember.visible = heat > 0.04
	ember.scale = Vector3.ONE * maxf(heat, 0.01)
	var fuse: Node3D = _parts.fuse
	var burns := clampf((f - 0.35) / 0.65, 0.0, 1.0)
	fuse.visible = ready and burns > 0.0 and f < 1.0
	if fuse.visible:
		fuse.position = _rest.fuse.lerp(Vector3(0, 0.18, -0.2), burns)
		fuse.scale = Vector3.ONE * (0.8 + 0.4 * sin(clock * 63.0))


## The pressure in the vessel climbs while it loads and is spent while the jet pours.
func _nozzle(f: float, since: float, ready: bool, clock: float) -> void:
	var pours := since < POURS
	var press := 1.0 - smoothstep(0.0, POURS, since) if pours else smoothstep(0.32, 0.96, f)
	var strains := ready and f > 0.72 and f < 1.0 and not pours
	var shiver := sin(clock * 61.0) * (0.007 if pours else (0.005 * smoothstep(0.72, 1.0, f) if strains else 0.0))
	var tank: Node3D = _parts.tank
	var swell := press * (1.0 + (0.1 * sin(clock * 23.0) if strains else 0.0))
	tank.scale = Vector3(1.0 + 0.2 * swell, 1.0 + 0.09 * swell, 1.0 + 0.2 * swell)
	_parts.rod.position.y = _rest.rod.y + 0.19 * press + shiver
	_parts.level.scale.y = maxf(press, 0.02)
	_parts.wheel.rotation.x = 11.0 * (press if not pours else 1.0) + (since * 9.0 if pours else 0.0)
	var barrel: Node3D = _parts.barrel
	barrel.position = _rest.barrel + Vector3(0, shiver, -0.1 * _blow(since, 1.9))
	barrel.rotation.x = NOZZLE_UP - 0.1 * _blow(since, 3.0) + 0.06 * (smoothstep(0.8, 1.0, f) if ready and not pours else 0.0)
	weapon.rotation.x = -0.05 * _blow(since, 2.6)
	var bead: Node3D = _parts.bead  # it presses out of the mouth before it bursts
	var out := smoothstep(0.84, 1.0, f) if ready and not pours else 0.0
	bead.visible = out > 0.02
	bead.scale = Vector3(1, 1, 1) * maxf(out * (1.0 + 0.12 * sin(clock * 37.0)), 0.01)


func _rifle(f: float, since: float, clock: float, kick: float, dip: float) -> void:
	var gun: Node3D = _parts.gun
	var man: Node3D = _parts.man
	var blow := _blow(since, 5.0) * cos(since * 5.0)
	# He lowers the gun to load it, lifts it to his cheek and holds his breath.
	var low := smoothstep(0.1, 0.26, f) * (1.0 - smoothstep(0.42, 0.62, f))
	gun.position = _rest.gun + Vector3(0, -0.05 * low, -kick * blow)
	gun.rotation.x = dip * low - 0.32 * _blow(since, 7.0) + 0.006 * sin(clock * 2.3) * (1.0 - low)
	man.rotation.x = 0.1 * low - kick * 1.5 * blow
	man.position = Vector3(0, 0, -kick * 0.45 * blow)
	var light: Node3D = _parts.charge
	var climbed := smoothstep(0.55, 1.0, f)
	light.visible = climbed > 0.02
	light.scale = Vector3(1, 1, maxf(climbed, 0.01))


func _ice(f: float, since: float, clock: float) -> void:
	var full := smoothstep(0.1, 1.0, f)
	var crystal: Node3D = _parts.crystal
	var burst := exp(-since * 7.0)
	crystal.position.y = _rest.crystal.y + (0.09 * full + 0.02 * sin(clock * 1.9) if type == "frost" else 0.0)
	crystal.rotation.y = clock * (0.35 if type == "frost" else 0.0)
	crystal.scale = Vector3.ONE * (0.9 + 0.13 * full + 0.22 * burst)
	var ring: Node3D = _parts.ring
	# The splinters close in on the crystal, faster and faster, and are flung out again.
	var out := lerpf(1.25, 0.72, full * full) + 0.9 * exp(-since * 4.0)
	ring.scale = Vector3(out, 1.0, out)
	ring.rotation.y = clock * 0.7 + full * full * 3.0
	ring.position.y = _rest.ring.y + 0.03 * sin(clock * 1.5) - 0.12 * burst


func _hammer(f: float, since: float, left: float, ready: bool) -> void:
	var up := _ratchet(smoothstep(0.16, 0.82, f), 8)
	var falls := clampf(1.0 - left / 0.1, 0.0, 1.0) if ready and f > 0.8 else 0.0
	var y := 0.3 * up * (1.0 - falls * falls)
	if up <= 0.0:
		y = 0.06 * exp(-since * 7.0) * absf(sin(since * 17.0))
	var hammer: Node3D = _parts.hammer
	hammer.position.y = _rest.hammer.y + y
	hammer.scale = Vector3(1.0 + 0.07 * exp(-since * 14.0), 1.0 - 0.1 * exp(-since * 14.0), 1.0 + 0.07 * exp(-since * 14.0))
	_span(_parts.chain, _rest.chain, Vector3(0, hammer.position.y + 0.5, 0))


func _claws(f: float, since: float, clock: float) -> void:
	var full := smoothstep(0.1, 1.0, f)
	var open := exp(-since * 4.0)
	for i in 3:
		var a := TAU * i / 3.0 + PI / 3.0
		var claw: Node3D = _parts["claw%d" % i]
		claw.basis = Basis(Vector3(cos(a), 0, -sin(a)), 0.5 * open - 0.12 * full)
	var crystal: Node3D = _parts.crystal
	crystal.rotation.y = clock * 0.9 + full * full * 6.0
	crystal.position.y = _rest.crystal.y + 0.05 * full + 0.02 * sin(clock * 2.1) + 0.1 * open
	crystal.scale = Vector3.ONE * (0.92 + 0.12 * full + 0.2 * open)
	var ring: Node3D = _parts.ring
	var out := lerpf(1.2, 0.8, full) + 0.8 * open
	ring.scale = Vector3(out, 1.0, out)
	ring.rotation.y = -clock * 1.6 - full * full * 9.0


func _laser(f: float, since: float, clock: float) -> void:
	var full := smoothstep(0.1, 1.0, f)
	weapon.position = Vector3(0, _height, 0)
	var barrel: Node3D = _parts.barrel
	barrel.position.z = _rest.barrel.z - 0.09 * _blow(since, 4.0)
	barrel.rotation.x = -0.06 * _blow(since, 5.0)
	_parts.ring1.rotation.z = clock * 1.3 + full * full * 8.0
	_parts.ring2.rotation.z = -clock * 1.7 - full * full * 10.0
	_parts.ring1.position.z = _rest.ring1.z + 0.05 * full
	_parts.ring2.position.z = _rest.ring2.z + 0.07 * full
	var core: Node3D = _parts.core
	core.scale = Vector3.ONE * maxf(1.35 * exp(-since * 3.5), full * (0.75 + 0.1 * sin(clock * 34.0)))


func _orb(f: float, since: float, clock: float) -> void:
	var full := smoothstep(0.1, 1.0, f)
	var orb: Node3D = _parts.orb
	orb.scale = Vector3.ONE * (0.8 + 0.2 * full + 0.35 * exp(-since * 6.0) + 0.025 * sin(clock * 31.0) * full)
	orb.position.y = _rest.orb.y + 0.02 * sin(clock * 1.7)
	var turn := clock * 1.1 + full * full * 5.0
	_parts.ring1.basis = Basis.from_euler(Vector3(0.5 + 0.2 * sin(clock * 0.9), turn, 0.3))
	_parts.ring2.basis = Basis.from_euler(Vector3(-0.6, -turn * 0.8, 0.5 + 0.2 * cos(clock * 0.7)))


# --- Glitter and smoke ---------------------------------------------------------------------------

## What is seen in the air round a weapon that loads or has just fired.
func breathe(fx: Fx, f: float, since: float, ready: bool, clock: float) -> void:
	if clock < _next:
		return
	_next = clock + 0.045
	match type:
		"rockfall":
			if ready and f > 0.35 and f < 1.0:  # the fuse burns
				var at: Vector3 = _parts.fuse.global_position
				fx.grain(Fx.SPARK, at, Fx.any_way() * 0.9 + Vector3(0, 0.7, 0), HOT * 5.0, 0.22, Vector2(0.012, 0.006), 0.2, 4.0, 1.0, 0.03)
			if since > 0.08 and since < 1.1:  # and smoke curls out of the mouth
				_smoke(fx, muzzle(), 0.5)
		"water", "steam", "tide":
			var mouth := muzzle()
			if since < POURS:  # spray round the mouth
				fx.grain(Fx.PUFF, mouth, Fx.any_way() * 0.35 + Vector3(0, 0.2, 0), WET * 1.15, 0.35, Vector2(0.05, 0.17), 0.3, 1.2, 1.5, 0.0, 0.0, randf() * TAU)
				fx.grain(Fx.SPARK, mouth, Fx.any_way() * 0.9 + Vector3(0, 0.5, 0), WET * 1.2, 0.4, Vector2(0.014, 0.008), 0.7, 6.0, 0.5, 0.03)
			elif f > 0.35 and f < 1.0:  # the basin's water is sucked in, round and round
				var a := clock * 9.0 + randf()
				var side := Vector3(sin(a), 0, cos(a))
				fx.grain(Fx.SPARK, weapon.global_position + side * 0.34 + Vector3(0, 0.035, 0), side.cross(Vector3.UP) * -1.3 - side * 0.55, WET * (0.7 + 0.7 * f), 0.32, Vector2(0.018, 0.008), 0.5, 0.0, 0.4, 0.09)
				if f > 0.7 and randf() < 0.35:
					fx.grain(Fx.CHIP, mouth, Vector3(randf_range(-0.1, 0.1), 0, randf_range(-0.1, 0.1)), WET, 0.45, Vector2(0.018, 0.012), 0.8, 7.0)
			elif f >= 1.0 and randf() < 0.03:  # full: it drips
				fx.grain(Fx.CHIP, mouth, Vector3.ZERO, WET, 0.5, Vector2(0.016, 0.012), 0.8, 7.0)
		"sniper", "deadeye":
			if since > 0.05 and since < (0.6 if type == "sniper" else 1.2):
				_smoke(fx, muzzle(), 0.25)
			elif f > 0.5 and f < 1.0:
				_gather(fx, muzzle(), 0.3 if type == "sniper" else 0.5, COLD)
		"bombard":
			if f > 0.45 and f < 1.0:
				_gather(fx, _parts.crystal.global_position + Vector3(0, 0.12, 0), 0.35, COLD)
		"slow", "frost":
			if f > 0.3 and f < 1.0:
				_gather(fx, muzzle() + Vector3(0, 0.3 if type == "slow" else 0.0, 0), 0.75, COLD)
		"tremor":
			if f > 0.3 and f < 0.85 and randf() < 0.4:  # grit falls off the block
				fx.chips(weapon.global_position + Fx.any_way() * 0.2 + Vector3(0, 0.15, 0), Color(0.3, 0.29, 0.28), 1, 0.4, 0.025)
		"storm":
			if f > 0.2 and f < 1.0:  # the wind begins to turn
				var a := clock * 11.0 + randf()
				var out := Vector3(sin(a), 0, cos(a))
				fx.grain(Fx.SPARK, muzzle() + out * 0.42 + Vector3(0, randf_range(-0.35, 0.1), 0), out.cross(Vector3.UP) * -2.2 - out * 1.0 + Vector3(0, 0.6, 0),
					VIOLET.lerp(PINK, randf()) * 1.5, 0.3, Vector2(0.013, 0.005), 0.15, 0.0, 0.5, 0.05)
		"tempest":
			if f > 0.3 and f < 1.0:
				_gather(fx, muzzle(), 0.45, PINK)
		"thunder":
			if f < 1.0 and randf() < 0.1 + 0.5 * f * f:  # current jumps about the ball
				var from := muzzle() + Fx.any_way() * 0.17
				fx.bolt(from, muzzle() + Fx.any_way() * 0.34 - Vector3(0, 0.22, 0), VIOLET * 2.0, 0.035, 0.12, 0)


## A mote of light is drawn in toward a point.
static func _gather(fx: Fx, to: Vector3, far: float, color: Color) -> void:
	var from := Fx.any_way() * far * randf_range(0.7, 1.1)
	var life := 0.32
	fx.grain(Fx.SPARK, to + from, -from / life * 0.92, color * 2.2, life, Vector2(0.006, 0.016), 0.15, 0.0, 0.0, 0.05)


static func _smoke(fx: Fx, at: Vector3, thick: float) -> void:
	fx.grain(Fx.PUFF, at, Vector3(randf_range(-0.12, 0.12), randf_range(0.35, 0.6), randf_range(-0.12, 0.12)), Color(0.3, 0.29, 0.28), randf_range(0.6, 1.0), Vector2(0.05, 0.2), thick, -0.1, 0.6)
