extends Node3D
## Äger simuleringen, stegar den i fast tick-rate och skickar spelarens
## handlingar in som kommandon. Visningen läser sedan tillståndet.

const MAX_TICKS_PER_FRAME := 5  # skydd mot "spiral of death" vid lagg

var world: SimWorld
var _accum := 0.0
var _rig: CameraRig
var _grid_view: GridView
var _monster_view: MonsterView
var _combat_view: CombatView
var _item_view: ItemView
var _hud: Label        ## övre panelen: våg och resurser
var _hud_bottom: Label ## nedre panelen: bygge och info under musen
var _banner: Label
var _hover_cell: Variant = null
var _build_kind: int = SimGrid.Cell.EMPTY  ## EMPTY = inget valt (rutnätet dolt)
var _build_tower: String = "gun"
var _build_dir: int = 0
var _overview := false

## Tangent -> [byggtyp, torntyp]
const BUILD_KEYS := {
	KEY_1: [SimGrid.Cell.TOWER, "gun"], KEY_2: [SimGrid.Cell.TOWER, "cannon"],
	KEY_3: [SimGrid.Cell.FENCE, ""], KEY_4: [SimGrid.Cell.BELT, ""],
	KEY_5: [SimGrid.Cell.MINER, ""], KEY_6: [SimGrid.Cell.FACTORY, ""],
}
const ITEM_NAMES := {
	SimBuilding.Item.MINERAL: "mineraler", SimBuilding.Item.METAL: "metall",
	SimBuilding.Item.AMMO: "ammo", SimBuilding.Item.SHELL: "granater",
}
const KIND_NAMES := {
	SimGrid.Cell.TOWER: "Torn", SimGrid.Cell.FENCE: "Staket", SimGrid.Cell.BELT: "Band",
	SimGrid.Cell.MINER: "Gruva", SimGrid.Cell.FACTORY: "Fabrik",
}
const DIR_NAMES := ["öst", "syd", "väst", "norr"]


func _ready() -> void:
	world = SimWorld.new(40, 30)
	_setup_environment()

	_grid_view = GridView.new()
	add_child(_grid_view)
	_grid_view.setup(world)
	_grid_view.sync()

	_monster_view = MonsterView.new()
	add_child(_monster_view)
	_monster_view.setup(world)

	_combat_view = CombatView.new()
	add_child(_combat_view)
	_combat_view.setup(world)

	_item_view = ItemView.new()
	add_child(_item_view)
	_item_view.setup(world)
	_grid_view.set_build_kind(_build_kind)

	var layer := CanvasLayer.new()
	_hud = _make_panel(layer, true)
	_hud_bottom = _make_panel(layer, false)
	_banner = Label.new()
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.add_theme_font_size_override("font_size", 64)
	_banner.add_theme_constant_override("outline_size", 12)
	_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	_banner.visible = false
	layer.add_child(_banner)
	add_child(layer)

	# Utvecklarhjälp: `godot --path . -- --demo-maze [--fast-waves]`
	var args := OS.get_cmdline_user_args()
	if "--demo-maze" in args:
		_build_demo()
	if "--overview" in args:
		_overview = true  # utvecklarhjälp: utzoomad kamera för skärmbilder
	if "--fast-waves" in args:
		world.wave_gap_ticks = 150  # en ny våg var 5:e sekund
	if "--monster-gallery" in args:
		_build_gallery()

	_rig = CameraRig.new()
	_rig.position = Vector3(world.grid.width / 2.0, 0, world.grid.height / 2.0)
	_rig.bounds_max = Vector2(world.grid.width, world.grid.height)
	add_child(_rig)
	if _overview:
		_rig.camera.size = 36.0


