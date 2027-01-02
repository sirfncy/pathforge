extends Node3D
## Owns the simulation, steps it at a fixed tick rate and sends the player's
## actions in as commands. The view and the UI then read the state.

const MAX_TICKS_PER_FRAME := 15  # guard against the "spiral of death" when lagging
const MAP_SIZE := Vector2i(38, 56)
const MAP_SEED := 1337
const LOADED := 0.62  ## of the wait is over when the game stands there; its icons and first pictures are left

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
var _held_at: Variant = null       ## where --hold keeps the mouse (for pictures)
var _last_countdown_sec := 0
var _fallen := false      ## the camera has gone to see the village fall
var _light: Lighting

# Player mode: "none", "build" or "demolish".
var _mode := "none"
var _build_id := ""
var _build_dir: int = 0
var _selected: Variant = null
var _dragging := false
var _drag_last: Variant = null   ## last tile in a drag
var _drag_reverse := -1  ## belt drag from an input: direction into it, else -1
var _drag_head: Variant = null   ## last tile the current belt/fence drag placed
var _run := ""                    ## which game this is: its saves belong together
var _beaten := 0                  ## waves beaten when it was last looked at
var _saved_tick := 0
var _autosaves := true            ## not in developer runs
var _drag_cells := {}             ## tiles placed by the current drag


func _ready() -> void:
	GameSettings.apply(get_tree())
	var args := OS.get_cmdline_user_args()
	# The dev scenes (demo maze, monster gallery) use the small 40x30 map without terrain.
	var loaded := {}
	if GameSession.load_on_start:
		GameSession.load_on_start = false
		var lp := GameSession.load_path
		if lp == "" and not Versions.saves_here().is_empty():
			lp = Versions.saves_here()[0].path
		loaded = SimSave.read_file(lp) if lp != "" else {}
		GameSession.load_path = ""
	if not loaded.is_empty():
		world = SimSave.from_dict(loaded)
		world.auto_waves = false  # waves are always started by hand
	elif "--demo-maze" in args or "--monster-gallery" in args:
		world = SimWorld.new(40, 30)
	else:
		var map_seed := GameSession.map_seed if GameSession.map_seed != 0 else MAP_SEED
		if _flag("seed") != "":
			map_seed = int(_flag("seed"))
		world = SimWorld.new(MAP_SIZE.x, MAP_SIZE.y, SimWaves.default_waves(), map_seed)
		world.difficulty = GameSession.difficulty
		world.endless = true  # keep going until the monsters win
		world.enable_fog()
		world.quests = true  # the quests lead the game
		world.auto_waves = false  # the player starts each wave
	_run = SimSave.run_of(loaded) if not loaded.is_empty() else "%08x%04x" % [int(Time.get_unix_time_from_system()), randi() % 0x10000]
	_beaten = world.waves_cleared
	_saved_tick = world.tick
	_autosaves = "--autosave" in args or not Array(args).any(func(arg: String) -> bool: return arg.begins_with("--"))
	LoadingScreen.work(0.43)
	_setup_environment()
	GameSettings.apply_graphics.call_deferred(get_tree())  # once the scene is current

	_grid_view = GridView.new()
	add_child(_grid_view)
	_grid_view.setup(world)
	_grid_view.sync()
	LoadingScreen.work(0.56)
	add_child(Wildlife.new(world.grid))

	_monster_view = MonsterView.new()
	add_child(_monster_view)
	_monster_view.setup(world)

	_combat_view = CombatView.new()
	add_child(_combat_view)
	_combat_view.setup(world, _grid_view.lamps)
	_combat_view.grid_view = _grid_view
	_grid_view.fx = _combat_view.fx
	_monster_view.fx = _combat_view.fx
	_monster_view.village = _grid_view.village
	_monster_view.rifts = _grid_view.rifts
	for rift in _grid_view.rifts:
		rift.fx = _combat_view.fx

	_item_view = ItemView.new()
	add_child(_item_view)
	_item_view.setup(world)
	var charms := TowerItemView.new()
	add_child(charms)
	charms.setup(world)
	_grid_view.set_build_kind(SimGrid.Cell.EMPTY)

	LoadingScreen.work(0.58)
	_audio = GameAudio.new()
	add_child(_audio)
	_grid_view.village.struck.connect(func(_at: Vector3): _audio.play("demolish"))
	_grid_view.village.struck.connect(_combat_view.life_lost)
	_grid_view.shaken.connect(func(strength: float): _audio.play("explosion" if strength > 0.5 else "demolish", 0.45))

	_thumbs = Thumbnails.new()
	add_child(_thumbs)
	var layer := CanvasLayer.new()
	add_child(layer)
	_hud = GameHud.new()
	layer.add_child(_hud)
	_hud.setup(world, _thumbs)
	_connect_hud()
	LoadingScreen.work(LOADED)
	_thumbs.generate(_grid_view)

	_dev_aids(args)

	_rig = CameraRig.new()
	_rig.position = Vector3(world.grid.width / 2.0, 0, world.grid.height / 2.0)
	_rig.bounds_max = Vector2(world.grid.width, world.grid.height)
	add_child(_rig)
	_rig.still = _flag("shot") != ""
	_hud.camera = _rig.camera
	if not "--shot" in str(args) or "--weather" in str(args):  # dynamic weather: short nights, some rain
		var weather := Weather.new()
		add_child(weather)
		weather.setup(_light, _rig)
	var look := _flag("look").split(",", false)
	if look.size() > 1:
		_rig.position = Vector3(float(look[0]) + 0.5, 0, float(look[1]) + 0.5)
		_rig.camera.size = float(look[2]) if look.size() > 2 else 7.0
	if "--overview" in args:
		_rig.camera.size = 36.0
	if not loaded.is_empty():
		var cam: Array = loaded.get("extra", {}).get("camera", [])
		if cam.size() == 3:
			_rig.position = Vector3(cam[0], 0, cam[1])
			_rig.camera.size = cam[2]
	_audio.play_music("build")
	if _thumbs.working():
		_thumbs.came.connect(func(share: float): LoadingScreen.glide(lerpf(LOADED, 1.0, share)))
		_thumbs.ready_all.connect(LoadingScreen.finish)
	else:
		LoadingScreen.finish()


