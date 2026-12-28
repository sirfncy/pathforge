class_name CombatView
extends Node3D
## Shots in flight, and what happens where things strike, freeze, burn and die. Shots are drawn
## between the simulation's ticks; the rest answers its events. All light, smoke and sparks are
## thrown into Fx.

const DUST := Color(0.66, 0.56, 0.42)
const EARTH := Color(0.2, 0.14, 0.09)
const ROCK := Color(0.42, 0.4, 0.37)
const BONE := Color(0.6, 0.54, 0.43)
const IRON := Color(0.17, 0.17, 0.19)
const BONY := ["skeleton", "flaming_skull"]
const SMOKE := Color(0.17, 0.155, 0.15)
const PALE := Color(1.0, 0.94, 0.82)
const FIRE := Color(1.0, 0.45, 0.1)
const CRYSTAL := Color(0.2, 0.72, 1.0)
const ELECTRIC := Color(0.3, 0.75, 1.0)
const LASER := Color(1.0, 0.16, 0.55)
const LIGHTNING := Color(0.5, 0.32, 1.0)
const FROST := Color(0.5, 0.85, 1.0)
const GOLD := Color(1.0, 0.68, 0.2)
const BLOOD := Color(0.17, 0.005, 0.008)
const EMBER := Color(1.0, 0.52, 0.15)  ## the light in a healer's crook

## The shots of each tower: what flies and how big, how high it arches (tiles, over a distance of
## four), length and width of its trail, how it leaves the weapon and how it lands.
const SHOTS := {
	"arrow": {"model": "arrow", "size": 1.35, "arch": 0.3, "tail": 1.6, "width": 0.065, "muzzle": "bow", "lands": "arrow"},
	"volley": {"model": "arrow", "size": 1.15, "arch": 0.2, "tail": 1.4, "width": 0.06, "muzzle": "bow", "lands": "arrow"},
	"ranger": {"model": "arrow", "size": 1.65, "arch": 0.35, "tail": 2.2, "width": 0.075, "muzzle": "bow", "lands": "arrow"},
	"sniper": {"model": "bolt", "size": 1.3, "arch": 0.0, "tail": 3.4, "width": 0.12, "muzzle": "rifle", "lands": "crystal"},
	"deadeye": {"model": "bolt", "size": 1.7, "arch": 0.0, "tail": 6.0, "width": 0.18, "muzzle": "shock", "lands": "crystal"},
	"bombard": {"model": "bolt", "size": 1.05, "arch": 0.12, "tail": 2.6, "width": 0.1, "muzzle": "star", "lands": "crystal"},
	"splash": {"model": "boulder", "size": 0.19, "arch": 1.3, "tail": 1.2, "width": 0.16, "muzzle": "dust", "lands": "stone"},
	"trebuchet": {"model": "boulder", "size": 0.26, "arch": 1.9, "tail": 1.8, "width": 0.24, "muzzle": "dust", "lands": "stone"},
	"rockfall": {"model": "ball", "size": 1.3, "arch": 0.7, "tail": 1.2, "width": 0.14, "muzzle": "fire", "lands": "fire"},
}
const HIT_HEIGHT := 0.55  ## where shots end whose monster is gone


class Shot:
	var node: MeshInstance3D
	var style: Dictionary
	var light: Color       ## of its trail and its blow
	var glows := false     ## it sheds light: crystal, magic, aether, electric
	var from: Vector3      ## where it leaves the weapon
	var high := HIT_HEIGHT ## how high up it strikes
	var start: Vector2     ## where the simulation has it start
	var at: Vector3
	var way := Vector3.FORWARD
	var trail := 0
	var next_puff := 0.0


## The jet of a Water Cannon while it pours: it follows the monster it carries back.
class Jet:
	var cell: Vector2i      ## the tower's tile
	var target: int         ## a monster's id
	var to := Vector3.ZERO  ## where it strikes now
	var born := 0.0
	var ends := INF         ## when the tower stops pouring
	var ribbon := 0
	var next := 0.0         ## when it throws up more spray
	var next_pool := 0.0
	var kind := "water"


var grid_view: GridView  ## for where shots leave each tower's weapon, and its recoil
var fx: Fx
var tremor := 0.0  ## how much a boss shakes the ground, 0..1 …
var tremor_at := Vector3.ZERO  ## … and where

var _world: SimWorld
var _shots := {}         ## projectile id -> Shot
var _jets: Array[Jet] = []
var _surge := {}         ## monster id -> when the water round its feet foams again
var _pulses: Array = []  ## frost waves under way: [MeshInstance3D, start, life]
static var _meshes := {} ## "arrow0", "boulder2" … -> Mesh


func setup(world: SimWorld, lamps: Lamps) -> void:
	_world = world
	fx = Fx.new(Vector2i(world.grid.width, world.grid.height))
	fx.lamps = lamps
	add_child(fx)


# --- Shots -----------------------------------------------------------------------------------

func draw(alpha: float, pace: float) -> void:
	fx.advance(get_process_delta_time(), pace)
	tremor = move_toward(tremor, 0.0, get_process_delta_time() * pace * 1.1)
	_draw_pulses()
	var flying := {}
	var leaving := {}  # tower -> how many shots it lets go now
	if not _world.projectiles.is_empty():
		var targets := {}
		for m in _world.monsters:
			targets[m.id] = m
		for p in _world.projectiles:
			flying[p.id] = true
			var s: Shot = _shots.get(p.id)
			if s != null:
				_fly(s, p, targets.get(p.target_id), alpha)
			else:
				var n: int = leaving.get(p.source_id, 0)
				leaving[p.source_id] = n + 1
				s = _launch(p, n)
				_shots[p.id] = s
				_fly(s, p, targets.get(p.target_id), alpha)
				if p.spread == 0:  # (the boulders of a volley leave together)
					_muzzle(s, n)
	for id in _shots.keys():
		if not flying.has(id):
			var s: Shot = _shots[id]
			fx.let_go(s.trail)
			s.node.queue_free()
			_shots.erase(id)


func _launch(p: SimProjectile, n: int) -> Shot:
	var tower := _tower(p.source_id)
	var s := Shot.new()
	s.style = SHOTS.get(tower.type if tower != null else "arrow", SHOTS.arrow)
	s.light = PALE * 0.75
	if p.electric:
		s.light = ELECTRIC * 1.8
	elif p.magic == 2:
		s.light = ItemView.AETHER * 1.8
	elif p.magic == 1 or s.style.model == "bolt":
		s.light = CRYSTAL * 1.8
	elif s.style.model == "ball":
		s.light = FIRE * 1.3
	elif s.style.model == "boulder":
		s.light = DUST * 0.9
	s.glows = p.electric or p.magic > 0 or s.style.model == "bolt"
	s.node = MeshInstance3D.new()
	s.node.mesh = _shot_mesh(s.style.model, 1 if p.electric else p.magic)
	add_child(s.node)
	s.start = Vector2(p.prev_pos) / SimWorld.UNIT
	s.from = Vector3(s.start.x, HIT_HEIGHT, s.start.y)  # a ricochet goes on from the monster it hit
	if tower != null and Vector2(tower.cell).distance_to(s.start - Vector2(0.5, 0.5)) < 0.8:
		s.from.y = 1.8
		var muzzle = grid_view.muzzle_point(tower.cell, n) if grid_view != null else null
		if muzzle != null:
			s.from = muzzle
	s.trail = fx.take_trail()
	return s


