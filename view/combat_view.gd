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
				node.scale = Vector3.ONE * (2.0 if tt == "trebuchet" else 1.7)
			elif tt in MINERAL_ARROWS:  # big arrows that glow like minerals
				node = Models.make("td/weapon-ammo-arrow")
				node.scale = Vector3.ONE * (1.35 if tt == "deadeye" else 1.1)
			else:
				node = Models.make("td/weapon-ammo-arrow")
				node.scale = Vector3.ONE * 0.8
			if p.electric:
				_make_magic(node, Color(0.55, 0.9, 1.0), 7.0)
			elif p.magic == 2:
				_make_magic(node, ItemView.AETHER, 6.0)
			elif tt in MINERAL_ARROWS:
				_make_magic(node, MINERAL_GLOW, 4.5)
			elif p.magic == 1:
				_make_magic(node, ItemView.MAGIC, 5.0)
			_add_speed_lines(node, 0.09 if base == "splash" else 0.04)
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
		_trail_mat.albedo_color = Color(0.95, 0.97, 1.0, 0.55)
		# Bright at the shot, fading to nothing at the far end (the cylinder's UV runs top to bottom).
		var fade := Gradient.new()
		fade.set_color(0, Color(1, 1, 1, 0))
		fade.set_color(1, Color(1, 1, 1, 1))
		fade.add_point(0.6, Color(1, 1, 1, 0.35))
		var ft := GradientTexture2D.new()
		ft.gradient = fade
		ft.width = 4
		ft.height = 64
		ft.fill_from = Vector2(0, 0)
		ft.fill_to = Vector2(0, 1)
		_trail_mat.albedo_texture = ft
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
	for off in [Vector2(0, 0), Vector2(1.4, 0.6), Vector2(-1.4, -0.5)]:
		var length := 2.0 if off == Vector2.ZERO else 1.2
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


## The Sniper Tower and its upgrades shoot arrows that glow like minerals.
const MINERAL_ARROWS := ["sniper", "deadeye", "bombard"]
const MINERAL_GLOW := Color(0.45, 0.9, 1.0)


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
					var sc := Vector2i(int(p.x), int(p.y))
					grid_view.tower_fired(sc, String(e.get("tower", "")))
					if String(e.get("tower", "")) in MINERAL_ARROWS:  # a mineral flash at the muzzle
						var fm = grid_view.muzzle_point(sc)
						if fm != null:
							_burst(fm, MINERAL_GLOW * 5.0, 10, 1.4)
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
				var pts := _zap_points(e.points, top)
				match _tower_type(int(e.get("id", -1))):
					"tempest":
						_beam(pts)
					_:
						_thunder(pts)
			"tornado":
				var to := Vector2(e.to) / SimWorld.UNIT
				_tornado_run(Vector3(p.x, 0.0, p.y), Vector3(to.x, 0.0, to.y))
			"pulse":
				var pr: float = e.radius / float(SimWorld.UNIT)
				match String(e.get("tower", "slow")):
					"frost":  # a white blizzard ring and ice shards flung out
						_pulse(at, pr, Color(0.85, 0.97, 1.0))
						_burst(at + Vector3(0, 1.4, 0), Color(0.8, 0.95, 1.0) * 4.0, 40, pr * 2.5)
					"tremor":  # the ground heaves: rolling shock rings and dust, no ice
						_tremor(at, pr)
					_:
						_pulse(at, pr, Color(0.45, 0.9, 1.0))
			"stun":  # dazed: a ring of little stars spins over the monster for a second
				_stun_stars(e.id, at)
			"frostwave":
				var fto := Vector2(e.to) / SimWorld.UNIT
				_frost_wave(Vector3(p.x, 0.0, p.y), Vector3(fto.x, 0.0, fto.y), e.seconds)
			"meteor":
				_meteor_fall(Vector3(p.x, 0.0, p.y), e.seconds)
			"meteor_hit":
				var mr: float = e.radius / float(SimWorld.UNIT)
				_shockwave(Vector3(p.x, 0.05, p.y), Color(1.0, 0.45, 0.1), mr, 0.5)
				_shockwave(Vector3(p.x, 0.05, p.y), Color(1.0, 0.85, 0.4), mr * 0.6, 0.35)
				_burst(at + Vector3(0, 0.3, 0), Color(1.0, 0.5, 0.12) * 6.0, 70, mr * 4.0)
				_burst(at + Vector3(0, 0.2, 0), Color(0.3, 0.22, 0.18) * 1.5, 40, mr * 2.5)
				_flash(at, Color(1.0, 0.55, 0.2), 8.0, 0.5)
			"plague":
				_plague_cloud(Vector3(p.x, 0.0, p.y), e.radius / float(SimWorld.UNIT), e.seconds)
			"belt_broken":  # a monster smashed a ground belt: wood splinters
				_burst(at + Vector3(0, 0.15, 0), Color(0.75, 0.5, 0.25) * 2.0, 18, 1.2)
			"life_gained":  # the Resource Eater is full: a life
				_burst(at + Vector3(0, 0.6, 0), Color(1.0, 0.3, 0.35) * 4.0, 40, 2.5)
				_float_text(at + Vector3(0, 1.2, 0), "+1 ♥", Color(1.0, 0.4, 0.45))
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