## Developer aids, after `--` on the command line: a ready-made scene (DevScenes.ALL), and
## --look=x,y[,zoom], --overview, --quality=low|medium|high, --profile, --weather=night|rain|…,
## --select=x,y, --open-build, --open-category[=Defense], --shot=file.png [--shot-delay=4,4.3,…],
## --seed=n, --lives=n, --wave=n [--run=seconds] [--wounded=percent], --tier=n, --veteran, --force-defeat, --force-victory,
## --fast-waves, --walls=x,y;…, --belts=x,y,dir,tier;…, --place=KIND,x,y,dir;… [--slow-build] [--fill=wood],
## --demolish-at=x,y, --autosave (developer runs do not save by themselves otherwise), --fx-test=storm|fire|frost|…
func _dev_aids(args: PackedStringArray) -> void:
	for scene: String in DevScenes.ALL:
		if "--" + scene in args:
			DevScenes.build(scene, world, self)
	if "--fast-waves" in args:
		world.wave_gap_ticks = 150  # a new wave every 5 seconds
	_dev_buildings(args)
	if _flag("fx-test") != "":  # that effect over and over (see CombatView)
		if world.fog:  # in daylight, not under the fog of war
			world.revealed.fill(1)
			world.reveal_version += 1
		var again := Timer.new()
		again.wait_time = 1.2
		again.autostart = true
		again.timeout.connect(func(): _combat_view.show_off(_flag("fx-test"), Vector3(20, 0, 15)))
		add_child(again)
	if "--profile" in args:
		_profile = true
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true)
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)  # see the real frame rate
	if _flag("quality") != "":  # without changing the settings
		GameSettings.quality = _flag("quality")
	if _flag("lives") != "":
		world.lives = int(_flag("lives"))
	if "--force-defeat" in args:
		world.lives = 0
	if "--force-victory" in args:
		world.result = SimWorld.Result.WON
	if "--veteran" in args:  # every tower starts with 35 kills (level 3)
		world.step()
		for t in world.towers:
			t.kills = 35
	if _flag("tier") != "":
		world.tier = int(_flag("tier"))
	if _flag("wave") != "":  # --wave=20: the nineteen before it are beaten, by towers that lacked what they lack now
		world.monsters.clear()
		world.skip_to_wave(int(_flag("wave")))
		for t in world.towers:
			t.hungry = 0 if t.has_ammo() else SimWorld.TICK_RATE * (4 + t.id * 7 % 31)
	if _flag("run") != "":  # --run=12: the next wave was called so many seconds ago
		world.queue_command({"type": "next_wave_now"})
		for i in int(float(_flag("run")) * SimWorld.TICK_RATE):
			world.step()
	if _flag("wounded") != "":  # --wounded=74: all of them have so much of their health left (a boss: its tricks)
		for m in world.monsters:
			m.hp = m.max_hp * int(_flag("wounded")) / 100
	if _flag("wave") != "":
		_grid_view.sync()
		_grid_view.rifts.back().settle()
	if _flag("quest") != "":  # --quest=slow_tower: that one is next
		world.quests = true
		world.quest = SimWorld.QUESTS.find(_flag("quest"))
	if "--open-build" in args:
		_hud.open_build_menu(true)
	if "--open-category" in args or _flag("open-category") != "":
		_hud.open_category(_flag("open-category") if _flag("open-category") != "" else "Production")
	if _flag("demolish-at") != "":  # after 3.45 s, to see the collapse
		var at := _flag("demolish-at").split(",")
		get_tree().create_timer(3.45).timeout.connect(func(): _demolish(Vector2i(int(at[0]), int(at[1]))))
	if _flag("shot") != "":  # a picture after a while, or several (--shot-delay=4,4.3,4.6), and quit
		var delays := (_flag("shot-delay") if _flag("shot-delay") != "" else "4").split(",")
		for i in delays.size():
			get_tree().create_timer(float(delays[i])).timeout.connect(func():
				get_viewport().get_texture().get_image().save_png(_flag("shot") if i == 0 else "%s-%d.png" % [_flag("shot").get_basename(), i + 1])
				if i == delays.size() - 1:
					get_tree().quit())
	if _flag("hold") != "":  # as if the mouse held it there: --hold=fence,15,24 or --hold=demolish,12,25 (or none, link)
		var at := _flag("hold").split(",")
		if at[0] in ["demolish", "link"]:
			_mode = at[0]
		else:
			_choose_build(at[0])
		_held_at = Vector2i(int(at[1]), int(at[2]))
	if _flag("then") != "":  # what the menu does, a second apart: --then=save,title (tools/test_updates.py)
		var at := 1.0
		for step in _flag("then").split(","):
			get_tree().create_timer(at).timeout.connect({"save": _save_game, "restart": _restart, "title": _quit_to_title,
				"load": func(): Updater.of(get_tree()).go_on(SimSave.list_saves()[0])}[step])
			at += 1.0
	if _flag("select") != "":
		var at := _flag("select").split(",")
		_select(Vector2i(int(at[0]), int(at[1])))


## Walls, belts and anything else (KIND = a SimGrid.Cell name) at given places; storehouses come
## full (--fill=wood: of one kind only).
func _dev_buildings(args: PackedStringArray) -> void:
	var walls := _flag("walls").split(";", false)
	var belts := _flag("belts").split(";", false)
	var others := _flag("place").split(";", false)
	if walls.is_empty() and belts.is_empty() and others.is_empty():
		return
	world.instant_build = not "--slow-build" in args  # --slow-build: watch them go up
	world.free_towers = true
	world.tier = SimTownHall.MAX_TIER  # anything may be placed, whatever its tier
	for spec in walls:
		var p := spec.split(",")
		world.queue_command({"type": "place_fence", "cell": Vector2i(int(p[0]), int(p[1]))})
	for spec in belts:
		var p := spec.split(",")
		world.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(int(p[0]), int(p[1])),
			"dir": int(p[2]), "tower": "t%s" % p[3]})
	for spec in others:
		var p := spec.split(",")
		world.queue_command({"type": "build", "kind": SimGrid.Cell[p[0]], "cell": Vector2i(int(p[1]), int(p[2])),
			"dir": int(p[3]) if p.size() > 3 else 0})
	world.step()
	for b in world.buildings.values():
		if b is SimStorehouse:
			for item in SimStorehouse.ACCEPTS:
				b.stored[item] = 20 if _flag("fill") in ["", BuildCatalog.ITEM_NAMES[item].to_lower()] else 0


