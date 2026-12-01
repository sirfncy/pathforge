class_name CombatView
extends Node3D
## Draws projectiles (interpolated) and effects for simulation events.


var _world: SimWorld
var _nodes := {}  # projectile id -> Node3D (arrow or cannonball)
var _shot_mesh: SphereMesh
var _spark_mesh: SphereMesh


var grid_view: GridView  ## for where shots leave each tower's weapon, and its recoil


func setup(world: SimWorld) -> void:
	_world = world
	_shot_mesh = SphereMesh.new()
	_shot_mesh.radius = 0.08
	_shot_mesh.height = 0.16
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.7, 0.3) * 4.0
	_shot_mesh.material = mat

	_spark_mesh = SphereMesh.new()
	_spark_mesh.radius = 0.05
	_spark_mesh.height = 0.1
	_spark_mesh.radial_segments = 6
	_spark_mesh.rings = 3
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.vertex_color_use_as_albedo = true
	_spark_mesh.material = smat


func draw(alpha: float) -> void:
	var alive := {}
	var targets := {}
	for m in _world.monsters:
		targets[m.id] = m
	for p in _world.projectiles:
		alive[p.id] = true
		var node: Node3D = _nodes.get(p.id)
		if node == null:
			# Arrows for the arrow family (cannonballs for the sniper), stone boulders for the splash family (huge for the trebuchet).
			var tt := _tower_type(p.source_id)
			var base: String = SimTowerTypes.TYPES.get(tt, {}).get("base", "arrow")
			if tt == "rockfall":  # the Cannon Tower fires iron cannonballs
				node = Models.make("td/weapon-ammo-cannonball")
				node.scale = Vector3.ONE * 2.0
			elif base == "splash":
				node = Models.make("td/weapon-ammo-boulder")
				Models.naturalize(node, Models.STONE)  # plain grey stone
				node.scale = Vector3.ONE * (2.6 if tt == "trebuchet" else 2.2)
			elif tt == "bombard":  # the cannon fires a heavy iron shell
				node = Models.make("td/weapon-ammo-cannonball")
				node.scale = Vector3.ONE * 2.4
			elif tt in ["sniper", "deadeye"]:  # a rifle bullet
				node = Models.make("td/weapon-ammo-bullet")
				node.scale = Vector3.ONE * (1.6 if tt == "deadeye" else 1.2)
			else:
				node = Models.make("td/weapon-ammo-arrow")
				node.scale = Vector3.ONE * 0.8
			if p.electric:
				_make_magic(node, Color(0.55, 0.9, 1.0), 7.0)
			elif p.magic == 2:
				_make_magic(node, ItemView.AETHER, 6.0)
			elif p.magic == 1:
				_make_magic(node, ItemView.MAGIC, 5.0)
			_add_speed_lines(node, 0.09 if base == "splash" or tt in ["bombard"] else 0.04)
			add_child(node)
			_nodes[p.id] = node
			# It leaves from the weapon on top of the tower and flies in an arc to the target.
			node.set_meta("from", Vector2(p.prev_pos) / SimWorld.UNIT)
			node.set_meta("h0", LAUNCH_HEIGHT.get(base, 1.8))
			var src := _tower_cell(p.source_id)
			if grid_view != null and src.x >= 0:
				var mp = grid_view.muzzle_point(src)
				if mp != null:
					# Start exactly at the muzzle: the offset from the sim's start fades out in flight.
					node.set_meta("off", Vector2(mp.x, mp.z) - Vector2(p.prev_pos) / SimWorld.UNIT)
					node.set_meta("h0", mp.y)
			node.set_meta("arc", 1.3 if base == "splash" else 0.25)
		var v := Vector2(p.prev_pos).lerp(Vector2(p.pos), alpha) / SimWorld.UNIT
		var from: Vector2 = node.get_meta("from")
		var t := 1.0
		var tgt: SimMonster = targets.get(p.target_id)
		if tgt != null:
			var gone := v.distance_to(from)
			var left := v.distance_to(Vector2(p.aim(tgt.pos)) / SimWorld.UNIT)
			t = gone / maxf(gone + left, 0.001)
		var h0: float = node.get_meta("h0")
		var arc: float = node.get_meta("arc")
		var y := lerpf(h0, HIT_HEIGHT, t) + arc * 4.0 * t * (1.0 - t)
		var climb := (h0 - HIT_HEIGHT) * -1.0 + arc * 4.0 * (1.0 - 2.0 * t)  # dy/dt, for the pitch
		var off: Vector2 = node.get_meta("off", Vector2.ZERO)
		node.position = Vector3(v.x + off.x * (1.0 - t), y, v.y + off.y * (1.0 - t))
		var vel := Vector2(p.pos - p.prev_pos)
		if vel.length_squared() > 0.0:
			node.rotation.y = atan2(vel.x, vel.y)  # the arrow model points along +Z
			var run := maxf(from.distance_to(Vector2(p.aim(tgt.pos)) / SimWorld.UNIT) if tgt != null else 1.0, 0.5)
			node.rotation.x = -atan2(climb, run)  # nose up while rising, down while falling
	for id in _nodes.keys():
		if not alive.has(id):
			_nodes[id].queue_free()
			_nodes.erase(id)