## Tremor Tower: the ground rolls. Three soft ripples spread out one after another, a ring
## of dust lifts off the ground and little stones hop up and settle.
var _ripple_mesh: PlaneMesh


func _tremor(at: Vector3, radius: float) -> void:
	if _ripple_mesh == null:
		var g := Gradient.new()  # a soft band near the edge of the disc, nothing inside
		g.offsets = PackedFloat32Array([0.0, 0.62, 0.82, 0.92, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 0), Color(1, 1, 1, 0), Color(1, 1, 1, 0.8), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 128
		tex.height = 128
		_ripple_mesh = PlaneMesh.new()
		_ripple_mesh.size = Vector2(2, 2)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_texture = tex
		m.disable_fog = true
		_ripple_mesh.material = m
	for k in 3:
		var ring := MeshInstance3D.new()
		ring.mesh = _ripple_mesh
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.position = Vector3(at.x, 0.1 + k * 0.005, at.z)
		ring.scale = Vector3.ONE * 0.2
		var col := Color(0.25, 0.75, 1.0, 0.0) if k == 0 else Color(0.75, 0.55, 0.3, 0.0)  # mineral blue, then earth
		ring.material_override = (_ripple_mesh.material as StandardMaterial3D).duplicate()
		(ring.material_override as StandardMaterial3D).albedo_color = col
		add_child(ring)
		var life := 0.9 + k * 0.15
		var tw := create_tween()
		tw.tween_interval(k * 0.16)
		tw.tween_property(ring.material_override, "albedo_color:a", 1.0 - k * 0.12, 0.12)
		tw.parallel().tween_property(ring, "scale", Vector3.ONE * radius * (1.0 - k * 0.12), life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
		tw.parallel().tween_property(ring.material_override, "albedo_color:a", 0.0, life).set_delay(0.25).set_ease(Tween.EASE_IN_OUT)
		tw.tween_callback(ring.queue_free)
	# Dust lifting off the ground in a ring, and pebbles hopping up and falling back.
	_burst(at + Vector3(0, 0.1, 0), Color(0.72, 0.6, 0.45) * 1.4, 40, radius * 1.3)
	_burst(at + Vector3(0, 0.3, 0), Color(0.3, 0.8, 1.0) * 3.0, 16, 1.2)  # the crystal's pulse
	_flash(at, Color(0.35, 0.8, 1.0), 2.5, 0.5)
	for i in 10:
		var a := TAU * i / 6.0 + randf() * 0.5
		var r := randf_range(0.4, radius * 0.6)
		var stone := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3.ONE * randf_range(0.06, 0.12)
		stone.mesh = sm
		stone.material_override = _fx_mat(Color(0.5, 0.46, 0.42, 1.0), false)
		var base := Vector3(at.x + cos(a) * r, 0.08, at.z + sin(a) * r)
		stone.position = base
		add_child(stone)
		var hop := randf_range(0.25, 0.5)
		var st := create_tween()
		st.tween_interval(r / maxf(radius, 0.1) * 0.5)
		st.tween_property(stone, "position:y", hop, 0.18).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		st.parallel().tween_property(stone, "rotation", Vector3(randf() * 3, randf() * 3, 0), 0.4)
		st.tween_property(stone, "position:y", 0.08, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		st.tween_property(stone, "scale", Vector3.ZERO, 0.4).set_delay(0.3)
		st.tween_callback(stone.queue_free)


## Stars circling over a stunned monster's head while it stands still (one second).
func _stun_stars(_monster_id: int, at: Vector3) -> void:
	var ring := Node3D.new()
	ring.position = at + Vector3(0, 0.55, 0)
	add_child(ring)
	for i in 4:
		var star := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.05
		sm.height = 0.1
		sm.radial_segments = 4
		sm.rings = 2
		star.mesh = sm
		star.material_override = _fx_mat(Color(1.0, 0.95, 0.4) * 2.0)
		star.position = Vector3(cos(i * TAU / 4.0), 0, sin(i * TAU / 4.0)) * 0.22
		ring.add_child(star)
	_burst(at + Vector3(0, 0.4, 0), Color(0.3, 1.0, 0.85) * 4.0, 12, 1.5)
	_float_text(at + Vector3(0, 0.9, 0), "STUN!", Color(0.4, 1.0, 0.85))
	var tw := create_tween().set_parallel()
	tw.tween_property(ring, "rotation:y", TAU * 2.0, 1.0)
	tw.tween_property(ring, "scale", Vector3.ZERO, 0.2).set_delay(0.85)
	tw.chain().tween_callback(ring.queue_free)


## The chain's points in the world: from the weapon on top of the tower, then each monster.
func _zap_points(points: Array, top: Vector3) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in points.size():
		var q := Vector2(points[i]) / SimWorld.UNIT
		out.append(Vector3(q.x, 2.6 if i == 0 else HIT_HEIGHT, q.y))
	if top != Vector3.ZERO and not out.is_empty():
		out[0] = top
	return out


var _fx_mats := {}  ## key -> material for the storm effects


## An unshaded, additive glow in one colour (or plain alpha blending when add is false).
func _fx_mat(col: Color, add := true) -> StandardMaterial3D:
	var key := "%s:%s" % [col, add]
	if not _fx_mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		if add:
			m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_fog = true
		m.albedo_color = col
		_fx_mats[key] = m
	return _fx_mats[key]


## A short-lived light where something strikes.
func _flash(at: Vector3, col: Color, energy: float, life: float) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = 3.0
	l.shadow_enabled = false
	l.position = at + Vector3(0, 0.4, 0)
	add_child(l)
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, life)
	tw.tween_callback(l.queue_free)


# --- Thunder Spire: forked lightning that bounces from monster to monster -------------------

const THUNDER_CORE := Color(1.0, 0.97, 1.0)   ## a white-hot core ...
const THUNDER_GLOW := Color(0.62, 0.42, 0.95)  ## ... in a soft violet glow


## A jagged path from a to b by midpoint displacement: big kinks first, finer ones after.
func _bolt_path(a: Vector3, b: Vector3, jag: float) -> PackedVector3Array:
	var pts := PackedVector3Array([a, b])
	var d := jag
	for _it in 5:
		var nxt := PackedVector3Array()
		for i in pts.size() - 1:
			nxt.append(pts[i])
			var mid := (pts[i] + pts[i + 1]) * 0.5
			mid += Vector3(randf_range(-d, d), randf_range(-d, d) * 0.6, randf_range(-d, d))
			nxt.append(mid)
		nxt.append(pts[pts.size() - 1])
		pts = nxt
		d *= 0.55
	return pts


## A flat ribbon through the points (the camera looks down on it), tapering at the end.
func _ribbon(im: ImmediateMesh, pts: PackedVector3Array, width: float, taper := false) -> void:
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var w0 := width * (1.0 - float(i) / pts.size() if taper else 1.0)
		var w1 := width * (1.0 - float(i + 1) / pts.size() if taper else 1.0)
		var side := (b - a).cross(Vector3.UP).normalized()
		if side == Vector3.ZERO:
			side = Vector3.RIGHT
		for v in [a - side * w0, a + side * w0, b + side * w1, a - side * w0, b + side * w1, b - side * w1]:
			im.surface_add_vertex(v)


## Fills one bolt: a wide blue glow, a white-hot core and a few forks branching off.
func _fill_bolt(im: ImmediateMesh, a: Vector3, b: Vector3) -> void:
	im.clear_surfaces()
	var jag := clampf(a.distance_to(b) * 0.12, 0.12, 0.5)
	var main := _bolt_path(a, b, jag)
	var forks: Array[PackedVector3Array] = []
	for _f in randi_range(2, 4):
		var from := main[randi_range(4, main.size() - 6)]
		var dir := (b - a).normalized().rotated(Vector3.UP, randf_range(-1.1, 1.1))
		var to := from + dir * randf_range(0.35, 0.9) + Vector3(0, randf_range(-0.4, 0.05), 0)
		forks.append(_bolt_path(from, to, jag * 0.5))
	# A deep blue glow, alpha blended so it reads on bright ground, and a pale blue core.
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _fx_mat(Color(THUNDER_GLOW, 0.4), false))
	_ribbon(im, main, 0.2)
	for fk in forks:
		_ribbon(im, fk, 0.1, true)
	im.surface_end()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _fx_mat(Color(THUNDER_CORE * 1.2, 1.0), false))
	_ribbon(im, main, 0.045)
	for fk in forks:
		_ribbon(im, fk, 0.022, true)
	im.surface_end()


