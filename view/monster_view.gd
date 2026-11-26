class_name MonsterView
extends Node3D
## Ritar monstren som animerade modeller (Quaternius Ultimate Monsters, CC0) med HP-mätare.
## Interpolerar mellan förra och nuvarande tick så att rörelsen ser mjuk ut fast
## simuleringen bara går i 30 Hz. Dödade monster spelar sin dödsanimation innan de försvinner.

## Utseende per våg: modell, höjd i rutor och gånganimation. Bara visning, inte simulering.
const LOOKS := [
	{"model": "GreenBlob", "height": 0.6, "walk": "Walk"},             # Kryp
	{"model": "Mushnub", "height": 0.65, "walk": "Walk"},              # Löpare
	{"model": "GreenSpikyBlob", "height": 0.8, "walk": "Walk"},        # Skal
	{"model": "Armabee", "height": 0.6, "walk": "Fast_Flying", "fly": 0.35},  # Svärm
	{"model": "Dino", "height": 1.0, "walk": "Walk"},                  # Best
	{"model": "Orc", "height": 0.95, "walk": "Run"},                   # Jägare
	{"model": "Yeti", "height": 1.25, "walk": "Walk"},                 # Koloss
	{"model": "Ghost", "height": 0.95, "walk": "Fast_Flying", "fly": 0.3},    # Spöke
	{"model": "Demon", "height": 1.45, "walk": "Walk"},                # Titan
	{"model": "Dragon_Evolved", "height": 1.5, "walk": "Fast_Flying", "fly": 0.4},  # Överherre
]
const DEATH_SECONDS := 1.4

var _world: SimWorld
var _nodes := {}     # monster-id -> Node3D (barn 0: modell, 1: hp_bg, 2: hp_fg)
var _killed := {}    # monster-id -> true, från händelser; avgör dödsanimation eller inte
var _scenes := {}    # modellnamn -> PackedScene
var _heights := {}   # modellnamn -> modellens höjd i egna enheter
var _bar_bg: QuadMesh
var _bar_fg: QuadMesh


func setup(world: SimWorld) -> void:
	_world = world
	_bar_bg = _bar_mesh(Color(0.05, 0.05, 0.05, 0.8), 0)
	_bar_fg = _bar_mesh(Color(0.3, 1.0, 0.4), 1)


func _bar_mesh(color: Color, priority: int) -> QuadMesh:
	var q := QuadMesh.new()
	q.size = Vector2(0.9, 0.12)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.billboard_keep_scale = true
	m.no_depth_test = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = priority
	m.albedo_color = color
	q.material = m
	return q


func _scene(model: String) -> PackedScene:
	if not _scenes.has(model):
		var scene: PackedScene = load("res://assets/monsters/%s.gltf" % model)
		_brighten(scene)
		_scenes[model] = scene
	return _scenes[model]


## Quaternius-atlasen är mörk mot vår målade terräng; ljusa upp grundfärgen.
## Ändrar de delade materialen en gång per modell.
func _brighten(scene: PackedScene) -> void:
	var inst := scene.instantiate()
	for mi in inst.find_children("*", "MeshInstance3D", true, false):
		var mesh := (mi as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var mat := mesh.surface_get_material(i) as StandardMaterial3D
			if mat != null and not mat.has_meta("brightened"):
				mat.set_meta("brightened", true)
				mat.albedo_color = Color(1.7, 1.7, 1.7)  # >1 ljusar upp den mörka atlasen
	inst.free()


## Modellens höjd i stående pose (mäts en gång per modell).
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
	for q in [_bar_bg, _bar_fg]:
		var bar := MeshInstance3D.new()
		bar.mesh = q
		bar.position.y = top
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bar)
	var ap := _anim_player(model)
	if ap != null and ap.has_animation(look.walk):
		ap.get_animation(look.walk).loop_mode = Animation.LOOP_LINEAR
		ap.play(look.walk)
		# Snabba monster tar snabbare steg; 60 enheter/tick ≈ normal takt.
		ap.speed_scale = clampf(speed / 60.0, 0.6, 2.0)
	return root


func _anim_player(model: Node) -> AnimationPlayer:
	var list := model.find_children("*", "AnimationPlayer", true, false)
	return list[0] if not list.is_empty() else null


## Anropas med händelserna från varje tick.
func note_events(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "kill":
			_killed[e.id] = true


## alpha = hur långt vi kommit mot nästa tick (0..1).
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
			model.rotation.y = lerp_angle(model.rotation.y, atan2(vel.x, vel.y), 0.3)  # modellerna tittar mot +Z
		var frac := clampf(float(m.hp) / m.max_hp, 0.0, 1.0)
		var bg: Node3D = node.get_child(1)
		var fg: Node3D = node.get_child(2)
		bg.visible = frac < 1.0
		fg.visible = frac < 1.0
		fg.scale.x = maxf(frac, 0.001)
	for id in _nodes.keys():
		if alive.has(id):
			continue
		var node: Node3D = _nodes[id]
		_nodes.erase(id)
		if _killed.has(id):
			_killed.erase(id)
			_play_death(node)
		else:
			node.queue_free()  # läckte ut genom utgången


func _play_death(node: Node3D) -> void:
	node.get_child(1).visible = false
	node.get_child(2).visible = false
	var ap := _anim_player(node.get_child(0))
	if ap != null and ap.has_animation("Death"):
		ap.speed_scale = 1.0
		ap.play("Death")
	var t := get_tree().create_timer(DEATH_SECONDS)
	t.timeout.connect(node.queue_free)