var _trail_mat: StandardMaterial3D
var _trail_mesh: CylinderMesh


## Speed lines: faint white streaks trailing behind a shot as it cuts through the air. The
## shot's model faces +Z, so the streaks run back along -Z (undoing the model's scale).
func _add_speed_lines(node: Node3D, width: float) -> void:
	if _trail_mat == null:
		_trail_mat = StandardMaterial3D.new()
		_trail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_trail_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_trail_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_trail_mat.albedo_color = Color(1, 1, 1, 0.32)
		_trail_mat.disable_fog = true
		_trail_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_trail_mesh = CylinderMesh.new()
		_trail_mesh.top_radius = 0.0     # the far end, behind the shot (rotated to -Z)
		_trail_mesh.bottom_radius = 1.0  # full width at the shot
		_trail_mesh.height = 1.0
		_trail_mesh.radial_segments = 6
		_trail_mesh.rings = 1
		_trail_mesh.material = _trail_mat
	var inv := 1.0 / maxf(node.scale.x, 0.01)
	for off in [Vector2(0, 0), Vector2(1.6, 0.6), Vector2(-1.6, -0.5)]:
		var length := 0.9 if off == Vector2.ZERO else 0.55
		var streak := MeshInstance3D.new()
		streak.mesh = _trail_mesh
		streak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var w := width * (1.0 if off == Vector2.ZERO else 0.45)
		# Cylinder axis (Y) along -Z: rotate it back, scale it to a thin, long streak.
		streak.transform = Transform3D(Basis(Vector3.RIGHT, -PI / 2.0).scaled(Vector3.ONE) * Basis.from_scale(Vector3(w, length, w)) * inv,
			Vector3(off.x * width, off.y * width, -length * 0.5 - 0.05) * inv)
		node.add_child(streak)


var _glow_mats := {}  # colour -> material


## Magic, aether and electric shots glow in their light all the way to the target.
func _make_magic(node: Node3D, col: Color, energy: float) -> void:
	if not _glow_mats.has(col):
		var m := StandardMaterial3D.new()
		m.albedo_color = col
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = energy
		_glow_mats[col] = m
	for mi in node.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).material_override = _glow_mats[col]


## Height where a shot leaves its tower: the catapult arm, the ballista on top.
const LAUNCH_HEIGHT := {"splash": 1.35, "arrow": 1.9}
const HIT_HEIGHT := 0.55  ## where shots meet the monsters


func _tower_cell(id: int) -> Vector2i:
	for t in _world.towers:
		if t.id == id:
			return t.cell
	return Vector2i(-1, -1)