## Places a shot on its path: from the weapon, in an arch, to the monster it is after.
func _fly(s: Shot, p: SimProjectile, target: SimMonster, alpha: float) -> void:
	var v := Vector2(p.prev_pos).lerp(Vector2(p.pos), alpha) / SimWorld.UNIT
	var goal := Vector2(p.aim(target.pos)) / SimWorld.UNIT if target != null else v
	if target != null:
		s.high = MonsterView.middle_of(target)
	var gone := v.distance_to(s.start)
	var far := gone + v.distance_to(goal)
	var t := gone / maxf(far, 0.001)
	var arch: float = s.style.arch * clampf(far / 4.0, 0.35, 1.5)
	# The simulation shoots from the middle of the tower: the way from there to the weapon's
	# muzzle fades out in flight.
	var ground := v + (Vector2(s.from.x, s.from.z) - s.start) * (1.0 - t)
	s.at = Vector3(ground.x, lerpf(s.from.y, s.high, t) + arch * 4.0 * t * (1.0 - t), ground.y)
	var end := s.from + (s.at - s.from) / t if t > 0.02 else Vector3(goal.x, 0.0, goal.y)
	end.y = s.high
	var ahead := end - s.from + Vector3(0, arch * 4.0 * (1.0 - 2.0 * t), 0)
	if ahead.length_squared() > 0.0001:
		s.way = ahead.normalized()
	var side := s.way.cross(Vector3.UP)
	side = side.normalized() if side.length_squared() > 0.0001 else Vector3.RIGHT
	var basis := Basis(-side, side.cross(s.way), s.way)
	if s.style.model in ["boulder", "ball"]:
		basis = Basis(side, -fx.now * 7.0) * basis  # it tumbles
	s.node.transform = Transform3D(basis.scaled(Vector3.ONE * float(s.style.size)), s.at)
	fx.set_trail(s.trail, s.from, end, maxf(t - s.style.tail / maxf(far, 0.1), 0.0), t, arch, s.style.width, s.light, 0.45)
	if fx.now < s.next_puff:
		return
	if s.style.model == "ball":  # smoke behind a cannonball
		s.next_puff = fx.now + 0.03
		fx.grain(Fx.PUFF, s.at - s.way * 0.1, Vector3(randf_range(-0.2, 0.2), 0.15, randf_range(-0.2, 0.2)), SMOKE * 1.6, 0.55, Vector2(0.08, 0.26), 0.55, -0.2, 2.0, 0.0, 0.5)
	elif s.glows:  # glitter falling off a glowing shot
		s.next_puff = fx.now + 0.035
		fx.grain(Fx.SPARK, s.at - s.way * 0.15, s.way * 1.2 + Vector3(randf_range(-0.5, 0.5), randf_range(-0.2, 0.6), randf_range(-0.5, 0.5)), s.light * 2.0, 0.35, Vector2(0.018, 0.008), 0.2, 3.0, 2.0, 0.02)
		if fx.lamps != null:
			fx.lamps.glint(s.at, s.light * 0.4, 1.5, 0.12)
	elif s.style.model == "boulder":  # grit
		s.next_puff = fx.now + 0.07
		fx.grain(Fx.CHIP, s.at, s.way * 1.5 + Vector3(randf_range(-0.4, 0.4), 0.2, randf_range(-0.4, 0.4)), ROCK, 0.5, Vector2(0.025, 0.015), 1.0, 9.0, 1.0, 0.0, 0.0, 6.0)


## What leaves the weapon together with shot number n of an attack.
func _muzzle(s: Shot, n: int) -> void:
	var side := s.way.cross(Vector3.UP).normalized()
	var up := side.cross(s.way)
	match s.style.muzzle:
		"bow":  # the string snaps forward and stirs the air
			for i in 4:
				var spread := side * randf_range(-0.9, 0.9) + up * randf_range(-0.5, 0.7)
				fx.grain(Fx.SPARK, s.from + spread * 0.05, s.way * randf_range(2.4, 4.2) + spread, s.light * 1.5, randf_range(0.1, 0.17), Vector2(0.014, 0.004), 0.3, 0.0, 3.0, 0.04)
			fx.grain(Fx.PUFF, s.from, s.way * 1.1, DUST, 0.3, Vector2(0.05, 0.2), 0.2, 0.0, 4.0)
		"star":
			if n == 0:
				fx.star(s.from + s.way * 0.3, s.light * 0.5, 0.5)
				fx.flash(s.from + s.way * 0.3, s.light * 0.35, 0.5, 0.12)
			fx.sparks(s.from + s.way * 0.25, s.light * 2.2, 4, 2.6, s.way * 1.6, 0.2, 0.018, 0.25)
		"rifle":
			_crack(s, 0.6, 7)
			_jet(s, 5, 2.4, 0.07, 0.24)
			var brass := -side * randf_range(0.9, 1.3) + Vector3(0, 1.5, 0)  # the empty case
			fx.grain(Fx.CHIP, s.from - s.way * 0.75, brass, Color(0.75, 0.52, 0.2), 0.7, Vector2(0.035, 0.03), 1.0, 9.0, 0.3, 0.0, 0.0, 16.0)
		"shock":  # a ring of air bursts out round the mouth
			_crack(s, 1.05, 14)
			_jet(s, 7, 3.6, 0.09, 0.3)
			for i in 12:
				var out := side.rotated(s.way, TAU * i / 12.0)
				fx.grain(Fx.PUFF, s.from + out * 0.05, out * 2.3 + s.way * 0.7, Color(0.62, 0.66, 0.7), 0.4, Vector2(0.05, 0.2), 0.42, 0.0, 4.5)
				if i % 2 == 0:
					fx.grain(Fx.SPARK, s.from, out * 3.0 + s.way * 1.5, s.light * 2.4, 0.2, Vector2(0.022, 0.008), 0.2, 0.0, 4.0, 0.05)
		"fire":  # powder: a tongue of flame, and smoke that rolls out and hangs in the air
			fx.star(s.from + s.way * 0.12, FIRE * 1.2, 0.7, 0.1)
			fx.flash(s.from + s.way * 0.1, FIRE, 0.85, 0.15)
			fx.sparks(s.from, FIRE * 4.0, 10, 4.2, s.way * 2.0, 0.2, 0.02, 0.32)
			for i in 4:
				fx.grain(Fx.PUFF, s.from + s.way * 0.08 * i, s.way * (1.2 + i * 0.9), SMOKE * 2.4, 0.4 + 0.1 * i, Vector2(0.09, 0.26), 0.75, -0.2, 3.4, 0.0, 1.0)
			for i in 8:
				var out := side.rotated(s.way, TAU * (i + randf()) / 8.0)
				fx.grain(Fx.PUFF, s.from, s.way * randf_range(0.7, 2.0) + out * randf_range(0.5, 1.2), SMOKE * 2.6, randf_range(0.8, 1.4), Vector2(0.1, 0.42), 0.55, -0.35, 2.8, 0.0, 0.6)
		"dust":  # the arm strikes its bar: dust jumps off the frame
			fx.dust(s.from - up * 0.25 - s.way * 0.1, DUST, 7, 0.2, 0.16, 0.45, 0.0, 0.5)
			fx.chips(s.from - up * 0.2, Color(0.4, 0.3, 0.2), 4, 1.6, 0.03)
			fx.grain(Fx.PUFF, s.from, s.way * 1.6, DUST, 0.45, Vector2(0.08, 0.3), 0.35, 0.0, 3.0)


## The crack of a rifle: a star of light and sparks ahead of it.
func _crack(s: Shot, size: float, sparks: int) -> void:
	fx.star(s.from - s.way * 0.05, s.light * 0.6, size)
	fx.flash(s.from - s.way * 0.05, s.light * 0.45, size * 0.8, 0.13)
	fx.sparks(s.from, s.light * 2.2, sparks, 3.4, s.way * 2.2, 0.2, 0.018, 0.22)


## Smoke driven out ahead of a barrel.
func _jet(s: Shot, count: int, speed: float, thin: float, wide: float) -> void:
	for i in count:
		var v := s.way * speed * (i + 1.0) / count + Vector3(randf_range(-0.15, 0.15), randf_range(0.0, 0.25), randf_range(-0.15, 0.15))
		fx.grain(Fx.PUFF, s.from, v, Color(0.5, 0.5, 0.5), randf_range(0.45, 0.8), Vector2(thin, wide), 0.4, -0.3, 3.4)


