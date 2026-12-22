extends Node3D
## Owns the simulation, steps it at a fixed tick rate and sends the player's
## actions in as commands. The view and the UI then read the state.

const MAX_TICKS_PER_FRAME := 15  # guard against the "spiral of death" when lagging (enough for 3x speed)
const SPEEDS := [1, 2, 3]
## The monsters run along x (40 tiles, as before); the map is twice as wide across (60).
## Towers placed along the path in the key-art battle, so every look shows up.
const TOWER_SHOWCASE := ["sniper", "deadeye", "bombard", "ranger", "frost", "tremor", "tempest", "thunder",
	"arrow", "splash", "trebuchet", "volley", "rockfall"]
const MAP_SIZE := Vector2i(38, 56)
const MAP_SEED := 1337

var world: SimWorld
var _accum := 0.0
var _profile := false
var _splitter_turn := 0  ## extra quarter turns for a splitter dropped onto a belt
var _prof := {}        ## part -> microseconds summed since the last report
var _prof_frames := 0
var _rig: CameraRig
var _grid_view: GridView
var _monster_view: MonsterView
var _combat_view: CombatView
var _item_view: ItemView
var _thumbs: Thumbnails
var _hud: GameHud
var _audio: GameAudio
var _hover_cell: Variant = null
var _overview := false
var _last_countdown_sec := 0
var _key_art := false
var _key_art_frames := 0
var _world_env: WorldEnvironment
var _sun: DirectionalLight3D

# Player mode: "none", "build" or "demolish".
var _mode := "none"
var _build_id := ""
var _build_dir: int = 0
var _selected: Variant = null
var _paused := false
var _speed_index := 0
var _dragging := false
var _drag_last: Variant = null   ## last tile in a drag
var _drag_reverse := -1  ## belt drag from an input: direction into it, else -1
var _drag_head: Variant = null   ## last tile the current belt/fence drag placed
var _drag_cells := {}             ## tiles placed by the current drag


func _ready() -> void:
	GameSettings.apply(get_tree())
	var args := OS.get_cmdline_user_args()
	# The dev scenes (demo maze, monster gallery) use the small 40x30 map without terrain.
	var loaded := {}
	if GameSession.load_on_start:
		GameSession.load_on_start = false
		var lp := GameSession.load_path
		if lp == "":
			for sv in SimSave.list_saves():
				if sv.ok:
					lp = sv.path
					break
		loaded = SimSave.read_file(lp) if lp != "" else {}
		GameSession.load_path = ""
	if not loaded.is_empty():
		world = SimSave.from_dict(loaded)
		world.auto_waves = false  # waves are always started by hand
	elif "--demo-maze" in args or "--monster-gallery" in args:
		world = SimWorld.new(40, 30)
	else:
		var map_seed := GameSession.map_seed if GameSession.map_seed != 0 else MAP_SEED
		world = SimWorld.new(MAP_SIZE.x, MAP_SIZE.y, SimWaves.default_waves(), map_seed)
		world.difficulty = GameSession.difficulty
		world.endless = true  # keep going until the monsters win
		world.enable_fog()
		world.quests = true  # the quests lead the game
		world.auto_waves = false  # the player starts each wave
	_setup_environment()
	GameSettings.apply_graphics.call_deferred(get_tree())  # once the scene is current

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
	_combat_view.grid_view = _grid_view

	_item_view = ItemView.new()
	add_child(_item_view)
	_item_view.setup(world)
	var charms := TowerItemView.new()
	add_child(charms)
	charms.setup(world)
	_grid_view.set_build_kind(SimGrid.Cell.EMPTY)

	_audio = GameAudio.new()
	add_child(_audio)

	_thumbs = Thumbnails.new()
	add_child(_thumbs)
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = GameHud.new()
	layer.add_child(_hud)
	_hud.setup(world, _thumbs)
	_connect_hud()
	_thumbs.generate(_grid_view)

	# Developer aids: `godot --path . -- --demo-maze [--fast-waves] [--overview] [--monster-gallery]`
	if "--demo-maze" in args:
		_build_demo()
	if "--overview" in args:
		_overview = true
	if "--fast-waves" in args:
		world.wave_gap_ticks = 150  # a new wave every 5 seconds
	if "--monster-gallery" in args:
		_build_gallery()
	if "--key-art" in args:
		_build_key_art()
	for arg in args:  # dev: --walls=x,y;x,y;... places walls (e.g. to look at how they join)
		if arg.begins_with("--walls="):
			world.instant_build = true
			for xy in arg.trim_prefix("--walls=").split(";"):
				var p := xy.split(",")
				world.queue_command({"type": "place_fence", "cell": Vector2i(int(p[0]), int(p[1]))})
			world.step()
	for arg in args:  # dev: --belts=x,y,dir,tier;... lays belts (to look at belt tiers)
		if arg.begins_with("--belts="):
			world.instant_build = true
			world.free_towers = true
			for xy in arg.trim_prefix("--belts=").split(";"):
				var p := xy.split(",")
				world.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(int(p[0]), int(p[1])),
					"dir": int(p[2]), "tower": "t%s" % p[3]})
			world.step()
	for arg in args:  # dev: --place=KIND,x,y,dir;... builds anything (KIND = a SimGrid.Cell name); storehouses come full
		if arg.begins_with("--place="):
			world.instant_build = not "--slow-build" in args  # --slow-build: watch them go up
			world.free_towers = true
			world.tier = maxi(world.tier, 4)  # anything may be placed, whatever its tier
			for spec in arg.trim_prefix("--place=").split(";"):
				var p := spec.split(",")
				world.queue_command({"type": "build", "kind": SimGrid.Cell[p[0]], "cell": Vector2i(int(p[1]), int(p[2])),
					"dir": int(p[3]) if p.size() > 3 else 0})
			world.step()
			for b in world.buildings.values():
				if b is SimStorehouse:
					var only := ""  # dev: --fill=wood fills it with one kind only
					for fa in args:
						if fa.begins_with("--fill="):
							only = fa
					for item in SimStorehouse.ACCEPTS:
						b.stored[item] = 20 if only == "" or BuildCatalog.ITEM_NAMES[item].to_lower() == only.trim_prefix("--fill=") else 0
	if "--probe-2x2" in args:  # dev: print where a 2×2 building fits
		var ok := []
		for y in world.grid.height:
			for x in world.grid.width:
				if world.can_build(Vector2i(x, y), SimGrid.Cell.SMELTER, 0):
					ok.append(Vector2i(x, y))
		print("2x2 mid: ", ok.filter(func(v): return v.x > 18 and v.x < 30 and v.y > 6 and v.y < 14).slice(0, 12))
		print("2x2 fits: ", ok.size(), " at 33,12: ", world.can_build(Vector2i(33, 12), SimGrid.Cell.SMELTER, 0), " afford ", world.can_afford(SimGrid.Cell.SMELTER), " tier ", world.tier)
		for b in world.buildings.values():
			if b is SimSmelter or b is SimWorkshop:
				print("big building at ", b.cell, " ", b)
	for a in args:  # dev: --fx-test=storm|tempest|thunder fires that effect over and over
		if str(a).begins_with("--fx-test="):
			var kind := str(a).get_slice("=", 1)
			if world.fog:  # see the effect in daylight, not under the fog of war
				world.revealed.fill(1)
				world.reveal_version += 1
			var ft := Timer.new()
			ft.wait_time = 0.25
			ft.autostart = true
			ft.timeout.connect(func() -> void:
				var c := Vector3(20, 0, 15)
				var pts: Array[Vector3] = [c + Vector3(0, 2.6, 0), c + Vector3(2.5, 0.55, 1.0), c + Vector3(3.5, 0.55, 3.0), c + Vector3(1.5, 0.55, 4.0)]
				if kind == "storm":
					_combat_view._tornado_run(Vector3(c.x, 0, c.z), Vector3(c.x + 4.0, 0, c.z + 2.0))
				elif kind == "tremor":
					_combat_view._tremor(Vector3(c.x, 0, c.z), 3.0)
				elif kind == "tempest":
					_combat_view._beam(pts)
				else:
					_combat_view._thunder(pts))
			add_child(ft)
	if "--tower-lineup" in args:  # dev: every tower type side by side, close up
		_build_tower_lineup()
	if "--battle" in args:  # dev: the key-art battle, but playable (used with --profile)
		_build_key_art(false)
		world.wave_gap_ticks = 300
	if "--maze" in args:  # dev: a full maze with towers, belts and waves under way
		_build_maze_scene()
	_profile = "--profile" in args
	if _profile:
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # see the real frame rate
	for arg in args:
		if arg.begins_with("--quality="):  # dev: try a graphics quality without changing settings
			GameSettings.quality = arg.trim_prefix("--quality=")
	if "--force-defeat" in args:  # dev: lose immediately, to look at the defeat screen
		world.lives = 0
	if "--force-victory" in args:  # dev: win at once, to look at the victory screen
		world.result = SimWorld.Result.WON
	if "--veteran" in args:  # dev: every tower starts with 35 kills (level 3), to look at levels
		world.step()
		for t in world.towers:
			t.kills = 35
	for arg in args:  # dev: --open-category[=Defense] shows a row of the hotkey bar
		if arg.begins_with("--open-category"):
			_hud.open_category(arg.get_slice("=", 1) if "=" in arg else "Production")
	if "--open-build" in args:
		_hud.open_build_menu(true)
	if "--tier1" in args:  # dev: the demo at tier 1, to see the Town Hall upgrade
		world.tier = 1
	for arg in args:  # dev: --demolish-at=x,y removes that building after 3.45 s (to see the collapse)
		if arg.begins_with("--demolish-at="):
			var xy := arg.trim_prefix("--demolish-at=").split(",")
			var dc := Vector2i(int(xy[0]), int(xy[1]))
			get_tree().create_timer(3.45).timeout.connect(func(): _demolish(dc))
	for arg in args:  # dev: --shot=<file.png> saves a screenshot after 4 s and quits
		if arg.begins_with("--shot="):
			var path: String = arg.trim_prefix("--shot=")
			var delay := 4.0
			for da in args:
				if da.begins_with("--shot-delay="):
					delay = float(da.trim_prefix("--shot-delay="))
			get_tree().create_timer(delay).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png(path)
				get_tree().quit())
	for arg in args:
		if arg.begins_with("--select="):  # e.g. --select=13,23 shows the building on that tile
			var xy := arg.trim_prefix("--select=").split(",")
			_select(Vector2i(int(xy[0]), int(xy[1])))

	_rig = CameraRig.new()
	_rig.position = Vector3(world.grid.width / 2.0, 0, world.grid.height / 2.0)
	_rig.bounds_max = Vector2(world.grid.width, world.grid.height)
	add_child(_rig)
	_hud.camera = _rig.camera
	if not _key_art and (not "--shot" in str(args) or "--weather" in str(args)):  # dynamic weather: short nights, some rain
		var weather := Weather.new()
		add_child(weather)
		weather.setup(_world_env.environment, _sun, _rig)
	for arg in args:  # dev: --look=x,y[,zoom] centres the camera on a tile, zoomed in
		if arg.begins_with("--look="):
			var lp := arg.trim_prefix("--look=").split(",")
			_rig.position = Vector3(float(lp[0]) + 0.5, 0, float(lp[1]) + 0.5)
			_rig.camera.size = float(lp[2]) if lp.size() > 2 else 7.0
	if _overview:
		_rig.camera.size = 36.0
	if not loaded.is_empty():
		var cam: Array = loaded.get("extra", {}).get("camera", [])
		if cam.size() == 3:
			_rig.position = Vector3(cam[0], 0, cam[1])
			_rig.camera.size = cam[2]
		_paused = true  # resume when the player is ready
		_hud.show_toast("Game loaded – press Space to continue", false)
	_audio.play_music("build")