func _thunder(pts: Array[Vector3]) -> void:
	if pts.size() < 2:
		return
	_burst(pts[0], THUNDER_GLOW * 6.0, 20, 1.8)  # the spire's crystal flares
	_flash(pts[0], THUNDER_GLOW, 4.0, 0.25)
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var tw := create_tween()
		tw.tween_interval(i * 0.07)  # it jumps from monster to monster, one after the other
		tw.tween_callback(func() -> void:
			var im := ImmediateMesh.new()
			var mi := MeshInstance3D.new()
			mi.mesh = im
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			_fill_bolt(im, a, b)
			_burst(b, THUNDER_CORE * 3.0, 18, 2.6)
			_burst(b, THUNDER_GLOW * 4.0, 10, 1.2)
			_shockwave(Vector3(b.x, 0.03, b.z), THUNDER_GLOW, 0.7, 0.25)
			_flash(b, THUNDER_GLOW, 6.0, 0.3)
			# It crackles: the bolt re-forks twice while it flickers, then fades.
			var ft := create_tween()
			ft.tween_property(mi, "transparency", 0.7, 0.04)
			ft.tween_callback(func() -> void: _fill_bolt(im, a, b))
			ft.tween_property(mi, "transparency", 0.0, 0.03)
			ft.tween_interval(0.05)
			ft.tween_callback(func() -> void: _fill_bolt(im, a, b))
			ft.tween_property(mi, "transparency", 0.5, 0.04)
			ft.tween_property(mi, "transparency", 0.0, 0.03)
			ft.tween_property(mi, "transparency", 1.0, 0.2)
			ft.tween_callback(mi.queue_free))