func _tower_type(id: int) -> String:
	for t in _world.towers:
		if t.id == id:
			return t.type
	return "arrow"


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
					grid_view.tower_fired(Vector2i(int(p.x), int(p.y)), String(e.get("tower", "")))
			"kill":
				var wname: String = _world.waves[e.wave].name if e.has("wave") and e.wave < _world.waves.size() else ""
				if wname in SPECTRAL:
					# Spirits don't bleed: they fall apart in a puff of ash.
					_burst(at, Color(0.55, 0.55, 0.58) * 1.5, 50, 2.2)
				else:
					_burst(at, Color(0.55, 0.02, 0.02) * 1.6, 45, 2.6)
					_splat(Vector3(at.x, 0.02, at.z), e.id)
			"splash":
				var r: float = e.radius / float(SimWorld.UNIT)
				_burst(at, Color(1.0, 0.45, 0.15) * 5.0, 50, r * 4.0)
			"hit":
				if e.get("electric", false):
					_burst(at, Color(0.5, 0.9, 1.0) * 5.0, 12, 2.2)
				else:
					_burst(at, Color(1.0, 0.8, 0.4) * 3.0, 6, 1.5)
				if e.get("crit", false):
					_float_text(at + Vector3(0, 0.7, 0), "CRIT!", Color(1.0, 0.25, 0.35))
			"zap":
				var top := Vector3.ZERO
				if grid_view != null and not e.points.is_empty():
					var zp := Vector2(e.points[0]) / SimWorld.UNIT
					var mp = grid_view.muzzle_point(Vector2i(int(zp.x), int(zp.y)))
					if mp != null:
						top = mp
				_lightning(e.points, top)
			"pulse":
				var pr: float = e.radius / float(SimWorld.UNIT)
				match String(e.get("tower", "slow")):
					"frost":  # a white blizzard ring and ice shards flung out
						_pulse(at, pr, Color(0.85, 0.97, 1.0))
						_burst(at + Vector3(0, 1.4, 0), Color(0.8, 0.95, 1.0) * 4.0, 40, pr * 2.5)
					"tremor":  # the ground heaves: rolling shock rings and dust, no ice
						_shockwave(at, Color(0.55, 0.85, 1.0), pr, 0.55)
						_shockwave(at, Color(0.9, 0.75, 0.5), pr * 0.7, 0.75)
						_burst(at + Vector3(0, 0.2, 0), Color(0.75, 0.65, 0.5) * 1.5, 30, pr * 2.0)
					_:
						_pulse(at, pr, Color(0.45, 0.9, 1.0))
			"drop":
				var col := TowerItemView.color_of(e.item)
				_burst(at + Vector3(0, 0.5, 0), col * 4.0, 60, 3.0)
				_float_text(at + Vector3(0, 1.2, 0), SimItems.item_name(e.item) + "!", col)
			"equip":
				var ecol := TowerItemView.color_of(e.item)
				_burst(at + Vector3(0, 2.0, 0), ecol * 5.0, 60, 3.0)
			"leak":
				_burst(at, Color(1.0, 0.1, 0.1) * 5.0, 30, 2.0)
				_float_text(at + Vector3(0, 0.8, 0), "−1 ♥", Color(1.0, 0.3, 0.25))
			"tier_up":
				_burst(at + Vector3(0, 1.5, 0), Color(0.5, 0.8, 1.0) * 5.0, 80, 4.0)
				_float_text(at + Vector3(0, 2.4, 0), "TIER %d" % e.tier, Color(0.6, 0.85, 1.0))
			"research_done":
				_burst(at + Vector3(0, 1.2, 0), Color(1.0, 0.8, 0.3) * 5.0, 50, 3.0)
				_float_text(at + Vector3(0, 1.9, 0), "%s %d" % [SimAcademy.STATS[e.stat].name, e.level], Color(1.0, 0.82, 0.35))
			"level_up":
				# Gold sparks spiral up the tower, a ring flashes out and the new level rises.
				_shockwave(at, Color(1.0, 0.8, 0.3), 1.6, 0.6)
				_pillar(at, Color(1.0, 0.82, 0.35), 2.6, 0.18, 0.8)
				_burst(at + Vector3(0, 1.2, 0), Color(1.0, 0.8, 0.3) * 5.0, 60, 3.0)
				_burst(at + Vector3(0, 2.2, 0), Color(1.0, 0.95, 0.6) * 6.0, 30, 1.5)
				_float_text(at + Vector3(0, 2.2, 0), "LEVEL %d" % e.level, Color(1.0, 0.82, 0.35))
			"upgraded":
				# A column of light slams down, a shockwave runs over the ground and the
				# tower's new name rises out of it.
				_pillar(at, Color(0.55, 0.85, 1.0), 6.0, 0.55, 1.1)
				_shockwave(at, Color(0.55, 0.85, 1.0), 3.2, 0.8)
				_shockwave(at, Color(1.0, 0.85, 0.45), 2.0, 0.55)
				_burst(at + Vector3(0, 0.8, 0), Color(0.6, 0.9, 1.0) * 6.0, 90, 4.5)
				_burst(at + Vector3(0, 2.5, 0), Color(1.0, 0.9, 0.5) * 6.0, 50, 2.5)
				_float_text(at + Vector3(0, 2.8, 0), SimTowerTypes.TYPES[e.to].name.to_upper(), Color(0.7, 0.92, 1.0))