## Where a shot strikes. radius = how far around it hurts, 0 for a single monster.
func _land(s: Shot, at: Vector3, radius: float) -> void:
	var way := s.way if s != null else Vector3.DOWN
	var light: Color = s.light if s != null else PALE * 0.75
	var glows := s != null and s.glows
	match s.style.lands if s != null else ("stone" if radius > 0.0 else "arrow"):
		"arrow":
			fx.grain(Fx.GLOW, at, Vector3.ZERO, light * 3.0, 0.1, Vector2(0.12, 0.34), 0.3)
			fx.sparks(at, light * (2.6 if glows else 1.7), 12 if glows else 6, 2.2, Vector3.UP * 0.6 - way * 1.2, 0.5)
			if glows:
				fx.flash(at, light * 0.4, 0.5, 0.14)
		"crystal":
			var big: bool = s.style.size > 1.5
			fx.star(at, light * 0.8, 1.5 if big else 0.85, 0.14)
			fx.flash(at, light * 0.6, 1.3 if big else 0.75)
			fx.sparks(at, light * 2.4, 22 if big else 12, 3.6 if big else 2.8, Vector3.UP * 0.5 + way * 0.7)
			fx.chips(at, Color(0.45, 0.8, 0.95), 9 if big else 5, 2.6, 0.05)
			if big:
				fx.ring(at, light * 0.8, 1.3, 0.3)
		"stone":
			_crater(at, radius, 1.0)
			if glows:
				fx.flash(at, light * 0.6, radius * 0.9, 0.22)
				fx.ring(at, light, radius * 1.05, 0.4, 0.18)
				fx.sparks(at, light * 2.4, 20, 3.4)
		"fire":
			_explosion(at, radius)
			if glows:
				fx.ring(at, light, radius * 1.1, 0.45, 0.16)
				fx.sparks(at, light * 2.4, 16, 3.6)


## A boulder comes down: earth and stone fly, and the dust rolls out.
func _crater(at: Vector3, radius: float, force: float) -> void:
	var ground := Vector3(at.x, 0.05, at.z)
	fx.grain(Fx.STAIN, ground, Vector3.ZERO, EARTH, 5.0, Vector2(radius * 0.42, radius * 0.5), 0.55)
	fx.grain(Fx.GLOW, at, Vector3.ZERO, PALE * 1.6, 0.1, Vector2(0.3, 0.7), 0.3)
	fx.ring(at, DUST * 1.2, radius, 0.42, 0.3, 0.55)
	fx.dust(ground, DUST, int(9 + radius * 2.0), radius * 0.95, 0.26 + radius * 0.12, 0.85)
	fx.chips(ground, ROCK, int(9 * force + radius * 2.0), 3.4 * force, 0.075)
	fx.chips(ground, EARTH * 1.6, 6, 2.6 * force, 0.05)


## Powder and iron: a ball of fire that turns to smoke, sparks and a scorched spot.
func _explosion(at: Vector3, radius: float) -> void:
	var ground := Vector3(at.x, 0.05, at.z)
	var middle := ground + Vector3(0, 0.3, 0)
	fx.grain(Fx.STAIN, ground, Vector3.ZERO, Color(0.03, 0.025, 0.02), 7.0, Vector2(radius * 0.4, radius * 0.46), 0.7)
	fx.star(middle, FIRE * 1.2, radius * 0.75, 0.13)
	fx.flash(middle, Color(1.0, 0.55, 0.2), radius * 0.75, 0.2)
	fx.ring(at, Color(1.0, 0.62, 0.3) * 1.5, radius, 0.3, 0.2)
	for i in 9:
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / 9.0)
		var v := way * randf_range(0.8, 2.6) * radius * 0.7 + Vector3(0, randf_range(0.6, 2.4), 0)
		fx.grain(Fx.PUFF, middle, v, SMOKE, randf_range(0.6, 1.15), Vector2(0.2, 0.36 + radius * 0.12), 0.8, -0.7, 3.0, 0.0, 1.0)
	fx.sparks(middle, FIRE * 5.0, 22, 5.0, Vector3.UP * 0.7, 0.2, 0.024, 0.55)
	fx.chips(ground, Color(0.12, 0.11, 0.1), 7, 3.6, 0.055)


## What flies: the goods the tower is loaded with. kind: 0 plain, 1 magic, 2 aether ammo.
static func _shot_mesh(model: String, kind: int) -> Mesh:
	match model:
		"boulder":  # as big as a tile: the shot has its size
			return Kit.kept("rubble%d" % kind, func(k: Kit) -> void:
				k.use(Kit.LUMP if kind == 0 else Kit.FLINT).rock(Vector3.ZERO, Vector3.ONE)
				if kind > 0:
					k.at = Transform3D(Basis.from_scale(Vector3.ONE * 6.9))
					ItemView.shards(k, kind))
		"ball":
			return Kit.kept("ball%d" % kind, func(k: Kit) -> void:
				k.use(Kit.IRON if kind == 0 else Kit.FLINT).ball(Vector3.ZERO, Vector3.ONE * 0.13, Vector3.ZERO, 14)
				if kind > 0:
					ItemView.shards(k, kind))
		"bolt":
			return Towers.bolt_mesh(kind)
	return Towers.arrow_mesh(kind)


func _tower(id: int) -> SimTower:
	for t in _world.towers:
		if t.id == id:
			return t
	return null


# --- Events ----------------------------------------------------------------------------------

## Called with the events from each tick.
func play_events(events: Array[Dictionary]) -> void:
	for e in events:
		if not e.has("pos"):
			continue  # e.g. the countdown event, which has no place on the map
		var p: Vector2 = Vector2(e.pos) / SimWorld.UNIT
		var at := Vector3(p.x, 0.35, p.y)
		match e.type:
			"shot":
				if grid_view != null:
					grid_view.tower_fired(Vector2i(int(p.x), int(p.y)))
			"kill":
				at.y = MonsterView.middle_of(e)
				_die(at, e.id, MonsterView.look_of(e)[0])
			"splash":
				_land(_shots.get(e.get("shot", -1)), at, e.radius / float(SimWorld.UNIT))
			"hit":
				var shot: Shot = _shots.get(e.get("shot", -1))
				at.y = shot.high if shot != null else HIT_HEIGHT
				_land(shot, at, 0.0)
				if e.get("electric", false):  # current jumps off the monster
					for i in 3:
						fx.bolt(at, at + Vector3(randf_range(-0.7, 0.7), randf_range(-0.3, 0.5), randf_range(-0.7, 0.7)), ELECTRIC * 2.0, 0.05, 0.2, 0)
				if e.get("crit", false):
					fx.star(at, Color(1.0, 0.3, 0.25), 1.0, 0.16)
					_float_text(at + Vector3(0, 0.6, 0), "CRIT!", Color(1.0, 0.36, 0.3))
			"zap":
				var tower := _tower(int(e.get("id", -1)))
				var pts := _zap_points(e.points)
				if tower != null and tower.type == "tempest":
					_beam(pts)
				else:
					_thunder(pts)
			"tornado":
				var to := Vector2(e.to) / SimWorld.UNIT
				_tornado_run(Vector3(p.x, 0.0, p.y), Vector3(to.x, 0.0, to.y))
			"pulse":
				var reach: float = e.radius / float(SimWorld.UNIT)
				if String(e.get("tower", "slow")) == "tremor":
					_tremor(at, reach)
				else:
					_pulse(at, reach, String(e.get("tower", "slow")) == "frost")
			"jet":
				var j := Jet.new()
				j.cell = Vector2i(int(p.x), int(p.y))
				j.target = e.id
				j.kind = e.get("tower", "water")
				j.born = fx.now
				j.ribbon = fx.take_trail()
				_jets.append(j)
				for m in _world.monsters:
					if m.id == e.id and grid_view != null:
						grid_view.aim_at(j.cell, m)
			"stun":  # dazed: a ring of little stars spins over the monster for a second
				for m in _world.monsters:
					if m.id == e.id:
						at.y = MonsterView.top_of(m)
				_stun_stars(at)
			"frostwave":
				var fto := Vector2(e.to) / SimWorld.UNIT
				_frost_wave(Vector3(p.x, 0.0, p.y), Vector3(fto.x, 0.0, fto.y), e.seconds)
			"sent_back":
				var start := Vector2(e.to) / SimWorld.UNIT
				_send_back(at, Vector3(start.x, 0.35, start.y))
			"meteor":
				_meteor_fall(Vector3(p.x, 0.0, p.y), e.seconds)
			"meteor_hit":
				var mr: float = e.radius / float(SimWorld.UNIT)
				_explosion(at, mr)
				_crater(at, mr * 0.9, 1.4)
			"plague":
				_plague_cloud(Vector3(p.x, 0.0, p.y), e.radius / float(SimWorld.UNIT), e.seconds)
			"mend":
				_mend(at, e.healed)
			"breath":
				_breath(at)
			"roar":
				_roar(at)
				for cell: Vector2i in e.towers:
					_hush(cell, Vector2(cell).distance_to(p - Vector2(0.5, 0.5)))
			"brood":
				_brood(at, e.into)
			"ward":
				_shake(at, 0.5)
				fx.flash(at + Vector3(0, 0.6, 0), EMBER * 0.6, 1.6, 0.5)
				fx.ring(at, EMBER * 0.7, 1.9, 0.6, 0.18, 0.2)
				fx.dust(at, DUST, 9, 0.9, 0.32, 0.45)
			"ward_broken":
				_break_ward(at)
			"belt_broken":  # a monster smashed a ground belt: wood splinters
				fx.chips(at, Color(0.5, 0.29, 0.13), 14, 2.6, 0.07)
				fx.dust(at, DUST, 5, 0.4, 0.22, 0.4)
			"life_gained":  # the Tree of Life has borne a fruit
				_shine(at + Vector3(0, 0.4, 0), Color(1.0, 0.25, 0.28), 1.2)
				_float_text(at + Vector3(0, 2.3, 0), "+1", Color(1.0, 0.45, 0.45), "aim_strongest")
			"equip":
				_shine(at + Vector3(0, 1.6, 0), Charms.COLORS[e.item].srgb_to_linear(), 1.3)
			"leak":
				fx.ring(at, Color(1.0, 0.15, 0.1) * 1.4, 1.4, 0.5)
				if _world.lives >= SimWorld.START_LIVES:  # lives to spare: else each goes with a house (life_lost)
					_float_text(at + Vector3(0, 0.8, 0), "−%d" % e.lives, Color(1.0, 0.4, 0.34), "aim_strongest")
			"tier_up":
				_rise(at, CRYSTAL, 5.0, 0.4)
				_float_text(at + Vector3(0, 2.4, 0), "TIER %d" % e.tier, UiTheme.TEXT)
			"research_done":
				_shine(at + Vector3(0, 1.0, 0), GOLD, 1.4)
				_float_text(at + Vector3(0, 1.9, 0), SimAcademy.NODES[e.node].name.to_upper(), UiTheme.TEXT)
			"level_up":
				_rise(at, GOLD, 2.6, 0.2)
				_float_text(at + Vector3(0, 2.2, 0), "LEVEL %d" % e.level, UiTheme.TEXT)
			"paired":
				for end: Vector2i in [e.pos, e.to]:
					fx.ring(Vector3(end.x, 0, end.y) / SimWorld.UNIT, ItemView.AETHER * 0.8, 1.0, 0.6, 0.2, 0.1)
			"upgraded":
				_rise(at, CRYSTAL, 6.0, 0.55)
				fx.ring(at, GOLD * 1.6, 2.0, 0.55)
				_float_text(at + Vector3(0, 2.8, 0), SimTowerTypes.TYPES[e.to].name.to_upper(), UiTheme.TEXT)


