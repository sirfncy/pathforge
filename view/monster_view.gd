class_name MonsterView
extends Node3D
## Draws the monsters (see Beast) with their health bars. Interpolates between the previous and
## the current tick, so motion looks smooth even though the simulation only runs at 30 Hz. Their
## feet follow the ground they really cover. Killed ones fall and burn away to ash; those that get
## through run on into the village and strike a house for every life they cost.

const HEAVY := ["golem", "tusker", "horned", "shellback", "mammoth", "beetle", "ogre", "rhino", "toad", "abomination", "knight"]
const HASTE := 1.5    ## seconds in which one that comes unannounced makes up for its climb
## The look of every wave (see SimWaves): the creature and its size. Display only, not simulation.
const LOOKS := [
	["crawler", 0.95],    # Crawler
	["hound", 0.85],      # Runner
	["shellback", 0.95],  # Shell
	["bat", 1.05],        # Swarm
	["tusker", 1.0],      # Beast
	["stalker", 0.9],     # Hunter
	["golem", 1.05],      # Colossus
	["wraith", 0.95],     # Wraith
	["horned", 1.0],      # Titan
	["drake", 1.6],       # Warlord
	["brood", 0.85],      # Ravager
	["mammoth", 1.0],     # Behemoth
	["jelly", 1.0],       # Phantom
	["beetle", 0.95],     # Juggernaut
	["spider", 0.95],     # Dread
	["zombie", 0.95],     # Zombie
	["ogre", 1.05],       # Brute
	["mantis", 0.95],     # Shade
	["worm", 1.05],       # Ravenous
	["scorpion", 1.45],   # Overlord
	["skeleton", 1.05],   # Marauder
	["toad", 1.15],       # Gorger
	["flaming_skull", 1.05],  # Revenant
	["rhino", 1.1],       # Ironhide
	["harpy", 1.0],       # Banshee
	["cerberus", 1.05],   # Hellhound
	["abomination", 1.05],  # Abomination
	["raptor", 1.05],     # Nightstalker
	["knight", 1.15],     # Doombringer
	["demon", 1.75],      # Archfiend
]
const HEALER := ["mender", 1.05]  ## a healer looks the same in every wave, so that one knows it at once
const YOUNG := ["crawler", 0.7]   ## what comes out of one that splits; its size by its mother's
const BOSSES := ["drake", "scorpion", "demon"]
const BROOD := 0.31               ## the young that a boss calls are like itself: how big, by its size
const DEATH_SECONDS := 1.5
const DAMAGE_SHOW_SECONDS := 0.35  ## damage stays pale this long before it drains away
const BAR_FADES := 1.6  ## seconds after the last hit that a health bar begins to fade
const CROWD := 20       ## waves of more than this have short bars
const MEND_SHOWS := 1.3
const WARD_CLOSES := 0.7  ## seconds

var _world: SimWorld
var _bodies := {}    # monster id -> Body
var _killed := {}    # monster id -> true, from events; decides whether to play the death
var _through := {}   # monster id -> the houses it will strike, for one that got through
var _raids: Array[Raid] = []
var _bar: QuadMesh
var _shell: SphereMesh  ## a boss's ward
## Health bars can be hidden (e.g. for the title-screen still).
var show_bars := true
var fx: Fx
var village: Village
var rifts: Array[Rift] = []  ## one for every gate that has begun to open
var _climbers := {}  # [wave, number] -> Body, still on its way up out of a rift


## A monster that got through and is on its way through the village.
class Raid:
	var body: Body
	var houses: Array[int]  ## where it strikes, one for each blow
	var speed := 2.0        ## tiles a second
	var from := Vector2.ZERO
	var way := 0.0          ## the share of its way to the next house that is behind it
	var rest := 0.0         ## seconds before it moves on