var _bolt_mat: StandardMaterial3D


## Chain lightning: a jagged bright line through the points, gone in a blink.
func _lightning(points: Array, top := Vector3.ZERO) -> void:
	if _bolt_mat == null:
		_bolt_mat = StandardMaterial3D.new()
		_bolt_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_bolt_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bolt_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		_bolt_mat.albedo_color = Color(0.85, 0.6, 1.0) * 4.0  # aether violet-white
	var im := ImmediateMesh.new()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _bolt_mat)
	for i in points.size() - 1:
		var a := Vector2(points[i]) / SimWorld.UNIT
		var b := Vector2(points[i + 1]) / SimWorld.UNIT
		var pa := Vector3(a.x, 2.6 if i == 0 else HIT_HEIGHT, a.y)
		if i == 0 and top != Vector3.ZERO:
			pa = top  # from the crystal on top of the tower
		var pb := Vector3(b.x, HIT_HEIGHT, b.y)
		var prev := pa
		for k in range(1, 7):  # a zig-zag in six steps
			var t := k / 6.0
			var p := pa.lerp(pb, t)
			if k < 6:
				p += Vector3(randf_range(-0.15, 0.15), randf_range(-0.12, 0.12), randf_range(-0.15, 0.15))
			var side := (p - prev).cross(Vector3.UP).normalized() * 0.07 + Vector3(0, 0.06, 0)
			for v in [prev - side, prev + side, p + side, prev - side, p + side, p - side]:
				im.surface_add_vertex(v)
			prev = p
		_burst(pb, Color(0.8, 0.55, 1.0) * 5.0, 12, 2.0)
	im.surface_end()
	add_child(mi)
	if top != Vector3.ZERO:
		_burst(top, Color(0.85, 0.6, 1.0) * 6.0, 16, 1.5)  # the crystal flares as it fires
	# The bolt flickers once and fades, rather than vanishing in a blink.
	var tw := create_tween()
	tw.tween_property(mi, "transparency", 0.6, 0.06)
	tw.tween_property(mi, "transparency", 0.0, 0.05)
	tw.tween_property(mi, "transparency", 1.0, 0.22)
	tw.tween_callback(mi.queue_free)


var _pulse_mesh: PlaneMesh


## Slow Tower: a frost wave with ice-crystal spokes sweeping out to the edge of its range.
var _pulse_meshes := {}  ## tint -> plane with the frost-wave shader in that colour


func _pulse(at: Vector3, radius: float, tint := Color(0.45, 0.9, 1.0)) -> void:
	if not _pulse_meshes.has(tint):
		var pm := PlaneMesh.new()
		pm.size = Vector2(2, 2)
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/frost_pulse.gdshader")
		m.set_shader_parameter("tint", tint)
		pm.material = m
		_pulse_meshes[tint] = pm
	var mi := MeshInstance3D.new()
	mi.mesh = _pulse_meshes[tint]
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, 0.12, at.z)
	mi.scale = Vector3(radius, 1, radius)
	add_child(mi)
	var tw := create_tween()
	tw.tween_method(func(v: float): mi.set_instance_shader_parameter("progress", v), 0.0, 1.0, 0.75)
	tw.tween_callback(mi.queue_free)