## A soft burst of light and glitter: something good happened here.
func _shine(at: Vector3, color: Color, size: float) -> void:
	fx.flash(at, color, size, 0.35)
	fx.star(at, color * 0.7, size, 0.3)
	fx.sparks(at, color * 3.0, 26, 2.6, Vector3.UP * 0.8, 0.25, 0.024, 0.7)


## Light shoots up out of the ground, a ring runs out and glitter rains down.
func _rise(at: Vector3, color: Color, height: float, width: float) -> void:
	var ground := Vector3(at.x, 0.02, at.z)
	fx.beam(ground, ground + Vector3(0, height, 0), color * 1.6, width, 0.9, 0.3)
	fx.flash(ground + Vector3(0, 0.4, 0), color, 1.4, 0.4)
	fx.ring(at, color * 1.5, 1.4 + height * 0.3, 0.7)
	fx.sparks(ground + Vector3(0, height * 0.4, 0), color * 3.0, 34, 3.2, Vector3.UP, 0.25, 0.024, 0.8)


## Blood and a pool of it on the ground; spirits leave ash instead, and stone, bone and iron break.
func _die(at: Vector3, id: int, kind: String) -> void:
	if kind == "flaming_skull":  # the fire goes out of it, and it is only bone
		fx.flash(at, FIRE * 0.9, 1.0, 0.35)
		fx.sparks(at, FIRE * 4.0, 26, 2.8, Vector3.UP * 1.0, 0.3, 0.026, 0.8)
	if kind in BONY:
		fx.chips(at, BONE, 14, 2.4, 0.06)
		fx.dust(at - Vector3(0, 0.3, 0), DUST, 4, 0.6, 0.22, 0.45)
		return
	if kind == "knight":  # nobody was in it
		fx.chips(at, IRON, 14, 2.6, 0.08)
		fx.sparks(at, FIRE * 3.6, 20, 2.4, Vector3.UP * 1.0)
		fx.flash(at, FIRE * 0.6, 0.9, 0.3)
		return
	if kind == "golem":
		fx.chips(at, ROCK, 16, 2.8, 0.085)
		fx.dust(at - Vector3(0, 0.3, 0), DUST, 7, 0.75, 0.28, 0.5)
		fx.sparks(at, FIRE * 4.0, 16, 2.6, Vector3.UP * 0.8)
		fx.flash(at, FIRE * 0.7, 0.9, 0.3)
		return
	if kind == "wraith" or kind == "jelly":
		for i in 9:
			fx.grain(Fx.PUFF, at + Vector3(randf_range(-0.2, 0.2), randf_range(-0.1, 0.4), randf_range(-0.2, 0.2)), Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 1.1), randf_range(-0.5, 0.5)),
				Color(0.3, 0.27, 0.36), randf_range(0.7, 1.2), Vector2(0.16, 0.45), 0.6, -0.3, 1.5)
		fx.sparks(at, Color(0.6, 0.5, 1.0) * 1.6, 12, 1.6, Vector3.UP * 1.4)
		return
	if kind == "brood" or kind == "toad":  # her sac bursts, or its throat
		fx.flash(at, FIRE * 0.6, 0.95, 0.3)
		fx.sparks(at, FIRE * 3.4, 18, 2.8, Vector3.UP * 0.9, 0.3, 0.026, 0.7)
		fx.chips(at, Color(0.2, 0.09, 0.06), 12, 2.6, 0.075)
	elif kind == "mender":  # and the light goes out
		fx.flash(at + Vector3(0, 0.5, 0), EMBER * 0.7, 0.9, 0.35)
		fx.sparks(at + Vector3(0, 0.5, 0), EMBER * 2.8, 16, 1.8, Vector3.UP * 1.2, 0.25, 0.022, 0.9)
	fx.sparks(at, BLOOD, 20, 3.0, Vector3.UP * 0.7, 1.0, 0.034, 0.55)
	for i in 4:
		fx.grain(Fx.PUFF, at, Vector3(randf_range(-0.8, 0.8), randf_range(0.1, 0.8), randf_range(-0.8, 0.8)), BLOOD, 0.4, Vector2(0.14, 0.34), 0.55, 1.0, 3.0)
	_splat(Vector3(at.x, 0.02, at.z), id)


## A house of the village has been struck, and a life is gone.
func life_lost(at: Vector3) -> void:
	_shake(at, 0.45)
	_float_text(at, "−1", Color(1.0, 0.4, 0.34), "aim_strongest")


## Something heavy: the ground shakes (see CameraRig.tremble).
func _shake(at: Vector3, strength: float) -> void:
	if strength >= tremor:
		tremor = strength
		tremor_at = at


## Before it roars: air and embers are drawn in to its chest.
func _breath(at: Vector3) -> void:
	var chest := at + Vector3(0, 0.75, 0)
	for i in 30:
		fx.later = i * 0.034
		var out := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(1.2, 2.1) + Vector3(0, randf_range(-0.6, 0.9), 0)
		var life := randf_range(0.38, 0.55)
		if i % 3 == 0:
			fx.grain(Fx.PUFF, chest + out, -out / life * 0.85, DUST, life, Vector2(0.3, 0.1), 0.3)
		else:
			fx.grain(Fx.SPARK, chest + out, -out / life * 0.9, EMBER * 1.2, life, Vector2(0.03, 0.014), 0.6, 0.0, 0.0, 0.06)
	fx.later = 0.0