# --- Tempest: a straight pink beam, like a laser from an eye ---------------------------------

const BEAM_PINK := Color(1.0, 0.28, 0.72)


func _beam_segment(a: Vector3, b: Vector3, width: float) -> Node3D:
	var root := Node3D.new()
	var dir := b - a
	var y := dir.normalized()
	var x := y.cross(Vector3.UP).normalized()
	if x == Vector3.ZERO:
		x = Vector3.RIGHT
	var z := x.cross(y)
	root.transform = Transform3D(Basis(x, y, z), (a + b) * 0.5)
	# Deep pink, alpha blended (not added), so it stays strong on bright grass; a hot core.
	for layer in [[width, Color(0.95, 0.15, 0.6, 0.35), false], [width * 0.55, Color(1.0, 0.2, 0.65, 0.85), false], [width * 0.2, Color(1.0, 0.7, 0.9, 1.0), true]]:
		var cm := CylinderMesh.new()
		cm.top_radius = layer[0]
		cm.bottom_radius = layer[0]
		cm.height = dir.length()
		cm.radial_segments = 10
		cm.rings = 1
		var mi := MeshInstance3D.new()
		mi.mesh = cm
		mi.material_override = _fx_mat(layer[1], layer[2])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	add_child(root)
	return root


func _beam(pts: Array[Vector3]) -> void:
	if pts.size() < 2:
		return
	_burst(pts[0], BEAM_PINK * 6.0, 18, 1.4)
	_flash(pts[0], BEAM_PINK, 4.0, 0.35)
	for i in pts.size() - 1:
		var seg := _beam_segment(pts[i], pts[i + 1], 0.13 if i == 0 else 0.07)
		var b := pts[i + 1]
		_burst(b, BEAM_PINK * 5.0, 14, 2.0)
		_shockwave(Vector3(b.x, 0.03, b.z), BEAM_PINK, 0.6, 0.3)
		if i == 0:
			_flash(b, BEAM_PINK, 5.0, 0.35)
		# The beam holds for a moment, then narrows to a thread and is gone.
		seg.scale = Vector3(0.3, 1.0, 0.3)
		var tw := create_tween()
		tw.tween_property(seg, "scale", Vector3(1.15, 1.0, 1.15), 0.05)
		tw.tween_property(seg, "scale", Vector3(1.0, 1.0, 1.0), 0.12)
		tw.tween_property(seg, "scale", Vector3(0.0, 1.0, 0.0), 0.2).set_ease(Tween.EASE_IN)
		tw.tween_callback(seg.queue_free)