func _connect_hud() -> void:
	_hud.build_chosen.connect(_choose_build)
	_hud.demolish_toggled.connect(func(): _set_mode("none" if _mode == "demolish" else "demolish"))
	_hud.rotate_pressed.connect(func(): _rotate(1))
	_hud.cancel_pressed.connect(_cancel)
	_hud.pause_toggled.connect(_toggle_pause)
	_hud.speed_cycled.connect(func(): _cycle_speed(1))
	_hud.speed_selected.connect(func(sp: int):
		_speed_index = SPEEDS.find(sp)
		_hud.show_toast("Speed %d×" % sp, false))
	_hud.mute_toggled.connect(func(): _audio.toggle_mute())
	_hud.recipe_chosen.connect(func(cell: Vector2i, recipe: String):
		world.queue_command({"type": "set_recipe", "cell": cell, "recipe": recipe})
		_audio.play("click"))
	_hud.close_selected.connect(func(): _select(null))
	_hud.demolish_selected.connect(func():
		if _selected != null:
			_demolish(_selected)
			_select(null))
	_hud.restart_pressed.connect(func(): get_tree().reload_current_scene())
	_hud.quit_pressed.connect(_quit_to_title)
	_hud.save_pressed.connect(_save_game)
	_hud.load_pressed.connect(_load_game)
	_hud.next_wave_pressed.connect(_call_next_wave)
	_hud.item_take.connect(_take_item)
	_hud.item_drag_start.connect(func(where: String, cell: Vector2i): _start_carry(where, cell))
	_hud.item_slot_clicked.connect(func(cell: Vector2i):
		if _mode == "carry":
			_drop_carry(cell))
	_hud.inventory_grab.connect(_grab_from_inventory)
	_hud.inventory_release.connect(_release_inventory_drag)
	_hud.card_picked.connect(_pick_card)
	_hud.tier_up_pressed.connect(func():
		var hall := world.town_hall()
		if world.waves_cleared < world.tier_wave_needed():
			_hud.show_toast("Beat wave %d first." % world.tier_wave_needed())
			return
		if hall == null or not hall.can_pay(world.next_tier_cost()):
			_hud.show_toast("Deliver the resources to the Town Hall first.")
			return
		world.queue_command({"type": "tier_up"})
		_hud.show_toast("Town Hall upgraded to Tier %d!" % (world.tier + 1), false)
		_audio.play("build"))
	_hud.miner_upgrade.connect(func(cell: Vector2i):
		var m := world.building_at(cell) as SimMiner
		if m == null or m.level >= 2:
			return
		if not world.can_pay(m.upgrade_cost()):
			_hud.show_toast("Not enough resources in your storehouses.")
			return
		world.queue_command({"type": "upgrade_miner", "cell": cell})
		_audio.play("build"))
	_hud.research_chosen.connect(func(stat: String):
		if world.research.get(stat, 0) >= SimAcademy.MAX_LEVEL:
			return
		world.queue_command({"type": "research_target", "stat": stat})
		_hud.show_toast("Researching %s – deliver the resources to the academy" % SimAcademy.STATS[stat].name, false)
		_audio.play("click"))
	_hud.upgrade_chosen.connect(func(cell: Vector2i, to: String):
		if world.tier < SimTowerTypes.TYPES[to].get("tier", 2):
			_hud.show_toast("Tower upgrades require Tier 2 – upgrade your Town Hall.")
			return
		var cost := world.upgrade_cost(to)
		if not world.can_pay(cost):
			_hud.show_toast("Not enough minerals in your storehouses.")
			return
		world.queue_command({"type": "upgrade", "cell": cell, "to": to})
		_hud.show_toast("Upgraded to %s" % SimTowerTypes.TYPES[to].name, false)
		_select(null)  # the panel closes once the upgrade is chosen
		_audio.play("build"))
	_hud.begin_pressed.connect(func():
		_paused = false
		_audio.play("click"))


## Test maze with two ready-made production chains (node -> mine -> belt -> factory -> belt -> tower).
func _build_demo() -> void:
	world.prep_ticks = 60  # short build time
	world.free_towers = true  # the demo's towers are built immediately, before there are minerals
	world.tier = 2  # the demo shows tier 2 buildings (armory, belt bridge)
	for x in [11, 21, 33]:
		var gap_top: bool = x == 21
		for y in range(2, 28):
			if (gap_top and y > 4) or (not gap_top and y < 25):
				world.queue_command({"type": "place_fence", "cell": Vector2i(x, y)})
	for fc in [Vector2i(26, 12), Vector2i(27, 12), Vector2i(28, 12), Vector2i(28, 13), Vector2i(28, 14)]:
		world.queue_command({"type": "place_fence", "cell": fc})  # a wall corner, to see one
	var C := SimGrid.Cell
	for b in [
		# Stone -> boulder factory -> splash tower.
		[C.MINER, Vector2i(7, 22), 0], [C.BELT, Vector2i(8, 22), 0], [C.FACTORY, Vector2i(9, 22), 3],
		[C.BELT, Vector2i(9, 21), 3],
		# Wood -> arrow factory ...
		[C.HARVESTER, Vector2i(7, 6), 0], [C.BELT, Vector2i(8, 6), 1], [C.BELT, Vector2i(8, 7), 1],
		[C.FACTORY, Vector2i(8, 8), 1], [C.BELT, Vector2i(8, 9), 1],
		# ... through a splitter to three arrow towers.
		[C.SPLITTER, Vector2i(8, 10), 1], [C.TOWER, Vector2i(8, 11), 0], [C.BELT, Vector2i(9, 10), 0],
		[C.TOWER, Vector2i(10, 10), 0], [C.TOWER, Vector2i(7, 10), 0],
		# Two wood mines feeding one arrow factory.
		[C.HARVESTER, Vector2i(13, 19), 1], [C.BELT, Vector2i(13, 20), 1], [C.BELT, Vector2i(13, 21), 1],
		[C.BELT, Vector2i(13, 22), 1], [C.FACTORY, Vector2i(13, 23), 2],
		[C.HARVESTER, Vector2i(17, 25), 2], [C.BELT, Vector2i(16, 25), 2],
		[C.BELT, Vector2i(15, 25), 2], [C.BELT, Vector2i(14, 25), 3], [C.BELT, Vector2i(14, 24), 3],
		[C.BELT, Vector2i(14, 23), 2], [C.BELT, Vector2i(12, 23), 1],
		# A second line that crosses the first on a belt bridge at (13, 21).
		[C.HARVESTER, Vector2i(12, 19), 1], [C.BELT, Vector2i(12, 20), 1], [C.BELT, Vector2i(12, 21), 0],
		[C.BRIDGE, Vector2i(13, 21), 0], [C.BELT, Vector2i(14, 21), 0], [C.BELT, Vector2i(15, 21), 0],
		[C.TOWER, Vector2i(16, 21), 0],
	]:
		world.queue_command({"type": "build", "kind": b[0], "cell": b[1], "dir": b[2]})
	world.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(9, 20), "tower": "splash"})
	world.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(12, 24), "tower": "arrow"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(9, 22), "recipe": "boulders"})
	for fc in [Vector2i(8, 8), Vector2i(13, 23)]:
		world.queue_command({"type": "set_recipe", "cell": fc, "recipe": "arrows"})
	world.queue_command({"type": "build", "kind": C.TOWN_HALL, "cell": Vector2i(4, 15)})
	world.queue_command({"type": "build", "kind": C.ACADEMY, "cell": Vector2i(16, 14), "dir": 0})
	world.queue_command({"type": "build", "kind": C.ARMORY, "cell": Vector2i(16, 18), "dir": 0})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(16, 18), "recipe": "fire_arrows"})
	# Late-game things: a Slow and a Storm Tower, an Item Forger, water from a pond.
	world.tier = 5
	world.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(24, 20), "tower": "slow"})
	world.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(24, 23), "tower": "storm"})
	world.queue_command({"type": "build", "kind": C.WORKSHOP, "cell": Vector2i(25, 16), "dir": 0})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(25, 16), "recipe": "power"})
	world.queue_command({"type": "build", "kind": C.SMELTER, "cell": Vector2i(26, 7), "dir": 0})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(26, 7), "recipe": "iron_bars"})
	for wc in [Vector2i(30, 4), Vector2i(31, 4), Vector2i(30, 5), Vector2i(31, 5)]:
		world.grid.set_cell(wc, C.WATER)
	world.queue_command({"type": "build", "kind": C.PUMP, "cell": Vector2i(29, 4), "dir": 3})  # its wheel in the pond
	for pc in [Vector2i(28, 4), Vector2i(27, 4), Vector2i(27, 5)]:
		world.queue_command({"type": "build", "kind": C.PIPE, "cell": pc})
	world.instant_build = true  # the demo starts finished; what the player builds takes time
	world.step()
	world.instant_build = false
	for ic in [[Vector2i(8, 11), "storm"], [Vector2i(10, 10), "power"], [Vector2i(7, 10), "frostwave"], [Vector2i(16, 21), "meteor"], [Vector2i(10, 12), "plague"]]:
		var tw := world.building_at(ic[0]) as SimTower
		if tw != null:
			tw.item = ic[1]
			tw.recompute()
	world.ground_items[Vector2i(23, 8)] = "crit"
	world.ground_items[Vector2i(25, 9)] = "bounce"
	world.ground_items[Vector2i(24, 10)] = "plague"
	world.inventory.assign(["range", "multishot"])


