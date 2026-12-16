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
const DAMAGE_SHOW_SECONDS := 0.35  ## damage stays yellow this long before it drains away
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


## Grim palette for the monsters: charcoal, blood red, ember orange, ash grey – one per wave,
## mixed with the model's own shading so eyes and details still read.
const PALETTE := [Color(0.75, 0.06, 0.04), Color(0.95, 0.38, 0.05), Color(0.12, 0.1, 0.1),
	Color(0.58, 0.58, 0.62), Color(0.52, 0.02, 0.09), Color(0.88, 0.2, 0.03), Color(0.24, 0.13, 0.1)]
var _dark_mats := {}  # "wave|material id" -> darkened material, shared by all monsters of a wave


func _darken(model: Node, wave: int) -> void:
	var tone: Color = PALETTE[wave % PALETTE.size()]
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i)
			if not (src is StandardMaterial3D):
				continue
			var key := "%d|%d" % [wave, src.get_instance_id()]
			if not _dark_mats.has(key):
				var mat := (src as StandardMaterial3D).duplicate() as StandardMaterial3D
				var lum: float = (src as StandardMaterial3D).albedo_color.get_luminance()
				# Strong, saturated tone in the shading; the lightest parts (eyes, teeth,
				# claws) stay bright so the monsters keep their character.
				var col: Color = tone * (0.35 + lum * 1.0)
				if lum > 0.8:
					col = col.lerp(Color(0.95, 0.9, 0.82), (lum - 0.8) * 4.0)
				mat.albedo_color = col
				mat.albedo_color.a = (src as StandardMaterial3D).albedo_color.a
				_dark_mats[key] = mat
			m.set_surface_override_material(i, _dark_mats[key])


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
				mat.albedo_color = Color(1.3, 1.3, 1.3)  # >1 brightens the dark atlas (more washes them out)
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
	var boss: bool = wave < _world.waves.size() and _world.waves[wave].get("boss", false)
	if boss:
		look = LOOKS[9].duplicate()
		look.height = 2.6  # bosses tower over the rest
	var root := Node3D.new()
	var model: Node3D = _scene(look.model).instantiate()
	var h := _model_height(look.model, model)
	model.scale = Vector3.ONE * (look.height / h)
	model.position.y = look.get("fly", 0.0)
	root.add_child(model)
	var top: float = look.height + look.get("fly", 0.0) + 0.2
	# Small enough to pass under a belt bridge without bumping its head (and its health bar).
	root.set_meta("under_scale", minf(0.72, (BeltShapes.BRIDGE_Y - 0.12) / (top + 0.1)))
	var bar := MeshInstance3D.new()
	bar.mesh = _bar
	bar.position.y = top
	bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(bar)
	# Tough monsters (few but heavy waves) wear a steel shield badge over their health bar;
	# bosses a gold crown, so the player sees at a glance which ones need a lot of damage.
	var wd: Dictionary = _world.waves[wave] if wave < _world.waves.size() else {}
	if boss or wd.get("count", 99) <= 10:
		var badge := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.16 if boss else 0.12
		bm.bottom_radius = 0.09 if boss else 0.12
		bm.height = 0.05
		bm.radial_segments = 8 if boss else 6
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(1.0, 0.8, 0.25) if boss else Color(0.6, 0.7, 0.85)
		mat.metallic = 0.8
		mat.roughness = 0.3
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		mat.emission_energy_multiplier = 0.8
		bm.material = mat
		badge.mesh = bm
		badge.position = Vector3(0, top + 0.3, 0)
		badge.rotation.x = PI / 2.0 - 0.5  # tilted toward the camera
		badge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(badge)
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
		# Near a belt bridge they shrink until they fit under it, starting a good way before
		# it so they are small in time, and grow back once they are past it.
		var bs := move_toward(float(node.get_meta("bridge_scale", 1.0)),
			float(node.get_meta("under_scale", 0.72)) if _near_bridge(p) else 1.0, get_process_delta_time() * 4.0)
		node.set_meta("bridge_scale", bs)
		node.scale = Vector3.ONE * bs
		var vel := Vector2(m.pos - m.prev_pos)
		if vel.length_squared() > 0.0:
			var model: Node3D = node.get_child(0)
			model.rotation.y = lerp_angle(model.rotation.y, atan2(vel.x, vel.y), 0.3)  # the models face +Z
		# Stealth: see-through while no Detect tower has it in range.
		var ghost := not m.visible()
		if bool(node.get_meta("ghost", false)) != ghost:
			node.set_meta("ghost", ghost)
			_set_ghost(node.get_child(0), 0.65 if ghost else 0.0)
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
			lag = move_toward(lag, frac, get_process_delta_time() * 5.0)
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


## Is a bridge within about a tile and a half of this point (tile centre to point)?
func _near_bridge(p: Vector2) -> bool:
	var c := Vector2i(floori(p.x), floori(p.y))
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var t := c + Vector2i(dx, dy)
			if _world.bridges.has(t) and (Vector2(t) + Vector2(0.5, 0.5)).distance_to(p) < 1.6:
				return true
	return false


func _play_death(node: Node3D) -> void:
	node.get_child(1).visible = false
	var ap := _anim_player(node.get_child(0))
	if ap != null and ap.has_animation("Death"):
		ap.speed_scale = 1.0
		ap.play("Death")
	var t := get_tree().create_timer(DEATH_SECONDS)
	t.timeout.connect(node.queue_free)


func _set_ghost(n: Node, amount: float) -> void:
	if n is GeometryInstance3D:
		(n as GeometryInstance3D).transparency = amount
	for c in n.get_children():
		_set_ghost(c, amount)