## The roar: dust runs out over the ground as far as it is heard.
func _roar(at: Vector3) -> void:
	var reach := SimTraits.ROAR_RANGE / float(SimWorld.UNIT)
	_shake(at, 1.0)
	fx.flash(at + Vector3(0, 0.9, 0), EMBER * 0.55, 1.5, 0.35)
	for k in 4:
		fx.later = k * 0.11
		fx.ring(at, DUST * (1.15 - k * 0.12), reach * (1.0 - k * 0.09), 0.7, 0.24, 0.5)
		fx.dust(at - Vector3(0, 0.25, 0), DUST, 9, reach * (0.62 - k * 0.1), 0.42, 0.42)
	for i in 18:
		var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.2, 0.95) * reach
		fx.later = way.length() / reach * 0.35
		fx.chips(Vector3(at.x, 0.05, at.z) + way, ROCK if i % 3 > 0 else EARTH * 1.6, 1, 2.0, 0.07)
	fx.later = 0.0


## A tower that a roar has silenced: dust is shaken off it, and then hangs round its weapon.
func _hush(cell: Vector2i, far: float) -> void:
	var top := Vector3(cell.x + 0.5, 1.9, cell.y + 0.5)
	var muzzle: Variant = grid_view.muzzle_point(cell) if grid_view != null else null
	if muzzle != null:
		top.y = muzzle.y
	fx.later = far * SimWorld.UNIT / SimTraits.ROAR_RANGE * 0.4
	fx.dust(top - Vector3(0, 0.35, 0), DUST, 6, 0.24, 0.22, 0.5)
	fx.chips(top - Vector3(0, 0.5, 0), ROCK, 4, 1.4, 0.05)
	var seconds := SimTraits.ROAR_TICKS / float(SimWorld.TICK_RATE)
	var turn := randf() * TAU
	for i in int(seconds * 5.0):
		fx.later += 0.2 * randf_range(0.8, 1.1)
		var way := Vector3.RIGHT.rotated(Vector3.UP, turn + i * 1.9)
		fx.grain(Fx.PUFF, top + way * 0.34, way.cross(Vector3.UP) * 0.5 + Vector3(0, 0.12, 0), SMOKE * 1.5, 1.0, Vector2(0.12, 0.26), 0.5, 0.0, 0.6)
	fx.later = 0.0


## The young break out of the ground round their mother.
func _brood(at: Vector3, into: Array) -> void:
	_shake(at, 0.45)
	fx.flash(at + Vector3(0, 0.5, 0), FIRE * 0.45, 1.5, 0.4)
	fx.ring(at, EMBER * 0.8, 1.7, 0.5, 0.2, 0.2)
	for m in _world.monsters:
		if m.id in into:
			var spot := Vector3(m.pos.x / float(SimWorld.UNIT), 0.05, m.pos.y / float(SimWorld.UNIT))
			fx.dust(spot, DUST, 4, 0.3, 0.26, 0.5)
			fx.chips(spot, EARTH * 1.5, 4, 2.4, 0.07)
			fx.sparks(spot, FIRE * 3.0, 6, 2.0, Vector3.UP * 1.3, 0.3, 0.022, 0.7)


## The shell bursts: dark glass flies, and the fire behind it goes out.
func _break_ward(at: Vector3) -> void:
	var middle := at + Vector3(0, 0.7, 0)
	_shake(at, 0.6)
	fx.star(middle + Vector3(0, 0.9, 0), EMBER * 0.9, 1.9, 0.16)
	fx.flash(middle + Vector3(0, 0.6, 0), EMBER * 0.7, 2.0, 0.3)
	fx.ring(at, EMBER * 0.9, 2.1, 0.45, 0.16, 0.2)
	for i in 34:
		var way := Fx.any_way()
		way.y = absf(way.y)
		fx.grain(Fx.CHIP, middle + way * Vector3(1.0, 0.7, 1.0), way * randf_range(1.6, 3.8) + Vector3(0, 1.0, 0), Color(0.1, 0.085, 0.08) * randf_range(0.7, 1.8), randf_range(0.6, 1.0),
			Vector2(0.13, 0.05) * randf_range(0.6, 1.3), 1.0, 9.0, 0.5, 0.0, 0.0, randf_range(-9.0, 9.0))
	fx.sparks(middle, EMBER * 3.0, 26, 3.6, Vector3.UP * 0.7, 0.3, 0.026, 0.7)


## A healer lifts its crook: embers stream from it to those round it, and rise in them. (What glows
## in their hides flares up too: see MonsterView.)
func _mend(at: Vector3, healed: Array) -> void:
	var to: Array[Vector3] = []
	for m in _world.monsters:
		if m.id in healed:
			to.append(Vector3(m.pos.x / float(SimWorld.UNIT), MonsterView.middle_of(m), m.pos.y / float(SimWorld.UNIT)))
	_embers(at + Vector3(0, 0.95, 0), to)


func _embers(lamp: Vector3, to: Array[Vector3]) -> void:
	fx.flash(lamp, EMBER * 0.7, 0.9, 0.6)
	for p in to:
		for i in 10:
			fx.later = i * 0.03
			var from := lamp + Fx.any_way() * 0.06
			var life := randf_range(0.4, 0.5)
			var way := (p + Fx.any_way() * 0.14 - from) / life + Vector3(0, 2.0 * life, 0)
			fx.grain(Fx.SPARK, from, way, EMBER * randf_range(1.0, 1.6), life, Vector2(0.05, 0.03), 0.9, 4.0, 0.0, 0.03)
		fx.later = 0.42
		for i in 8:
			var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + randf()) / 8.0) * randf_range(0.22, 0.42)
			fx.grain(Fx.SPARK, p + out - Vector3(0, 0.3, 0), Vector3(0, randf_range(0.7, 1.2), 0), EMBER * 1.3, randf_range(0.6, 0.95), Vector2(0.036, 0.012), 0.85, -0.3, 0.5, 0.04)
	fx.later = 0.0


# --- Water Cannon -------------------------------------------------------------------------------

const WATER := Color(0.2, 0.43, 0.55)
const FOAM := Color(0.6, 0.72, 0.77)
const STEAM := Color(0.62, 0.66, 0.68)
const REACHES := 0.13  ## seconds the jet takes to get there, and to run out in the end


## After the towers have turned (GridView.draw), or the jets would trail behind their nozzles.
func draw_jets(alpha: float) -> void:
	if _jets.is_empty() and _surge.is_empty():
		return
	var monsters := {}
	for m in _world.monsters:
		monsters[m.id] = m
		if m.wash > 0:
			_foam_round(m, alpha)
		else:
			_surge.erase(m.id)
	for id in _surge.keys():
		if not monsters.has(id):
			_surge.erase(id)
	for j: Jet in _jets.duplicate():
		var from = grid_view.muzzle_point(j.cell, 0) if grid_view != null else null
		var age := fx.now - j.born
		var m: SimMonster = monsters.get(j.target)
		if m != null and j.ends == INF:
			var at := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
			j.to = Vector3(at.x, MonsterView.middle_of(m) * 0.8, at.y)
			if from != null:  # it breaks against the near side of the monster
				var near := Vector3(from.x - j.to.x, 0, from.z - j.to.z)
				j.to += near.normalized() * minf(0.2, near.length())
		if j.ends == INF and (from == null or (age > (0.3 if j.kind == "water" else 0.75) and (m == null or m.wash == 0 or j.kind != "water")) or age > TowerRig.POURS):
			j.ends = fx.now
		var tail := clampf((fx.now - j.ends) / REACHES, 0.0, 1.0)
		if from == null or tail >= 1.0:
			fx.end_jet(j.ribbon)
			_jets.erase(j)
			continue
		var head := clampf(age / REACHES, 0.0, 1.0)
		var far: float = from.distance_to(j.to)
		fx.set_jet(j.ribbon, from, j.to, tail, head, 0.13 * far, 0.1 * clampf(far / 1.8, 0.5, 1.0) * (1.25 if j.kind == "tide" else 1.0), STEAM if j.kind == "steam" else WATER)
		if head >= 1.0 and tail == 0.0 and fx.now >= j.next:
			_spray(j, (j.to - from).normalized())