## Dev helper: every tower type in two rows on open ground, seen close up from the front.
func _build_tower_lineup() -> void:
	world.instant_build = true
	world.free_towers = true
	world.infinite_ammo = true  # no "out of ammo" markers
	world.tier = 5
	var types: Array = ["arrow", "volley", "ranger", "splash", "trebuchet", "rockfall", "sniper",
		"deadeye", "bombard", "slow", "frost", "tremor", "storm", "tempest", "thunder"]
	const PER_ROW := 5
	const GAP := 3
	for y in range(2, world.grid.height - 3 * GAP):
		for x0 in range(1, world.grid.width - PER_ROW * GAP):
			var ok := true
			for r in 3:
				for i in PER_ROW:
					if not world.can_build(Vector2i(x0 + i * GAP, y + r * GAP), SimGrid.Cell.TOWER):
						ok = false
			if not ok:
				continue
			for i in types.size():
				var c := Vector2i(x0 + (i % PER_ROW) * GAP, y + (i / PER_ROW) * GAP)
				world.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": types[i]})
				var label := Label3D.new()
				label.text = SimTowerTypes.TYPES[types[i]].name
				label.font_size = 64
				label.outline_size = 16
				label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
				label.no_depth_test = true
				label.position = Vector3(c.x + 0.5, 0.15, c.y + 1.45)
				add_child(label)
			world.step()
			var cam := Camera3D.new()
			cam.fov = 40
			add_child(cam)
			var mid := Vector3(x0 + (PER_ROW - 1) * GAP / 2.0 + 0.5, 0.8, y + GAP + 0.5)
			cam.position = mid + Vector3(0, 15.0, 11.0)  # steep, so the rows do not hide each other
			cam.look_at(mid, Vector3.UP)
			get_tree().create_timer(0.3).timeout.connect(func():  # after the camera rig took over
				cam.make_current()
				_hud.visible = false)
			return


## Dev helper: stage a dramatic scene for the title screen still and save it as a PNG.
## A battle on the real map – towers on good spots, monsters from many waves on the
## path – then a low perspective camera under a smoky sky. Run without --headless.
func _build_key_art(for_key_art := true) -> void:
	_battle_rules(25)
	world.queue_command({"type": "next_wave_now"})
	world.step()
	var path := world.flow.path_from(world.spawn_cell)
	var on_path := {}
	for c in path:
		on_path[c] = true
	var spots := []
	for i in range(5, path.size() - 5, 3):  # towers on both sides, close together
		var placed := 0
		for d in [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(0, 2), Vector2i(0, -2)]:
			var c: Vector2i = path[i] + d
			if placed < 2 and not on_path.has(c) and not spots.has(c) and world.can_build(c, SimGrid.Cell.TOWER):
				spots.append(c)
				placed += 1
	for i in spots.size():
		var type: String = TOWER_SHOWCASE[i % TOWER_SHOWCASE.size()]
		world.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": spots[i], "tower": type})
	for i in 30 * 16:  # let the battle develop; send waves often so the path is crowded
		if i % 45 == 0 and world.wave_starts.size() < 10:
			world.wave_starts.append(world.tick)  # overlapping waves (the button would wait)
		world.step()
	world.instant_build = false
	_key_art = for_key_art


## Everything free, built at once and in full view, with tougher monsters so that the path
## stays crowded.
func _battle_rules(hp_factor: int) -> void:
	world.instant_build = true
	world.infinite_ammo = true
	world.free_towers = true
	world.tier = 5  # every tower look may be shown
	if world.fog:  # the whole battlefield in view: no fog of war
		world.revealed.fill(1)
		world.reveal_version += 1
	world.wave_gap_ticks = 200
	var tough: Array[Dictionary] = []
	for wv in world.waves:
		var d: Dictionary = wv.duplicate()
		d.hp = d.hp * hp_factor
		tough.append(d)
	world.waves = tough


## Dev helper: a finished maze on the standard map (seed 1337), the way a good player builds
## one: a sealed box before the pass, using the pond, whose walls make the monsters walk back
## and forth. Towers stand in the walls, so each reaches the lanes on both sides; slowing and
## splash towers sit at the U-turns. Ammo lines and a small base lie beside it.
const MAZE_WALLS := [  # [from, to], both ends included
	[Vector2i(6, 18), Vector2i(22, 18)], [Vector2i(6, 32), Vector2i(26, 32)], [Vector2i(6, 21), Vector2i(6, 32)],
	[Vector2i(9, 19), Vector2i(9, 29)], [Vector2i(12, 21), Vector2i(12, 31)], [Vector2i(15, 19), Vector2i(15, 23)],
	[Vector2i(20, 21), Vector2i(20, 31)], [Vector2i(23, 19), Vector2i(23, 29)],
]
const MAZE_TOWERS := {
	Vector2i(9, 29): "slow", Vector2i(12, 21): "frost", Vector2i(20, 21): "tremor", Vector2i(23, 29): "rockfall",
	Vector2i(9, 20): "arrow", Vector2i(9, 23): "volley", Vector2i(9, 26): "ranger", Vector2i(12, 24): "sniper",
	Vector2i(12, 27): "arrow", Vector2i(12, 30): "splash", Vector2i(15, 21): "tempest", Vector2i(20, 24): "thunder",
	Vector2i(20, 27): "bombard", Vector2i(20, 30): "deadeye", Vector2i(23, 20): "storm", Vector2i(23, 23): "arrow",
	Vector2i(23, 26): "volley", Vector2i(6, 24): "arrow", Vector2i(6, 28): "trebuchet", Vector2i(6, 32): "splash",
	Vector2i(8, 32): "arrow", Vector2i(11, 32): "arrow", Vector2i(14, 32): "volley", Vector2i(17, 32): "slow",
	Vector2i(8, 18): "arrow", Vector2i(13, 18): "sniper", Vector2i(18, 18): "frost", Vector2i(22, 32): "splash",
}


func _build_maze_scene() -> void:
	_battle_rules(9)
	for c in MAZE_TOWERS:
		world.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": MAZE_TOWERS[c]})
	for run in MAZE_WALLS:
		var step: Vector2i = (run[1] - run[0]).sign()
		var c: Vector2i = run[0]
		while true:
			if not MAZE_TOWERS.has(c):
				world.queue_command({"type": "place_fence", "cell": c})
			if c == run[1]:
				break
			c += step
	var C := SimGrid.Cell
	for b in [
		# Wood -> arrows -> along the bottom wall, a splitter at each tower.
		[C.HARVESTER, 12, 35, 2], [C.BELT, 11, 35, 2], [C.FACTORY, 10, 35, 2], [C.BELT, 8, 35, 3], [C.BELT, 8, 34, 3],
		[C.SPLITTER, 8, 33, 3], [C.BELT, 9, 33, 0], [C.BELT, 10, 33, 0], [C.SPLITTER, 11, 33, 0], [C.BELT, 12, 33, 0],
		[C.BELT, 13, 33, 0], [C.SPLITTER, 14, 33, 0], [C.BELT, 15, 33, 0], [C.BELT, 16, 33, 0], [C.BELT, 17, 33, 3],
		# Stone -> boulders -> the splash tower in the corner.
		[C.MINER, 6, 40, 3], [C.BELT, 6, 39, 3], [C.BELT, 6, 38, 3], [C.FACTORY, 6, 37, 3], [C.BELT, 6, 35, 3],
		[C.BELT, 6, 34, 3], [C.BELT, 6, 33, 3],
		# Wood and stone to a storehouse, and the base round it.
		[C.HARVESTER, 13, 36, 0], [C.BELT, 14, 36, 0], [C.BELT, 15, 36, 0], [C.BELT, 16, 36, 1], [C.BELT, 16, 37, 1],
		[C.STOREHOUSE, 16, 38, 1], [C.MINER, 7, 41, 0], [C.BELT, 8, 41, 0], [C.BELT, 9, 41, 0], [C.BELT, 10, 41, 0],
		[C.BELT, 11, 41, 0], [C.BELT, 12, 41, 0], [C.BELT, 13, 41, 0], [C.BELT, 14, 41, 0], [C.BELT, 15, 41, 0],
		[C.BELT, 16, 41, 3], [C.BELT, 16, 40, 3], [C.BELT, 16, 39, 3],
		[C.TOWN_HALL, 20, 37, 0], [C.ACADEMY, 10, 37, 0], [C.ARMORY, 20, 41, 0], [C.SMELTER, 11, 43, 0],
	]:
		world.queue_command({"type": "build", "kind": b[0], "cell": Vector2i(b[1], b[2]), "dir": b[3]})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(10, 35), "recipe": "arrows"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(6, 37), "recipe": "boulders"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(20, 41), "recipe": "fire_arrows"})
	world.step()
	world.instant_build = false
	for i in 30 * 55:  # monsters all the way through the maze
		if i % 130 == 0 and world.wave_starts.size() < 9:
			world.wave_starts.append(world.tick)
		world.step()