class Body:
	var node: Node3D
	var beast: Beast
	var model: MeshInstance3D
	var bar: MeshInstance3D
	var scale := 1.0
	var walk := 0.0    ## where it is in its stride, in radians
	var at := Vector2.INF
	var going := Vector2.ZERO  ## how far it moved in the last tick
	var aside := 0.0   ## a pack runs in no straight line: how far to its left it keeps, in tiles
	var low := 0.72    ## its size while it passes under a belt bridge
	var heavy := false ## its steps raise dust
	var size := 1.0
	var ghost := false
	var hp := 1.0
	var fresh := 1.0   ## 0 = nothing has hurt it for a while: its bar is faint
	var lag := 1.0     ## the pale part of the bar ends here
	var hit := -10.0   ## when it was last hurt
	var lean := 0.0    ## the angle at which a Water Cannon's jet pushes it over
	var hurt := 0.0    ## it still flinches from a heavy blow, 0..1
	var mended := 0.0  ## seconds left in which the fire in it flares up: a healer has healed it
	var boss := false
	var breath := 0.0  ## before a roar it draws breath: 0..1, the fire in it swells
	var roared := -9.0 ## when it last roared, in seconds of its own time
	var time := 0.0
	var rear := 0.0    ## the angle at which it rears up for that; below 0 it throws itself forward
	var ward: MeshInstance3D  ## its shell, while it has one
	var ward_left := 0
	var ward_age := 0.0
	var ward_struck := 0.0
	var gate := 0      ## which rift it comes out of
	var late := 0.0    ## 1 = still deep in the rift though it should be on its way, 0 = where it should be
	var under := false ## not yet over the brink


func setup(world: SimWorld) -> void:
	_world = world
	_bar = QuadMesh.new()
	_bar.size = Vector2(2, 2)  # the shader gives it its real size
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/hp_bar.gdshader")
	mat.render_priority = 1
	_bar.material = mat
	_shell = SphereMesh.new()
	_shell.radius = 1.0
	_shell.height = 2.0
	_shell.radial_segments = 40
	_shell.rings = 20
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://view/shaders/ward.gdshader")
	glass.set_shader_parameter("noise", MeshBake.soft_noise())
	_shell.material = glass


## The creature of a wave (the thirty begin again when the game goes on).
static func kind_of(wave: int) -> String:
	return LOOKS[wave % LOOKS.size()][0]


## The icon with the portrait of a wave's monsters (see Thumbnails).
static func portrait_of(wave: int) -> String:
	return "monster_" + kind_of(wave)


## The creature and the size of one monster: a SimMonster, or what is said of it in a Dictionary
## (the event of its death).
static func look_of(m: Variant) -> Array:
	if m.healer:
		return HEALER
	var look: Array = LOOKS[m.wave % LOOKS.size()]
	if m.young:
		return [look[0], look[1] * BROOD] if look[0] in BOSSES else [YOUNG[0], look[1] * YOUNG[1]]
	return look


## How high over the ground its middle is: there the shots strike.
static func middle_of(m: Variant) -> float:
	var look := look_of(m)
	var beast := Beast.of(look[0])
	return beast.fly + beast.height * look[1] * 0.5


## … and how high the air over its head.
static func top_of(m: Variant) -> float:
	var look := look_of(m)
	var beast := Beast.of(look[0])
	return beast.fly + beast.height * look[1] + 0.15


## m = as in look_of, number = which one it is: no two walk quite alike.
func _make_body(m: Variant, number: int) -> Body:
	var wave: int = m.wave
	var look := look_of(m)
	var body := Body.new()
	body.beast = Beast.of(look[0])
	body.scale = look[1]
	body.gate = mini(m.gate, rifts.size() - 1)
	body.walk = fmod(number * 2.4, TAU)  # not all in step
	body.heavy = look[0] in HEAVY
	body.node = Node3D.new()
	body.model = body.beast.body()
	body.model.scale = Vector3.ONE * body.scale
	body.model.position.y = body.beast.fly
	body.model.set_instance_shader_parameter("elder", minf(wave / 10 * 0.5, 1.0))
	body.node.add_child(body.model)
	var room := clampf(0.45 - body.beast.mesh.get_aabb().size.x * body.scale * 0.5, 0.0, 0.15)
	body.aside = (0.4 + 0.6 * fposmod(number * 0.618, 1.0)) * (room if number % 2 == 0 else -room)
	if m.young and look[0] in BOSSES:  # they fan out over the road
		body.aside = 0.32 * sin(number * 2.4)
	var top := top_of(m)
	# Small enough to pass under a belt bridge without bumping its head (and its health bar).
	body.low = minf(0.72, (BeltShapes.BRIDGE_Y - 0.12) / (top + 0.1))
	body.bar = MeshInstance3D.new()
	body.bar.mesh = _bar
	body.bar.position.y = top
	body.bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.bar.extra_cull_margin = 1.0
	# Tough monsters (few but heavy waves) have a health bar in a bronze rim, bosses a big one,
	# so the player sees at a glance which ones need a lot of damage.
	var wd: Dictionary = _world.waves[wave] if wave < _world.waves.size() else {}
	body.boss = wd.get("boss", false) and not m.young
	_show_ghost(body, wd.get("traits", []).has("stealth"))
	var many: int = 99 if m.young else wd.get("count", 99)
	body.bar.set_instance_shader_parameter("rank", 2.0 if body.boss else 1.0 if many <= 10 else 0.0 if many <= CROWD else -1.0)
	body.bar.visible = false
	body.node.add_child(body.bar)
	if m.young:  # it wriggles out of its mother
		body.size = 0.3
		body.node.scale = Vector3.ONE * body.size
	add_child(body.node)
	return body


