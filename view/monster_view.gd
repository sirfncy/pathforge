class_name MonsterView
extends Node3D
## Draws the monsters as animated models (Quaternius Ultimate Monsters, CC0) with HP bars.
## Interpolates between the previous and current tick so motion looks smooth even though
## the simulation only runs at 30 Hz. Killed monsters play their death animation before disappearing.

## Appearance per wave: model, height in cells and walk animation. Display only, not simulation.
const LOOKS := [
	{"model": "GreenBlob", "height": 0.75, "walk": "Walk"},             # Crawler
	{"model": "Mushnub", "height": 0.85, "walk": "Walk"},              # Runner
	{"model": "GreenSpikyBlob", "height": 1.0, "walk": "Walk"},        # Shell
	{"model": "Armabee", "height": 1.0, "walk": "Fast_Flying", "fly": 0.4},  # Swarm
	{"model": "Dino", "height": 1.25, "walk": "Walk"},                  # Beast
	{"model": "Orc", "height": 1.2, "walk": "Run"},                   # Hunter
	{"model": "Yeti", "height": 1.55, "walk": "Walk"},                 # Colossus
	{"model": "Ghost", "height": 1.2, "walk": "Fast_Flying", "fly": 0.35},    # Wraith
	{"model": "Demon", "height": 1.75, "walk": "Walk"},                # Titan
	{"model": "Dragon_Evolved", "height": 1.8, "walk": "Fast_Flying", "fly": 0.5},  # Overlord
]
const DEATH_SECONDS := 1.4
const SKIN_SHADER := preload("res://view/shaders/monster.gdshader")

var _world: SimWorld
var _bodies := {}    # monster id -> Body
var _killed := {}    # monster id -> true, from events; decides whether to play the death animation
static var _scenes := {}  # model name -> PackedScene
var _heights := {}   # model name -> the model's height in its own units
var _bar: QuadMesh
const DAMAGE_SHOW_SECONDS := 0.35  ## damage stays yellow this long before it drains away
## Health bars can be hidden (e.g. for the title-screen still).
var show_bars := true


class Body:
	var node: Node3D
	var model: Node3D
	var bar: MeshInstance3D
	var anim: AnimationPlayer
	var stride := 1.0  ## how fast its legs go at normal game speed
	var low := 0.72    ## its size while it passes under a belt bridge
	var size := 1.0
	var ghost := false
	var hp := 1.0
	var lag := 1.0     ## the yellow part of the bar ends here
	var hit := -10.0   ## when it was last hurt


func setup(world: SimWorld) -> void:
	_world = world
	_bar = QuadMesh.new()
	_bar.size = Vector2(2, 2)  # the shader gives it its real size
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/hp_bar.gdshader")
	mat.render_priority = 1
	_bar.material = mat


## The look of a wave's monsters; every boss is the same dragon, towering over the rest.
static func look_of(wave: int, boss: bool) -> Dictionary:
	if not boss:
		return LOOKS[wave % LOOKS.size()]
	var look: Dictionary = LOOKS[9].duplicate()
	look.height = 2.6
	return look


## The icon with the portrait of a wave's monsters (see Thumbnails).
static func portrait_of(wave: int, boss: bool) -> String:
	return "monster_" + look_of(wave, boss).model


static func scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var packed: PackedScene = load("res://assets/monsters/%s.gltf" % model)
		_paint(packed)
		_scenes[model] = packed
	return _scenes[model]


## Gives a model our own skin shader, with the same picture on it. Once per model: the meshes
## are shared.
static func _paint(packed: PackedScene) -> void:
	var inst := packed.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat != null:
				var skin := ShaderMaterial.new()
				skin.shader = SKIN_SHADER
				skin.set_shader_parameter("skin", mat.albedo_texture)
				mesh.surface_set_material(i, skin)
	inst.free()


## The model's height in standing pose (measured once per model).
func _model_height(model: String, inst: Node3D) -> float:
	if not _heights.has(model):
		var top := 0.0
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var b := (mi as MeshInstance3D).get_aabb()
			top = maxf(top, b.position.y + b.size.y)
		_heights[model] = maxf(top, 0.01)
	return _heights[model]