func _setup_key_art_camera() -> void:
	_hud.visible = false
	_monster_view.show_bars = false
	var path := world.flow.path_from(world.spawn_cell)
	var near: Vector2i = path[path.size() / 5]
	var far: Vector2i = path[path.size() * 3 / 4]
	var look_at_pt := Vector3(far.x + 0.5, 0.0, far.y + 0.5).lerp(Vector3(near.x + 0.5, 0, near.y + 0.5), 0.55)
	var cam := Camera3D.new()
	cam.fov = 50
	cam.far = 250
	add_child(cam)
	# Behind and above the near end of the path, looking along it toward the far end and the sky.
	var along := (Vector3(far.x, 0, far.y) - Vector3(near.x, 0, near.y)).normalized()
	# Steep enough that no horizon shows: the battle fills the whole picture.
	cam.position = Vector3(near.x + 0.5, 0, near.y + 0.5) - along * 6.0 + Vector3(0, 13.0, 0)
	cam.look_at(look_at_pt + Vector3(0, -2.0, 0), Vector3.UP)
	cam.make_current()
	# Low, orange back light from the far end for drama.
	for child in get_children():
		if child is DirectionalLight3D:
			child.light_color = Color(1.0, 0.62, 0.4)
			child.light_energy = 1.6
			child.look_at_from_position(Vector3.ZERO, -along + Vector3(0, -0.35, 0), Vector3.UP)
			child.rotation.x = deg_to_rad(-14)
	# A smoky, burning sky for the key art.
	var env := _world_env.environment
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.08, 0.08, 0.1)
	sky_mat.sky_horizon_color = Color(0.55, 0.28, 0.14)
	sky_mat.ground_horizon_color = Color(0.3, 0.18, 0.12)
	sky_mat.ground_bottom_color = Color(0.05, 0.05, 0.05)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.fog_density = 0.012  # a light haze, so the battle stays crisp
	env.fog_light_color = Color(0.5, 0.29, 0.18)
	env.fog_sky_affect = 0.6
	env.ambient_light_energy = 0.7


func _save_key_art() -> void:
	var img := get_viewport().get_texture().get_image()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://assets/ui"))
	img.save_png(ProjectSettings.globalize_path("res://assets/ui/title_backdrop.png"))
	print("Saved key art to res://assets/ui/title_backdrop.png")
	get_tree().quit()


## Developer aid: all ten monster types standing still in a row, for reviewing their looks.
func _build_gallery() -> void:
	world.prep_ticks = 1 << 30  # no waves
	for i in world.waves.size():
		var m := SimMonster.new(100000 + i, Vector2i(14 + i * 2 - (i / 5) * 10, 13 + (i / 5) * 4), 0, 100)
		m.wave = i
		m.hp = 60  # shows the HP bar
		world.monsters.append(m)


func _exit_tree() -> void:
	Models.clear_cache()


func _setup_environment() -> void:
	# Dark fantasy in the spirit of Diablo: earthy and desaturated, deep cool shadows, warm
	# highlights, magic that glows, and a heavy vignette that pulls the eye to the middle.
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.62, 0.7)  # soft fill: bright, friendly shadows
	env.ambient_light_energy = 0.66
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.92  # a touch under 1: highlights keep their colour
	env.ssao_enabled = true
	env.ssao_radius = 1.0  # soft shade where things meet the ground, no dark lines round every stone
	env.ssao_intensity = 1.3
	env.ssao_detail = 0.0
	env.ssao_sharpness = 0.6
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 1.0
	env.fog_enabled = true
	env.fog_light_color = Color(0.3, 0.3, 0.33)
	env.fog_density = 0.004
	env.fog_sky_affect = 0.0
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.08
	env.adjustment_contrast = 1.08
	env.adjustment_brightness = 1.0
	# Grade: bright and warm, goblin-workshop cheerful (a curve per channel).
	var grade := Gradient.new()
	grade.set_color(0, Color(0.02, 0.02, 0.03))
	grade.set_color(1, Color(1.0, 0.97, 0.9))
	grade.add_point(0.5, Color(0.53, 0.51, 0.46))
	var lut := GradientTexture1D.new()
	lut.gradient = grade
	env.adjustment_color_correction = lut
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_world_env = we

	# The sun stands to the left of the camera: every shape gets a lit and a shaded side, and its
	# shadow falls beside it instead of hiding behind it.
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -20, 0)
	sun.light_color = Color(1.0, 0.93, 0.8)  # high, warm afternoon sun
	sun.light_energy = 1.75
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.6
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.2
	# One shadow map is enough: the camera only sees a thin slice of depth (see CameraRig).
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.light_angular_distance = 0.0
	add_child(sun)
	_sun = sun
	var vig_layer := CanvasLayer.new()  # under the HUD, over the 3D view
	vig_layer.layer = -1
	var vig := ColorRect.new()
	vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = load("res://view/shaders/vignette.gdshader")
	vig.material = vm
	vig_layer.add_child(vig)
	add_child(vig_layer)


func _process(delta: float) -> void:
	if _key_art:
		_key_art_frames += 1
		if _key_art_frames == 2:
			_setup_key_art_camera()
		elif _key_art_frames == 90:  # let shaders, particles and animations settle
			_save_key_art()
	var speed: int = SPEEDS[_speed_index]
	# The game stops when it is won or lost (the end screen shows; nothing counts down).
	var pace := 0.0
	if not _paused and world.card_offer.is_empty() and not _hud.is_menu_open() and not _hud.is_intro_open() and world.result == SimWorld.Result.PLAYING:
		pace = speed
	_accum += delta * pace
	var ticks := 0
	var t0 := Time.get_ticks_usec()
	var t_events := 0
	while _accum >= SimWorld.TICK_SECONDS and ticks < MAX_TICKS_PER_FRAME:
		world.step()
		var te := Time.get_ticks_usec()
		_combat_view.play_events(world.events)
		_monster_view.note_events(world.events)
		_audio.play_events(world.events)
		t_events += Time.get_ticks_usec() - te
		_accum -= SimWorld.TICK_SECONDS
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accum = 0.0
	# In a pause you can still build, upgrade and demolish, and see it happen.
	var ordered := ticks == 0 and world.has_commands() and world.result == SimWorld.Result.PLAYING
	if ordered:
		world.apply_commands()
		_combat_view.play_events(world.events)
		_monster_view.note_events(world.events)
		_audio.play_events(world.events)
	if _profile:
		_prof["max_ticks"] = maxi(_prof.get("max_ticks", 0), ticks * 120000)
	var t1 := Time.get_ticks_usec()
	_prof_add("sim", t1 - t0 - t_events)
	_prof_add("events", t_events)
	if ticks > 0 or ordered:
		_grid_view.sync()
	var t2 := Time.get_ticks_usec()
	_prof_add("grid_sync", t2 - t1)
	var alpha := clampf(_accum / SimWorld.TICK_SECONDS, 0.0, 1.0)
	_monster_view.draw(alpha, pace)
	var t3 := Time.get_ticks_usec()
	_prof_add("monsters", t3 - t2)
	_combat_view.draw(alpha)
	var t4 := Time.get_ticks_usec()
	_prof_add("combat", t4 - t3)
	_item_view.draw(alpha)
	var t5 := Time.get_ticks_usec()
	_prof_add("items", t5 - t4)
	_grid_view.draw(alpha, pace)
	var t6 := Time.get_ticks_usec()
	_prof_add("grid_draw", t6 - t5)
	# A tick sound for every second of the countdown.
	var cd := world.countdown_ticks()
	var cd_sec := ceili(cd / float(SimWorld.TICK_RATE)) if cd > 0 else 0
	if cd_sec != _last_countdown_sec and cd_sec > 0:
		_audio.play("click")
	_last_countdown_sec = cd_sec
	_audio.set_music_state("wave" if world.waves_started() > 0 and not world.monsters.is_empty() else "build")

	var p = _rig.mouse_ground_point()
	_hover_cell = GridView.world_to_cell(p) if p != null and not _hud.is_mouse_over_ui() else null
	if _build_id in ["belt", "belt2", "belt3", "miner", "factory", "splitter", "storehouse", "wall_hole", "bridge"] and not _dragging and _hover_cell != null:
		_grid_view.set_build_dir(_place_dir(_hover_cell))
	# Holding a faster belt over an older line: the whole line lights up, a click upgrades it.
	_upgrade_line = _belt_line_to_upgrade(_hover_cell) if _mode == "build" and not _dragging else []
	_grid_view.set_line_marks(_upgrade_line)
	_grid_view.demolish_mode = _mode == "demolish"
	GameSettings.set_demolish_cursor(_mode == "demolish")
	_grid_view.set_hover(_hover_cell)
	_grid_view.set_selected(_selected)
	var t7 := Time.get_ticks_usec()
	_hud.refresh({
		"paused": _paused, "speed": speed, "muted": _audio.muted, "mode": _mode, "carry_item": _carry.get("item", ""), "carry_slot": _carry.cell.x if _carry.get("from", "") == "inventory" else -1,
		"build_id": _build_id, "dir": _build_dir, "selected": _selected,
		"hover_text": _hover_info(),
	}, delta)
	_prof_add("hud", Time.get_ticks_usec() - t7)
	if _profile:
		_prof["worst_frame"] = maxi(_prof.get("worst_frame", 0), int(delta * 1000000.0 * 120))
		_prof_frames += 1
		if _prof_frames == 120:
			var parts := []
			for k in _prof:
				parts.append("%s %.2f" % [k, _prof[k] / 120000.0])
			print("PROFILE gpu %.2f ms  fps %d  draw_calls %d  objects %d  monsters %d  ms/frame: %s" % [
				RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()),
				Engine.get_frames_per_second(),
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME),
				world.monsters.size(), "  ".join(parts)])
			print("  nodes: grid %d  monsters %d  combat %d  total %d" % [_grid_view.get_child_count(),
				_monster_view.get_child_count(), _combat_view.get_child_count(), get_tree().get_node_count()])
			_prof.clear()
			_prof_frames = 0