## Testlabyrint med två färdiga produktionskedjor (nod -> gruva -> band -> fabrik -> band -> torn).
func _build_demo() -> void:
	world.prep_ticks = 60  # kort byggtid
	world.free_towers = true  # demons torn byggs direkt, innan det finns mineraler
	for x in [11, 21, 33]:
		var gap_top: bool = x == 21
		for y in range(2, 28):
			if (gap_top and y > 4) or (not gap_top and y < 25):
				world.queue_command({"type": "place_fence", "cell": Vector2i(x, y)})
	var C := SimGrid.Cell
	for b in [
		[C.MINER, Vector2i(7, 22), 0], [C.BELT, Vector2i(8, 22), 0], [C.FACTORY, Vector2i(9, 22), 3],
		[C.BELT, Vector2i(9, 21), 3], [C.TOWER, Vector2i(9, 20), 0],
		[C.MINER, Vector2i(7, 6), 0], [C.BELT, Vector2i(8, 6), 1], [C.BELT, Vector2i(8, 7), 1],
		[C.FACTORY, Vector2i(8, 8), 1], [C.BELT, Vector2i(8, 9), 1], [C.TOWER, Vector2i(8, 10), 0],
		# Kanonkedja: metall + mineraler -> granatfabrik -> kanontorn.
		[C.MINER, Vector2i(13, 19), 1], [C.BELT, Vector2i(13, 20), 1], [C.BELT, Vector2i(13, 21), 1],
		[C.BELT, Vector2i(13, 22), 1], [C.FACTORY, Vector2i(13, 23), 2],
		[C.MINER, Vector2i(17, 25), 2], [C.BELT, Vector2i(16, 25), 2],
		[C.BELT, Vector2i(15, 25), 2], [C.BELT, Vector2i(14, 25), 3], [C.BELT, Vector2i(14, 24), 3],
		[C.BELT, Vector2i(14, 23), 2], [C.BELT, Vector2i(12, 23), 1],
	]:
		world.queue_command({"type": "build", "kind": b[0], "cell": b[1], "dir": b[2]})
	world.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(12, 24), "tower": "cannon"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(13, 23), "recipe": "shell"})


## Utvecklarhjälp: alla tio monstertyper stillastående på rad, för att granska utseendet.
func _build_gallery() -> void:
	world.prep_ticks = 1 << 30  # inga vågor
	for i in world.waves.size():
		var m := SimMonster.new(100000 + i, Vector2i(14 + i * 2 - (i / 5) * 10, 13 + (i / 5) * 4), 0, 100)
		m.wave = i
		m.hp = 60  # syns HP-mätare
		world.monsters.append(m)


func _exit_tree() -> void:
	Models.clear_cache()


func _setup_environment() -> void:
	# Varmt, klart dagsljus som i Warcraft 3: stark sol, blåaktigt fyllnadsljus, mjuka skuggor.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.04)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.62, 0.78)
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.85
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.5
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.0
	env.glow_hdr_threshold = 1.2
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, 20, 0)
	sun.light_color = Color(1.0, 0.93, 0.8)
	sun.light_energy = 1.05
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 120.0
	add_child(sun)


func _process(delta: float) -> void:
	_accum += delta
	var ticks := 0
	while _accum >= SimWorld.TICK_SECONDS and ticks < MAX_TICKS_PER_FRAME:
		world.step()
		_combat_view.play_events(world.events)
		_monster_view.note_events(world.events)
		_accum -= SimWorld.TICK_SECONDS
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accum = 0.0
	if ticks > 0:
		_grid_view.sync()
	var alpha := clampf(_accum / SimWorld.TICK_SECONDS, 0.0, 1.0)
	_monster_view.draw(alpha)
	_combat_view.draw(alpha)
	_item_view.draw(alpha)
	_grid_view.draw()
	_update_hud()

	var p = _rig.mouse_ground_point()
	_hover_cell = GridView.world_to_cell(p) if p != null else null
	_grid_view.set_hover(_hover_cell)


## Panel i WC3-stil: mörkt, halvgenomskinligt trä med guldkant.
func _make_panel(layer: CanvasLayer, top: bool) -> Label:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.07, 0.05, 0.86)
	sb.border_color = Color(0.78, 0.62, 0.3)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 6
	panel.add_theme_stylebox_override("panel", sb)
	if top:
		panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE, Control.PRESET_MODE_MINSIZE, 10)
	else:
		panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 10)
		panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 19)
	label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.72))
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.9))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 2)
	panel.add_child(label)
	layer.add_child(panel)
	return label