func _make_body(wave: int, speed: int) -> Body:
	var boss: bool = wave < _world.waves.size() and _world.waves[wave].get("boss", false)
	var look := look_of(wave, boss)
	var root := Node3D.new()
	var model: Node3D = scene(look.model).instantiate()
	var h := _model_height(look.model, model)
	model.scale = Vector3.ONE * (look.height / h)
	model.position.y = look.get("fly", 0.0)
	root.add_child(model)
	var body := Body.new()
	body.node = root
	body.model = model
	var top: float = look.height + look.get("fly", 0.0) + 0.15
	# Small enough to pass under a belt bridge without bumping its head (and its health bar).
	body.low = minf(0.72, (BeltShapes.BRIDGE_Y - 0.12) / (top + 0.1))
	body.bar = MeshInstance3D.new()
	body.bar.mesh = _bar
	body.bar.position.y = top
	body.bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	body.bar.extra_cull_margin = 1.0
	# Tough monsters (few but heavy waves) have a steel knob on their health bar, bosses a big
	# bar with a gold one, so the player sees at a glance which ones need a lot of damage.
	var wd: Dictionary = _world.waves[wave] if wave < _world.waves.size() else {}
	body.bar.set_instance_shader_parameter("rank", 2.0 if boss else (1.0 if wd.get("count", 99) <= 10 else 0.0))
	root.add_child(body.bar)
	body.anim = _anim_player(model)
	if body.anim != null and body.anim.has_animation(look.walk):
		body.anim.get_animation(look.walk).loop_mode = Animation.LOOP_LINEAR
		body.anim.play(look.walk)
		# Fast monsters take faster steps; 60 units/tick ≈ normal pace.
		body.stride = clampf(speed / 60.0, 0.6, 2.0)
		body.anim.speed_scale = body.stride * _pace
	return body


func _anim_player(model: Node) -> AnimationPlayer:
	var list := model.find_children("*", "AnimationPlayer", true, false)
	return list[0] if not list.is_empty() else null


## Called with the events from each tick.
func note_events(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "kill":
			_killed[e.id] = true


var _pace := 1.0


## alpha = how far we've progressed toward the next tick (0..1); pace = game speed, 0 when paused.
func draw(alpha: float, pace: float) -> void:
	var delta := get_process_delta_time()
	var now := Time.get_ticks_msec() / 1000.0
	if pace != _pace:
		_pace = pace
		for b: Body in _bodies.values():
			if b.anim != null:
				b.anim.speed_scale = b.stride * pace
	var alive := {}
	for m in _world.monsters:
		alive[m.id] = true
		var b: Body = _bodies.get(m.id)
		if b == null:
			b = _make_body(m.wave, m.speed)
			add_child(b.node)
			_bodies[m.id] = b
		var p := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
		b.node.position = Vector3(p.x, 0.0, p.y)
		# Near a belt bridge they shrink until they fit under it, starting a good way before
		# it so they are small in time, and grow back once they are past it.
		var size := move_toward(b.size, b.low if _near_bridge(p) else 1.0, delta * 4.0)
		if size != b.size:
			b.size = size
			b.node.scale = Vector3.ONE * size
		var vel := Vector2(m.pos - m.prev_pos)
		if vel.length_squared() > 0.0:  # the models face +Z
			b.model.rotation.y = lerp_angle(b.model.rotation.y, atan2(vel.x, vel.y), 1.0 - exp(-14.0 * delta * pace))
		# Stealth: see-through while no Detect tower has it in range.
		var ghost: bool = not m.visible()
		if b.ghost != ghost:
			b.ghost = ghost
			_set_ghost(b.model, 0.65 if ghost else 0.0)
		# Damage shows yellow for a moment, then the yellow part drains down to the health.
		var hp := clampf(float(m.hp) / m.max_hp, 0.0, 1.0)
		b.bar.visible = hp < 1.0 and show_bars
		if hp == b.hp and b.lag == hp:
			continue
		if hp < b.hp:
			b.hit = now
		b.hp = hp
		if now - b.hit > DAMAGE_SHOW_SECONDS:
			b.lag = move_toward(b.lag, hp, delta * 5.0)
		b.lag = maxf(b.lag, hp)
		b.bar.set_instance_shader_parameter("hp", hp)
		b.bar.set_instance_shader_parameter("lag", b.lag)
	for id in _bodies.keys():
		if alive.has(id):
			continue
		var b: Body = _bodies[id]
		_bodies.erase(id)
		if _killed.has(id):
			_killed.erase(id)
			_play_death(b)
		else:
			b.node.queue_free()  # leaked out through the exit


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


func _play_death(b: Body) -> void:
	b.bar.visible = false
	if b.anim != null and b.anim.has_animation("Death"):
		b.anim.speed_scale = 1.0
		b.anim.play("Death")
	var tw := b.node.create_tween()  # lies still for a moment, then sinks into the ground
	tw.tween_interval(DEATH_SECONDS - 0.35)
	tw.tween_property(b.node, "position:y", -0.6, 0.35).set_ease(Tween.EASE_IN)
	tw.tween_callback(b.node.queue_free)


func _set_ghost(n: Node, amount: float) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).transparency = amount
	for c in n.get_children():
		_set_ghost(c, amount)