## Where the jet strikes it bursts into foam and drops, and soaks the ground.
func _spray(j: Jet, way: Vector3) -> void:
	j.next = fx.now + 0.028
	var flat := Vector3(way.x, 0, way.z).normalized()
	fx.grain(Fx.PUFF, j.to + Fx.any_way() * 0.08, flat * randf_range(0.2, 0.9) + Fx.any_way() * 0.5 + Vector3(0, 0.5, 0), FOAM, randf_range(0.25, 0.45),
		Vector2(0.06, randf_range(0.18, 0.3)), 0.34, 1.6, 2.0, 0.0, 0.0, randf() * TAU)
	if j.kind == "steam":  # it hisses up in clouds
		fx.grain(Fx.PUFF, j.to + Fx.any_way() * 0.12, flat * 0.3 + Fx.any_way() * 0.3 + Vector3(0, 0.9, 0), STEAM, randf_range(0.6, 1.0), Vector2(0.12, randf_range(0.4, 0.6)), 0.4, -0.3, 1.2, 0.0, 0.0, randf() * TAU)
		return
	for i in 4:  # a crown of drops
		var out := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.5, 1.5) - flat * 0.6
		fx.grain(Fx.SPARK, j.to, out + Vector3(0, randf_range(1.2, 2.4), 0), FOAM, randf_range(0.35, 0.6), Vector2(0.024, 0.012), 0.8, 8.0, 0.4, 0.03)
	if randf() < 0.3:
		fx.ring(Vector3(j.to.x, 0, j.to.z) + Fx.any_way() * 0.15, FOAM * 0.55, 0.62, 0.42, 0.3, 0.2)
	if fx.now >= j.next_pool:
		j.next_pool = fx.now + 0.2
		_puddle(j.to, 0.5)


func _puddle(at: Vector3, size: float) -> void:
	fx.grain(Fx.STAIN, Vector3(at.x, 0.05, at.z), Vector3.ZERO, Color(0.05, 0.065, 0.07), 4.5, Vector2(size * 0.7, size), 0.42)


## The water that takes a monster with it.
func _foam_round(m: SimMonster, alpha: float) -> void:
	if fx.now < _surge.get(m.id, 0.0):
		return
	if not _surge.has(m.id):
		_puddle(Vector3(m.pos.x, 0, m.pos.y) / SimWorld.UNIT, 0.45)
	_surge[m.id] = fx.now + 0.05
	var at := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
	var back := Vector2(m.pos - m.prev_pos).normalized()
	var foot := Vector3(at.x + back.x * 0.12, 0.08, at.y + back.y * 0.12)
	fx.grain(Fx.PUFF, foot + Vector3(randf_range(-0.16, 0.16), 0, randf_range(-0.16, 0.16)), Vector3(back.x * 2.6, randf_range(0.2, 0.7), back.y * 2.6) + Fx.any_way() * 0.35,
		FOAM * 0.95, randf_range(0.35, 0.6), Vector2(0.09, randf_range(0.2, 0.3)), 0.55, 1.0, 2.4, 0.0, 0.0, randf() * TAU)
	fx.grain(Fx.SPARK, foot, Vector3(back.x * 2.4, randf_range(0.8, 1.8), back.y * 2.4) + Fx.any_way() * 0.8, FOAM, 0.45, Vector2(0.017, 0.009), 0.7, 8.0, 0.4, 0.035)


# --- Portal -------------------------------------------------------------------------------------

## A monster is drawn down into the Portal, and the rift gives it up again.
func _send_back(at: Vector3, to: Vector3) -> void:
	for end: Vector3 in [at, to]:
		var ground := Vector3(end.x, 0.05, end.z)
		fx.flash(ground + Vector3(0, 0.3, 0), ItemView.AETHER * 0.45, 0.8, 0.2)
		fx.ring(end, ItemView.AETHER * 0.9, 0.95, 0.5, 0.2, 0.1)
		fx.sparks(ground + Vector3(0, 0.3, 0), ItemView.AETHER * 2.4, 14, 2.0, Vector3.UP * 1.4, 0.3, 0.02, 0.7)
	for i in 16:  # everything round it is pulled in
		var way := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 16.0 + randf() * 0.3)
		var side := way.cross(Vector3.UP)
		fx.grain(Fx.SPARK, Vector3(at.x, randf_range(0.1, 0.9), at.z) + way * randf_range(0.5, 0.8), side * 2.4 - way * 1.8 - Vector3(0, 0.7, 0), ItemView.AETHER * 2.0, 0.34, Vector2(0.024, 0.008), 0.25, 0.0, 0.3, 0.07)


# --- Slow, Frost and Tremor -------------------------------------------------------------------

var _pulse_mesh: PlaneMesh


## A wave of frost runs out over the ground to the edge of the tower's reach, leaving rime
## behind it that melts away.
func _pulse(at: Vector3, reach: float, deep: bool) -> void:
	if _pulse_mesh == null:
		_pulse_mesh = PlaneMesh.new()
		_pulse_mesh.size = Vector2(2, 2)
		var m := ShaderMaterial.new()
		m.shader = preload("res://view/shaders/frost_pulse.gdshader")
		m.set_shader_parameter("noise", MeshBake.soft_noise())
		_pulse_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _pulse_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, 0.07, at.z)
	mi.scale = Vector3(reach, 1, reach)
	mi.set_instance_shader_parameter("deep", 1.0 if deep else 0.0)
	mi.set_instance_shader_parameter("own", randf())
	add_child(mi)
	_pulses.append([mi, fx.now, 1.0 if deep else 0.85])
	fx.flash(at + Vector3(0, 1.3, 0), FROST * 0.55, 0.7, 0.2)
	fx.dust(at - Vector3(0, 0.2, 0), Color(0.75, 0.9, 1.0) * 0.9, 9 if deep else 6, reach * 0.72, 0.3, 0.28)
	for i in 14 if deep else 8:  # crystals of ice, glinting as they fall
		var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
		fx.grain(Fx.STAR, at + way * randf_range(0.3, 0.9) * reach + Vector3(0, randf_range(0.0, 0.5), 0), Vector3(0, 0.3, 0), Color(0.75, 0.93, 1.0) * 1.6, randf_range(0.35, 0.8), Vector2(0.16, 0.07), 0.2)


func _draw_pulses() -> void:
	for i in range(_pulses.size() - 1, -1, -1):
		var p: Array = _pulses[i]
		var age: float = (fx.now - p[1]) / p[2]
		if age >= 1.0:
			p[0].queue_free()
			_pulses.remove_at(i)
		else:
			p[0].set_instance_shader_parameter("progress", age)


## The ground heaves: rolling rings of earth and dust, and stones that hop.
func _tremor(at: Vector3, reach: float) -> void:
	for k in 3:
		fx.later = k * 0.13
		fx.ring(at, (DUST if k > 0 else CRYSTAL) * 1.1, reach * (1.0 - k * 0.14), 0.75, 0.34, 0.6)
		fx.dust(at - Vector3(0, 0.25, 0), DUST, 7, reach * (0.75 - k * 0.2), 0.34, 0.45)
	fx.later = 0.0
	fx.flash(at, CRYSTAL * 0.6, 1.2, 0.3)
	for i in 14:  # the farther out, the later it hops
		var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * randf_range(0.25, 0.9) * reach
		fx.later = way.length() / maxf(reach, 0.1) * 0.35
		fx.chips(Vector3(at.x, 0.05, at.z) + way, ROCK, 1, 2.0, 0.08)
	fx.later = 0.0


## Stars circling over a stunned monster's head while it stands still (one second).
func _stun_stars(at: Vector3) -> void:
	var ring := Node3D.new()
	ring.position = at
	add_child(ring)
	if not _meshes.has("star"):
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 6
		sm.rings = 3
		sm.material = ItemView.glow(Color(1.0, 0.85, 0.3), 2.0)
		_meshes["star"] = sm
	for i in 4:
		var star := MeshInstance3D.new()
		star.mesh = _meshes["star"]
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		star.position = Vector3(cos(i * TAU / 4.0), 0, sin(i * TAU / 4.0)) * 0.24
		ring.add_child(star)
	fx.star(at - Vector3(0, 0.2, 0), GOLD, 0.7, 0.18)
	_float_text(at + Vector3(0, 0.3, 0), "STUN!", Color(1.0, 0.88, 0.5))
	var tw := create_tween().set_parallel()
	tw.tween_property(ring, "rotation:y", TAU * 2.0, 1.0)
	tw.tween_property(ring, "scale", Vector3.ZERO, 0.2).set_delay(0.85)
	tw.chain().tween_callback(ring.queue_free)