func _update_hud() -> void:
	var started := world.waves_started()
	var wave_txt := "Byggtid"
	if started > 0:
		wave_txt = "Våg %d/%d: %s" % [started, world.waves.size(), world.waves[started - 1].name]
	var next := world.ticks_to_next_wave()
	var next_txt := "Sista vågen"
	if next >= 0:
		next_txt = "Nästa våg (%s) om %d s" % [world.waves[started].name, ceili(next / float(SimWorld.TICK_RATE))]
	var build_txt: String = KIND_NAMES.get(_build_kind, "inget valt")
	if _build_kind == SimGrid.Cell.TOWER:
		build_txt = SimTowerTypes.TYPES[_build_tower].name
	if GridView.is_directional(_build_kind):
		build_txt += " mot " + DIR_NAMES[_build_dir]
	if _build_kind != SimGrid.Cell.EMPTY:
		build_txt += "  (%s)" % _cost_text(world.cost_of(_build_kind, _build_tower))
	_hud.text = "%s     %s          Liv %d/%d     Mineraler %d     Metall %d     Dödade %d     Väglängd %.1f" % [
		wave_txt, next_txt, world.lives, SimWorld.START_LIVES, world.stock(SimBuilding.Item.MINERAL),
		world.stock(SimBuilding.Item.METAL), world.killed, world.flow.distance(world.spawn_cell) / 10.0]
	var info := _hover_info()
	_hud_bottom.text = "Bygg: %s\n1 gevär   2 kanon   3 staket   4 band   5 gruva   6 fabrik      R vrid   Esc avmarkera   klick på fabrik byter recept   högerklick riv%s" % [
		build_txt, ("\n" + info) if info != "" else ""]
	match world.result:
		SimWorld.Result.WON:
			_banner.text = "SEGER\n[R] spela igen"
			_banner.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5))
			_banner.visible = true
		SimWorld.Result.LOST:
			_banner.text = "FÖRLUST\n[R] spela igen"
			_banner.add_theme_color_override("font_color", Color(1.0, 0.3, 0.25))
			_banner.visible = true
		_:
			_banner.visible = false


## Text om det som står under muspekaren.
func _hover_info() -> String:
	if _hover_cell == null or not world.grid.in_bounds(_hover_cell):
		return ""
	var c: Vector2i = _hover_cell
	var b: SimBuilding = world.buildings.get(c)
	if b is SimTower:
		return "%s: %s %d/%d" % [SimTowerTypes.TYPES[b.type].name, ITEM_NAMES[b.ammo_item], b.ammo, SimTower.AMMO_MAX]
	if b is SimMiner:
		return "Gruva: %d %s i lager, %d/min" % [b.buffer, ITEM_NAMES[b.item], 60 * SimWorld.TICK_RATE / SimMiner.INTERVAL]
	if b is SimFactory:
		var r: Dictionary = b.get_recipe()
		var parts := []
		for item in r.inputs:
			parts.append("%d %s" % [r.inputs[item], ITEM_NAMES[item]])
		return "Fabrik, recept %s: %s -> %d %s   |   lager: %d mineraler, %d metall, %d klara" % [
			r.name, " + ".join(parts), r.out_count, ITEM_NAMES[r.out],
			b.stock(SimBuilding.Item.MINERAL), b.stock(SimBuilding.Item.METAL), b.output]
	if b is SimBelt:
		return "Band mot %s" % DIR_NAMES[b.dir]
	if world.grid.get_resource(c) == SimGrid.Ore.MINERAL:
		return "Mineralnod (bygg en gruva här)"
	if world.grid.get_resource(c) == SimGrid.Ore.METAL:
		return "Metallnod (bygg en gruva här)"
	return ""


func _cost_text(cost: Dictionary) -> String:
	if cost.is_empty():
		return "gratis"
	var parts := []
	for item in cost:
		parts.append("%d %s" % [cost[item], ITEM_NAMES[item]])
	return ", ".join(parts)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_R:
			if world.result != SimWorld.Result.PLAYING:
				get_tree().reload_current_scene()
				return
			_build_dir = (_build_dir + (3 if event.shift_pressed else 1)) % 4
			_grid_view.set_build_dir(_build_dir)
		elif event.keycode == KEY_ESCAPE:
			_build_kind = SimGrid.Cell.EMPTY
			_grid_view.set_build_kind(_build_kind)
		elif BUILD_KEYS.has(event.keycode):
			_build_kind = BUILD_KEYS[event.keycode][0]
			if _build_kind == SimGrid.Cell.TOWER:
				_build_tower = BUILD_KEYS[event.keycode][1]
			_grid_view.set_build_kind(_build_kind, _build_tower)
	if _hover_cell == null:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			var existing: SimBuilding = world.buildings.get(_hover_cell)
			if existing is SimFactory:
				world.queue_command({"type": "set_recipe", "cell": _hover_cell,
					"recipe": SimRecipes.next_recipe(existing.recipe)})
			elif _build_kind != SimGrid.Cell.EMPTY:
				world.queue_command({"type": "build", "kind": _build_kind, "cell": _hover_cell,
					"dir": _build_dir, "tower": _build_tower})
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			world.queue_command({"type": "remove", "cell": _hover_cell})
