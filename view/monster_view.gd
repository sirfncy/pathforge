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

var _world: SimWorld
var _nodes := {}     # monster id -> Node3D (child 0: model, 1: hp_bg, 2: hp_fg)
var _killed := {}    # monster id -> true, from events; decides whether to play the death animation
var _scenes := {}    # model name -> PackedScene
var _heights := {}   # model name -> the model's height in its own units
var _bar: QuadMesh
const DAMAGE_SHOW_SECONDS := 1.0  ## damage stays yellow this long before it drains away
## Health bars can be hidden (e.g. for the title-screen still).
var show_bars := true


func setup(world: SimWorld) -> void:
	_world = world
	_bar = QuadMesh.new()
	_bar.size = Vector2(0.9, 0.12)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/shaders/hp_bar.gdshader")
	mat.render_priority = 1
	_bar.material = mat


func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var scene: PackedScene = load("res://assets/monsters/%s.gltf" % model)
		_brighten(scene)
		_scenes[model] = scene
	return _scenes[model]


## The Quaternius atlas is dark against our painted terrain; brighten the base color.
## Modifies the shared materials once per model.
func _brighten(scene: PackedScene) -> void:
	var inst := scene.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat != null and not mat.has_meta("brightened"):
				mat.set_meta("brightened", true)
				mat.albedo_color = Color(1.7, 1.7, 1.7)  # >1 brightens the dark atlas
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


func _make_node(wave: int, speed: int) -> Node3D:
	var look: Dictionary = LOOKS[wave % LOOKS.size()]
	var root := Node3D.new()
	var model: Node3D = _scene(look.model).instantiate()
	var h := _model_height(look.model, model)
	model.scale = Vector3.ONE * (look.height / h)
	model.position.y = look.get("fly", 0.0)
	root.add_child(model)
	var top: float = look.height + look.get("fly", 0.0) + 0.2
	var bar := MeshInstance3D.new()
	bar.mesh = _bar
	bar.position.y = top
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bar)
	var ap := _anim_player(model)
	if ap != null and ap.has_animation(look.walk):
		ap.get_animation(look.walk).loop_mode = Animation.LOOP_LINEAR
		ap.play(look.walk)
		# Fast monsters take faster steps; 60 units/tick ≈ normal pace.
		ap.speed_scale = clampf(speed / 60.0, 0.6, 2.0)
	return root


func _anim_player(model: Node) -> AnimationPlayer:
	var list := model.find_children("*", "AnimationPlayer", true, false)
	return list[0] if not list.is_empty() else null


## Called with the events from each tick.
func note_events(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "kill":
			_killed[e.id] = true


## alpha = how far we've progressed toward the next tick (0..1).
func draw(alpha: float) -> void:
	var alive := {}
	for m in _world.monsters:
		alive[m.id] = true
		var node: Node3D = _nodes.get(m.id)
		if node == null:
			node = _make_node(m.wave, m.speed)
			add_child(node)
			_nodes[m.id] = node
		var p := Vector2(m.prev_pos).lerp(Vector2(m.pos), alpha) / SimWorld.UNIT
		node.position = Vector3(p.x, 0.0, p.y)
		var vel := Vector2(m.pos - m.prev_pos)
		if vel.length_squared() > 0.0:
			var model: Node3D = node.get_child(0)
			model.rotation.y = lerp_angle(model.rotation.y, atan2(vel.x, vel.y), 0.3)  # the models face +Z
		var frac := clampf(float(m.hp) / m.max_hp, 0.0, 1.0)
		var bar: MeshInstance3D = node.get_child(1)
		bar.visible = frac < 1.0 and show_bars
		# Damage shows yellow for a second, then the yellow part drains down to the health.
		var now := Time.get_ticks_msec() / 1000.0
		var shown: float = node.get_meta("hp", 1.0)
		var lag: float = node.get_meta("lag", 1.0)
		if frac < shown:
			node.set_meta("hit_time", now)
		if now - float(node.get_meta("hit_time", -10.0)) > DAMAGE_SHOW_SECONDS:
			lag = move_toward(lag, frac, get_process_delta_time() * 1.5)
		lag = maxf(lag, frac)
		node.set_meta("hp", frac)
		node.set_meta("lag", lag)
		bar.set_instance_shader_parameter("hp", frac)
		bar.set_instance_shader_parameter("lag", lag)
	for id in _nodes.keys():
		if alive.has(id):
			continue
		var node: Node3D = _nodes[id]
		_nodes.erase(id)
		if _killed.has(id):
			_killed.erase(id)
			_play_death(node)
		else:
			node.queue_free()  # leaked out through the exit


func _play_death(node: Node3D) -> void:
	node.get_child(1).visible = false
	node.get_child(2).visible = false
	var ap := _anim_player(node.get_child(0))
	if ap != null and ap.has_animation("Death"):
		ap.speed_scale = 1.0
		ap.play("Death")
	var t := get_tree().create_timer(DEATH_SECONDS)
	t.timeout.connect(node.queue_free)