# --- Storm, Laser and Thunder -----------------------------------------------------------------

## The chain's points in the world: from the weapon on top of the tower, then each monster.
func _zap_points(points: Array) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in points.size():
		var q := Vector2(points[i]) / SimWorld.UNIT
		var high := 2.6 if i == 0 else HIT_HEIGHT
		if i > 0:
			for m in _world.monsters:
				if (m.pos - Vector2i(points[i])).length_squared() < 90000:  # within 0.3 tiles
					high = MonsterView.middle_of(m)
					break
		out.append(Vector3(q.x, high, q.y))
	if grid_view != null and not out.is_empty():
		var top = grid_view.muzzle_point(Vector2i(int(out[0].x), int(out[0].z)))
		if top != null:
			out[0] = top
	return out


## Thunder Spire: lightning that jumps from monster to monster, one after the other.
func _thunder(pts: Array[Vector3]) -> void:
	if pts.size() < 2:
		return
	fx.star(pts[0], LIGHTNING, 0.9, 0.16)
	fx.flash(pts[0], LIGHTNING, 0.9, 0.2)
	for i in pts.size() - 1:
		var b := pts[i + 1]
		fx.later = i * 0.07
		fx.bolt(pts[i], b, LIGHTNING * 2.6, 0.2 if i == 0 else 0.15, 0.42, 4 if i == 0 else 2)
		fx.star(b, LIGHTNING, 0.8, 0.16)
		fx.flash(b, LIGHTNING, 0.85, 0.24)
		fx.sparks(b, Color(0.8, 0.7, 1.0) * 3.0, 9, 3.4, Vector3.UP * 0.6)
		fx.grain(Fx.STAIN, Vector3(b.x, 0.05, b.z), Vector3.ZERO, Color(0.05, 0.035, 0.06), 3.0, Vector2(0.28, 0.32), 0.55)
	fx.later = 0.0


## Laser: a beam that burns from monster to monster.
func _beam(pts: Array[Vector3]) -> void:
	if pts.size() < 2:
		return
	fx.star(pts[0], LASER, 0.8, 0.3)
	fx.flash(pts[0], LASER, 0.8, 0.3)
	for i in pts.size() - 1:
		var b := pts[i + 1]
		fx.later = i * 0.03
		fx.beam(pts[i], b, LASER * 2.2, 0.21 if i == 0 else 0.13, 0.42, 0.55)
		fx.star(b, LASER, 0.75, 0.26)
		fx.flash(b, LASER, 0.75, 0.3)
		fx.sparks(b, LASER * 3.2, 10, 3.2, (pts[i] - b).normalized() + Vector3.UP * 0.4)
	fx.later = 0.0


## The Storm Tower's tornado: it spins up at the tower's foot and runs over the ground in a
## straight line to the target, weaving a little from side to side, then blows itself out.
func _tornado_run(from: Vector3, to: Vector3) -> void:
	if not _meshes.has("tornado"):
		_meshes["tornado"] = _funnel()
	var tor := MeshInstance3D.new()
	tor.mesh = _meshes["tornado"]
	tor.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tor.set_instance_shader_parameter("own", randf() * 9.0)
	tor.position = from
	tor.scale = Vector3(0.2, 0.05, 0.2)
	add_child(tor)
	var side := (to - from).cross(Vector3.UP).normalized()
	var run := clampf(from.distance_to(to) / 9.0, 0.25, 0.9)  # about nine tiles a second
	var wobble := randf() * TAU
	var next := [0.0]
	create_tween().tween_property(tor, "scale", Vector3.ONE * 1.35, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var mv := create_tween()
	mv.tween_method(func(t: float) -> void:
		tor.position = from.lerp(to, t) + side * sin(t * TAU * 1.5 + wobble) * 0.22 * sin(t * PI)
		if fx.now >= next[0]:  # dust, leaves and now and then lightning along its track
			next[0] = fx.now + 0.03
			_whirl(tor.position),
		0.0, 1.0, run)
	mv.tween_callback(func() -> void:
		fx.dust(to, DUST, 9, 0.8, 0.3, 0.5)
		fx.ring(to, Color(0.8, 0.78, 0.95), 1.0, 0.35, 0.3, 0.4))
	mv.tween_property(tor, "scale", Vector3(1.9, 0.02, 1.9), 0.28).set_ease(Tween.EASE_IN)
	mv.tween_callback(tor.queue_free)


func _whirl(at: Vector3) -> void:
	var way := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	var round_it := way.cross(Vector3.UP)
	fx.grain(Fx.PUFF, at + way * 0.15 + Vector3(0, 0.08, 0), (way + round_it) * 0.9, DUST, 0.65, Vector2(0.15, 0.45), 0.6, -0.3, 2.5)
	fx.grain(Fx.CHIP, at + way * 0.3 + Vector3(0, randf_range(0.2, 0.9), 0), round_it * 3.0 + Vector3(0, 1.2, 0), Color(0.22, 0.33, 0.1) if randf() < 0.6 else ROCK, 0.45, Vector2(0.045, 0.03), 1.0, 3.0, 1.0, 0.0, 0.0, 12.0)
	if randf() < 0.22:
		fx.bolt(at + way * 0.2 + Vector3(0, 1.2, 0), at + way * 0.15 + Vector3(0, 0.05, 0), LIGHTNING * 2.2, 0.06, 0.12, 0)


## A funnel, narrow at the ground and wide at the top. The shader makes it whirl.
static func _funnel() -> ArrayMesh:
	const TURN := 20
	const UP := 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for shell: float in [0.62, 1.0]:  # an inner and an outer one
		var first := int(shell == 1.0) * (TURN + 1) * (UP + 1)
		for y in UP + 1:
			for x in TURN + 1:
				var h := y / float(UP)
				var a := TAU * x / TURN
				var r := (0.06 + 0.4 * pow(h, 1.35)) * shell
				st.set_uv(Vector2(x / float(TURN), h))
				st.set_uv2(Vector2(int(shell == 1.0), 0))
				st.set_normal(Vector3(cos(a), 0, sin(a)))
				st.add_vertex(Vector3(cos(a) * r, h * 1.25, sin(a) * r))
				if x < TURN and y < UP:
					var i := first + y * (TURN + 1) + x
					for k in [i, i + 1, i + TURN + 1, i + 1, i + TURN + 2, i + TURN + 1]:
						st.add_index(k)
	var m := ShaderMaterial.new()
	m.shader = preload("res://view/shaders/tornado.gdshader")
	m.set_shader_parameter("noise", MeshBake.soft_noise())
	st.set_material(m)
	return st.commit()


# --- Spell items ------------------------------------------------------------------------------

## Frost Wave: a low wall of ice shards rolls out from the tower over the ground, in a cloud of
## snow.
func _frost_wave(from: Vector3, to: Vector3, seconds: float) -> void:
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var wall := Node3D.new()
	wall.look_at_from_position(from, from + dir, Vector3.UP)
	if not _meshes.has("shard"):
		_meshes["shard"] = Kit.kept("frost_shard", func(k: Kit) -> void: k.use(Kit.ICE).crystal(Vector3(0, -0.2, 0), Vector3(0, 0.5, 0), 0.07))
	for k in 11:  # shards across the front, taller in the middle
		var x := (k - 5) / 5.0
		var shard := MeshInstance3D.new()
		shard.mesh = _meshes["shard"]
		shard.position = Vector3(x * 1.0, 0.1, absf(x) * 0.3)
		shard.rotation = Vector3(-0.4, k * 0.7, -x * 0.35)
		shard.scale = Vector3(2.0, 1.3 * (1.0 - absf(x) * 0.5) * randf_range(0.8, 1.1), 2.0)
		wall.add_child(shard)
	wall.scale = Vector3.ONE * 0.2
	add_child(wall)
	fx.flash(from + Vector3(0, 0.5, 0), FROST, 1.4, 0.25)
	create_tween().tween_property(wall, "scale", Vector3.ONE, 0.15)
	var mv := create_tween()
	mv.tween_method(func(t: float) -> void:
		wall.position = from.lerp(to, t)
		for i in 2:
			var spot := wall.position + side * randf_range(-1.0, 1.0) + Vector3(0, 0.12, 0)
			fx.grain(Fx.PUFF, spot, dir * 1.4 + Vector3(0, 0.6, 0), Color(0.66, 0.84, 0.98), 0.6, Vector2(0.16, 0.45), 0.42, 0.3, 2.0)
		if randf() < 0.5:
			fx.chips(wall.position + side * randf_range(-0.9, 0.9), Color(0.5, 0.82, 0.95), 1, 2.6, 0.06),
		0.0, 1.0, seconds)
	mv.tween_property(wall, "scale", Vector3(1.2, 0.01, 1.2), 0.2).set_ease(Tween.EASE_IN)
	mv.tween_callback(wall.queue_free)


## Meteor Core: a burning rock streaks down out of the sky onto the spot.
func _meteor_fall(at: Vector3, seconds: float) -> void:
	var rock := MeshInstance3D.new()
	rock.mesh = Kit.kept("meteor", func(k: Kit) -> void: k.rock(Vector3.ZERO, Vector3.ONE, Vector3.ZERO, 4))
	rock.material_override = ItemView.glow(Color(0.5, 0.12, 0.03), 1.2)
	rock.scale = Vector3.ONE * 0.34
	var start := at + Vector3(-3.0, 12.0, -2.0)
	rock.position = start
	add_child(rock)
	fx.grain(Fx.RING, at, Vector3.ZERO, FIRE * 1.6, seconds * 1.6, Vector2(1.7, 0.2), 0.4, 0.0, 0.0, 0.16)  # where it will land
	var trail := fx.take_trail()
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		var fall := t * t
		rock.position = start.lerp(at, fall)
		rock.rotation = Vector3(t * 9.0, t * 5.0, 0)
		fx.set_trail(trail, start, at, maxf(fall - 0.35, 0.0), fall, 0.0, 0.34, FIRE * 2.4, 0.3)
		fx.grain(Fx.PUFF, rock.position, Vector3(randf_range(-0.4, 0.4), 0.8, randf_range(-0.4, 0.4)), SMOKE, 0.6, Vector2(0.24, 0.5), 0.7, 0.0, 1.0, 0.0, 1.0),
		0.0, 1.0, seconds)
	tw.tween_callback(func() -> void:
		fx.let_go(trail)
		rock.queue_free())