func _prof_add(part: String, usec: int) -> void:
	if _profile:
		_prof[part] = _prof.get(part, 0) + usec


## Short text about the tile under the mouse, when nothing is selected.
func _hover_info() -> String:
	if _hover_cell == null or not world.grid.in_bounds(_hover_cell):
		return ""
	var c: Vector2i = _hover_cell
	var id := BuildCatalog.id_for(world, c)
	if id != "":
		return "%s – click for details." % BuildCatalog.info(id).name
	match world.grid.get_cell(c):
		SimGrid.Cell.ROCK, SimGrid.Cell.WATER: return ""
	if world.ground_items.has(c):
		var gi: String = world.ground_items[c]
		return "%s – %s. Click to pick it up." % [SimItems.item_name(gi), SimItems.ITEMS[gi].effect]
	match world.grid.get_resource(c):
		SimGrid.Ore.AETHER:
			return "Aether – mining it requires Town Hall Tier 4." if world.tier < 4 \
				else "Aether – mine it for aether ammo, aether items and Tier 5."
		SimGrid.Ore.IRON:
			return "Iron – mining it requires Town Hall Tier 3." if world.tier < 3 else "Iron – smelt it into bars and steel."
		SimGrid.Ore.MINERAL:
			return "Minerals – the only node on the map. Store them to upgrade towers." if world.tier >= 2 \
				else "Minerals – mining them requires Town Hall Tier 2."
		SimGrid.Ore.WOOD: return "Wood – build a harvester here (wood → arrows)."
		SimGrid.Ore.STONE: return "Stone – build a mine here (stone → boulders)."
	return ""


# ------------------------------------------------------------------ modes

func _set_mode(mode: String) -> void:
	_mode = mode
	if mode != "carry":
		_carry = {}
	if mode != "build":
		_build_id = ""
		_grid_view.set_build_kind(SimGrid.Cell.EMPTY)
	if mode == "demolish":
		_select(null)


func _choose_build(id: String) -> void:
	var e := BuildCatalog.by_id(id)
	if e.is_empty():
		return
	_mode = "build"
	_build_id = id
	_manual_dir = false  # the automatic direction again, until R is pressed
	_select(null)
	_grid_view.set_build_kind(e.kind, e.tower if e.tower != "" else "arrow")
	_grid_view.set_build_dir(_build_dir)
	_hud.open_build_menu(false)
	_audio.play("click")


func _cancel() -> void:
	if _hud.is_build_menu_open():
		_hud.open_build_menu(false)
	elif _mode != "none":
		_set_mode("none")
	elif _selected != null:
		_select(null)
	elif _hud.is_category_open():
		_hud.close_category()


func _select(c: Variant) -> void:
	if c != null and world.grid.in_bounds(c):
		var big := world.building_at(c)
		if big != null:
			c = big.cell  # any tile of a large building selects the building
	_selected = c


func _rotate(step: int) -> void:
	if _mode != "build":
		# Not building: R turns the belt under the mouse (or the selected one) a quarter turn.
		var c: Variant = _hover_cell if _hover_cell != null and world.building_at(_hover_cell) is SimBelt else _selected
		if c != null and world.grid.in_bounds(c):
			var br: SimBelt = world.bridges.get(c)
			var bl := br if br != null else world.building_at(c) as SimBelt
			if bl != null:
				var nd := posmod(bl.dir + step, 4)
				for k in 3:  # skip a way that would point straight into another belt
					if br != null or not world.belt_faces_belt(c, nd):
						break
					nd = posmod(nd + step, 4)
				world.queue_command({"type": "rotate", "cell": c, "dir": nd, "bridge": br != null})
				_audio.play("click")
		return
	_build_dir = posmod(_build_dir + step, 4)
	_manual_dir = true  # the player turned it: their way wins over the automatic one
	_splitter_turn = posmod(_splitter_turn + step, 4)
	_grid_view.set_build_dir(_build_dir)


func _save_game() -> void:
	var extra := {"camera": [_rig.position.x, _rig.position.z, _rig.camera.size]}
	if SimSave.save_file(world, extra):
		_hud.show_toast("Game saved", false)
		_audio.play("click")
	else:
		_hud.show_toast("Could not save the game")


func _load_game() -> void:
	if not SimSave.has_save():
		_hud.show_toast("There is no saved game yet")
		return
	GameSession.load_on_start = true
	get_tree().reload_current_scene()


func _quit_to_title() -> void:
	if ResourceLoader.exists("res://game/title.tscn"):
		get_tree().change_scene_to_file("res://game/title.tscn")
	else:
		get_tree().quit()


func _call_next_wave() -> void:
	if world.waves_started() < world.waves.size():
		world.queue_command({"type": "next_wave_now"})
		_audio.play("click")


## Carrying a tower item from the inventory: dropped on a tower (or open ground) where the
## mouse is let go, or with the next click if the slot was only clicked.
var _carry := {}  # {"from": "inventory", "cell": Vector2i(slot, 0), "item": String}


## Moves an item from a tower, the Item Forger or the ground into the inventory.
func _take_item(where: String, cell: Vector2i) -> void:
	if world.item_at(where, cell) == "":
		return
	if world.inventory.size() >= SimWorld.INVENTORY_SIZE:
		_hud.show_toast("Your inventory is full – put an item on a tower first.")
		_audio.play("error")
		return
	world.queue_command({"type": "move_item", "from": where, "from_cell": cell, "to": "inventory", "to_cell": Vector2i.ZERO})
	_audio.play("click")


## The player chose one of the offered item cards (the game waits until then).
func _pick_card(i: int) -> void:
	var full := world.inventory.size() >= SimWorld.INVENTORY_SIZE
	if world.pick_card(i):
		_audio.play_events(world.events)
		if full:
			_hud.show_toast("Inventory full – it is by the Town Hall", false)


## The player pressed an inventory slot: start carrying that item (drag or click-then-click).
func _grab_from_inventory(slot: int) -> void:
	_start_carry("inventory", Vector2i(slot, 0))


## The mouse was let go after pressing an inventory slot: drop the item where it points,
## unless it is still over the inventory (then it was a click: carry on until the next click).
func _release_inventory_drag(over_ui: bool) -> void:
	if _mode != "carry":
		return
	if _carry.from != "inventory" and _hud.is_mouse_over_inventory():
		_take_item(_carry.from, _carry.cell)  # dragged out of its slot into the inventory
		_set_mode("none")
		return
	var slot_cell = _hud.tower_slot_under_mouse()  # let go over the open tower's empty item slot
	if slot_cell != null:
		_drop_carry(slot_cell)
		return
	if over_ui:
		return
	var p = _rig.mouse_ground_point()
	if p == null:
		return
	var c := GridView.world_to_cell(p)
	if world.grid.in_bounds(c):
		_drop_carry(c)


func _start_carry(where: String, cell: Vector2i) -> void:
	var item := world.item_at(where, cell)
	if item == "":
		return
	_set_mode("carry")
	_carry = {"from": where, "cell": cell, "item": item}
	if where == "ground":
		_select(null)  # from the inventory or a panel's slot, the open panel stays
	_audio.play("click")


func _drop_carry(c: Vector2i) -> void:
	var t := world.building_at(c) as SimTower
	if t != null:
		if t.construction <= 0 and t.ammo_item == SimBuilding.Item.NONE:
			_hud.show_toast("The %s takes no items." % SimTowerTypes.TYPES[t.type].name)
			_audio.play("error")
			return
		if t.construction > 0:
			_hud.show_toast("That tower isn't ready for an item yet.")
			_audio.play("error")
			return
		if not SimItems.works_on(_carry.item, t.type):
			_hud.show_toast("%s does nothing on the %s." % [SimItems.item_name(_carry.item), SimTowerTypes.TYPES[t.type].name])
			_audio.play("error")
			return
		world.queue_command({"type": "move_item", "from": _carry.from, "from_cell": _carry.cell, "to": "tower", "to_cell": t.cell})
		_hud.show_toast("%s put on the %s" % [SimItems.item_name(_carry.item), SimTowerTypes.TYPES[t.type].name], false)
	elif world.can_drop_item_at(c):
		world.queue_command({"type": "move_item", "from": _carry.from, "from_cell": _carry.cell, "to": "ground", "to_cell": c})
	else:
		_hud.show_toast("Put it on a tower, or down on open ground.")
		_audio.play("error")
		return
	_audio.play("build")
	_set_mode("none")


func _toggle_pause() -> void:
	_paused = not _paused
	_hud.show_toast("Paused" if _paused else "Resumed", false)


func _cycle_speed(step: int) -> void:
	_speed_index = posmod(_speed_index + step, SPEEDS.size())
	_hud.show_toast("Speed %d×" % SPEEDS[_speed_index], false)


# ------------------------------------------------------------------ building