# --- Storm Tower: a little tornado spins out and runs from monster to monster ----------------


## A funnel: stacked rings, narrow at the ground and wide at the top, each a bit off-centre.
func _make_tornado() -> Node3D:
	var root := Node3D.new()
	var spin := Node3D.new()
	spin.name = "spin"
	root.add_child(spin)
	var layers := 7
	for i in layers:
		var t := i / float(layers - 1)
		var tm := TorusMesh.new()
		tm.inner_radius = 0.06 + t * 0.32
		tm.outer_radius = tm.inner_radius + 0.05 + t * 0.05
		tm.rings = 24
		tm.ring_segments = 6
		var mi := MeshInstance3D.new()
		mi.mesh = tm
		mi.material_override = _fx_mat(Color(0.86, 0.9, 0.97, 0.75 - t * 0.25), false)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(sin(t * 5.0) * 0.05, 0.08 + t * 1.0, cos(t * 5.0) * 0.05)
		mi.scale = Vector3(1, 0.5, 1)
		spin.add_child(mi)
	var core := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.04
	cm.height = 1.1
	cm.radial_segments = 10
	core.mesh = cm
	core.material_override = _fx_mat(Color(0.72, 0.8, 0.9, 0.38), false)
	core.position.y = 0.6
	core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	spin.add_child(core)
	# Debris whirling round it: leaves and bits of grit.
	for k in 6:
		var bit := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.05, 0.03, 0.05)
		bit.mesh = bm
		bit.material_override = _fx_mat(Color(0.45, 0.55, 0.3, 0.9) if k % 2 == 0 else Color(0.5, 0.42, 0.32, 0.9), false)
		var a := TAU * k / 6.0
		bit.position = Vector3(cos(a) * (0.2 + 0.05 * k), 0.2 + 0.13 * k, sin(a) * (0.2 + 0.05 * k))
		spin.add_child(bit)
	return root