## What stands after --name= on the command line ("" if nothing does).
func _flag(name: String) -> String:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--%s=" % name):
			return arg.get_slice("=", 1)
	return ""


func _connect_hud() -> void:
	var panel := _hud.building_panel
	_hud.build_chosen.connect(_choose_build)
	_hud.demolish_toggled.connect(func(): _set_mode("none" if _mode == "demolish" else "demolish"))
	panel.recipe_chosen.connect(func(cell: Vector2i, recipe: String):
		world.queue_command({"type": "set_recipe", "cell": cell, "recipe": recipe})
		_audio.play("click"))
	panel.close_selected.connect(func(): _select(null))
	panel.clear_pressed.connect(func(cell: Vector2i, raised: bool):
		world.queue_command({"type": "clear_belt", "cell": cell, "bridge": raised})
		_audio.play("demolish", 0.4))
	panel.demolish_selected.connect(func():
		if _selected != null:
			world.queue_command({"type": "stroke"})
			_demolish(_selected)
			_select(null))
	_hud.restart_pressed.connect(_restart)
	_hud.quit_pressed.connect(_quit_to_title)
	_hud.save_pressed.connect(_save_game)
	_hud.load_pressed.connect(_load_game)
	_hud.next_wave_pressed.connect(_call_next_wave)
	_hud.place_chosen.connect(func(cell: Vector2i):
		_rig.visit(GridView.cell_to_world(cell))
		if world.building_at(cell) != null:
			_set_mode("none")
			_select(cell))
	panel.link_pressed.connect(func():
		_set_mode("link")
		_audio.play("click"))
	panel.twin_wanted.connect(func(): _choose_build("twinstone"))
	panel.item_take.connect(_take_item)
	panel.item_drag_start.connect(func(where: String, cell: Vector2i): _start_carry(where, cell))
	panel.item_slot_clicked.connect(func(cell: Vector2i):
		if _mode == "carry":
			_drop_carry(cell))
	_hud.inventory_grab.connect(_grab_from_inventory)
	_hud.inventory_release.connect(_release_inventory_drag)
	_hud.card_picked.connect(_pick_card)
	panel.tier_up_pressed.connect(func():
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
	panel.research_chosen.connect(func(node: String):
		world.queue_command({"type": "research", "node": node})
		_audio.play("click"))
	panel.upgrade_chosen.connect(func(cell: Vector2i, to: String):
		var needs: int = SimTowerTypes.TYPES[to].get("tier", 2)
		if world.tier < needs:
			_hud.show_toast("%s requires Tier %d – upgrade your Town Hall." % [SimTowerTypes.TYPES[to].name, needs])
			return
		var cost := world.upgrade_cost(to)
		if not world.can_pay(cost):
			_hud.show_toast("Not enough resources in your storehouses.")
			return
		world.queue_command({"type": "upgrade", "cell": cell, "to": to})
		_hud.show_toast("Upgraded to %s" % SimTowerTypes.TYPES[to].name, false)
		_select(null)  # the panel closes once the upgrade is chosen
		_audio.play("build"))


func _exit_tree() -> void:
	Models.clear_cache()


func _setup_environment() -> void:
	_light = Lighting.new()
	add_child(_light)
	var vig_layer := CanvasLayer.new()  # under the HUD, over the 3D view
	vig_layer.layer = -1
	var vig := Vignette.new()
	vig_layer.add_child(vig)
	add_child(vig_layer)


func _process(delta: float) -> void:
	# The player cannot pause: time goes on behind the menu too, and waits only while a card is chosen.
	# The game stops when it is won or lost (the end screen shows; nothing counts down).
	var pace := 0.0
	if not LoadingScreen.covers() and world.card_offer.is_empty() and world.result == SimWorld.Result.PLAYING:
		pace = 1.0
	_accum += delta * pace
	var ticks := 0
	var t0 := Time.get_ticks_usec()
	var t_events := 0
	while _accum >= SimWorld.TICK_SECONDS and ticks < MAX_TICKS_PER_FRAME:
		world.step()
		var te := Time.get_ticks_usec()
		_play_events()
		t_events += Time.get_ticks_usec() - te
		_accum -= SimWorld.TICK_SECONDS
		ticks += 1
	if ticks == MAX_TICKS_PER_FRAME:
		_accum = 0.0
	if world.waves_cleared != _beaten:
		_beaten = world.waves_cleared
		_autosave()
	# While time stands still you can still build, upgrade and demolish, and see it happen.
	var ordered := ticks == 0 and world.has_commands() and world.result == SimWorld.Result.PLAYING
	if ordered:
		world.apply_commands()
		_play_events()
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
	# When it is over the monsters stop, but fire burns on, and the last one through gets there.
	var live := pace if world.result == SimWorld.Result.PLAYING else 1.0
	if world.result == SimWorld.Result.LOST and not _fallen:
		_fallen = true
		_rig.glide_to(_grid_view.village.middle(), 13.0, 1.5)
	_monster_view.draw(alpha, live)
	var t3 := Time.get_ticks_usec()
	_prof_add("monsters", t3 - t2)
	_combat_view.draw(alpha, live)
	var t4 := Time.get_ticks_usec()
	_prof_add("combat", t4 - t3)
	_grid_view.village.draw(delta * live)
	var quake := _grid_view.rifts[0]
	for rift in _grid_view.rifts:
		rift.draw(delta * pace)
		if rift.tremor > quake.tremor:
			quake = rift
	if _combat_view.tremor > quake.tremor:
		_rig.tremble(_combat_view.tremor * pace, _combat_view.tremor_at)
	else:
		_rig.tremble(quake.tremor * pace, Vector3(quake.start.x, 0, quake.start.y))
	_item_view.draw(alpha)
	var t5 := Time.get_ticks_usec()
	_prof_add("items", t5 - t4)
	_grid_view.draw(alpha, pace)
	_combat_view.draw_jets(alpha)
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
	if _held_at != null:
		_hover_cell = _held_at
	if _build_id in ["belt", "belt2", "belt3", "miner", "factory", "splitter", "storehouse", "wall_hole", "bridge"] and not _dragging and _hover_cell != null:
		_grid_view.set_build_dir(_place_dir(_hover_cell))
	# Holding a faster belt over an older line: the whole line lights up, a click upgrades it.
	_upgrade_line = _belt_line_to_upgrade(_hover_cell) if _mode == "build" and not _dragging else []
	_grid_view.set_line_marks(_upgrade_line)
	_grid_view.demolish_mode = _mode == "demolish"
	if _mode == "link" and (_selected == null or not world.buildings.get(_selected) is SimTwinstone):
		_set_mode("none")  # it is gone
	_grid_view.linking = _selected if _mode == "link" else null
	GameSettings.set_demolish_cursor(_mode == "demolish")
	_grid_view.set_hover(_hover_cell)
	_grid_view.set_selected(_selected)
	var t7 := Time.get_ticks_usec()
	_hud.last_stand = _grid_view.village.under_attack()
	_hud.lives_shown = _grid_view.village.lives_shown()
	_hud.refresh({
		"mode": _mode, "build_id": _build_id, "selected": _selected, "hover": _hover_cell, "road_gain": _grid_view.road_gain,
		"carry_item": _carry.get("item", ""), "carry_slot": _carry.cell.x if _carry.get("from", "") == "inventory" else -1,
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


func _play_events() -> void:
	_combat_view.play_events(world.events)
	_monster_view.note_events(world.events)
	_audio.play_events(world.events)
	for e in world.events:
		if e.type == "undone" and not e.ok:
			_hud.show_toast("Not all of it could be undone.")


func _prof_add(part: String, usec: int) -> void:
	if _profile:
		_prof[part] = _prof.get(part, 0) + usec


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
	_copied = {}
	_manual_dir = false  # the automatic direction again, until R is pressed
	_select(null)
	_grid_view.set_build_kind(e.kind, e.tower if e.tower != "" else "arrow")
	_grid_view.set_build_dir(_build_dir)
	_hud.open_build_menu(false)
	_audio.play("click")


var _copied := {}  ## what Q copied besides the kind of building: commands that the new one gets


## Chooses the building under the mouse (or the selected one) to build another: with the same recipe,
## target and ammo.
func _copy_building() -> void:
	var c: Variant = _hover_cell if _hover_cell != null else _selected
	if c == null or _dragging or not world.grid.in_bounds(c):
		return
	if world.bridges.has(c):
		_choose_build("bridge")
		return
	var b := world.building_at(c)
	if b == null and world.grid.get_cell(c) != SimGrid.Cell.FENCE:
		return
	var id := BuildCatalog.id_for(world, b.cell if b != null else c)
	if b is SimTower:
		id = SimTowerTypes.TYPES[b.type].get("base", b.type)
	_choose_build(id)
	if b is SimTower:
		_copied = {"set_aim": {"aim": b.aim_choice}, "set_ammo": {"pick": b.ammo_pick}}
	elif b is SimFactory and b.recipe != "":
		_copied = {"set_recipe": {"recipe": b.recipe}}


## Takes back what was last built, turned or demolished.
func _undo() -> void:
	if _dragging or world.result != SimWorld.Result.PLAYING:
		return
	if world.undo.is_empty() and not world.has_commands():
		_hud.show_toast("Nothing to undo.")
		return
	world.queue_command({"type": "undo"})
	_audio.play("demolish")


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
	if _mode != "build" or (not _dragging and _hover_cell != null \
			and ((_build_id.begins_with("belt") and world.building_at(_hover_cell) is SimBelt) \
			or ((_build_id.begins_with("belt") or _build_id == "bridge") and world.bridges.has(_hover_cell)))):  # a belt or a bridge in hand
		# R turns the belt under the mouse (or the selected one) a quarter turn.
		var c: Variant = _hover_cell if _hover_cell != null and (world.building_at(_hover_cell) is SimBelt or world.bridges.has(_hover_cell)) else _selected
		if c != null and world.grid.in_bounds(c):
			var br: SimBelt = world.bridges.get(c)
			var bl := br if br != null else world.building_at(c) as SimBelt
			if bl != null:
				var nd := posmod(bl.dir + step, 4)
				for k in 3:  # skip a way that would point straight into another belt
					if br != null or not world.belt_faces_belt(c, nd):
						break
					nd = posmod(nd + step, 4)
				world.queue_command({"type": "stroke"})
				world.queue_command({"type": "rotate", "cell": c, "dir": nd, "bridge": br != null})
				_audio.play("click")
		return
	_build_dir = posmod(_build_dir + step, 4)
	_manual_dir = true  # the player turned it: their way wins over the automatic one
	_splitter_turn = posmod(_splitter_turn + step, 4)
	_grid_view.set_build_dir(_build_dir)


## What a save holds beside the world: where the camera was, and which game this is.
func _extra() -> Dictionary:
	return {"camera": [_rig.position.x, _rig.position.z, _rig.camera.size], "run": _run}


## The game saves by itself when a wave is beaten and when the player leaves, if anything has happened.
func _autosave() -> void:
	if not _autosaves or world.tick == _saved_tick or world.result != SimWorld.Result.PLAYING \
			or (world.waves_started() == 0 and world.belts_built == 0 and world.fences_built == 0):
		return
	if SimSave.save_file(world, _extra(), "", Versions.stamp(), _run):
		_saved_tick = world.tick
		SimSave.tidy(_run)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and is_node_ready():
		_autosave()


func _save_game() -> void:
	if SimSave.save_file(world, _extra(), "", Versions.stamp()):
		_saved_tick = world.tick
		SimSave.tidy(_run)
		_hud.show_toast("Game saved", false)
		_audio.play("click")
	else:
		_hud.show_toast("Could not save the game")


func _load_game() -> void:
	var save := Versions.save_to_load(_run, world.result != SimWorld.Result.PLAYING)
	if save.is_empty():
		_hud.show_toast("There is no saved game yet")
		return
	GameSession.load_path = save.path
	GameSession.load_on_start = true
	get_tree().change_scene_to_file(Versions.GAME)


## The same map again.
func _restart() -> void:
	_autosave()
	Versions.new_game(get_tree(), world.map_seed, world.difficulty)


func _quit_to_title() -> void:
	_autosave()
	Versions.to_title(get_tree())


func _call_next_wave() -> void:
	if world.waves_started() < world.waves.size():
		world.queue_command({"type": "next_wave_now"})
		_audio.play("click")


## Carrying a tower item from the inventory: dropped on a tower (or open ground) where the
## mouse is let go, or with the next click if the slot was only clicked.
var _carry := {}  # {"from": "inventory", "cell": Vector2i(slot, 0), "item": String}


## Moves an item from a tower, the Item Forger or the ground into the inventory.
func _take_item(where: String, cell: Vector2i) -> void:
	if world.item_at(where, cell) == "" or _item_stays(where):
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
	var slot_cell = _hud.building_panel.slot_under_mouse()  # let go over the open tower's empty item slot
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


## An item on a tower cannot be taken from it while the monsters come.
func _item_stays(where: String) -> bool:
	if where != "tower" or not world.wave_running():
		return false
	_hud.show_toast("Items stay on their towers during a wave.")
	_audio.play("error")
	return true


func _start_carry(where: String, cell: Vector2i) -> void:
	var item := world.item_at(where, cell)
	if item == "" or _item_stays(where):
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
		if t.item != "" and _item_stays("tower"):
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


# ------------------------------------------------------------------ building

## Try to build on the tile. Explains why it fails, so the player isn't confused.
func _try_build(c: Vector2i, dir: int, quiet := false) -> bool:
	var e := BuildCatalog.by_id(_build_id)
	if e.is_empty() or not world.grid.in_bounds(c):
		return false
	if world.grid.is_terrain(c) and not (e.kind == SimGrid.Cell.BRIDGE and world.grid.get_cell(c) == SimGrid.Cell.WATER):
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
			why = "A bridge goes over open ground, water, walls, belts, splitters and pipes."
		elif not world.can_afford(e.kind):
			why = "Not enough resources in your storehouses."
		if why != "":
			if not quiet:
				_hud.show_toast(why)
				_audio.play("error")
			return false
		_turn_bridge_to(c)
		world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir})
		_audio.play("build")
		return true
	if e.kind == SimGrid.Cell.SPLITTER and world.building_at(c) is SimBelt:
		if not world.can_build(c, e.kind, dir):
			if not quiet:
				_hud.show_toast("A splitter here would block the monsters' path.")
				_audio.play("error")
			return false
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
				_hud.show_toast("Wall holes require Tier 3 – upgrade your Town Hall." if world.tier < 3 \
					else "A wall here would block the monsters' path.")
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
	elif e.kind == SimGrid.Cell.PORTAL and world.portal() != null:
		reason = "You can only have one Portal."
	elif e.kind == SimGrid.Cell.PORTAL and not world.on_road(c):
		reason = "The Portal must stand on the monsters' road."
	elif e.kind == SimGrid.Cell.TOWN_HALL and not world.town_hall_unlocked():
		reason = "Beat wave 3 before you build the Town Hall."
	elif e.kind == SimGrid.Cell.TOWN_HALL and world.has_town_hall():
		reason = "You can only have one Town Hall."
	elif not world.can_afford(e.kind, e.tower):
		reason = "Not enough resources in your storehouses."
	elif not world.can_build(c, e.kind, dir):
		reason = "That would block the monsters' path."
	elif e.kind == SimGrid.Cell.BELT and world.belt_faces_belt(c, dir) and not _hole_turns(c, dir):
		reason = "Belts can't point into each other."
	if reason != "":
		if not quiet:
			_hud.show_toast(reason)
			_audio.play("error")
		return false
	if e.kind == SimGrid.Cell.BELT and world.belt_faces_belt(c, dir):  # a Wall hole that turns to take the line
		world.queue_command({"type": "rotate", "cell": c + SimBuilding.DIRS[dir], "dir": dir})
	if e.kind == SimGrid.Cell.BELT:
		_turn_bridge_to(c)
	var lone := world.lone_twinstone()  # the one that a new Twinstone is paired with
	world.queue_command({"type": "build", "kind": e.kind, "cell": c, "dir": dir, "tower": e.tower})
	for what: String in _copied:
		world.queue_command(_copied[what].merged({"type": what, "cell": c}))
	if e.kind in [SimGrid.Cell.TOWER, SimGrid.Cell.FACTORY, SimGrid.Cell.STOREHOUSE, SimGrid.Cell.SPLITTER] \
			or (e.kind == SimGrid.Cell.TWINSTONE and (lone == null or not _is_fed(lone))):
		# A belt line that ends next to the new building turns to feed it.
		for d in 4:
			var n: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
			if n is SimBelt and n.front() != c and world.building_at(n.front()) == null:
				world.queue_command({"type": "rotate", "cell": n.cell, "dir": (d + 2) % 4})
	if e.kind == SimGrid.Cell.BELT:
		# A belt that runs into a bridge from the side turns the bridge to carry its items across.
		var br: SimBelt = world.bridges.get(c + SimBuilding.DIRS[dir])
		var below := world.building_at(c + SimBuilding.DIRS[dir]) as SimBelt
		if br != null and br.dir != dir and below != null and below.dir % 2 != dir % 2 and not world.carries_on(br):
			world.queue_command({"type": "rotate", "cell": br.cell, "dir": dir, "bridge": true})
		# A belt leading away from a factory whose output port is free becomes its output:
		# the factory turns to face it.
		# The belt behind a new belt joins it if it was the dead end of a line.
		var prev: SimBuilding = world.building_at(c - SimBuilding.DIRS[dir])
		if prev is SimBelt and prev.dir != dir and world.building_at(prev.front()) == null and not world.bridges.has(prev.cell) and not (_drag_cells.get(prev.cell) is String):
			world.queue_command({"type": "rotate", "cell": prev.cell, "dir": dir})
	_audio.play("build")
	return true


## The way from a raised belt that ends in the air beside c, to c: -1 if there is none, or if something
## comes to c already.
func _bridge_end_beside(c: Vector2i) -> int:
	if _source_feeds(c, c):
		return -1
	for d in 4:
		var end: SimBelt = world.bridges.get(c - SimBuilding.DIRS[d])
		if world.ends_in_air(end) and end.dir != (d + 2) % 4:
			return d
	return -1


## A line that begins beside a raised belt that ends in the air goes on from it: that one turns.
func _turn_bridge_to(c: Vector2i) -> void:
	var d := _bridge_end_beside(c) if _drag_cells.is_empty() else -1
	if d >= 0:
		world.queue_command({"type": "rotate", "cell": c - SimBuilding.DIRS[d], "dir": d, "bridge": true})


## Is what a belt at c would face a Wall hole that nothing feeds yet? Then it can as well lead the other way.
func _hole_turns(c: Vector2i, dir: int) -> bool:
	var hole := world.building_at(c + SimBuilding.DIRS[dir]) as SimBelt
	return hole != null and hole.walled and not _source_feeds(hole.cell, c)


func _demolish(c: Vector2i) -> void:
	if world.bridges.has(c) or world.building_at(c) != null or world.grid.get_cell(c) == SimGrid.Cell.FENCE:
		world.queue_command({"type": "remove", "cell": c})
		_audio.play("demolish")


## The chosen Twinstone gets the one at c for its twin.
func _link_with(c: Vector2i) -> void:
	if c == _selected or not world.buildings.get(c) is SimTwinstone:
		_hud.show_toast("Choose another Twinstone.")
		return
	world.queue_command({"type": "pair", "cell": _selected, "with": c})
	_set_mode("none")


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
		var dir := SimBuilding.DIRS.find(step)
		var on_bridge: bool = _drag_cells.get(head) is String and _drag_cells[head] == "bridge"
		if _drag_cells.has(nxt):
			# Never back along our own line; straight across it, and on beyond, it goes on a bridge.
			var own := world.building_at(nxt) as SimBelt
			if not _build_id.begins_with("belt") or _drag_reverse >= 0 or nxt == c or _drag_cells[nxt] is String \
					or own == null or own.dir % 2 == dir % 2 or not _drag_cells.has(own.back()) or not _bridge_over(nxt, dir, on_bridge):
				break
			if not _drag_cells.get(head) is String:
				world.queue_command({"type": "rotate", "cell": head, "dir": dir})
			_drag_cells[nxt] = "bridge"
			head = nxt
			continue
		if _build_id == "bridge":  # raised belts, one after the other, also round corners
			if not _try_build(nxt, dir, true) and not world.bridges.has(nxt):
				break
			world.queue_command({"type": "rotate", "cell": head, "dir": dir, "bridge": true})
			_drag_cells[nxt] = "bridge"
			head = nxt
			continue
		if _build_id.begins_with("belt") and _drag_reverse >= 0:
			# Dragged out from a building's input: the line flows back towards it.
			var back := (dir + 2) % 4
			if _goes_along(nxt, back, on_bridge):
				_drag_cells[nxt] = "along"
				head = nxt
				continue
			if _drag_cells.get(head) is String and _drag_cells[head] == "along" and (world.building_at(nxt) is SimBelt or world.building_at(nxt) is SimSplitter):
				break
			var gap := world.building_at(nxt) as SimBelt
			var from_gap := world.building_at(head) as SimBelt
			if from_gap != null and from_gap.walled and not on_bridge and from_gap.dir % 2 != dir % 2:
				break
			if gap != null and gap.walled and (gap.dir == back or (gap.dir == dir and _hole_turns(head, dir))):  # through a Wall hole, the same way
				if gap.dir != back:
					world.queue_command({"type": "rotate", "cell": nxt, "dir": back})
				_drag_cells[nxt] = "hole"
				head = nxt
				continue
			if _bridge_over(nxt, back, on_bridge, nxt != c):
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
			if hole != null and hole.walled and (hole.dir == dir or (hole.dir % 2 == dir % 2 and _hole_turns(head, dir))):
				var head_belt := world.building_at(head) as SimBelt
				if hole.dir != dir:  # first, for a belt never turns to face another
					world.queue_command({"type": "rotate", "cell": nxt, "dir": dir})
				if on_bridge:
					world.queue_command({"type": "rotate", "cell": head, "dir": dir, "bridge": true})
				elif head_belt != null and not (head_belt.walled and head_belt.dir % 2 != dir % 2):
					world.queue_command({"type": "rotate", "cell": head, "dir": dir})
				var tool_tower: String = BuildCatalog.by_id(_build_id).get("tower", "")
				if tool_tower.begins_with("t") and int(tool_tower.substr(1)) > hole.tier:  # a faster line: the hole's belt too
					world.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": nxt, "dir": dir, "tower": tool_tower})
				_drag_cells[nxt] = "hole"
				head = nxt
				continue
			var head_hole := world.building_at(head) as SimBelt
			if head_hole != null and head_hole.walled and not on_bridge:
				if head_hole.dir % 2 != dir % 2:
					break  # out of a Wall hole only straight on, through the wall
				if head_hole.dir != dir:
					world.queue_command({"type": "rotate", "cell": head, "dir": dir})  # it faces the way the line leaves
			# Onto a line that runs the same way: along it, and on where it ends.
			if _drag_cells.get(head) is String and _drag_cells[head] == "along" and not _goes_along(nxt, dir, false):
				if world.building_at(nxt) is SimBelt or world.building_at(nxt) is SimSplitter or (head_hole != null and head_hole.dir != dir and world.building_at(head_hole.front()) != null):
					break  # that line leads on elsewhere
				if head_hole != null and head_hole.dir != dir:
					world.queue_command({"type": "rotate", "cell": head, "dir": dir})
			# Turn the head belt (placed by this drag) so it feeds the new one.
			if on_bridge or not _drag_cells.get(head) is String:
				world.queue_command({"type": "rotate", "cell": head, "dir": dir, "bridge": on_bridge})
			_build_dir = dir
			_grid_view.set_build_dir(dir)
			if _goes_along(nxt, dir, on_bridge):
				var tool: String = BuildCatalog.by_id(_build_id).get("tower", "")
				if tool.begins_with("t") and int(tool.substr(1)) > (world.building_at(nxt) as SimBelt).tier:
					world.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": nxt, "dir": dir, "tower": tool})
				_drag_cells[nxt] = "along"
				head = nxt
				continue
			# Across another belt line: hop over it on a belt bridge (Town Hall tier 2).
			if _bridge_over(nxt, dir, on_bridge, nxt != c):
				if not _drag_cells.get(head) is String:  # once more: against a line it can only turn now that it climbs
					world.queue_command({"type": "rotate", "cell": head, "dir": dir})
				_drag_cells[nxt] = "bridge"
				head = nxt
				continue
			var across := world.building_at(nxt) as SimBelt
			if across != null and across.dir % 2 != dir % 2 and world.tier < 2:
				_hud.show_toast("Crossing a belt needs a Belt Bridge – Tier 2.")
		var place_dir := dir
		if _build_id.begins_with("belt"):
			var into := _auto_belt_dir(nxt, head, false)  # end next to a tower/factory: point into it
			if into >= 0 and not _manual_dir and not _takes_from(world.building_at(nxt + step), nxt) and not world.belt_faces_belt(nxt, into):
				place_dir = into
		if not _try_build(nxt, place_dir, true):
			break  # blocked: the line stops here until the mouse finds a free tile
		_drag_cells[nxt] = true
		head = nxt
	_drag_head = head


## Of two Twinstones, is this the one where goods come out? Before anything leads to either of them it
## is the one that has something to give them to, or else the one that was built last.
func _is_exit(s: SimTwinstone) -> bool:
	var other := world.buildings.get(s.twin) as SimTwinstone
	if other == null:
		return false
	var flow := world.flow_from(s)
	if flow != 0:
		return flow != 1
	var here := not SimTwinstone.takers(world, s).is_empty()
	var there := not SimTwinstone.takers(world, other).is_empty()
	return here if here != there else s.id > other.id


## Does it hand goods to c, although it does not face that way: a mine, a splitter, a Twinstone?
func _gives_to(b: SimBuilding, c: Vector2i) -> bool:
	return b is SimMiner or (b is SimSplitter and c in b.outputs()) or (b is SimTwinstone and _is_exit(b))


## Does it take goods from c?
func _takes_from(b: SimBuilding, c: Vector2i) -> bool:
	return b is SimTower or b is SimLifeTree or b is SimPortal or (b is SimFactory and c in b.input_cells()) \
		or (b is SimTwinstone and not _is_exit(b))


## Direction from c into the intake of a factory, or -1. A belt drag that starts there
## runs towards it, unless something already feeds c. (A tower takes ammo from every side, so beside
## one the line goes the way it is drawn.)
func _belt_into_input(c: Vector2i) -> int:
	if _source_feeds(c, c):
		return -1
	for d in 4:
		var b := world.building_at(c + SimBuilding.DIRS[d])
		if b is SimFactory and _takes_from(b, c):
			return d
	return -1


## Does a dragged line that reaches c run on along a belt that is there already, the same way?
func _goes_along(c: Vector2i, dir: int, up: bool) -> bool:
	var on := world.building_at(c) as SimBelt
	return on != null and not on.walled and not up and on.dir == dir and not world.bridges.has(c)


## A dragged belt line reaching a belt that runs across it or against it, a splitter, a pipe, a wall, water or a node
## goes over it on a bridge: an existing bridge turns to carry the line, or a new one is built. False if it
## can't cross. up: the line is on a bridge already, and stays up over whatever belts there are.
func _bridge_over(c: Vector2i, dir: int, up := false, further := false) -> bool:
	var under_b := world.building_at(c)
	if under_b == null and further and world.belt_faces_belt(c, dir) and not _hole_turns(c, dir):
		pass  # a line comes against this one: up before it, and over
	elif under_b is SimSplitter:  # a line that ends at a splitter feeds it; drawn on past it, it goes over
		var beyond := world.building_at(c + SimBuilding.DIRS[dir])
		if not further or beyond is SimTower or (beyond is SimBelt and beyond.dir == dir and not up):
			return false
	elif under_b is SimBelt:
		if (under_b as SimBelt).dir == dir and not up:
			return false
	elif not (under_b is SimPipe) and not world.grid.get_cell(c) in [SimGrid.Cell.FENCE, SimGrid.Cell.WATER] \
			and not (under_b == null and world.grid.get_resource(c) != SimGrid.Ore.NONE):
		return false
	var br: SimBelt = world.bridges.get(c)
	if br != null:
		if br.dir != dir and world.carries_on(br):
			return false  # it carries another line
		if br.dir != dir:
			world.queue_command({"type": "rotate", "cell": c, "dir": dir, "bridge": true})
		return true
	if not world.can_build(c, SimGrid.Cell.BRIDGE):
		return false
	if not world.can_afford(SimGrid.Cell.BRIDGE):
		_hud.show_toast("Not enough resources in your storehouses.")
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
			if not world.carries_on(br) and br.front() != c and br.dir == d:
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
			if _gives_to(b, c):
				var away := (d + 2) % 4  # they output to several sides: point away
				if not world.belt_faces_belt(c, away):
					return away
			elif b != null and not (b is SimTower) and b.front() == c and not world.belt_faces_belt(c, b.dir):
				return b.dir
	for d in 4:
		var n := c + SimBuilding.DIRS[d]
		if came_from != null and n == came_from:
			continue
		var b: SimBuilding = world.building_at(n)
		if _takes_from(b, c) or b is SimTownHall:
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
	if _manual_dir and line.size() == 1:
		return  # the player turned it
	# Start: a line ending next to it (pointing at nothing) now feeds it – unless the start
	# already has a source (a factory, a mine, a belt or a splitter feeding it).
	for d in 4:
		if _source_feeds(first, line[1] if line.size() > 1 else first):
			break
		var n: SimBuilding = world.building_at(first + SimBuilding.DIRS[d])
		if n is SimBelt and not in_line.has(n.cell) and world.building_at(n.front()) == null:
			world.queue_command({"type": "rotate", "cell": n.cell, "dir": (d + 2) % 4})
			break
	if _manual_dir:
		return  # the player turned it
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


## A line drawn from a building that wants goods to one that hands them out would lead nowhere: it is
## turned round. Every other line goes the way it was drawn.
func _reverse_line_into_splitter() -> void:
	var line: Array = _drag_cells.keys()
	if line.size() < 2 or "along" in _drag_cells.values():
		return
	var last: Vector2i = line[-1]
	var ahead: Vector2i = last + (last - line[-2])
	var target: SimBuilding = world.building_at(ahead)
	# Into a splitter, a factory's output port or a Twinstone that gives goods: the line must lead
	# away instead – unless it was drawn from a source (e.g. a factory's output) to feed that splitter.
	if not (target is SimSplitter or target is SimMiner or (target is SimFactory and target.front() == last) or (target is SimTwinstone and _is_exit(target))):
		return
	if _source_feeds(line[0], line[1]) or not range(4).any(func(d: int) -> bool:
			return _takes_from(world.building_at(line[0] + SimBuilding.DIRS[d]), line[0])):
		return
	# Rotate from the far end first so no two belts ever face each other on the way.
	for i in line.size():
		var c: Vector2i = line[i]
		var to: Vector2i = (c + (c - line[1])) if i == 0 else line[i - 1]
		var raised: bool = _drag_cells[c] is String and _drag_cells[c] == "bridge"
		world.queue_command({"type": "rotate", "cell": c, "dir": SimBuilding.DIRS.find(to - c), "bridge": raised})


## Does something hand items to c (a building facing it, a mine, a splitter output)?
## `except` is a neighbour to ignore (the next belt of the same line).
func _source_feeds(c: Vector2i, except: Vector2i) -> bool:
	for d in 4:
		var n := c + SimBuilding.DIRS[d]
		if n == except:
			continue
		if world.bridges.has(n) and world.bridges[n].front() == c:
			return true
		var b: SimBuilding = world.building_at(n)
		if b == null or b is SimTower:
			continue
		if _gives_to(b, c) or b.front() == c:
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
			if (pass_i == 0 and not (b is SimSplitter) and not (b is SimMiner) and b.front() == c) or (pass_i == 1 and _gives_to(b, c)):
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
		elif _takes_from(b, c) or b is SimSplitter:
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
		if (n.front() == b.cell and not world.climbs(n)) or _gives_to(n, b.cell):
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
		elif (kind == SimGrid.Cell.FACTORY and b is SimTower) or (b is SimTwinstone and not _is_exit(b)):
			score = 1
		if score > best_score:
			best = d
			best_score = score
	return best


## A bridge crosses the belt under it: it runs across that belt, taking the way of a belt that
## already leads into it from the side, or the chosen direction if that already crosses.
func _auto_bridge_dir(c: Vector2i) -> int:
	var under := world.building_at(c) as SimBelt
	for d in 4:  # the line that comes here goes on: a raised belt, or one on the ground
		var from: Vector2i = c - SimBuilding.DIRS[d]
		var n := world.building_at(from) as SimBelt
		if (world.bridges.has(from) and world.bridges[from].dir == d) or (under == null and n != null and n.dir == d):
			return d
	if _bridge_end_beside(c) >= 0:
		return _bridge_end_beside(c)
	if under == null:
		return -1
	for d in 4:
		var n: SimBuilding = world.building_at(c - SimBuilding.DIRS[d])
		if n is SimBelt and n.front() == c and d % 2 != under.dir % 2:
			return d  # a side belt points in: carry its items across
	if _build_dir % 2 != under.dir % 2:
		return _build_dir
	return (under.dir + 1) % 4


## Direction that puts a building's back to a belt ending at c (the belt's own direction) or to a
## Twinstone that gives goods, or -1.
func _auto_intake_dir(c: Vector2i) -> int:
	for d in 4:
		var b: SimBuilding = world.building_at(c + SimBuilding.DIRS[d])
		if (b is SimBelt and not b.elevated and b.front() == c) or (b is SimTwinstone and _is_exit(b)):
			return (d + 2) % 4
	return -1


## A splitter follows the belt it is built on, or the belt that ends at c, or turns its back to a
## Twinstone that gives goods.
func _auto_splitter_dir(c: Vector2i) -> int:
	var here: SimBuilding = world.building_at(c)
	if here is SimBelt:
		return posmod(here.dir + _splitter_turn, 4)  # R turns it from the belt's direction
	for d in 4:
		var b: SimBuilding = world.building_at(c - SimBuilding.DIRS[d])
		if (b is SimBelt and b.front() == c) or (b is SimTwinstone and _is_exit(b)):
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


## With a faster belt chosen and the mouse over a line: every slower belt of it on the ground, in the
## order the goods go. What goes over bridges and through walls follows the belt before it.
func _belt_line_to_upgrade(c: Variant) -> Array:
	if c == null or not _build_id in ["belt2", "belt3"]:
		return []
	var tier := 2 if _build_id == "belt2" else 3
	var asked := [c, tier, _grid_view.seen()]
	if asked == _line_asked:
		return _upgrade_line
	_line_asked = asked
	for at_bridge in [true, false]:
		var slower := world.belt_line(c, at_bridge).filter(func(b: SimBelt) -> bool: return not b.elevated and b.tier < tier)
		if not slower.is_empty():
			return slower.map(func(b: SimBelt) -> Vector2i: return b.cell)
	return []


var _line_asked := []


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
		if _mode == "demolish" or _build_id in ["belt", "belt2", "belt3", "fence", "pipe", "bridge"]:
			_drag_to(_hover_cell)


func _on_left_click() -> void:
	if _hover_cell == null:
		return
	var c: Vector2i = _hover_cell
	if _mode in ["build", "demolish"]:
		world.queue_command({"type": "stroke"})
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
			# A raised line goes on from any bridge, also round a corner.
			if _build_id == "bridge" and world.bridges.has(c):
				_dragging = true
				_drag_last = c
				_drag_cells = {c: "bridge"}
				_drag_head = c
				_drag_reverse = -1
				return
			var onto_belt: bool = (_build_id in ["splitter", "bridge", "fence", "wall_hole"] and world.building_at(c) is SimBelt) \
				or (_build_id == "wall_hole" and world.grid.get_cell(c) == SimGrid.Cell.FENCE) \
				or (_build_id == "bridge" and not world.bridges.has(c) and (world.building_at(c) is SimPipe or world.building_at(c) is SimSplitter or world.grid.get_cell(c) == SimGrid.Cell.FENCE))
			if not onto_belt and world.grid.get_cell(c) != SimGrid.Cell.EMPTY and not world.grid.is_terrain(c):
				_select(c)  # clicking an existing building shows it
				_set_mode("none")
				return
			_dragging = true
			_drag_last = c
			_drag_cells = {}
			_drag_head = null
			_drag_reverse = _belt_into_input(c) if _build_id.begins_with("belt") and not _manual_dir else -1
			if _try_build(c, _drag_reverse if _drag_reverse >= 0 else _place_dir(c)):
				_drag_cells[c] = "bridge" if _build_id == "bridge" else true
				_drag_head = c
		"demolish":
			_demolish(c)
			_dragging = true
			_drag_last = c
		"carry":
			_drop_carry(c)
		"link":
			_link_with(c)
		_:
			if world.ground_items.has(c):
				_take_item("ground", c)  # pick up an item lying here
				return
			if world.bridges.has(c) or (world.grid.get_cell(c) != SimGrid.Cell.EMPTY and not world.grid.is_terrain(c)):
				_select(c)
				_audio.play("click")
			else:
				_select(null)


func _handle_key(event: InputEventKey) -> void:
	if event.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _hud.chat_open():
		_hud.open_chat()
		return
	if world.result != SimWorld.Result.PLAYING and event.keycode == KEY_R:
		_restart()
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
				world.queue_command({"type": "stroke"})
				_demolish(_selected)
				_select(null)
		KEY_Q:
			_copy_building()
		KEY_Z:
			_undo()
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