## Try to build on the tile. Explains why it fails, so the player isn't confused.
func _try_build(c: Vector2i, dir: int, quiet := false) -> bool:
	var e := BuildCatalog.by_id(_build_id)
	if e.is_empty() or not world.grid.in_bounds(c):
		return false
	if world.grid.is_terrain(c):
		if not quiet:
			_hud.show_toast("You can't build on rock or water.")
			_audio.play("error")
		return false
	if e.kind == SimGrid.Cell.BRIDGE:
		var why := ""
		if world.tier < 2:
			why = "Belt bridges require Tier 2 – upgrade your Town Hall."
		elif world.bridges.has(c):
			why = "There is already a bridge here."
		elif not world.can_build(c, e.kind):
			why = "A bridge goes on open ground, a belt or a pipe."
		elif not world.can_afford(e.kind):
			why = "Not enough resources in your storehouses."
		if why != "":
			if not quiet:
				_hud.show_toast(why)
				_audio.play("error")
			return false
		world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir})
		_audio.play("build")
		return true
	if e.kind == SimGrid.Cell.SPLITTER and world.building_at(c) is SimBelt:
		world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir})
		_audio.play("build")
		return true
	# A Wall hole on a wall: the wall gets an opening.
	if e.kind == SimGrid.Cell.WALL_HOLE and world.grid.get_cell(c) == SimGrid.Cell.FENCE:
		if not world.can_afford(SimGrid.Cell.WALL_HOLE):
			if not quiet:
				_hud.show_toast("Not enough resources in your storehouses.")
				_audio.play("error")
			return false
		world.queue_command({"type": "build", "kind": SimGrid.Cell.WALL_HOLE, "cell": c, "dir": dir})
		_audio.play("build")
		return true
	# A wall or a Wall hole on a belt: the belt goes through a gap in the wall.
	if e.kind in [SimGrid.Cell.FENCE, SimGrid.Cell.WALL_HOLE] and world.building_at(c) is SimBelt:
		if not world.can_build(c, SimGrid.Cell.WALL_HOLE):
			if not quiet:
				_hud.show_toast("A wall here would block the monsters' path.")
				_audio.play("error")
			return false
		if not world.can_afford(SimGrid.Cell.WALL_HOLE):
			if not quiet:
				_hud.show_toast("Not enough resources in your storehouses.")
				_audio.play("error")
			return false
		world.queue_command({"type": "build", "kind": SimGrid.Cell.WALL_HOLE, "cell": c, "dir": dir})
		_audio.play("build")
		return true
	# A faster belt laid over a slower one upgrades it.
	var under: SimBuilding = world.building_at(c)
	if e.kind == SimGrid.Cell.BELT and under is SimBelt and e.tower.begins_with("t") and int(e.tower.substr(1)) > under.tier:
		if e.get("tier", 1) > world.tier or not world.can_afford(e.kind, e.tower):
			if not quiet:
				_hud.show_toast("Not enough resources in your storehouses." if e.get("tier", 1) <= world.tier else "%s requires Tier %d." % [e.name, e.tier])
				_audio.play("error")
			return false
		world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir, "tower": e.tower})
		_audio.play("build")
		return true
	if world.grid.get_cell(c) != SimGrid.Cell.EMPTY:
		return false
	var reason := ""
	var on_node := world.grid.get_resource(c) != SimGrid.Ore.NONE
	var extractor: bool = e.kind == SimGrid.Cell.MINER or e.kind == SimGrid.Cell.HARVESTER
	var wood := world.grid.get_resource(c) == SimGrid.Ore.WOOD
	if extractor and not on_node:
		reason = "%s must be built on a node." % ("Harvesters" if e.kind == SimGrid.Cell.HARVESTER else "Mines")
	elif not extractor and on_node:
		reason = "Nodes are reserved for mines and harvesters."
	elif e.kind == SimGrid.Cell.MINER and wood:
		reason = "Wood needs a Harvester, not a mine."
	elif e.kind == SimGrid.Cell.HARVESTER and not wood:
		reason = "Harvesters only work on wood – use a mine here."
	elif e.kind == SimGrid.Cell.MINER and world.grid.get_resource(c) == SimGrid.Ore.MINERAL and world.tier < 2:
		reason = "Mining minerals requires Tier 2 – upgrade your Town Hall."
	elif e.kind == SimGrid.Cell.MINER and world.grid.get_resource(c) == SimGrid.Ore.AETHER and world.tier < 4:
		reason = "Mining aether requires Tier 4 – upgrade your Town Hall."
	elif not world.near_revealed(c):
		reason = "Too far out – build closer to light up the land."
	elif world.ground_items.has(c):
		reason = "An item lies here – pick it up first."
	elif e.get("tier", 1) > world.tier:
		reason = "%s requires Tier %d – upgrade your Town Hall." % [e.name, e.tier]
	elif e.kind == SimGrid.Cell.PUMP and world.grid.get_cell(SimPump.footprint_at(c, dir)[1]) != SimGrid.Cell.WATER:
		reason = "A Water Pump must stand next to water."
	elif e.kind in [SimGrid.Cell.ARMORY, SimGrid.Cell.WORKSHOP] and world.tier < 2:
		reason = "%s requires Tier 2 – upgrade your Town Hall." % e.name
	elif e.kind == SimGrid.Cell.MINER and world.grid.get_resource(c) == SimGrid.Ore.IRON and world.tier < 3:
		reason = "Mining iron requires Tier 3 – upgrade your Town Hall."
	elif e.kind == SimGrid.Cell.TOWER and SimTowerTypes.TYPES.get(e.tower, {}).get("tier", 1) > world.tier:
		reason = "%s requires Tier %d – upgrade your Town Hall." % [e.name, SimTowerTypes.TYPES[e.tower].tier]
	elif e.kind == SimGrid.Cell.TOWN_HALL and not world.town_hall_unlocked():
		reason = "Beat wave 3 before you build the Town Hall."
	elif e.kind == SimGrid.Cell.TOWN_HALL and world.has_town_hall():
		reason = "You can only have one Town Hall."
	elif not world.can_afford(e.kind, e.tower):
		reason = "Not enough resources in your storehouses."
	elif not world.can_build(c, e.kind, dir):
		reason = "That would block the monsters' path."
	elif e.kind == SimGrid.Cell.BELT and world.belt_faces_belt(c, dir):
		reason = "Belts can't point into each other."
	if reason != "":
		if not quiet:
			_hud.show_toast(reason)
			_audio.play("error")
		return false
	world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir, "tower": e.tower})
	if e.kind in [SimGrid.Cell.TOWER, SimGrid.Cell.FACTORY, SimGrid.Cell.STOREHOUSE, SimGrid.Cell.SPLITTER]:
		# A belt line that ends next to the new building turns to feed it.
		for d in 4:
			var n: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
			if n is SimBelt and n.front() != c and world.building_at(n.front()) == null:
				world.queue_command({"type": "rotate", "cell": n.cell, "dir": (d + 2) % 4})
	if e.kind == SimGrid.Cell.BELT:
		# A belt that runs into a bridge from the side turns the bridge to carry its items across.
		var br: SimBelt = world.bridges.get(c + SimBuilding.DIRS[dir])
		var below := world.building_at(c + SimBuilding.DIRS[dir]) as SimBelt
		if br != null and br.dir != dir and below != null and below.dir % 2 != dir % 2:
			world.queue_command({"type": "rotate", "cell": br.cell, "dir": dir, "bridge": true})
		# A belt leading away from a factory whose output port is free becomes its output:
		# the factory turns to face it.
		# The belt behind a new belt joins it if it was the dead end of a line.
		var prev: SimBuilding = world.building_at(c - SimBuilding.DIRS[dir])
		if prev is SimBelt and prev.dir != dir and world.building_at(prev.front()) == null:
			world.queue_command({"type": "rotate", "cell": prev.cell, "dir": dir})
	_audio.play("build")
	return true


func _demolish(c: Vector2i) -> void:
	if world.grid.in_bounds(c) and world.grid.get_cell(c) != SimGrid.Cell.EMPTY and not world.grid.is_terrain(c):
		world.queue_command({"type": "remove", "cell": c})
		_audio.play("demolish")


## Mouse drag. Demolish: everything the mouse passes is removed. Belts and fences: the line
## always grows forward from its head – it never steps back onto tiles this drag placed, and it
## only rotates belts it placed itself, so existing belts are never turned by passing over them.
func _drag_to(c: Vector2i) -> void:
	if _drag_last == null or c == _drag_last:
		return
	if _mode == "demolish":
		var from: Vector2i = _drag_last
		while from != c:
			from += _step_toward(from, c)
			_demolish(from)
		_drag_last = c
		return
	_drag_last = c
	if _drag_head == null:
		return
	var head: Vector2i = _drag_head
	while head != c:
		var step := _step_toward(head, c)
		var nxt := head + step
		if _drag_cells.has(nxt):
			break  # never go back over our own line
		var dir := SimBuilding.DIRS.find(step)
		if _build_id.begins_with("belt") and _drag_reverse >= 0:
			# Dragged out from a building's input: the line flows back towards it.
			var back := (dir + 2) % 4
			if _bridge_over(nxt, back):
				_drag_cells[nxt] = "bridge"
				head = nxt
				continue
			if not _try_build(nxt, back, true):
				break
			_drag_cells[nxt] = true
			head = nxt
			continue
		if _build_id.begins_with("belt"):
			# Through a Wall hole: it turns to the way the line comes from (only along its own
			# axis – a belt can't go through the wall sideways), and the line carries on beyond.
			var hole := world.building_at(nxt) as SimBelt
			if hole != null and hole.walled:
				if hole.dir % 2 != dir % 2:
					break
				var head_belt := world.building_at(head) as SimBelt
				if head_belt != null and not (head_belt.walled and head_belt.dir % 2 != dir % 2):
					world.queue_command({"type": "rotate", "cell": head, "dir": dir})
				if hole.dir != dir:
					world.queue_command({"type": "rotate", "cell": nxt, "dir": dir})
				var tool_tower: String = BuildCatalog.by_id(_build_id).get("tower", "")
				if tool_tower.begins_with("t") and int(tool_tower.substr(1)) > hole.tier:  # a faster line: the hole's belt too
					world.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": nxt, "dir": dir, "tower": tool_tower})
				_drag_cells[nxt] = "hole"
				head = nxt
				continue
			var head_hole := world.building_at(head) as SimBelt
			if head_hole != null and head_hole.walled:
				if head_hole.dir % 2 != dir % 2:
					break  # out of a Wall hole only straight on, through the wall
				if head_hole.dir != dir:
					world.queue_command({"type": "rotate", "cell": head, "dir": dir})  # it faces the way the line leaves
			# Turn the head belt (placed by this drag) so it feeds the new one.
			if not _drag_cells.get(head) is String:  # a bridge of this drag already points on
				world.queue_command({"type": "rotate", "cell": head, "dir": dir})
			_build_dir = dir
			_grid_view.set_build_dir(dir)
			# Across another belt line: hop over it on a belt bridge (Town Hall tier 2).
			if _bridge_over(nxt, dir):
				_drag_cells[nxt] = "bridge"
				head = nxt
				continue
			var across := world.building_at(nxt) as SimBelt
			if across != null and across.dir % 2 != dir % 2 and world.tier < 2:
				_hud.show_toast("Crossing a belt needs a Belt Bridge – Tier 2.")
		var place_dir := dir
		if _build_id.begins_with("belt"):
			var into := _auto_belt_dir(nxt, head, false)  # end next to a tower/factory: point into it
			if into >= 0 and not world.belt_faces_belt(nxt, into):
				place_dir = into
		if not _try_build(nxt, place_dir, true):
			break  # blocked: the line stops here until the mouse finds a free tile
		_drag_cells[nxt] = true
		head = nxt
	_drag_head = head