## The Storm Tower's tornado: it spins up at the tower's foot and runs over the ground in a
## straight line to the target, weaving a little from side to side, then blows itself out.
func _tornado_run(from: Vector3, to: Vector3) -> void:
	var tor := _make_tornado()
	tor.position = from
	tor.scale = Vector3.ONE * 0.3
	add_child(tor)
	_burst(from + Vector3(0, 0.3, 0), Color(0.9, 0.95, 1.0) * 3.0, 16, 1.6)
	var dist := from.distance_to(to)
	var run := clampf(dist / 9.0, 0.25, 0.9)  # about nine tiles a second
	var side := (to - from).cross(Vector3.UP).normalized()
	var spin := tor.get_node("spin") as Node3D
	var st := create_tween()
	st.tween_property(spin, "rotation:y", -TAU * (run + 0.5) * 3.0, run + 0.5)
	var grow := create_tween()
	grow.tween_property(tor, "scale", Vector3.ONE * 1.5, 0.12)
	var wobble := randf() * TAU
	var mv := create_tween()
	mv.tween_method(func(t: float) -> void:
		tor.position = from.lerp(to, t) + side * sin(t * TAU * 1.5 + wobble) * 0.22 * sin(t * PI)
		if randf() < 0.25:  # dust kicked up along its track
			_burst(tor.position + Vector3(0, 0.15, 0), Color(0.75, 0.68, 0.55) * 1.6, 4, 1.2),
		0.0, 1.0, run)
	mv.tween_callback(func() -> void:
		_burst(to + Vector3(0, 0.4, 0), Color(0.85, 0.9, 0.95) * 2.5, 18, 2.4)
		_shockwave(Vector3(to.x, 0.03, to.z), Color(0.85, 0.92, 1.0), 0.8, 0.3))
	mv.tween_property(tor, "scale", Vector3(0.0, 1.6, 0.0), 0.3).set_ease(Tween.EASE_IN)
	mv.tween_callback(tor.queue_free)


var _pulse_mesh: PlaneMesh


# --- Spell items -------------------------------------------------------------------------

## Frost Wave: a low wall of ice shards rolls out from the tower over the ground, leaving a
## trail of frost mist behind it.
func _frost_wave(from: Vector3, to: Vector3, seconds: float) -> void:
	var dir := (to - from).normalized()
	var side := dir.cross(Vector3.UP).normalized()
	var wall := Node3D.new()
	wall.position = from
	wall.look_at_from_position(from, from + dir, Vector3.UP)
	for k in 9:  # shards across the front, taller in the middle
		var x := (k - 4) / 4.0
		var shard := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.0
		cm.bottom_radius = 0.12
		cm.height = 0.7 * (1.0 - absf(x) * 0.5)
		cm.radial_segments = 4
		shard.mesh = cm
		shard.material_override = _fx_mat(Color(0.55, 0.85, 1.0, 0.8), false)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		shard.position = Vector3(x * 0.9, cm.height / 2.0, absf(x) * 0.25)
		shard.rotation = Vector3(-0.35, k * 0.7, x * 0.3)
		wall.add_child(shard)
	wall.scale = Vector3(0.3, 0.3, 0.3)
	add_child(wall)
	_burst(from + Vector3(0, 0.4, 0), Color(0.8, 0.95, 1.0) * 4.0, 30, 2.5)
	var grow := create_tween()
	grow.tween_property(wall, "scale", Vector3.ONE, 0.15)
	var mv := create_tween()
	mv.tween_method(func(t: float) -> void:
		wall.position = from.lerp(to, t)
		if randf() < 0.5:  # frost mist and ice flung up behind the front
			_burst(wall.position + side * randf_range(-0.8, 0.8) + Vector3(0, 0.2, 0), Color(0.75, 0.92, 1.0) * 3.0, 5, 1.3),
		0.0, 1.0, seconds)
	mv.tween_property(wall, "scale", Vector3(1.2, 0.0, 1.2), 0.2).set_ease(Tween.EASE_IN)
	mv.tween_callback(wall.queue_free)