## Plague Flask: a green cloud of poison boils on the road for a while.
func _plague_cloud(at: Vector3, radius: float, seconds: float) -> void:
	fx.flash(at + Vector3(0, 0.3, 0), Color(0.4, 1.0, 0.12), radius, 0.3)
	fx.grain(Fx.STAIN, at, Vector3.ZERO, Color(0.1, 0.2, 0.03), seconds, Vector2(radius * 0.4, radius * 0.9), 0.5)
	var next := [0.0]
	create_tween().tween_method(func(_t: float) -> void:
		if fx.now < next[0]:
			return
		next[0] = fx.now + 0.05
		var spot := at + Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU) * sqrt(randf()) * radius * 0.85
		fx.grain(Fx.PUFF, spot + Vector3(0, 0.12, 0), Vector3(randf_range(-0.2, 0.2), 0.35, randf_range(-0.2, 0.2)), Color(0.22, 0.42, 0.04), 1.3, Vector2(0.26, 0.75), 0.62, 0.1, 0.8)
		if randf() < 0.5:  # bubbles popping
			fx.sparks(spot + Vector3(0, 0.15, 0), Color(0.55, 1.0, 0.2) * 1.8, 3, 1.2, Vector3.UP, 0.3, 0.02, 0.35),
		0.0, 1.0, maxf(seconds - 1.0, 0.1))


# --- Marks and words --------------------------------------------------------------------------

const SPLAT_SECONDS := 12.0
var _splat_mesh: QuadMesh


## A pool of blood on the ground that slowly fades away.
func _splat(at: Vector3, seed_id: int) -> void:
	if _splat_mesh == null:
		_splat_mesh = QuadMesh.new()
		_splat_mesh.size = Vector2(0.75, 0.75)
		var m := ShaderMaterial.new()
		m.shader = preload("res://view/shaders/blood_splat.gdshader")
		m.set_shader_parameter("noise", MeshBake.soft_noise())
		_splat_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _splat_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var size := 0.7 + (seed_id % 7) * 0.08
	mi.transform = Transform3D(Basis(Vector3.UP, seed_id * 1.7) * Basis(Vector3.RIGHT, -PI / 2.0) * Basis.from_scale(Vector3.ONE * size), at)
	mi.set_instance_shader_parameter("seed", float(seed_id % 97))
	add_child(mi)
	var tw := create_tween()
	tw.tween_interval(SPLAT_SECONDS * 0.6)
	tw.tween_property(mi, "transparency", 1.0, SPLAT_SECONDS * 0.4)
	tw.tween_callback(mi.queue_free)


## Text that pops up, rises and fades out, e.g. when a monster leaks through.
func _float_text(at: Vector3, text: String, color: Color, glyph := "") -> void:
	var l := Label3D.new()
	l.text = text
	l.font = UiTheme.title_font()
	l.font_size = 72
	l.outline_size = 16
	l.outline_modulate = Color(0, 0, 0, 0.75)
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.008
	l.position = at
	l.scale = Vector3.ONE * 0.4
	add_child(l)
	var tw := create_tween().set_parallel()
	tw.tween_property(l, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", at.y + 1.0, 1.4).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "modulate:a", 0.0, 0.5).set_delay(0.9)
	tw.tween_property(l, "outline_modulate:a", 0.0, 0.5).set_delay(0.9)
	if glyph != "":  # a symbol after the text; together they are in the middle
		const SIDE := 0.44
		var s := Sprite3D.new()
		s.texture = GlyphIcon.SHEET
		s.region_enabled = true
		s.region_rect = GlyphIcon.spot_of(glyph)
		s.pixel_size = SIDE / GlyphIcon.CELL
		s.billboard = l.billboard
		s.no_depth_test = true
		s.modulate = color
		var wide := l.font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.font_size).x * l.pixel_size + 0.06
		s.offset.x = wide / 2.0 / s.pixel_size
		l.offset.x = -SIDE / 2.0 / l.pixel_size
		l.add_child(s)
		tw.tween_property(s, "modulate:a", 0.0, 0.5).set_delay(0.9)
	tw.chain().tween_callback(l.queue_free)


## Dev (--fx-test=…): one effect at a spot, to look at it.
func show_off(kind: String, at: Vector3) -> void:
	var pts: Array[Vector3] = [at + Vector3(0, 2.6, 0), at + Vector3(2.5, 0.55, 1.0), at + Vector3(3.5, 0.55, 3.0), at + Vector3(1.5, 0.55, 4.0)]
	match kind:
		"storm": _tornado_run(at, at + Vector3(4.0, 0, 2.0))
		"tremor": _tremor(at, 3.0)
		"slow": _pulse(at, 3.0, false)
		"frost": _pulse(at, 4.0, true)
		"tempest": _beam(pts)
		"thunder": _thunder(pts)
		"stone": _crater(at, 1.7, 1.0)
		"fire": _explosion(at, 2.6)
		"kill": _die(at + Vector3(0, 0.35, 0), randi() % 97, "hound")
		"spirit": _die(at + Vector3(0, 0.35, 0), 0, "wraith")
		"rubble": _die(at + Vector3(0, 0.6, 0), 0, "golem")
		"burst": _die(at + Vector3(0, 0.4, 0), randi() % 97, "brood")
		"breath": _breath(at + Vector3(0, 0.35, 0))
		"roar": _roar(at + Vector3(0, 0.35, 0))
		"brood": _brood(at + Vector3(0, 0.35, 0), [])
		"ward": _break_ward(at + Vector3(0, 0.35, 0))
		"mend": _embers(at + Vector3(0, 1.3, 0), [at + Vector3(1.6, 0.6, 1.2), at + Vector3(-1.2, 0.6, 1.8)] as Array[Vector3])
		"level": _rise(at, GOLD, 2.6, 0.2)
		"upgrade": _rise(at, CRYSTAL, 6.0, 0.55)
		"frostwave": _frost_wave(at, at + Vector3(4, 0, 0), 1.0)
		"meteor": _meteor_fall(at, 0.8)
		"plague": _plague_cloud(at, 1.6, 3.0)