## Direction from c into a building that takes items from c (a factory's input, a tower),
## or -1. A belt drag that starts there runs towards that input.
func _belt_into_input(c: Vector2i) -> int:
	for d in 4:  # something feeds c (a mine, a factory's output): the line flows away instead
		var src := world.building_at(c + SimBuilding.DIRS[d])
		if src is SimMiner or src is SimHarvester or (src is SimFactory and src.front() == c):
			return -1
	for d in 4:
		var b := world.building_at(c + SimBuilding.DIRS[d])
		if b == null or b.construction < 0:
			continue
		if (b is SimFactory or b is SimAcademy) and c in b.input_cells():
			return d
		if b is SimTower or b is SimEater:
			return d
	return -1


## A dragged belt line reaching a belt that runs across it goes over it on a bridge: an
## existing bridge turns to carry the line, or a new one is built. False if it can't cross.
func _bridge_over(c: Vector2i, dir: int) -> bool:
	var under_b := world.building_at(c)
	if under_b is SimPipe:
		pass  # a pipe: the belt hops over it whichever way it runs
	elif not (under_b is SimBelt) or (under_b as SimBelt).dir % 2 == dir % 2:
		return false
	var br: SimBelt = world.bridges.get(c)
	if br != null:
		if br.dir != dir:
			world.queue_command({"type": "rotate", "cell": c, "dir": dir, "bridge": true})
		return true
	if not world.can_build(c, SimGrid.Cell.BRIDGE) or not world.can_afford(SimGrid.Cell.BRIDGE):
		return false
	world.queue_command({"type": "build", "kind": SimGrid.Cell.BRIDGE, "cell": c, "dir": dir})
	return true


## Automatic belt direction for a belt placed at c.
## 1. Next to something that outputs into c (mine, factory, belt): continue away from it.
## 2. Next to something that takes items from c (tower, factory input): point into it.
## `came_from` is excluded (the previous belt of a drag). Returns -1 when nothing applies.
func _auto_belt_dir(c: Vector2i, came_from: Variant = null, sources := true) -> int:
	var here := world.building_at(c) as SimBelt
	if came_from == null and here != null and not here.elevated:
		return here.dir  # a belt laid over a belt (an upgrade) keeps that belt's direction
	if came_from == null:
		# Next to a bridge: carry on from its exit, or run up into it (a ramp joins them).
		for d in 4:
			var br: SimBelt = world.bridges.get(c + SimBuilding.DIRS[d])
			if br == null:
				continue
			if br.front() == c:
				return br.dir
			var under := world.building_at(br.cell) as SimBelt
			if under != null and under.dir % 2 != d % 2 and not world.belt_faces_belt(c, d):
				return d
		var gap := _gap_belt_dir(c)
		if gap >= 0:
			return gap
		var join := _join_line_dir(c)
		if join >= 0:
			return join
	if sources:
		for d in 4:
			var n := c + SimBuilding.DIRS[d]
			if came_from != null and n == came_from:
				continue
			var b: SimBuilding = world.building_at(n)
			if b is SimMiner or (b is SimSplitter and c in b.outputs()):
				var away := (d + 2) % 4  # mines and splitters output to several sides: point away
				if not world.belt_faces_belt(c, away):
					return away
			elif b != null and not (b is SimTower) and b.front() == c and not world.belt_faces_belt(c, b.dir):
				return b.dir
	for d in 4:
		var n := c + SimBuilding.DIRS[d]
		if came_from != null and n == came_from:
			continue
		var b: SimBuilding = world.building_at(n)
		if b is SimTower or b is SimEater or ((b is SimFactory or b is SimAcademy) and c in b.input_cells()) \
				or world.building_at(n) is SimTownHall:
			return d
	return -1


## A dragged belt line joins the belts it ends next to, following the direction it was
## drawn in: a line that ends beside the start of another line feeds into it, and the dead
## end of another line next to where the drag began turns to feed the new line.
func _join_drag_ends() -> void:
	var line: Array = _drag_cells.keys()
	if line.is_empty():
		return
	var first: Vector2i = line[0]
	var last: Vector2i = line[-1]
	if _drag_cells.get(last) is String:
		return  # the line ends on a bridge: leave the belt under it alone
	var in_line := {}
	for c in line:
		in_line[c] = true
	# Start: a line ending next to it (pointing at nothing) now feeds it – unless the start
	# already has a source (a factory, a mine, a belt or a splitter feeding it).
	for d in 4:
		if _source_feeds(first, line[1] if line.size() > 1 else first):
			break
		var n: SimBuilding = world.building_at(first + SimBuilding.DIRS[d])
		if n is SimBelt and not in_line.has(n.cell) and world.building_at(n.front()) == null:
			world.queue_command({"type": "rotate", "cell": n.cell, "dir": (d + 2) % 4})
			break
	# End: if the last belt leads nowhere, point it into the start of a neighbouring line.
	var last_dir := SimBuilding.DIRS.find(last - line[-2]) if line.size() > 1 else _build_dir
	if world.building_at(last + SimBuilding.DIRS[last_dir]) != null:
		return  # already delivers somewhere
	for d in 4:
		var n: SimBuilding = world.building_at(last + SimBuilding.DIRS[d])
		if n is SimBelt and not in_line.has(n.cell) and n.front() != last and not _is_fed(n) \
				and not world.belt_faces_belt(last, d):
			world.queue_command({"type": "rotate", "cell": last, "dir": d})
			return


## A belt line dragged up to a splitter (or to a factory's output port) would point into
## it. Those hand items out, so reverse such a line to lead away instead.
func _reverse_line_into_splitter() -> void:
	var line: Array = _drag_cells.keys()
	if line.size() < 2:
		return
	var last: Vector2i = line[-1]
	var ahead: Vector2i = last + (last - line[-2])
	var target: SimBuilding = world.building_at(ahead)
	# Into a splitter, or into a factory's output port: the line must lead away instead –
	# unless it was drawn from a source (e.g. a factory's output) to feed that splitter.
	if not (target is SimSplitter or (target is SimFactory and target.front() == last)):
		return
	if _source_feeds(line[0], line[1]):
		return
	# Rotate from the far end first so no two belts ever face each other on the way.
	for i in line.size():
		var c: Vector2i = line[i]
		var to: Vector2i = (c + (c - line[1])) if i == 0 else line[i - 1]
		world.queue_command({"type": "rotate", "cell": c, "dir": SimBuilding.DIRS.find(to - c)})


## Does something hand items to c (a building facing it, a mine, a splitter output)?
## `except` is a neighbour to ignore (the next belt of the same line).
func _source_feeds(c: Vector2i, except: Vector2i) -> bool:
	for d in 4:
		var n := c + SimBuilding.DIRS[d]
		if n == except:
			continue
		var b: SimBuilding = world.building_at(n)
		if b == null or b is SimTower:
			continue
		if b is SimMiner or (b is SimSplitter and c in b.outputs()) or b.front() == c:
			return true
	return false


## A belt dropped into a hole in a line: something feeds into c and a belt (or a building
## that takes items) waits on another side. Point at that receiver so the line closes,
## whatever the selected rotation is. -1 when c is not such a gap.
func _gap_belt_dir(c: Vector2i) -> int:
	var feeder := -1
	for pass_i in 2:  # first something that faces c (a factory, a belt), then mines and splitters
		for d in 4:
			var b: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
			if b == null or b is SimTower or feeder >= 0:
				continue
			if (pass_i == 0 and not (b is SimSplitter) and not (b is SimMiner) and b.front() == c) \
					or (pass_i == 1 and (b is SimMiner or (b is SimSplitter and c in b.outputs()))):
				feeder = d
	if feeder < 0:
		return -1
	var best := -1
	var best_score := 0
	for d in 4:
		if d == feeder:
			continue
		var b: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
		var score := 0
		if b is SimBelt and b.front() != c and not _is_fed(b) and not world.belt_faces_belt(c, d):
			score = 3 if b.dir == d else 2   # the start of a line carrying on the same way fits best
		elif b is SimTower or b is SimEater or (b is SimFactory and c in b.input_cells()) or b is SimSplitter:
			score = 1
		if score > best_score:
			best = d
			best_score = score
	return best


## A belt placed next to the end of a belt line joins it, whatever the rotation:
## - next to the last belt of a line (nothing in front of it): continue away from it
##   (_try_build turns that belt toward the new one);
## - next to the first belt of a line (nothing feeds it): point into it.
## -1 when no such line end is next to c.
func _join_line_dir(c: Vector2i) -> int:
	# (A belt beside the end of another line no longer turns away from it: next to a
	# parallel line that laid it sideways.)
	for d in 4:
		var b: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
		if b is SimBelt and b.front() != c and not _is_fed(b) and not world.belt_faces_belt(c, d):
			return d
	return -1