## Meteor Core: a burning rock streaks down out of the sky onto the spot.
func _meteor_fall(at: Vector3, seconds: float) -> void:
	var rock := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.35
	sm.height = 0.7
	sm.radial_segments = 8
	sm.rings = 5
	rock.mesh = sm
	rock.material_override = _fx_mat(Color(1.0, 0.5, 0.12) * 2.5, false)
	rock.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var start := at + Vector3(-3.0, 12.0, -2.0)
	rock.position = start
	add_child(rock)
	var mark := MeshInstance3D.new()  # a glowing mark on the ground where it will land
	var tm := TorusMesh.new()
	tm.inner_radius = 0.85
	tm.outer_radius = 1.0
	tm.rings = 32
	tm.ring_segments = 4
	mark.mesh = tm
	mark.material_override = _fx_mat(Color(1.0, 0.35, 0.1, 0.8))
	mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mark.position = at + Vector3(0, 0.06, 0)
	mark.scale = Vector3(1.6, 0.2, 1.6)
	add_child(mark)
	var mt := create_tween()
	mt.tween_property(mark, "scale", Vector3(0.3, 0.2, 0.3), seconds)
	mt.tween_callback(mark.queue_free)
	var tw := create_tween()
	tw.tween_method(func(t: float) -> void:
		rock.position = start.lerp(at, t * t)
		_burst(rock.position, Color(1.0, 0.45, 0.1) * 4.0, 4, 0.6),
		0.0, 1.0, seconds)
	tw.tween_callback(rock.queue_free)


## Plague Flask: a green cloud of poison bubbles on the road for a while.
func _plague_cloud(at: Vector3, radius: float, seconds: float) -> void:
	var cloud := Node3D.new()
	cloud.position = at
	for k in 7:
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 0.6
		sm.radial_segments = 10
		sm.rings = 5
		puff.mesh = sm
		puff.material_override = _fx_mat(Color(0.4, 0.85, 0.15, 0.22))
		puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * k / 7.0
		var r := 0.0 if k == 0 else radius * 0.55
		puff.position = Vector3(cos(a) * r, 0.25, sin(a) * r)
		puff.scale = Vector3.ONE * (radius * 0.9 if k == 0 else radius * 0.6)
		cloud.add_child(puff)
	cloud.scale = Vector3(0.2, 0.2, 0.2)
	add_child(cloud)
	_burst(at + Vector3(0, 0.4, 0), Color(0.5, 1.0, 0.2) * 4.0, 40, radius * 2.0)
	var tw := create_tween()
	tw.tween_property(cloud, "scale", Vector3.ONE, 0.3).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tw.tween_method(func(t: float) -> void:
		cloud.rotation.y = t * 2.0
		if randf() < 0.3:  # bubbles popping
			var a := randf() * TAU
			_burst(at + Vector3(cos(a), 0.3, sin(a)) * randf() * radius, Color(0.55, 1.0, 0.25) * 3.0, 3, 0.8),
		0.0, 1.0, maxf(seconds - 0.6, 0.1))
	tw.tween_property(cloud, "scale", Vector3(1.2, 0.0, 1.2), 0.3).set_ease(Tween.EASE_IN)
	tw.tween_callback(cloud.queue_free)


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
	tm.rings = 48  # round, not a hexagon
	tm.ring_segments = 6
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