## Monsters that leave ash instead of blood.
const SPECTRAL := ["Wraith", "Phantom", "Shade"]
const SPLAT_SECONDS := 12.0
var _splat_mesh: QuadMesh


## A pool of blood on the ground that slowly fades away.
func _splat(at: Vector3, seed_id: int) -> void:
	if _splat_mesh == null:
		_splat_mesh = QuadMesh.new()
		_splat_mesh.size = Vector2(0.75, 0.75)
		var m := ShaderMaterial.new()
		m.shader = load("res://view/shaders/blood_splat.gdshader")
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


## A glowing column of light that shoots up from the ground and fades.
func _pillar(at: Vector3, color: Color, height: float, radius: float, life: float) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 0.6
	cm.bottom_radius = radius
	cm.height = height
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color * 2.5, 0.9)
	mat.disable_fog = true
	cm.material = mat
	mi.mesh = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, height / 2.0, at.z)
	mi.scale = Vector3(1.6, 0.05, 1.6)
	add_child(mi)
	var tw := create_tween()
	tw.tween_property(mi, "scale", Vector3(1.0, 1.0, 1.0), life * 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3(0.05, 1.15, 0.05), life * 0.75).set_ease(Tween.EASE_IN)
	tw.tween_callback(mi.queue_free)


## A bright ring that runs out over the ground and fades.
func _shockwave(at: Vector3, color: Color, radius: float, life: float) -> void:
	var mi := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.9
	tm.outer_radius = 1.0
	tm.rings = 6
	tm.ring_segments = 40
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color * 3.0, 1.0)
	mat.disable_fog = true
	tm.material = mat
	mi.mesh = tm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(at.x, 0.12, at.z)
	mi.scale = Vector3(0.1, 0.1, 0.1)
	add_child(mi)
	var tw := create_tween().set_parallel()
	tw.tween_property(mi, "scale", Vector3(radius, 0.4, radius), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(mat, "albedo_color:a", 0.0, life).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(mi.queue_free)


func _burst(at: Vector3, color: Color, amount: int, speed: float) -> void:
	var ps := GPUParticles3D.new()
	ps.one_shot = true
	ps.explosiveness = 1.0
	ps.amount = amount
	ps.lifetime = 0.5
	ps.draw_pass_1 = _spark_mesh
	ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ps.process_material = _burst_material(color, speed)
	ps.position = at
	add_child(ps)
	ps.emitting = true
	# Freed on a timer: `finished` is not reliable for emitters that end up off screen.
	get_tree().create_timer(ps.lifetime + 0.3, false).timeout.connect(ps.queue_free)


var _burst_mats := {}  # "color|speed" -> ParticleProcessMaterial, shared by all bursts of that kind

func _burst_material(color: Color, speed: float) -> ParticleProcessMaterial:
	var key := "%s|%s" % [color, speed]
	if _burst_mats.has(key):
		return _burst_mats[key]
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = speed * 0.4
	pm.initial_velocity_max = speed
	pm.gravity = Vector3(0, -6, 0)
	pm.scale_min = 0.6
	pm.scale_max = 1.2
	pm.color = color
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 1))
	fade.set_color(1, Color(0, 0, 0, 1))
	var ramp := GradientTexture1D.new()
	ramp.gradient = fade
	pm.color_ramp = ramp
	_burst_mats[key] = pm
	return pm


## Text that rises and fades out, e.g. when a monster leaks through.
func _float_text(at: Vector3, text: String, color: Color) -> void:
	var l := Label3D.new()
	l.text = text
	l.font_size = 64
	l.outline_size = 14
	l.modulate = color
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.pixel_size = 0.008
	l.position = at
	add_child(l)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", at.y + 1.2, 1.4)
	tw.tween_property(l, "modulate:a", 0.0, 1.4).set_delay(0.4)
	tw.chain().tween_callback(l.queue_free)