## Does anything hand items to this building?
func _is_fed(b: SimBuilding) -> bool:
	for d in 4:
		var n: SimBuilding = world.building_at(b.cell + SimBuilding.DIRS[d])
		if n == null or n is SimTower:
			continue
		if n.front() == b.cell or n is SimMiner or (n is SimSplitter and b.cell in n.outputs()):
			return true
	return false


## Automatic direction for a mine or factory placed at c: face something that can take
## its output. Prefers a belt leading away (pointing the same way), then any belt that
## does not point back into c, then a factory (for mines) or a tower (for factories).
## Returns -1 when nothing applies.
func _auto_output_dir(c: Vector2i, kind: int) -> int:
	var best := -1
	var best_score := 0
	for d in 4:
		var b: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
		var score := 0
		if b is SimBelt and b.front() != c:
			score = 3 if b.dir == d else 2
		elif kind == SimGrid.Cell.MINER and b is SimFactory and b.front() != c:
			score = 1
		elif kind == SimGrid.Cell.FACTORY and b is SimTower:
			score = 1
		if score > best_score:
			best = d
			best_score = score
	return best


## A bridge crosses the belt under it: it runs across that belt, taking the way of a belt that
## already leads into it from the side, or the chosen direction if that already crosses.
func _auto_bridge_dir(c: Vector2i) -> int:
	var under := world.building_at(c) as SimBelt
	if under == null:
		return -1
	for d in 4:
		var n: SimBuilding = world.building_at(c - SimBuilding.DIRS[d])
		if n is SimBelt and n.front() == c and d % 2 != under.dir % 2:
			return d  # a side belt points in: carry its items across
	if _build_dir % 2 != under.dir % 2:
		return _build_dir
	return (under.dir + 1) % 4


## Direction that puts a building's back to a belt ending at c (the belt's own direction), or -1.
func _auto_intake_dir(c: Vector2i) -> int:
	for d in 4:
		var b: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
		if b is SimBelt and not b.elevated and b.front() == c:
			return b.dir
	return -1


## A splitter follows the belt it is built on, or the belt that ends at c.
func _auto_splitter_dir(c: Vector2i) -> int:
	var here: SimBuilding = world.building_at(c)
	if here is SimBelt:
		return posmod(here.dir + _splitter_turn, 4)  # R turns it from the belt's direction
	for d in 4:
		var b: SimBuilding = world.building_at(c - SimBuilding.DIRS[d])
		if b is SimBelt and b.front() == c:
			return d
	return -1


## Direction to use when placing the current building at c (automatic where it helps).
func _place_dir(c: Vector2i) -> int:
	if _manual_dir:
		return _build_dir
	var auto := -1
	match _build_id:
		"belt", "belt2", "belt3": auto = _auto_belt_dir(c)
		"wall_hole": auto = _wall_hole_dir(c)
		"factory":
			auto = _auto_intake_dir(c)  # a belt ending here feeds the factory's input at the back
			if auto < 0:
				auto = _auto_output_dir(c, SimGrid.Cell.FACTORY)
		"storehouse":
			# Output toward a belt leading away (but never back into the incoming belt),
			# otherwise straight on, so the incoming belt arrives at the back.
			var feed := _auto_intake_dir(c)
			var out := _auto_output_dir(c, SimGrid.Cell.STOREHOUSE)
			auto = out if out >= 0 and (feed < 0 or out != (feed + 2) % 4) else feed
		"splitter": auto = _auto_splitter_dir(c)
		"bridge": auto = _auto_bridge_dir(c)
	return auto if auto >= 0 else _build_dir


## A Wall hole sits in a wall line: its belt runs across the wall. Walls north and south
## mean the belt runs east-west, walls east and west mean north-south; along that line it
## follows the belts nearby (else it points east or south).
func _wall_hole_dir(c: Vector2i) -> int:
	var wall_axis := -1  # 0: the wall runs east-west, 1: north-south
	for d in 4:
		var n := c + SimBuilding.DIRS[d]
		if world.grid.in_bounds(n) and world.grid.get_cell(n) in [SimGrid.Cell.FENCE, SimGrid.Cell.WALL_HOLE]:
			wall_axis = d % 2
			break
	var belt := _auto_belt_dir(c)
	if wall_axis < 0:
		return belt
	var belt_axis := 1 - wall_axis  # across the wall
	if belt >= 0 and belt % 2 == belt_axis:
		return belt
	return belt_axis  # 0 east or 1 south


var _manual_dir := false        ## R was pressed while building: keep the player's direction
var _upgrade_line: Array = []   ## the older belt line under the mouse a faster belt would replace


## With a faster belt chosen and the mouse over a slower ground belt: every slower belt of
## that line (following it both ways), else an empty list.
func _belt_line_to_upgrade(c: Variant) -> Array:
	if c == null or not _build_id in ["belt2", "belt3"]:
		return []
	var tier := 2 if _build_id == "belt2" else 3
	var start := world.building_at(c) as SimBelt
	if start == null or start.elevated or start.tier >= tier:
		return []
	var line := {c: true}
	var cur := start
	for i in 400:  # downstream
		var nb := world.building_at(cur.front()) as SimBelt
		if nb == null or nb.elevated or nb.tier >= tier or line.has(nb.cell):
			break
		line[nb.cell] = true
		cur = nb
	cur = start
	for i in 400:  # upstream: the one belt that feeds it
		var prev: SimBelt = null
		for d in 4:
			var pb := world.building_at(cur.cell + SimBuilding.DIRS[d]) as SimBelt
			if pb != null and not pb.elevated and pb.front() == cur.cell and pb.tier < tier and not line.has(pb.cell):
				prev = pb
				break
		if prev == null:
			break
		line[prev.cell] = true
		cur = prev
	return line.keys()


## One straight step from a toward b (x first, then y).
func _step_toward(a: Vector2i, b: Vector2i) -> Vector2i:
	if a.x != b.x:
		return Vector2i(signi(b.x - a.x), 0)
	return Vector2i(0, signi(b.y - a.y))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		_handle_key(event)
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_on_left_click()
			else:
				if _dragging and _build_id.begins_with("belt"):
					_reverse_line_into_splitter()
					_join_drag_ends()
				_dragging = false
				_drag_last = null
				_drag_head = null
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			_cancel()
	elif event is InputEventMouseMotion and _dragging and _hover_cell != null:
		if _mode == "demolish" or _build_id in ["belt", "belt2", "belt3", "fence", "pipe"]:
			_drag_to(_hover_cell)


func _on_left_click() -> void:
	if _hover_cell == null:
		return
	var c: Vector2i = _hover_cell
	match _mode:
		"build":
			# A faster belt over an older line: replace the whole line.
			if not _upgrade_line.is_empty():
				var tool_tower: String = BuildCatalog.by_id(_build_id).get("tower", "")
				for lc in _upgrade_line:
					var lb := world.building_at(lc) as SimBelt
					if lb != null:
						world.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": lc, "dir": lb.dir, "tower": tool_tower})
				_audio.play("build")
				return
			# A belt drag may start from a Wall hole: the line runs out of it.
			var hole_start := world.building_at(c) as SimBelt
			if _build_id.begins_with("belt") and hole_start != null and hole_start.walled:
				_dragging = true
				_drag_last = c
				_drag_cells = {c: "hole"}
				_drag_head = c
				_drag_reverse = -1
				return
			var onto_belt: bool = (_build_id in ["splitter", "bridge", "fence", "wall_hole"] and world.building_at(c) is SimBelt) \
				or (_build_id == "wall_hole" and world.grid.get_cell(c) == SimGrid.Cell.FENCE) \
				or (_build_id == "bridge" and world.building_at(c) is SimPipe)  # a bridge also goes over a pipe
			if not onto_belt and world.grid.get_cell(c) != SimGrid.Cell.EMPTY and not world.grid.is_terrain(c):
				_select(c)  # clicking an existing building shows it
				_set_mode("none")
				return
			_dragging = true
			_drag_last = c
			_drag_cells = {}
			_drag_head = null
			_drag_reverse = _belt_into_input(c) if _build_id.begins_with("belt") else -1
			if _try_build(c, _drag_reverse if _drag_reverse >= 0 else _place_dir(c)):
				_drag_cells[c] = true
				_drag_head = c
		"demolish":
			_demolish(c)
			_dragging = true
			_drag_last = c
		"carry":
			_drop_carry(c)
		_:
			if world.ground_items.has(c):
				_take_item("ground", c)  # pick up an item lying here
				return
			if world.grid.get_cell(c) != SimGrid.Cell.EMPTY and not world.grid.is_terrain(c):
				_select(c)
				_audio.play("click")
			else:
				_select(null)


func _handle_key(event: InputEventKey) -> void:
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _hud.chat_open():
		_hud.open_chat()
		return
	if world.result != SimWorld.Result.PLAYING and event.keycode == KEY_R:
		get_tree().reload_current_scene()
		return
	match event.keycode:
		KEY_ESCAPE:
			# Esc first backs out of whatever is going on; with nothing to cancel it opens the menu.
			if _hud.is_build_menu_open() or _mode != "none" or _selected != null or _hud.is_category_open():
				_cancel()
			else:
				_hud.toggle_menu()
		KEY_B:
			_hud.open_build_menu(not _hud.is_build_menu_open())
		KEY_X:
			_set_mode("none" if _mode == "demolish" else "demolish")
		KEY_R:
			_rotate(-1 if event.shift_pressed else 1)
		KEY_DELETE, KEY_BACKSPACE:
			if _selected != null:
				_demolish(_selected)
				_select(null)
		KEY_P:
			_toggle_pause()
		KEY_M:
			_audio.toggle_mute()
		KEY_N:
			_call_next_wave()
		KEY_H, KEY_F1:
			_hud.toggle_help()
		KEY_F10:
			_hud.toggle_menu()
		KEY_F5:
			_save_game()
		KEY_F9:
			_load_game()
		_:
			# 1–4 open the hotbar categories.
			var ci := BuildCatalog.CATEGORY_KEYS.find(event.keycode)
			if ci >= 0:
				_hud.open_category(BuildCatalog.CATEGORIES[ci])