## Those that will set foot on the land in a moment are seen climbing up out of the rifts.
## Returns them: [wave, number] -> ticks before one stands on its first tile.
func _climb_out(alpha: float, dt: float) -> Dictionary:
	var coming := {}
	for i in range(_world.waves_cleared, _world.wave_starts.size()):
		_look_ahead(coming, i, _world.wave_starts[i], alpha)
	var next := _world.next_wave_due()
	if next >= 0 and _world.result == SimWorld.Result.PLAYING:
		_look_ahead(coming, _world.wave_starts.size(), maxi(next, _world.tick), alpha)
	for key: Array in coming:
		var w: Dictionary = _world.waves[key[0]]
		var back: float = coming[key] * w.speed / SimWorld.UNIT
		var b: Body = _climbers.get(key)
		if b == null:
			b = _make_body({"wave": key[0], "healer": SimWaves.is_healer(w, key[1]), "young": false, "gate": _gate_of(key[0], key[1])}, key[1])
			b.late = 1.0 if back < Rift.DEEP - 0.3 else 0.0
			_climbers[key] = b
		var rift := rifts[b.gate]
		_place(b, rift.start - rift.way * back, rift.way, dt)
	return coming


func _gate_of(wave: int, number: int) -> int:
	return mini(SimWaves.gate_of(wave, number), rifts.size() - 1)


func _look_ahead(coming: Dictionary, wave: int, start: int, alpha: float) -> void:
	if wave >= _world.waves.size():
		return
	var w: Dictionary = _world.waves[wave]
	var far: float = Rift.DEEP * SimWorld.UNIT / w.speed  # ticks it takes to climb out
	var boss: bool = w.get("boss", false)
	if boss:
		var seconds := (start + 1 - _world.tick - alpha) / SimWorld.TICK_RATE
		if seconds < Rift.WARNING and seconds > -3.0:
			rifts[0].stir(seconds, true)
	for n in range(maxi(ceili(float(_world.tick - start) / w.interval), 0), w.count):
		var left: float = start + n * w.interval + 1 - _world.tick - alpha
		if left > far:
			break
		coming[[wave, n]] = left
		if not boss:
			rifts[_gate_of(wave, n)].stir(left / SimWorld.TICK_RATE, false)


## Puts a body where it belongs at this moment: on the ground, or on its way up out of its rift.
func _place(b: Body, p: Vector2, way: Vector2, dt: float) -> void:
	var rift := rifts[b.gate]
	if b.late > 0.0:
		b.late = maxf(b.late - dt / HASTE, 0.0)
		p = p.lerp(rift.start - rift.way * Rift.DEEP, b.late * b.late)
	_turn(b, way, dt if b.at != Vector2.INF else 1.0)
	var turn := b.model.rotation.y
	var deep := Vector2.ZERO
	var back := (rift.start - p).dot(rift.way)
	if back > 0.0:
		deep = Rift.climb(back, (b.beast.height + b.beast.fly) * b.scale)
	b.model.rotation.x = -deep.y - b.lean - b.rear
	b.node.position = Vector3(p.x + cos(turn) * b.aside, deep.x, p.y - sin(turn) * b.aside)
	if b.under and deep.x > -0.12:
		rift.break_out(Vector3(p.x + 0.2 * rift.way.x, 0.05, p.y + 0.2 * rift.way.y), b.boss)
	b.under = deep.x <= -0.12
	_stride(b, p.distance_to(b.at) if b.at != Vector2.INF else 0.0, dt, deep.x == 0.0)
	b.at = p


## Called with the events from each tick.
func note_events(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "kill":
			_killed[e.id] = true
		elif e.type == "leak" and village != null:
			_through[e.id] = village.send(e.lives)
		elif e.type == "mend":
			for id: int in e.healed + [e.id]:
				if _bodies.has(id):
					_bodies[id].mended = MEND_SHOWS
		elif e.type == "roar" and _bodies.has(e.id):
			_bodies[e.id].roared = _bodies[e.id].time
		elif e.type == "sent_back" and _bodies.has(e.id):
			_draw_down(_bodies[e.id], Vector2(e.pos) / SimWorld.UNIT)
			_bodies.erase(e.id)  # it climbs up out of the rift again


## alpha = how far we've progressed toward the next tick (0..1); pace = game speed, 0 when paused.
func draw(alpha: float, pace: float) -> void:
	var delta := get_process_delta_time()
	var now := Time.get_ticks_msec() / 1000.0
	var alive := {}
	var coming := _climb_out(alpha, delta * pace)
	for m in _world.monsters:
		alive[m.id] = true
		var b: Body = _bodies.get(m.id)
		var p := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
		if b == null:
			b = _of_climber(m.wave) if not m.sent_back and not m.young else null
			if b == null:
				b = _make_body(m, m.id)
				b.late = 1.0 if p.distance_to(rifts[b.gate].start) < 0.4 and not m.young and not _world.wave_starts.is_empty() else 0.0
			_bodies[m.id] = b
		# Near a belt bridge they shrink until they fit under it, starting a good way before
		# it so they are small in time, and grow back once they are past it.
		var size := move_toward(b.size, b.low if _near_bridge(p) else 1.0, delta * 4.0)
		if size != b.size:
			b.size = size
			b.node.scale = Vector3.ONE * size
		var vel := Vector2(m.pos - m.prev_pos)
		if m.wash > 0:
			vel = -vel  # it still wants to get on, and struggles against the water
		if vel.length_squared() > 0.0:
			b.going = vel
		b.lean = move_toward(b.lean, 0.36 + 0.13 * sin(now * 15.0 + m.id) if m.wash > 0 else 0.0, delta * 3.0)
		if m.boss:
			_show_tricks(b, m, delta * pace)
		_place(b, p, b.going if b.going != Vector2.ZERO else Vector2.RIGHT, delta * pace)
		if b.hurt > 0.0 or b.mended > 0.0 or b.breath > 0.0:
			b.hurt = maxf(b.hurt - delta * 7.0, 0.0)
			b.mended = maxf(b.mended - delta * pace, 0.0)
			var glow := maxf(smoothstep(MEND_SHOWS, MEND_SHOWS - 0.5, b.mended) * smoothstep(0.0, 0.6, b.mended), b.breath)
			b.model.set_instance_shader_parameter("hurt", b.hurt if b.hurt > glow else -glow)
		# Stealth: see-through while no Detect tower has it in range.
		if b.ghost == m.visible():
			_show_ghost(b, not m.visible())
		# Damage shows pale for a moment, then the pale part drains down to the health.
		var hp := clampf(float(m.hp) / m.max_hp, 0.0, 1.0)
		b.bar.visible = hp < 1.0 and show_bars
		var fresh := 1.0 if hp < b.hp else clampf(1.0 - (now - b.hit - BAR_FADES) * 2.0, 0.0, 1.0)
		if fresh != b.fresh:
			b.fresh = fresh
			b.bar.set_instance_shader_parameter("fresh", fresh)
		if hp == b.hp and b.lag == hp:
			continue
		if hp < b.hp:
			b.hit = now
			b.hurt = maxf(b.hurt, clampf((b.hp - hp) * 6.0, 0.0, 1.0))
		b.hp = hp
		if now - b.hit > DAMAGE_SHOW_SECONDS:
			b.lag = move_toward(b.lag, hp, delta * 5.0)
		b.lag = maxf(b.lag, hp)
		b.bar.set_instance_shader_parameter("hp", hp)
		b.bar.set_instance_shader_parameter("lag", b.lag)
	for key: Array in _climbers.keys():
		if not coming.has(key):  # the wave was called off: it sinks back
			var node: Node3D = _climbers[key].node
			node.position.y -= delta * 2.5
			if node.position.y < -3.5:
				node.queue_free()
				_climbers.erase(key)
	for id in _bodies.keys():
		if alive.has(id):
			continue
		var b: Body = _bodies[id]
		_bodies.erase(id)
		if _killed.has(id):
			_killed.erase(id)
			_play_death(b)
		elif not (_through.get(id, []) as Array).is_empty():
			_raid(b, _through[id])
		else:  # there are lives to spare: the village stands
			fx.flash(b.node.position + Vector3(0, 0.35, 0), Color(1.0, 0.1, 0.08), 1.3, 0.3)
			b.node.queue_free()
		_through.erase(id)
	for houses: Array in _through.values():  # one that was never drawn strikes at once
		for house: int in houses:
			village.strike(house)
	_through.clear()
	_run_raids(delta * pace)


## What a boss can do (see SimTraits.TRICKS): it rears up before it roars, and has its shell.
func _show_tricks(b: Body, m: SimMonster, dt: float) -> void:
	b.time += dt
	var since := b.time - b.roared
	var draws := clampf(1.0 - m.roar_in / float(SimTraits.ROAR_BREATH), 0.0, 1.0) if m.traits.has("roar") else 0.0
	b.breath = maxf(smoothstep(0.0, 1.0, draws), move_toward(b.breath, 0.0, dt * 1.6))
	var rear := 0.42 * smoothstep(0.0, 0.8, draws)
	if since < 1.0:
		rear = -0.24 * (1.0 - smoothstep(0.35, 1.0, since))
	b.rear = lerpf(b.rear, rear, 1.0 - exp(-(16.0 if since < 0.4 else 7.0) * dt))
	b.model.position.y = b.beast.fly + maxf(b.rear, 0.0) * 0.7 * b.scale
	if m.ward <= 0:
		if b.ward != null:
			b.ward.queue_free()
			b.ward = null
			b.bar.set_instance_shader_parameter("ward", 0.0)
		return
	if b.ward == null:
		b.ward = MeshInstance3D.new()
		b.ward.mesh = _shell
		b.ward.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tall := b.beast.height * b.scale
		b.ward.position.y = b.beast.fly + tall * 0.44
		b.ward.scale = Vector3(0.78 * b.scale, tall * 0.66, 0.78 * b.scale)
		b.node.add_child(b.ward)
		b.ward_left = 0
		b.ward_age = 0.0
	b.ward_age += dt
	if b.ward_age - dt < WARD_CLOSES:
		b.ward.set_instance_shader_parameter("closed", smoothstep(0.0, 1.0, b.ward_age / WARD_CLOSES))
	if m.ward != b.ward_left:
		b.ward_struck = 1.0 if m.ward < b.ward_left else 0.0
		b.ward_left = m.ward
		b.ward.set_instance_shader_parameter("left", m.ward / float(m.ward_full))
		b.bar.set_instance_shader_parameter("ward", m.ward / float(m.ward_full))
	elif b.ward_struck <= 0.0:
		return
	b.ward.set_instance_shader_parameter("struck", b.ward_struck)
	b.ward_struck = maxf(b.ward_struck - dt * 6.0, 0.0)


static func _show_ghost(b: Body, ghost: bool) -> void:
	b.ghost = ghost
	b.model.transparency = 0.65 if ghost else 0.0


## The first of a wave that is still seen climbing: it has just set foot on the land.
func _of_climber(wave: int) -> Body:
	var first: Array = []
	for key: Array in _climbers:
		if key[0] == wave and (first.is_empty() or key[1] < first[1]):
			first = key
	if first.is_empty():
		return null
	var b: Body = _climbers[first]
	_climbers.erase(first)
	return b


## The creatures face +Z.
func _turn(b: Body, way: Vector2, dt: float) -> void:
	b.model.rotation.y = lerp_angle(b.model.rotation.y, atan2(way.x, way.y), 1.0 - exp(-14.0 * dt))


## Those on foot step as far as they get (in tiles); wings beat as long as time goes on.
func _stride(b: Body, far: float, dt: float, dusty: bool) -> void:
	var stride := dt if b.beast.fly > 0.0 else far / (b.scale * b.size)
	if stride <= 0.0:
		return
	var was := b.walk
	b.walk = fmod(b.walk + stride / b.beast.step * TAU, TAU)
	# A foot of a heavy one comes down, on the left and on the right in turn: dust.
	if b.heavy and dusty and (b.walk < was or (was < PI and b.walk >= PI)):
		var side := 0.2 if b.walk < was else -0.2
		var turn := b.model.rotation.y
		fx.dust(b.node.position + Vector3(cos(turn) * side, 0.06, -sin(turn) * side), CombatView.DUST, 2, 0.09, 0.17, 0.26)
	b.model.set_instance_shader_parameter("walk", b.walk)


## It got through the gate: now it runs amok.
func _raid(b: Body, houses: Array[int]) -> void:
	var r := Raid.new()
	r.body = b
	r.houses = houses
	r.speed = clampf(b.going.length() * SimWorld.TICK_RATE / SimWorld.UNIT * 1.7, 1.5, 3.2)
	r.from = Vector2(b.node.position.x, b.node.position.z)
	b.bar.visible = false
	b.model.transparency = 0.0
	_raids.append(r)


func _run_raids(dt: float) -> void:
	for i in range(_raids.size() - 1, -1, -1):
		var r := _raids[i]
		var b := r.body
		r.rest -= dt
		if dt <= 0.0 or r.rest > 0.0:
			continue
		var at := village.on_way(r.from, r.houses[0], r.way)
		if r.way < 1.0:
			var ahead := village.on_way(r.from, r.houses[0], r.way + 0.02) - at
			r.way += 0.02 * r.speed * dt / ahead.length()
			b.node.position = Vector3(at.x, 0, at.y)
			_turn(b, ahead, dt)
			_stride(b, r.speed * dt, dt, true)
			continue
		var house: int = r.houses.pop_front()
		village.strike(house)
		if r.houses.is_empty():  # it goes up in the fire
			_raids.remove_at(i)
			var into := village.on_way(r.from, house, 1.1)
			var tw := b.node.create_tween().set_parallel()
			tw.tween_property(b.node, "position", Vector3(into.x, 0, into.y), 0.3)
			tw.tween_property(b.model, "transparency", 1.0, 0.3)
			tw.chain().tween_callback(b.node.queue_free)
		else:
			r.rest = 0.5
			if r.houses[0] != house:
				r.from = at
				r.way = 0.0


## Is a bridge within about a tile and a half of this point (tile centre to point)?
func _near_bridge(p: Vector2) -> bool:
	if _world.bridges.is_empty():
		return false
	var c := Vector2i(floori(p.x), floori(p.y))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var t := c + Vector2i(dx, dy)
			if _world.bridges.has(t) and (Vector2(t) + Vector2(0.5, 0.5)).distance_to(p) < 1.6:
				return true
	return false


## The Portal takes it: it spins down into the ground.
func _draw_down(b: Body, at: Vector2) -> void:
	b.bar.visible = false
	var tw := b.node.create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(b.node, "position", Vector3(at.x, -0.35, at.y), 0.36)
	tw.tween_property(b.node, "scale", Vector3(0.06, 0.4, 0.06), 0.36).set_trans(Tween.TRANS_SINE)
	tw.tween_property(b.model, "rotation:y", b.model.rotation.y + 8.0, 0.36)
	tw.chain().tween_callback(b.node.queue_free)


## It falls over and burns away from within.
func _play_death(b: Body) -> void:
	b.bar.visible = false
	b.model.material_override = b.beast.skin(Beast.DYING)
	b.model.transparency = 0.0
	b.model.set_instance_shader_parameter("hurt", 0.0)
	var tw := b.node.create_tween().set_parallel()
	tw.tween_method(func(t: float) -> void: b.model.set_instance_shader_parameter("fall", t), 0.0, 1.0, DEATH_SECONDS)
	if b.beast.fly > 0.0:
		tw.tween_property(b.model, "position:y", 0.0, 0.35).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.chain().tween_callback(b.node.queue_free)
