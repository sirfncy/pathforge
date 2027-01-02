extends SceneTree
## Run: godot --headless --path . --script res://tests/run_tests.gd

var _failures := 0
var _checks := 0


func _init() -> void:
	_test_tick_advances()
	_test_commands_apply_on_next_tick()
	_test_building_in_a_pause()
	_test_out_of_bounds_ignored()
	_test_determinism()
	_test_open_field_path()
	_test_fence_lengthens_path()
	_test_cannot_fully_block()
	_test_cannot_fence_spawn_exit_or_monster()
	_test_monsters_leak()
	_test_village_burns_with_the_lives()
	_test_monsters_follow_maze()
	_test_diagonal_cost()
	_test_no_corner_cutting()
	_test_cannot_fence_diagonal_corner()
	_test_isqrt()
	_test_tower_blocks_path()
	_test_tower_kills_monster()
	_test_tower_targets_closest_to_exit()
	_test_monster_traits()
	_test_auto_goes_on_at_once()
	_test_patch_notes()
	_test_projectile_fizzles_without_target()
	_test_remove_tower()
	_test_determinism_with_towers()
	_test_wave_schedule()
	_test_waves_overlap_on_timer()
	_test_lose_when_lives_run_out()
	_test_win_when_all_killed()
	_test_default_waves_get_harder()
	_test_default_map_has_nodes()
	_test_miner_only_on_nodes()
	_test_belt_carries_item()
	_test_belt_rejects_from_front()
	_test_full_chain_feeds_tower()
	_test_tower_needs_ammo()
	_test_belts_never_block_path()
	_test_determinism_with_factory()
	_test_building_is_free()
	_test_storehouse_is_the_bank()
	_test_wood_and_stone_nodes()
	_test_boulder_recipe()
	_test_switch_recipe_keeps_inputs()
	_test_towers_take_their_own_ammo()
	_test_upgrade_costs_minerals_and_keeps_state()
	_test_kills_are_credited_to_the_tower()
	_test_tower_levels_add_dps()
	_test_splash_hits_group()
	_test_rotate_belt()
	_test_next_wave_now()
	_test_belts_never_face_each_other()
	_test_first_wave_triggers()
	_test_save_and_load_continue_identically()
	_test_saves_know_their_version()
	_test_versions()
	_test_old_saves_go()
	_test_flow_is_measured()
	_test_supply_is_shown()
	_test_volume()
	_test_loading_bar()
	_test_shell_and_game_fit()
	_test_miner_outputs_to_every_side()
	_test_splitter_shares_three_ways()
	_test_splitter_on_a_belt()
	_test_town_hall_tiers()
	_test_first_wave_waits_for_towers()
	_test_quest_line()
	_test_demolish_refunds()
	_test_armory_makes_special_ammo()
	_test_academy_research()
	_test_academy_net()
	_test_town_hall_removed_from_any_tile()
	_test_splitter_on_curve_keeps_flowing()
	_test_factory_outputs_to_side_belt()
	_test_splitter_in_line_uses_all_outputs()
	_test_construction_takes_time()
	_test_bridge_lets_lines_cross()
	_test_goods_get_on_only_where_they_belong()
	_test_raised_line_turns_over_another()
	_test_bridge_over_a_splitter()
	_test_splitter_feeds_the_line_under_a_bridge()
	_test_splitter_leaves_the_road_open()
	_test_what_was_paid_comes_back()
	_test_a_save_keeps_bursts_and_boosts()
	_test_the_last_life_is_the_last()
	_test_waves_are_named()
	_test_every_node_can_be_reached()
	_test_sounds_have_their_names()
	_test_the_last_stroke_can_be_undone()
	_test_undo_at_random()
	_test_bridges_keep_lines_apart()
	_test_bridges_turn_and_stand_anywhere()
	_test_clear_belt()
	_test_full_belts_keep_their_word()
	_test_items_stay_during_a_wave()
	_test_storehouse_only_from_belts()
	_test_storehouse_output()
	_test_academy_needs_tier2()
	_test_two_upgrades_each()
	_test_item_factory_and_tower_items()
	_test_spell_items()
	_test_manual_waves()
	_test_slow_and_storm_towers()
	_test_cards_every_five_waves()
	_test_water_speeds_up_buildings()
	_test_sniper_takes_magic_arrows()
	_test_long_lines_feed_every_tower()
	_test_fast_lines_stay_fast()
	_test_waves_keep_growing()
	_test_towers_grow_with_the_tiers()
	_test_road_is_foreseen()
	_test_water_cannon()
	_test_portal()
	_test_twinstones()
	_test_every_price_can_be_paid()
	_test_early_start_pays()
	_test_hungry_towers_are_told()
	_test_just_enough_ammo_is_enough()
	_test_rates_can_be_split()
	_test_some_split()
	_test_some_heal()
	_test_boss_roars()
	_test_boss_calls_its_young()
	_test_boss_is_warded()
	_test_bosses_learn()
	_test_second_gate()
	_test_second_gate_on_every_map()
	_test_old_apps_know_the_shaders()
	if _checks == 0:
		_failures += 1
		print("FAIL: no checks were run (compile error?)")
	if _failures == 0:
		print("ALL TESTS OK (%d checks)" % _checks)
	else:
		print("%d TEST(S) FAILED" % _failures)
	quit(1 if _failures > 0 else 0)


## Test world: a single wave that starts immediately (15 monsters, 100 HP, 1 per second).
const TEST_WAVE := {"name": "Test", "hp": 100, "speed": 60, "count": 15, "interval": 30}

func _w(w: int = 40, h: int = 30, waves: Array[Dictionary] = [TEST_WAVE]) -> SimWorld:
	var world := SimWorld.new(w, h, waves)
	world.prep_ticks = 0
	world.infinite_ammo = true
	world.free_towers = true
	world.tier = 2  # everything unlocked; _test_town_hall_tiers checks the locks
	world.instant_build = true  # _test_construction_takes_time checks build times
	for y in h:  # no nodes in test worlds unless the test places them itself
		for x in w:
			world.grid.set_resource(Vector2i(x, y), SimGrid.Ore.NONE)
	world._recompute_flow()  # nodes block the monsters: the path changes without them
	return world


## World without monsters, for testing the production chain.
func _factory_world() -> SimWorld:
	var no_waves: Array[Dictionary] = []
	var w := _w(20, 11, no_waves)
	w.infinite_ammo = false
	return w


func _check(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures += 1
		print("FAIL: ", msg)


func _test_tick_advances() -> void:
	var w := _w()
	for i in 10:
		w.step()
	_check(w.tick == 10, "tick should be 10 after 10 steps")


func _test_commands_apply_on_next_tick() -> void:
	var w := _w()
	var c := Vector2i(3, 4)
	w.queue_command({"type": "place_fence", "cell": c})
	_check(w.grid.get_cell(c) == SimGrid.Cell.EMPTY, "command should not be applied before step()")
	w.step()
	_check(w.grid.get_cell(c) == SimGrid.Cell.FENCE, "fence should exist after step()")
	w.queue_command({"type": "remove", "cell": c})
	w.step()
	_check(w.grid.get_cell(c) == SimGrid.Cell.EMPTY, "fence should be gone after remove")


## What is built while the game stands still shows at once, and changes nothing about the outcome.
func _test_building_in_a_pause() -> void:
	var paused := _w()
	var running := _w()
	var c := Vector2i(3, 4)
	for w: SimWorld in [paused, running]:
		for i in 30:
			w.step()
		w.queue_command({"type": "place_fence", "cell": c})
		_build(w, SimGrid.Cell.TOWER, Vector2i(5, 4))
	_check(paused.has_commands(), "commands wait until they are carried out")
	paused.apply_commands()
	_check(paused.grid.get_cell(c) == SimGrid.Cell.FENCE and paused.tick == 30, "built in the pause, without time passing")
	_check(not paused.has_commands(), "each command is carried out once")
	for i in 400:
		paused.step()
		running.step()
	_check(paused.checksum() == running.checksum(), "building in a pause gives the same game")


func _test_out_of_bounds_ignored() -> void:
	var w := _w(5, 5)
	w.queue_command({"type": "place_fence", "cell": Vector2i(10, 10)})
	w.step()
	_check(w.tick == 1, "out-of-bounds command should be ignored without crashing")


func _test_determinism() -> void:
	var a := _w()
	var b := _w()
	for w in [a, b]:
		for i in 100:
			if i % 7 == 0:
				w.queue_command({"type": "place_fence", "cell": Vector2i(i % 40, i % 30)})
			w.step()
	_check(a.checksum() == b.checksum(), "same commands should give the same state")


func _test_open_field_path() -> void:
	var w := _w(40, 30)
	var path := w.flow.path_from(w.spawn_cell)
	_check(path.size() == 40, "straight path across empty map should be 40 cells, was %d" % path.size())
	_check(path[-1] == w.exit_cell, "path should end at the exit")


func _test_fence_lengthens_path() -> void:
	var w := _w(40, 30)
	var before := w.flow.distance(w.spawn_cell)
	for y in range(5, 25):
		w.queue_command({"type": "place_fence", "cell": Vector2i(20, y)})
	w.step()
	var after := w.flow.distance(w.spawn_cell)
	_check(after > before, "a wall should lengthen the path (%d -> %d)" % [before, after])


func _test_cannot_fully_block() -> void:
	var w := _w(10, 10)
	for y in 9:
		w.queue_command({"type": "place_fence", "cell": Vector2i(5, y)})
	w.step()
	_check(w.grid.get_cell(Vector2i(5, 8)) == SimGrid.Cell.FENCE, "an almost complete wall should be buildable")
	_check(not w.can_build(Vector2i(5, 9)), "the last gap should not be closable")
	w.queue_command({"type": "place_fence", "cell": Vector2i(5, 9)})
	w.step()
	_check(w.grid.get_cell(Vector2i(5, 9)) == SimGrid.Cell.EMPTY, "the command should be ignored")
	_check(w.flow.reachable(w.spawn_cell), "the path should still exist")


func _test_cannot_fence_spawn_exit_or_monster() -> void:
	var w := _w(10, 10)
	_check(not w.can_build(w.spawn_cell), "not on the entrance")
	_check(not w.can_build(w.exit_cell), "not on the exit")
	w.step()  # first monster spawns
	var m: SimMonster = w.monsters[0]
	_check(not w.can_build(m.target), "not where a monster is heading")


func _test_monsters_leak() -> void:
	var w := _w(40, 30)
	w.lives = 30  # more than the 15 test monsters
	for i in 2000:
		w.step()
	_check(w.spawned == 15, "all test monsters should have spawned")
	_check(w.leaked == 15 and w.lives == 30 - 15, "all should leak and cost lives")
	_check(w.result == SimWorld.Result.WON, "a round with lives left should count as won")


func _test_village_burns_with_the_lives() -> void:
	_check(Village.harm(SimWorld.START_LIVES).max() == 0, "with all lives left the village is whole")
	_check(Village.harm(SimWorld.START_LIVES + 7).max() == 0, "lives to spare do not harm it")
	_check(Village.harm(0) == [2, 2, 2, 2, 2, 1], "with no lives left every house is lost and the chapel burns")
	for lives in range(SimWorld.START_LIVES, 0, -1):
		var before := Village.harm(lives)
		var after := Village.harm(lives - 1)
		var changed := 0
		for i in 5:
			changed += after[i] - before[i]
		_check(changed == 1, "every life lost should harm one house (%d lives)" % lives)
	# A boss that costs five lives strikes the first two houses twice and the third once.
	var w := _w(20, 10)
	var village := Village.new()
	village._world = w
	w.lives = SimWorld.START_LIVES - 5
	_check(village.send(5) == [0, 0, 1, 1, 2], "a boss should go from house to house")
	w.lives -= 2  # two get through in the same tick
	_check(village.send(1) == [2] and village.send(1) == [3], "each should have a blow of its own")
	_check(village.send(1).is_empty() and village.under_attack(), "no more blows than lives lost")
	village.free()


func _test_monsters_follow_maze() -> void:
	# A monster should never stand on a fence, even when we build while they walk.
	var w := _w(20, 12)
	var ok := true
	for i in 1200:
		if i % 40 == 5:
			w.queue_command({"type": "place_fence", "cell": Vector2i(4 + (i / 40) % 12, (i * 7) % 12)})
		w.step()
		for m in w.monsters:
			if not w.grid.is_walkable(m.cell()):
				ok = false
	_check(ok, "monsters should never end up on a fence")


func _test_diagonal_cost() -> void:
	var g := SimGrid.new(5, 5)
	var f := SimFlowField.new()
	f.compute(g, Vector2i(4, 4))
	_check(f.distance(Vector2i(0, 0)) == 80, "no diagonal steps: 8 straight steps = 80, was %d" % f.distance(Vector2i(0, 0)))
	var path := f.path_from(Vector2i(0, 0))
	var straight := path.size() == 9
	for i in range(1, path.size()):
		var d := path[i] - path[i - 1]
		straight = straight and absi(d.x) + absi(d.y) == 1
	_check(straight, "the path walks whole tiles, never diagonally")


func _test_no_corner_cutting() -> void:
	var g := SimGrid.new(3, 3)
	g.set_cell(Vector2i(1, 2), SimGrid.Cell.FENCE)
	var f := SimFlowField.new()
	f.compute(g, Vector2i(2, 2))
	_check(f.distance(Vector2i(1, 1)) == 20, "a fence in the corner should force two straight steps")
	g.set_cell(Vector2i(2, 1), SimGrid.Cell.FENCE)
	f.compute(g, Vector2i(2, 2))
	_check(not f.reachable(Vector2i(1, 1)), "two diagonal fences should not be slippable between")


func _test_cannot_fence_diagonal_corner() -> void:
	var w := _w(10, 10)
	var m := SimMonster.new(99, Vector2i(2, 2), 10)
	m.target = Vector2i(3, 3)
	w.monsters.append(m)
	_check(not w.can_build(Vector2i(3, 2)), "not on the corner cell while a monster walks diagonally")
	_check(not w.can_build(Vector2i(2, 3)), "not on the other corner cell either")


func _test_isqrt() -> void:
	var ok := true
	for n in [0, 1, 2, 3, 4, 15, 16, 17, 999999, 1000000, 2000000, 12250000]:
		var r := SimWorld.isqrt(n)
		if not (r * r <= n and (r + 1) * (r + 1) > n):
			ok = false
	_check(ok, "isqrt should be exact")


func _test_tower_blocks_path() -> void:
	var w := _w(10, 10)
	var before := w.flow.distance(w.spawn_cell)
	w.queue_command({"type": "place_tower", "cell": Vector2i(4, 5)})
	w.step()
	_check(w.towers.size() == 1, "the tower should exist")
	_check(w.flow.distance(w.spawn_cell) > before, "the tower should block the path")
	for y in 10:
		if y != 5:
			w.queue_command({"type": "place_tower", "cell": Vector2i(6, y)})
	w.step()
	_check(w.towers.size() == 9 or w.towers.size() == 10, "an almost complete tower wall should be buildable")
	_check(w.flow.reachable(w.spawn_cell), "towers should not be able to close the path")


func _test_tower_kills_monster() -> void:
	var w := _w(40, 30)
	# Towers along the path. 100 HP / 25 damage = 4 hits per monster.
	for x in [6, 14, 22, 30]:
		w.queue_command({"type": "place_tower", "cell": Vector2i(x, 14)})
	for i in 2000:
		w.step()
	_check(w.killed > 0, "the towers should kill monsters, killed %d" % w.killed)
	_check(w.killed + w.leaked == 15, "every monster should either die or leak (%d+%d)" % [w.killed, w.leaked])


func _test_tower_targets_closest_to_exit() -> void:
	var w := _w(20, 11)
	w.queue_command({"type": "place_tower", "cell": Vector2i(8, 4)})
	w.step()
	var far := SimMonster.new(500, Vector2i(6, 5), 0)
	var near := SimMonster.new(501, Vector2i(9, 5), 0)
	w.monsters = [far, near]
	w.towers[0].cooldown = 0
	w._fire_towers()
	_check(w.projectiles.size() == 1, "one shot should be fired")
	_check(w.projectiles[0].target_id == 501, "the tower should target the monster closest to the exit")


## With Auto on nobody waits long for the next wave once one is beaten.
func _test_auto_goes_on_at_once() -> void:
	var easy := {"name": "S", "hp": 10, "speed": 5, "count": 1, "interval": 10}
	var w := _w(40, 30, [easy, easy, easy.merged({"traits": ["stealth"]}), easy])
	w.step()
	_check(w.stealth_ahead() == 2, "two waves before Stealth it is told")
	w.monsters[0].hp = 0
	w.step()
	w.step()
	_check(not w.wave_running() and w.ticks_to_next_wave() > SimWaves.BREATH_TICKS - 5 and w.ticks_to_next_wave() <= SimWaves.BREATH_TICKS,
		"a beaten wave is followed after %d ticks" % w.ticks_to_next_wave())
	w.auto_waves = false
	_check(w.ticks_to_next_wave() == -1, "but not without Auto")
	w.auto_waves = true
	for i in SimWaves.BREATH_TICKS:
		w.step()
	_check(w.waves_started() == 2, "and there it is")
	w.wave_starts.append(w.tick)
	_check(w.stealth_ahead() == -1, "what has come is no longer ahead")


func _test_patch_notes() -> void:
	var notes := PatchNotes.all()
	var before := ""
	for v: String in notes:
		_check(before == "" or Versions.later(before, v), "the newest version first: %s, %s" % [before, v])
		_check(not notes[v].notes.is_empty() and notes[v].date.length() == 10, "notes for %s" % v)
		before = v
	_check(not Versions.later(Versions.running(), notes.keys()[0]), "there are notes for the version that is made")


func _test_monster_traits() -> void:
	var w := _w(20, 11)
	w.queue_command({"type": "place_tower", "cell": Vector2i(8, 4)})
	w.step()
	var t: SimTower = w.towers[0]
	# Stealth: an Arrow Tower can't see it; a Detect tower in range reveals it.
	var ghost := SimMonster.new(600, Vector2i(9, 5), 0)
	ghost.traits = ["stealth"]
	w.monsters = [ghost]
	t.cooldown = 0
	w._reveal_stealth()
	w._fire_towers()
	_check(w.projectiles.is_empty(), "a tower without Detect should not shoot a stealthed monster")
	var slow := SimTower.new(990, Vector2i(10, 4), 0, "slow")
	w.towers.append(slow)
	w.infinite_ammo = false
	w._reveal_stealth()
	_check(not ghost.visible(), "a Detect tower without ammo should reveal nothing")
	slow.ammo = 1
	w._reveal_stealth()
	_check(ghost.visible(), "a Detect tower in range should reveal a stealthed monster")
	# Armored: half damage, unless the tower pierces.
	var tank := SimMonster.new(601, Vector2i(9, 5), 0, 1000)
	tank.traits = ["armored", "immune", "regen"]
	w._damage(tank, 100, t.id)
	_check(tank.hp == 950, "armor should halve an Arrow Tower's hit (hp %d)" % tank.hp)
	var sn := SimTower.new(991, Vector2i(12, 4), 0, "sniper")
	w.towers.append(sn)
	w._damage(tank, 100, sn.id)
	_check(tank.hp == 850, "a piercing hit should do full damage (hp %d)" % tank.hp)
	_check(tank.burn_ticks > 0, "a burning hit should stop regen")
	# Immune: no slow from a plain Slow Tower, but from an Arcane one.
	_check(not w._can_slow(tank, slow.id), "an immune monster should not be slowed by a Slow Tower")
	var fr := SimTower.new(992, Vector2i(14, 4), 0, "frost")
	w.towers.append(fr)
	_check(w._can_slow(tank, fr.id), "an Arcane tower should slow an immune monster")
	# Regen: a boss heals a far smaller share than other monsters.
	var healed := {}
	for boss in [false, true]:
		var rw := _w(20, 11)
		rw.waves = [{"name": "X", "hp": 10000, "speed": 0, "count": 1, "interval": 30, "boss": boss}] as Array[Dictionary]
		var rm := SimMonster.new(700, Vector2i(9, 5), 0, 10000)
		rm.traits = ["regen"]
		rm.boss = boss
		rm.hp = 5000
		rw.monsters = [rm]
		for i in SimTraits.REGEN_EVERY:
			rw._move_monsters()
			rw.tick += 1
		healed[boss] = rm.hp - 5000
	_check(healed[false] == 200 and healed[true] == 50, "regen per second should be 200 and 50 for a boss, was %s" % healed)
	# The first Stealth wave can't end a game on its own.
	for wv in SimWaves.default_waves():
		if "stealth" in wv.get("traits", []):
			_check(wv.count < SimWorld.START_LIVES, "the first Stealth wave should be smaller than the starting lives")
			break
	# Every trait's counter is on a tower unlocked before the first wave with that trait.
	var waves := SimWaves.default_waves()
	for i in waves.size():
		for tr in waves[i].get("traits", []):
			if SimTraits.counter(tr) == "":
				continue
			var best := 9
			for id in SimTraits.towers_with(SimTraits.counter(tr)):
				best = mini(best, SimTowerTypes.TYPES[id].get("tier", 2))
			var need := 1
			for tier in SimTownHall.TIER_WAVES:
				if tier <= best:
					need = maxi(need, SimTownHall.TIER_WAVES[tier] + 1)
			_check(i + 1 > need, "wave %d (%s) comes before its counter is unlocked (after wave %d)" % [i + 1, tr, need])


func _test_projectile_fizzles_without_target() -> void:
	var w := _w(20, 11)
	w.projectiles.append(SimProjectile.new(900, Vector2i(500, 500), 12345, 10, 100))
	w._move_projectiles()
	_check(w.projectiles.is_empty(), "shots without a target should disappear")


func _test_remove_tower() -> void:
	var w := _w(10, 10)
	w.queue_command({"type": "place_tower", "cell": Vector2i(3, 3)})
	w.step()
	w.queue_command({"type": "remove", "cell": Vector2i(3, 3)})
	w.step()
	_check(w.towers.is_empty(), "the tower should be removed")
	_check(w.grid.get_cell(Vector2i(3, 3)) == SimGrid.Cell.EMPTY, "the cell should be empty")


func _test_determinism_with_towers() -> void:
	var a := _w()
	var b := _w()
	for w in [a, b]:
		for i in 900:
			if i % 23 == 0:
				w.queue_command({"type": "place_tower", "cell": Vector2i(3 + (i * 3) % 34, (i * 5) % 30)})
			w.step()
	_check(a.killed > 0 or a.leaked > 0, "something should have happened")
	_check(a.checksum() == b.checksum(), "same commands with towers should give the same state")


func _test_wave_schedule() -> void:
	var w := SimWorld.new(40, 30)  # real waves and real build time
	_check(w.waves.size() == 30 and w.waves[9].get("boss", false) and w.waves[19].get("boss", false) and w.waves[29].get("boss", false), "30 waves, bosses on 10, 20 and 30")
	_check(w.waves[9].lives == 5 and w.waves[29].lives == 5 and w.waves[9].count == 1, "a boss is one monster that costs 5 lives")
	var sizes := {}
	for wave in w.waves:
		sizes[wave.count] = true
	_check(sizes.has(6) and sizes.has(22), "wave sizes vary from a few to many")
	for i in SimWaves.PREP_TICKS:
		w.step()
	_check(w.spawned == 0, "no monsters during build time")
	_check(w.waves_started() == 0 or w.waves_started() == 1, "first wave just about to start")
	w.step()
	_check(w.spawned == 1 and w.waves_started() == 1, "first monster when build time is over")
	_check(w.ticks_to_next_wave() == SimWaves.WAVE_GAP_TICKS - 1, "countdown to wave 2")


func _test_waves_overlap_on_timer() -> void:
	# Two slow waves with a short gap: wave 2 should arrive even if wave 1 is alive.
	var slow := {"name": "S", "hp": 100000, "speed": 5, "count": 3, "interval": 10}
	var w := _w(40, 30, [slow, slow])
	w.wave_gap_ticks = 60
	for i in 61:
		w.step()
	_check(w.waves_started() == 2, "wave 2 should have started on time")
	_check(w.monsters.size() == 4, "monsters from both waves should be on the map, was %d" % w.monsters.size())
	_check(w.monsters[-1].wave == 1, "the newest monster should belong to wave 2")


func _test_lose_when_lives_run_out() -> void:
	var many := {"name": "M", "hp": 100, "speed": 200, "count": SimWorld.START_LIVES + 5, "interval": 5}
	var w := _w(20, 10, [many])
	for i in 600:
		w.step()
	_check(w.result == SimWorld.Result.LOST, "loss when lives run out")
	_check(w.lives == 0, "lives should not go negative")
	var before := w.monsters.size()
	for i in 100:
		w.step()
	_check(w.monsters.size() == before, "the simulation stands still after a loss")
	_check(w.leaked == SimWorld.START_LIVES, "no more leaks after a loss")


func _test_win_when_all_killed() -> void:
	var weak := {"name": "W", "hp": 10, "speed": 30, "count": 5, "interval": 30}
	var w := _w(20, 11, [weak])
	for x in [4, 8, 12]:
		w.queue_command({"type": "place_tower", "cell": Vector2i(x, 4)})
	for i in 1500:
		w.step()
	_check(w.killed == 5 and w.leaked == 0, "all should be killed (%d killed, %d leaked)" % [w.killed, w.leaked])
	_check(w.result == SimWorld.Result.WON, "win when all waves are done")


func _test_default_waves_get_harder() -> void:
	var ws := SimWaves.default_waves()
	var ok := true
	for i in range(1, ws.size()):
		if ws[i].hp <= ws[i - 1].hp and ws[i].speed <= ws[i - 1].speed and SimWaves.whole(ws[i]) <= SimWaves.whole(ws[i - 1]):
			ok = false
	_check(ok, "each wave has more health, is faster or has more of them than the last")
	var names := {}
	for w in ws:
		names[w.name] = true
	_check(names.size() == ws.size(), "each wave should have a new monster type")


const E := 0  # directions: east, south, west, north
const S := 1
const W := 2
const N := 3


func _build(w: SimWorld, kind: int, c: Vector2i, dir: int = E) -> void:
	w.queue_command({"type": "build", "kind": kind, "cell": c, "dir": dir})
	if kind == SimGrid.Cell.FACTORY or kind == SimGrid.Cell.ARMORY:  # no recipe is chosen by default
		w.queue_command({"type": "set_recipe", "cell": c, "recipe": "arrows" if kind == SimGrid.Cell.FACTORY else "fire_arrows"})


func _test_default_map_has_nodes() -> void:
	var w := SimWorld.new(40, 30)
	var count := {SimGrid.Ore.MINERAL: 0, SimGrid.Ore.WOOD: 0, SimGrid.Ore.STONE: 0}
	for y in 30:
		for x in 40:
			var ore := w.grid.get_resource(Vector2i(x, y))
			if count.has(ore):
				count[ore] += 1
	_check(count[SimGrid.Ore.MINERAL] == 8, "two 2x2 mineral nodes, had %d tiles" % count[SimGrid.Ore.MINERAL])
	_check(count[SimGrid.Ore.WOOD] == 20 and count[SimGrid.Ore.STONE] == 16, "five wood and four stone nodes (%d, %d)" % [count[SimGrid.Ore.WOOD], count[SimGrid.Ore.STONE]])
	var mineral_near_edge := false
	for y in w.grid.height / 5:
		for x in 40:
			if w.grid.get_resource(Vector2i(x, y)) == SimGrid.Ore.MINERAL:
				mineral_near_edge = true
	_check(mineral_near_edge, "a mineral node sits near the top edge of the map")


func _test_miner_only_on_nodes() -> void:
	var w := _factory_world()
	w.grid.set_resource(Vector2i(3, 3), SimGrid.Ore.MINERAL)
	_check(w.can_build(Vector2i(3, 3), SimGrid.Cell.MINER), "miner on node")
	_check(not w.can_build(Vector2i(4, 3), SimGrid.Cell.MINER), "no miner off a node")
	_check(not w.can_build(Vector2i(3, 3), SimGrid.Cell.BELT), "no belt on a node")
	_check(not w.can_build(Vector2i(3, 3), SimGrid.Cell.TOWER), "no tower on a node")


func _test_belt_carries_item() -> void:
	var w := _factory_world()
	for x in range(2, 6):
		_build(w, SimGrid.Cell.BELT, Vector2i(x, 2), E)
	w.step()
	var first: SimBelt = w.buildings[Vector2i(2, 2)]
	first.accept(SimBuilding.Item.MINERAL, Vector2i(1, 2))
	for i in 3 * 32:  # three cells at about one cell per second
		w.step()
	var last: SimBelt = w.buildings[Vector2i(5, 2)]
	_check(first.item == SimBuilding.Item.NONE, "the item should have left the first belt")
	_check(last.item == SimBuilding.Item.MINERAL, "the item should have reached the last belt")


func _test_belt_rejects_from_front() -> void:
	var b := SimBelt.new(1, Vector2i(5, 5), E)
	_check(not b.accept(SimBuilding.Item.MINERAL, Vector2i(6, 5)), "a belt does not accept from its output")
	_check(b.accept(SimBuilding.Item.MINERAL, Vector2i(5, 4)), "a belt accepts from the side")
	_check(not b.accept(SimBuilding.Item.MINERAL, Vector2i(4, 5)), "a full belt does not accept")


## Node -> miner -> belt -> factory -> belt -> tower.
func _make_chain(w: SimWorld) -> void:
	w.grid.set_resource(Vector2i(2, 2), SimGrid.Ore.WOOD)
	_build(w, SimGrid.Cell.HARVESTER, Vector2i(2, 2), E)
	_build(w, SimGrid.Cell.BELT, Vector2i(3, 2), E)
	_build(w, SimGrid.Cell.BELT, Vector2i(4, 2), E)
	_build(w, SimGrid.Cell.FACTORY, Vector2i(5, 2), E)  # 2×2: (5..6, 2..3), output at (7, 2)
	_build(w, SimGrid.Cell.BELT, Vector2i(7, 2), E)
	_build(w, SimGrid.Cell.BELT, Vector2i(8, 2), S)
	_build(w, SimGrid.Cell.BELT, Vector2i(8, 3), S)
	_build(w, SimGrid.Cell.TOWER, Vector2i(8, 4))
	w.step()


func _test_full_chain_feeds_tower() -> void:
	var w := _factory_world()
	_make_chain(w)
	_check(w.buildings.size() == 8, "all 8 buildings should exist, found %d" % w.buildings.size())
	for i in 30 * 20:  # 20 seconds
		w.step()
	var miner: SimMiner = w.buildings[Vector2i(2, 2)]
	var factory: SimFactory = w.buildings[Vector2i(5, 2)]
	var tower: SimTower = w.buildings[Vector2i(8, 4)]
	_check(tower.ammo > 0, "the tower should have received ammo, had %d" % tower.ammo)
	# 20 s / 1.5 s per mineral ≈ 13 minerals ≈ 52 ammo, but the tower's magazine only holds 10.
	_check(tower.ammo == SimTower.AMMO_MAX, "the tower should be full after 20 s, had %d" % tower.ammo)
	# The rest is used up all the same: the belt in front of the tower never jams.
	var last_belt: SimBelt = w.buildings[Vector2i(8, 3)]
	var moving := false
	for i in 30:
		w.step()
		moving = moving or last_belt.progress < SimWorld.UNIT
	_check(moving, "ammo keeps flowing into a full tower: the surplus is used up")


func _test_tower_needs_ammo() -> void:
	var weak := {"name": "W", "hp": 10, "speed": 30, "count": 3, "interval": 30}
	var waves: Array[Dictionary] = [weak]
	var w := _w(20, 11, waves)
	w.infinite_ammo = false
	_build(w, SimGrid.Cell.TOWER, Vector2i(4, 4))
	for i in 900:
		w.step()
	_check(w.killed == 0 and w.leaked == 3, "a tower without ammo should not fire")
	var w2 := _w(20, 11, waves)
	w2.infinite_ammo = false
	_build(w2, SimGrid.Cell.TOWER, Vector2i(4, 4))
	w2.step()
	(w2.buildings[Vector2i(4, 4)] as SimTower).ammo = 2
	for i in 900:
		w2.step()
	_check(w2.killed == 3, "two arrows are worth eight shots (15 arrows for 60 shots a minute), was %d" % w2.killed)
	var arrow := SimTower.new(1, Vector2i.ZERO, 0, "arrow")
	var splash := SimTower.new(2, Vector2i.ZERO, 0, "splash")
	_check(is_equal_approx(arrow.ammo_per_minute(), 15.0) and is_equal_approx(splash.ammo_per_minute(), 15.0),
		"firing non-stop: an arrow tower uses 15 arrows a minute, a splash tower 15 boulders")
	_check((w2.buildings[Vector2i(4, 4)] as SimTower).ammo <= 1, "the ammo is (nearly) used up")


func _test_belts_never_block_path() -> void:
	var w := _factory_world()
	var before := w.flow.distance(w.spawn_cell)
	for y in range(1, 10):
		_build(w, SimGrid.Cell.BELT, Vector2i(10, y), S)
	w.step()
	_check(w.flow.distance(w.spawn_cell) == before, "belts never block the path: monsters walk over them")
	_build(w, SimGrid.Cell.BELT, Vector2i(10, 0), S)
	_build(w, SimGrid.Cell.BELT, Vector2i(10, 10), S)
	w.step()
	_check(w.flow.reachable(w.spawn_cell), "belts should not be able to close the path completely")


func _test_determinism_with_factory() -> void:
	var a := _factory_world()
	var b := _factory_world()
	for w in [a, b]:
		_make_chain(w)
		for i in 700:
			w.step()
	_check(a.checksum() == b.checksum(), "the production chain should be deterministic")


const MIN := SimBuilding.Item.MINERAL
const WOOD := SimBuilding.Item.WOOD
const STONE := SimBuilding.Item.STONE


func _test_building_is_free() -> void:
	# Logistics are free; walls cost 2 stone and arrow towers 5 wood from the storehouses.
	var w := _factory_world()
	w.free_towers = false
	for spec in [[SimGrid.Cell.TOWER, Vector2i(6, 6), "arrow"], [SimGrid.Cell.FACTORY, Vector2i(3, 8), ""],
			[SimGrid.Cell.FENCE, Vector2i(15, 2), ""], [SimGrid.Cell.BELT, Vector2i(15, 8), ""]]:
		w.queue_command({"type": "build", "kind": spec[0], "cell": spec[1], "tower": spec[2]})
	w.step()
	_check(w.towers.is_empty() and w.grid.get_cell(Vector2i(15, 2)) == SimGrid.Cell.EMPTY, "no walls or towers without stone")
	_check(not w.buildings.has(Vector2i(3, 8)) and w.buildings.has(Vector2i(15, 8)), "belts are free; a factory needs wood")
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(12, 8))
	w.step()
	(w.buildings[Vector2i(12, 8)] as SimStorehouse).stored = {SimBuilding.Item.STONE: 2, SimBuilding.Item.WOOD: 5}
	w.queue_command({"type": "remove", "cell": Vector2i(3, 8)})
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(6, 6), "tower": "arrow"})
	w.queue_command({"type": "place_fence", "cell": Vector2i(15, 2)})
	w.step()
	_check(w.towers.size() == 1 and w.grid.get_cell(Vector2i(15, 2)) == SimGrid.Cell.FENCE and w.stock(SimBuilding.Item.STONE) == 0 \
		and w.stock(SimBuilding.Item.WOOD) == 0,
		"an arrow tower costs 5 wood, a wall 2 stone")


func _test_storehouse_is_the_bank() -> void:
	# Mine -> belt -> storehouse: what arrives is the player's funds.
	var w := _factory_world()
	w.reserve.clear()  # count only what is in the storehouses
	w.grid.set_resource(Vector2i(2, 5), SimGrid.Ore.MINERAL)
	_build(w, SimGrid.Cell.MINER, Vector2i(2, 5))
	_build(w, SimGrid.Cell.BELT, Vector2i(3, 5), E)
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(4, 5))
	for i in SimMiner.INTERVAL * 6 + 90:  # a belt carries about one item a second
		w.step()
	_check(w.stock(MIN) >= 4, "minerals delivered to a storehouse count as funds, had %d" % w.stock(MIN))
	# Payments are taken from several storehouses in build order.
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(8, 8))
	w.step()
	var a: SimStorehouse = w.buildings[Vector2i(4, 5)]
	var b: SimStorehouse = w.buildings[Vector2i(8, 8)]
	a.stored[MIN] = 4
	b.stored[MIN] = 8
	w._pay({MIN: 10})
	_check(a.stock(MIN) == 0 and b.stock(MIN) == 2, "payment is taken from several storehouses (%d, %d)" % [a.stock(MIN), b.stock(MIN)])
	_check(not a.accept(SimBuilding.Item.ARROW, Vector2i(3, 5)), "storehouses don't take ammo")


func _test_wood_and_stone_nodes() -> void:
	var w := _factory_world()
	w.grid.set_resource(Vector2i(2, 2), SimGrid.Ore.WOOD)
	w.grid.set_resource(Vector2i(2, 6), SimGrid.Ore.STONE)
	_build(w, SimGrid.Cell.HARVESTER, Vector2i(2, 2))
	_build(w, SimGrid.Cell.MINER, Vector2i(2, 6))
	w.step()
	_check((w.buildings[Vector2i(2, 2)] as SimMiner).item == WOOD, "a mine on a wood node yields wood")
	_check((w.buildings[Vector2i(2, 6)] as SimMiner).item == STONE, "a mine on a stone node yields stone")


func _test_boulder_recipe() -> void:
	var f := SimFactory.new(1, Vector2i(5, 5))
	_check(not f.accept(WOOD, Vector2i(4, 5)), "a factory without a recipe takes nothing")
	f.set_recipe("arrows")
	_check(f.accept(WOOD, Vector2i(4, 5)) and not f.accept(STONE, Vector2i(4, 5)), "the arrow recipe takes wood only")
	f.set_recipe("boulders")
	_check(f.accept(STONE, Vector2i(4, 5)) and not f.accept(WOOD, Vector2i(4, 5)), "the boulder recipe takes stone only")
	var w := _factory_world()
	_build(w, SimGrid.Cell.FACTORY, Vector2i(5, 5))
	w.step()
	w.queue_command({"type": "set_recipe", "cell": Vector2i(5, 5), "recipe": "boulders"})
	w.step()
	var wf: SimFactory = w.buildings[Vector2i(5, 5)]
	wf.inputs[STONE] = SimRecipes.RECIPES.boulders.inputs[STONE]
	for i in SimRecipes.RECIPES.boulders.ticks + 5:
		w.step()
	_check(wf.output == SimRecipes.RECIPES.boulders.out_count and wf.stock(STONE) == 0, "2 stone become a boulder")


func _test_switch_recipe_keeps_inputs() -> void:
	var f := SimFactory.new(1, Vector2i(5, 5))
	f.inputs[WOOD] = 7
	f.output = 5
	f.set_recipe("boulders")
	_check(f.stock(WOOD) == 7, "raw materials should remain on recipe switch")
	_check(f.output == 0, "old products should disappear")
	_check(SimRecipes.next_recipe("arrows") == "boulders" and SimRecipes.next_recipe("boulders") == "arrows", "clicking cycles through the recipes")


func _test_towers_take_their_own_ammo() -> void:
	var s := SimTower.new(1, Vector2i(3, 3), 0, "splash")
	_check(not s.accept(SimBuilding.Item.ARROW, Vector2i(2, 3)), "a splash tower does not take arrows")
	_check(s.accept(SimBuilding.Item.BOULDER, Vector2i(2, 3)), "a splash tower takes boulders")
	var a := SimTower.new(2, Vector2i(3, 3))
	_check(not a.accept(SimBuilding.Item.BOULDER, Vector2i(2, 3)), "an arrow tower does not take boulders")
	_check(not a.accept(WOOD, Vector2i(2, 3)), "towers don't take raw wood")


func _test_upgrade_costs_minerals_and_keeps_state() -> void:
	var w := _factory_world()
	w.reserve.clear()
	_build(w, SimGrid.Cell.TOWER, Vector2i(6, 6))
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(2, 2))
	w.step()
	w.free_towers = false  # the tower is built; the upgrade itself must be paid
	var t: SimTower = w.buildings[Vector2i(6, 6)]
	t.ammo = 7
	t.kills = 3
	w.queue_command({"type": "upgrade", "cell": Vector2i(6, 6), "to": "volley"})
	w.step()
	_check(t.type == "arrow", "no upgrade without minerals")
	(w.buildings[Vector2i(2, 2)] as SimStorehouse).stored[MIN] = 20
	w.queue_command({"type": "upgrade", "cell": Vector2i(6, 6), "to": "trebuchet"})
	w.step()
	_check(t.type == "arrow", "an arrow tower can't become a trebuchet")
	w.queue_command({"type": "upgrade", "cell": Vector2i(6, 6), "to": "volley"})
	w.step()
	_check(t.type == "volley" and t.range_units == SimTowerTypes.TYPES.volley.range, "the tower became a Volley Tower")
	_check(t.ammo == 7 and t.kills == 3 and t.ammo_item == SimBuilding.Item.ARROW, "upgrades keep ammo, kills and ammo type")
	_check(w.stock(MIN) == 20 - SimTowerTypes.TYPES.volley.cost[MIN], "the upgrade cost minerals")


func _test_kills_are_credited_to_the_tower() -> void:
	var weak := {"name": "W", "hp": 10, "speed": 30, "count": 4, "interval": 30}
	var waves: Array[Dictionary] = [weak]
	var w := _w(20, 11, waves)
	_build(w, SimGrid.Cell.TOWER, Vector2i(6, 4))
	for i in 1200:
		w.step()
	_check((w.towers[0] as SimTower).kills == w.killed and w.killed > 0, "the tower counts its kills (%d of %d)" % [(w.towers[0] as SimTower).kills, w.killed])


func _test_tower_levels_add_dps() -> void:
	_check(SimTower.kills_for_level(2) == 10 and SimTower.kills_for_level(3) == 30, "levels at 10 and 30 kills")
	var t := SimTower.new(1, Vector2i(3, 3), 0, "arrow")
	_check(t.level() == 1 and t.shot_damage() == t.damage, "a new tower is level 1 with no bonus")
	t.kills = 30
	_check(t.level() == 3 and t.shot_damage() == t.damage * (100 + 2 * SimTower.LEVEL_DAMAGE_PCT) / 100,
		"30 kills -> level 3, +%d %% damage" % (2 * SimTower.LEVEL_DAMAGE_PCT))
	t.set_type("volley")
	_check(t.level() == 3, "upgrading keeps the level")
	# Reaching a level sends an event.
	var weak := {"name": "W", "hp": 10, "speed": 30, "count": 12, "interval": 20}
	var waves: Array[Dictionary] = [weak]
	var w := _w(20, 11, waves)
	_build(w, SimGrid.Cell.TOWER, Vector2i(6, 4))
	var ups := 0
	for i in 2400:
		w.step()
		for e in w.events:
			if e.type == "level_up":
				ups += 1
	var tw := w.towers[0] as SimTower
	_check(tw.kills >= 10 and ups == tw.level() - 1, "level-up events (%d kills, level %d, %d events)" % [tw.kills, tw.level(), ups])


func _test_splash_hits_group() -> void:
	var w := _w(20, 11)
	var a := SimMonster.new(500, Vector2i(10, 5), 0)
	var b := SimMonster.new(501, Vector2i(11, 5), 0)
	var c := SimMonster.new(502, Vector2i(15, 5), 0)
	w.monsters = [a, b, c]
	var p := SimProjectile.new(900, SimWorld.cell_center(Vector2i(10, 5)), 500, 30, 100)
	p.splash = 1300
	w.projectiles.append(p)
	w._move_projectiles()
	_check(a.hp == 70 and b.hp == 70, "monsters near the impact should be damaged (%d, %d)" % [a.hp, b.hp])
	_check(c.hp == 100, "monsters far away should not be damaged")


func _test_rotate_belt() -> void:
	var w := _factory_world()
	_build(w, SimGrid.Cell.BELT, Vector2i(3, 3), E)
	w.step()
	w.queue_command({"type": "rotate", "cell": Vector2i(3, 3), "dir": S})
	w.step()
	_check((w.buildings[Vector2i(3, 3)] as SimBelt).dir == S, "the belt should be rotatable")


func _test_next_wave_now() -> void:
	var w := SimWorld.new(40, 30)
	for i in 100:
		w.step()
	_check(w.waves_started() == 0, "still build time")
	w.queue_command({"type": "next_wave_now"})
	w.step()
	_check(w.waves_started() == 1 and w.spawned == 1, "the first wave should start immediately")
	_check(w.ticks_to_next_wave() == SimWaves.WAVE_GAP_TICKS - 1, "the next wave comes a full gap later")
	w.queue_command({"type": "next_wave_now"})
	w.step()
	_check(w.waves_started() == 1, "no new wave while one is still under way")
	w.monsters.clear()
	for i in 600:
		w.step()
		if w.waves_cleared >= 1:
			break
	w.monsters.clear()
	w.step()
	w.queue_command({"type": "next_wave_now"})
	w.step()
	_check(w.waves_started() == 2, "once it is beaten the next wave can be called early")


func _test_belts_never_face_each_other() -> void:
	var w := _factory_world()
	_build(w, SimGrid.Cell.BELT, Vector2i(5, 5), E)
	w.step()
	_build(w, SimGrid.Cell.BELT, Vector2i(6, 5), W)  # would point back into (5,5)
	w.step()
	_check(not w.buildings.has(Vector2i(6, 5)), "a belt facing another belt head-on is rejected")
	_build(w, SimGrid.Cell.BELT, Vector2i(6, 5), E)  # same cell, same direction is fine
	w.step()
	_check(w.buildings.has(Vector2i(6, 5)), "a belt continuing in the same direction is allowed")
	w.queue_command({"type": "rotate", "cell": Vector2i(6, 5), "dir": W})
	w.step()
	_check((w.buildings[Vector2i(6, 5)] as SimBelt).dir == E, "rotating into a head-on pair is rejected")


func _test_first_wave_triggers() -> void:
	# Time: the countdown starts 5 s before the 3-minute mark and the wave comes at 3:00.
	var w := SimWorld.new(40, 30)
	for i in SimWaves.PREP_TICKS - SimWaves.COUNTDOWN_TICKS + 1:
		w.step()
	_check(w.waves_begin_tick == SimWaves.PREP_TICKS, "countdown starts by itself near 3 minutes")
	_check(w.countdown_ticks() == SimWaves.COUNTDOWN_TICKS - 1, "5 s countdown")
	# Fences: the tenth fence starts the countdown.
	var f := SimWorld.new(40, 30)
	f.free_towers = true  # walls cost stone; this test is about the trigger
	for i in SimWaves.FENCES_TO_START:
		f.queue_command({"type": "place_fence", "cell": Vector2i(20, 2 + i)})
	f.step()
	_check(f.waves_begin_tick == f.tick - 1 + SimWaves.COUNTDOWN_TICKS, "10 fences start the countdown")
	var countdown_events := 0
	for e in f.events:
		if e.type == "countdown":
			countdown_events += 1
	_check(countdown_events == 1, "a countdown event tells the view to show 5-4-3-2-1")
	# Belts.
	var b := SimWorld.new(40, 30)
	for i in SimWaves.BELTS_TO_START - 1:
		b.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(2 + i, 9), "dir": 0})
	b.step()
	_check(b.waves_begin_tick < 0, "19 belts are not enough")
	b.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(30, 9), "dir": 0})
	b.step()
	_check(b.waves_begin_tick > 0, "the 20th belt starts the countdown")
	# A tower with ammo.
	var t := SimWorld.new(40, 30)
	t.free_towers = true
	t.queue_command({"type": "place_tower", "cell": Vector2i(10, 10)})
	t.step()
	_check(t.waves_begin_tick < 0, "an empty tower does not start the waves")
	(t.towers[0] as SimTower).ammo = 1
	t.step()
	_check(t.waves_begin_tick > 0, "the first tower with ammo starts the countdown")
	_check(t.spawned == 0, "no monsters during the countdown")
	for i in SimWaves.COUNTDOWN_TICKS:
		t.step()
	_check(t.spawned == 1, "the first monster comes when the countdown ends")


func _test_save_and_load_continue_identically() -> void:
	# A busy world: terrain, production chain, towers, monsters and projectiles in flight.
	var w := SimWorld.new(40, 60, SimWaves.default_waves(), 1337)
	w.prep_ticks = 0
	w.infinite_ammo = false
	w.free_towers = true
	_make_chain(w)
	for x in [6, 14, 22, 30]:
		w.queue_command({"type": "place_tower", "cell": Vector2i(x, 28)})
	for i in 600:
		w.step()
	for t in w.towers:
		t.ammo = 5
	for i in 30:
		w.step()
	var d := SimSave.to_dict(w)
	var text := var_to_str(d)          # the same round trip as a file
	var loaded := SimSave.from_dict(str_to_var(text))
	_check(loaded.checksum() == w.checksum(), "a loaded world has the same state")
	for i in 900:
		w.step()
		loaded.step()
	_check(loaded.checksum() == w.checksum(), "a loaded world continues exactly like the original")
	_check(loaded.spawned > 0, "the test world actually had something going on")


func _test_saves_know_their_version() -> void:
	var w := _w()
	var path := "user://test_versions.save"
	_check(SimSave.save_file(w, {}, path, "0.4.0") and SimSave.read_file(path).game == "0.4.0", "a save notes the version it was made in")
	var d := SimSave.read_file(path)
	for format in [SimSave.OLDEST_FORMAT - 1, SimSave.OLDEST_FORMAT, SimSave.FORMAT_VERSION + 1]:
		d.version = format
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(var_to_str(d))
		f.close()
		_check(SimSave.read_file(path).is_empty() == (format != SimSave.OLDEST_FORMAT), "format %d can be read: %s" % [format, format == SimSave.OLDEST_FORMAT])
	DirAccess.remove_absolute(path)


## Which version plays which save, and which fetched ones may go (Versions, Updater).
func _test_versions() -> void:
	_check(Versions.later("0.10.0", "0.9.1") and Versions.later("1.0", "0.9.9") and Versions.later("0.4.1", "0.4"), "versions are compared number by number")
	_check(not Versions.later("0.4.0", "0.4.0") and not Versions.later("0.4", "0.4.0") and not Versions.later("", "0.1.0"), "no version is later than itself")
	var numbered := {"game": "0.5.0", "version": 99, "ok": false}
	var before := {"game": "", "version": 18, "ok": true}
	var ancient := {"game": "", "version": 17, "ok": false}
	_check(not Versions.in_shell() and Versions.of_save(before) == Versions.running() and Versions.of_save(ancient) == "", "from source this version plays every save it can read")
	_check(Versions.stamp() == "", "what is saved from source has no version")
	ProjectSettings.set_setting("application/config/shell", "4.7")
	_check(Versions.of_save(numbered) == "0.5.0" and Versions.of_save(before) == Versions.FIRST_NUMBERED and Versions.of_save(ancient) == "", "a save goes on in the version it was made in")
	var first := "%s.%s.0" % [Versions.running().get_slice(".", 0), Versions.running().get_slice(".", 1)]
	_check(Versions.of_save({"game": first, "version": SimSave.FORMAT_VERSION, "ok": true}) == Versions.running(), "a save gets the fixes that came after it")
	_check(Versions.stamp() == Versions.running() and Versions.running() != "", "in the shell a save gets the number of the version")
	ProjectSettings.set_setting("application/config/shell", null)
	var out := ["0.9.1", "0.9.0", "0.8.10", "0.8.9", "0.8.0", "0.5.2", "0.5.0", "1.8.11"]
	for pair in [["0.8.2", "0.8.10"], ["0.8.10", "0.8.10"], ["0.8.11", "0.8.11"], ["0.9.0", "0.9.1"], ["0.5.0", "0.5.0"], ["0.7.0", "0.7.0"]]:
		_check(Versions.best_for(pair[0], out) == pair[1], "a save from %s goes on in %s" % pair)
	_check(Versions.takes("0.8.5", "0.8.0") and not Versions.takes("0.8.0", "0.8.5") and not Versions.takes("0.9.0", "0.8.5"), "never in an older one, nor in one with new rules")
	var keep: Array[String] = ["0.6.0", "0.4.0"]
	var gone := func(file: String, age := 0.0) -> bool: return Versions.to_remove(file, keep, age)
	_check(gone.call("0.5.0.pck") and not gone.call("0.6.0.pck") and not gone.call("0.4.0.pck"), "a version that no save needs may go")
	_check(gone.call("0.7.0.12.part", 7200.0) and not gone.call("0.7.0.12.part", 60.0), "half a version goes when it has been left")
	_check(gone.call("0.5.0.bad") and not gone.call("0.6.1.bad") and not gone.call("up"), "a version that failed is remembered until there is a newer one")
	var list := {"0.4.0": {"4.7": {}}, "0.10.0": {"4.7": {}, "4.8": {}}, "0.11.0": {"4.8": {}}}
	_check(Updater.newest_in(list, "4.7") == {"fits": "0.10.0", "any": "0.11.0"}, "the newest version is the one that fits the shell")
	_check(Updater.newest_in({}, "4.7") == {"fits": "", "any": ""}, "an empty list has nothing")


## The game saves by itself, and cleans up after itself (SimSave.outdated).
func _test_old_saves_go() -> void:
	var at := func(i: int) -> String: return "2026-12-%02dT12-00-00.save" % i
	var files := PackedStringArray(["notes.txt", "mine.save", "auto_a_%s.part" % at.call(1)])
	for i in range(1, 6):
		files.append("auto_a_" + at.call(i))
		files.append("auto_map7-1_" + at.call(i))
	files.append("save_" + at.call(1))
	var gone := SimSave.outdated(files, "a")
	gone.sort()
	var expected := []
	for i in [1, 2]:
		expected.append("auto_a_" + at.call(i))
	for i in [1, 2, 3, 4]:
		expected.append("auto_map7-1_" + at.call(i))
	_check(gone == expected, "three of this game stay, one of the other, and nothing else is touched: %s" % [gone])
	var many := PackedStringArray()
	for i in range(1, 29):
		many.append("auto_g%d_" % i + at.call(i))
		many.append("save_" + at.call(i))
		many.append("save_" + at.call(i).replace("2026", "2025"))
	gone = SimSave.outdated(many, "g1")
	var left := Array(many).filter(func(f: String) -> bool: return f not in gone)
	_check("auto_g1_" + at.call(1) in left and left.filter(func(f: String) -> bool: return f.begins_with("auto_")).size() == 1 + SimSave.KEEP_OTHER_GAMES, "the game that is played stays, however old, and the last few others")
	_check(left.filter(func(f: String) -> bool: return f.begins_with("save_")).size() == SimSave.KEEP_OWN and "save_" + at.call(28) in left, "the newest of the player's own stay")
	var w := _w()
	w.map_seed = 7
	var path := "user://test_run.save"
	_check(SimSave.save_file(w, {"run": "abc"}, path) and SimSave.run_of(SimSave.read_file(path)) == "abc" and SimSave.run_of({"map_seed": 7}) == "map7-0", "a save knows which game it is of")
	_check(not FileAccess.file_exists(path + ".part") and SimSave.save_file(w, {}, path), "and is written whole, also over another")
	DirAccess.remove_absolute(path)


func _test_supply_is_shown() -> void:
	var C := SimGrid.Cell
	var w := _factory_world()
	_build(w, C.SPLITTER, Vector2i(5, 5), E)
	for x in [2, 3, 4, 6]:
		_build(w, C.BELT, Vector2i(x, 5), E)
	_build(w, C.TOWER, Vector2i(7, 5), 0)
	_build(w, C.TOWER, Vector2i(5, 4), 0)
	_build(w, C.BELT, Vector2i(10, 8), E)
	for i in 60:
		w.step()
	var tower := w.buildings[Vector2i(7, 5)] as SimTower
	var first := w.buildings[Vector2i(2, 5)] as SimBelt
	var line := SimSupply.line(w, tower)
	_check(line.ways.size() == 5 and line.ends.is_empty(), "a tower's line: four belts and the splitter: %d" % line.ways.size())
	line = SimSupply.line(w, first)
	_check(line.ways.size() == 5 and line.ends.size() == 2 and tower in line.ends, "a belt's line leads to both towers")
	_check(SimSupply.use_of(tower, tower.ammo_item) == tower.ammo_per_minute() and SimSupply.use_of(tower, SimBuilding.Item.WOOD) == 0.0, "a tower uses its own ammo only")
	_check(SimSupply.lacks(w, tower, tower.ammo_item), "without ammo it lacks some")
	for i in 1200:  # an arrow every two seconds for both: 15 a minute each
		if i % 60 == 0:
			first.accept(tower.ammo_item, Vector2i(1, 5))
		w.step()
	var other := w.buildings[Vector2i(5, 4)] as SimTower
	var both := tower.arriving.per_minute(w.tick) + other.arriving.per_minute(w.tick)
	_check(absf(both - 30.0) < 2.0, "what reaches the towers is counted: %f" % both)
	_check(not SimSupply.lacks(w, tower, tower.ammo_item) and not SimSupply.lacks(w, other, other.ammo_item), "full towers lack nothing")


func _test_flow_is_measured() -> void:
	var flow := SimFlow.new()
	_check(is_zero_approx(flow.per_minute(5)), "nothing has passed yet")
	for i in 30:
		flow.note(i / 2 * 120 + i % 2 * 15)  # by twos, 30 a minute
	_check(is_equal_approx(flow.per_minute(1755), 30.0), "items that come by twos are counted evenly: %f" % flow.per_minute(1755))
	_check(flow.per_minute(2400) < 20.0 and is_zero_approx(flow.per_minute(1755 + SimFlow.MEMORY)), "it sinks when they stop coming")
	# A full Mk3 belt into a splitter with three ways out: 120 in, 40 each way.
	var w := _factory_world()  # no monsters: they would trample it
	w.tier = 6
	var mid := Vector2i(10, 5)
	for i in 4:
		w.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(6 + i, 5), "dir": 0, "tower": "t3"})
	w.queue_command({"type": "build", "kind": SimGrid.Cell.SPLITTER, "cell": mid, "dir": 0})
	for d in [3, 0, 1]:
		w.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": mid + SimBuilding.DIRS[d], "dir": d, "tower": "t3"})
	w.step()
	var sp := w.buildings.get(mid) as SimSplitter
	_check(sp != null, "the splitter stands")
	if sp == null:
		return
	for i in 1200:
		(w.buildings[Vector2i(6, 5)] as SimBelt).accept(SimBuilding.Item.STONE, Vector2i(5, 5))
		for d in [3, 0, 1]:  # their ends are emptied
			var end := w.buildings[mid + SimBuilding.DIRS[d]] as SimBelt
			if end.progress >= SimWorld.UNIT:
				end.item = SimBuilding.Item.NONE
		w.step()
	var out := [3, 0, 1].map(func(d: int) -> int: return roundi(sp.flows[d].per_minute(w.tick)))
	var all := roundi(sp.flow.per_minute(w.tick))
	_check(out[0] == out[1] and out[1] == out[2] and absi(out[0] * 3 - all) <= 2 and all > 100, "a splitter says what leaves by each side: %s of %d" % [out, all])


func _test_volume() -> void:
	_check(is_zero_approx(GameSettings.volume_db(GameSettings.NORMAL)) and GameSettings.volume_db(100) < 4.0 and GameSettings.volume_db(40) < -11.0, "80 % is as mixed")
	_check(VolumeBar.percent_at(0, 240) == 0 and VolumeBar.percent_at(240, 240) == 100 and VolumeBar.percent_at(120, 240) == 50 and VolumeBar.percent_at(-50, 240) == 0, "the bar follows the mouse")
	var before := [GameSettings.music, GameSettings.sound]
	GameSettings.load_settings()
	GameSettings.music = 0
	GameSettings.sound = 40
	GameSettings.apply_volume()
	var music := AudioServer.get_bus_index("Music")
	var sound := AudioServer.get_bus_index("Sound")
	_check(music > 0 and sound > 0 and AudioServer.is_bus_mute(music) and not AudioServer.is_bus_mute(sound) and AudioServer.get_bus_volume_db(sound) < -11.0, "music and sound each have a volume")
	GameSettings.music = before[0]
	GameSettings.sound = before[1]
	GameSettings.apply_volume()


func _test_loading_bar() -> void:
	var last := -1.0
	for tenths in [0, 5, 20, 100, 3000]:
		var share := LoadingScreen.guess(tenths / 10.0)
		_check(share > last and share <= 0.5, "waiting for another copy the bar never stands still, and leaves it half")
		last = share
	_check(is_zero_approx(LoadingScreen.guess(-5.0)), "a clock that was set back does no harm")
	var from := func(args: Array) -> float: return LoadingScreen._went_before(PackedStringArray(args), 1002.0)
	_check(is_equal_approx(from.call(["version=0.9.0", "parent=1", "since=1000.00", "seed=5"]), LoadingScreen.guess(2.0)), "the new copy goes on where the bar had come")
	_check(from.call(["version=0.9.0", "parent=1", "since=1000.00"]) == 0.0, "not when it only shows the title screen")
	_check(from.call(["version=0.9.0", "since=1000.00", "seed=5"]) == 0.0 and from.call([]) == 0.0, "nor when it was started by hand")
	var loading: GDScript = load("res://game/loading.gd")
	var done := 0.0
	for part: Array in loading.PARTS:
		_check(ResourceLoader.exists(part[0]) and part[1] > done, "%s is there to load, in order" % part[0])
		done = part[1]
	_check(ResourceLoader.exists(loading.PLAY) and done < load("res://game/main.gd").LOADED, "and then the game itself")


## Players keep the shell they once downloaded, so what it relies on in the game must stay:
## these paths and these names (shell/boot.gd).
func _test_shell_and_game_fit() -> void:
	var shell: GDScript = load("res://shell/boot.gd")
	_check(shell.can_instantiate() and ResourceLoader.exists(shell.TITLE) and ResourceLoader.exists(shell.GAME), "the shell finds the scenes")
	_check(shell.TITLE == Versions.TITLE and shell.GAME == Versions.GAME, "the shell and the game mean the same scenes")
	var session: GDScript = load("res://game/game_session.gd")
	var before := [session.load_on_start, session.load_path, session.map_seed, session.difficulty]
	session.load_on_start = true
	session.load_path = "a"
	session.map_seed = 7
	session.difficulty = 1
	_check(GameSession.load_on_start and GameSession.load_path == "a" and GameSession.map_seed == 7 and GameSession.difficulty == 1, "the shell can tell the game what to start")
	session.load_on_start = before[0]
	session.load_path = before[1]
	session.map_seed = before[2]
	session.difficulty = before[3]
	for pair in [["0.10.0", "0.9.1"], ["0.4.0", "0.4.0"], ["0.4", "0.4.1"]]:
		_check(shell.later(pair[0], pair[1]) == Versions.later(pair[0], pair[1]), "both compare versions the same way")


func _test_miner_outputs_to_every_side() -> void:
	# A mine facing east feeds a belt to the north and a belt to the south.
	var w := _factory_world()
	w.grid.set_resource(Vector2i(5, 5), SimGrid.Ore.MINERAL)
	_build(w, SimGrid.Cell.MINER, Vector2i(5, 5), E)
	_build(w, SimGrid.Cell.BELT, Vector2i(5, 4), N)
	_build(w, SimGrid.Cell.BELT, Vector2i(5, 3), N)
	_build(w, SimGrid.Cell.BELT, Vector2i(5, 6), S)
	_build(w, SimGrid.Cell.BELT, Vector2i(5, 7), S)
	for i in SimMiner.INTERVAL * 4 + 5:
		w.step()
	var north := 0
	var south := 0
	for c in [Vector2i(5, 4), Vector2i(5, 3)]:
		if (w.buildings[c] as SimBelt).item != SimBuilding.Item.NONE:
			north += 1
	for c in [Vector2i(5, 6), Vector2i(5, 7)]:
		if (w.buildings[c] as SimBelt).item != SimBuilding.Item.NONE:
			south += 1
	_check(north > 0 and south > 0, "a mine feeds belts on any side, regardless of its rotation (%d north, %d south)" % [north, south])
	# A belt pointing into the mine gets nothing.
	var w2 := _factory_world()
	w2.grid.set_resource(Vector2i(5, 5), SimGrid.Ore.MINERAL)
	_build(w2, SimGrid.Cell.MINER, Vector2i(5, 5), E)
	_build(w2, SimGrid.Cell.BELT, Vector2i(6, 5), W)
	for i in SimMiner.INTERVAL * 2:
		w2.step()
	_check((w2.buildings[Vector2i(6, 5)] as SimBelt).item == SimBuilding.Item.NONE, "a belt pointing into the mine is not fed")


## A splitter hands items from behind to front, left and right in turn, skipping full outputs.
func _test_splitter_shares_three_ways() -> void:
	var w := _w(20, 11)
	var C := SimGrid.Cell
	w.queue_command({"type": "build", "kind": C.BELT, "cell": Vector2i(5, 5), "dir": 0})
	w.queue_command({"type": "build", "kind": C.SPLITTER, "cell": Vector2i(6, 5), "dir": 0})
	w.queue_command({"type": "build", "kind": C.BELT, "cell": Vector2i(7, 5), "dir": 0})   # front
	w.queue_command({"type": "build", "kind": C.BELT, "cell": Vector2i(6, 4), "dir": 3})   # left (north)
	w.queue_command({"type": "build", "kind": C.BELT, "cell": Vector2i(6, 6), "dir": 1})   # right (south)
	w.step()
	var sp: SimSplitter = w.buildings[Vector2i(6, 5)]
	var got := {Vector2i(7, 5): 0, Vector2i(6, 4): 0, Vector2i(6, 6): 0}
	for i in 3:
		_check(sp.accept(SimBuilding.Item.WOOD, Vector2i(5, 5)), "the splitter takes an item from behind")
		for k in 40:
			sp.tick(w)
		for c in got:
			var b: SimBelt = w.buildings[c]
			if b.item != SimBuilding.Item.NONE:
				got[c] += 1
				b.item = SimBuilding.Item.NONE
	_check(got.values() == [1, 1, 1], "three items go to three different outputs (%s)" % [got.values()])
	# A full output is skipped.
	(w.buildings[Vector2i(7, 5)] as SimBelt).item = SimBuilding.Item.STONE
	(w.buildings[Vector2i(7, 5)] as SimBelt).progress = SimWorld.UNIT  # jammed at its end
	var east_next := sp.next_out == 0
	sp.accept(SimBuilding.Item.WOOD, Vector2i(5, 5))
	for k in 40:  # a jammed output is skipped at once
		sp.tick(w)
	_check(east_next and sp.item == SimBuilding.Item.NONE and (w.buildings[Vector2i(6, 6)] as SimBelt).item == SimBuilding.Item.WOOD,
		"a full output is skipped and the next one gets the item")
	# Shut outputs: with left and right shut, everything goes straight on.
	for c in got:
		(w.buildings[c] as SimBelt).item = SimBuilding.Item.NONE
		(w.buildings[c] as SimBelt).progress = 0
	w.queue_command({"type": "splitter_toggle", "cell": Vector2i(6, 5), "side": "left"})
	w.queue_command({"type": "splitter_toggle", "cell": Vector2i(6, 5), "side": "right"})
	w.step()
	var front_only := true
	for i in 3:
		sp.accept(SimBuilding.Item.WOOD, Vector2i(5, 5))
		for k in 40:
			sp.tick(w)
		front_only = front_only and (w.buildings[Vector2i(7, 5)] as SimBelt).item == SimBuilding.Item.WOOD \
			and (w.buildings[Vector2i(6, 4)] as SimBelt).item == SimBuilding.Item.NONE \
			and (w.buildings[Vector2i(6, 6)] as SimBelt).item == SimBuilding.Item.NONE
		(w.buildings[Vector2i(7, 5)] as SimBelt).item = SimBuilding.Item.NONE
	_check(front_only, "with left and right shut, a splitter only feeds straight on")


## Building a splitter on a belt replaces the belt and keeps its direction and item.
func _test_splitter_on_a_belt() -> void:
	var w := _w(20, 11)
	w.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(5, 5), "dir": 1})
	w.step()
	(w.buildings[Vector2i(5, 5)] as SimBelt).item = SimBuilding.Item.STONE
	w.queue_command({"type": "build", "kind": SimGrid.Cell.SPLITTER, "cell": Vector2i(5, 5), "dir": 1})
	w.step()
	var sp = w.buildings.get(Vector2i(5, 5))
	_check(sp is SimSplitter and sp.dir == 1 and w.grid.get_cell(Vector2i(5, 5)) == SimGrid.Cell.SPLITTER,
		"the splitter replaces the belt, facing the way it was placed")
	_check(sp is SimSplitter and sp.item == SimBuilding.Item.STONE, "the belt's item moves into the splitter")
	var again := SimSave.from_dict(SimSave.to_dict(w))
	_check(again.buildings.get(Vector2i(5, 5)) is SimSplitter and again.checksum() == w.checksum(), "splitters survive save and load")


## One Town Hall; tier 2 costs wood and stone and unlocks mineral mines and tower upgrades.
func _test_town_hall_tiers() -> void:
	var w := _w(20, 11)
	w.tier = 1
	var C := SimGrid.Cell
	w.grid.set_resource(Vector2i(3, 3), SimGrid.Ore.MINERAL)
	_check(not w.can_build(Vector2i(3, 3), C.MINER), "no mineral mine before tier 2")
	_build(w, C.TOWER, Vector2i(8, 4))
	w.step()
	w.queue_command({"type": "upgrade", "cell": Vector2i(8, 4), "to": "volley"})
	w.step()
	_check((w.buildings[Vector2i(8, 4)] as SimTower).type == "arrow", "no tower upgrades before tier 2")
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 1, "no tier upgrade without a Town Hall")
	_build(w, C.TOWN_HALL, Vector2i(12, 8))
	w.step()
	_check(w.has_town_hall() and not w.can_build(Vector2i(14, 8), C.TOWN_HALL), "only one Town Hall")
	_check(w.grid.get_cell(Vector2i(13, 9)) == C.TOWN_HALL and w.town_hall_at(Vector2i(13, 9)) != null, "the hall covers 2×2 tiles")
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 1, "tier 2 costs resources")
	_build(w, C.STOREHOUSE, Vector2i(15, 2))
	w.step()
	var sh: SimStorehouse = w.buildings[Vector2i(15, 2)]
	sh.stored[SimBuilding.Item.WOOD] = 160
	sh.stored[SimBuilding.Item.STONE] = 150
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 1, "the storehouses do not pay for the Town Hall")
	var hall := w.town_hall()
	_check(hall.accept(SimBuilding.Item.WOOD, hall.cell + Vector2i(-1, 1)) and hall.accept(SimBuilding.Item.WOOD, hall.cell + Vector2i(2, 0)),
		"the hall takes deliveries on every side")
	hall.stored[SimBuilding.Item.WOOD] = 160
	hall.stored[SimBuilding.Item.STONE] = 150
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 2 and hall.stock(SimBuilding.Item.WOOD) == 110 and hall.stock(SimBuilding.Item.STONE) == 100, "tier 2 bought with 50 wood and 50 stone delivered to the hall")
	_check(w.can_build(Vector2i(3, 3), C.MINER), "tier 2 unlocks the mineral mine")
	w.queue_command({"type": "upgrade", "cell": Vector2i(8, 4), "to": "volley"})
	w.step()
	_check((w.buildings[Vector2i(8, 4)] as SimTower).type == "volley", "tier 2 unlocks tower upgrades")
	w.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(8, 7), "tower": "sniper"})
	w.step()
	_check(w.buildings.get(Vector2i(8, 7)) == null, "no Sniper Tower before tier 3")
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 2, "tier 3 needs minerals")
	hall.stored[SimBuilding.Item.MINERAL] = 300
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 3, "tier 3 bought with 300 minerals")
	w.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(8, 7), "tower": "sniper"})
	w.step()
	var sn := w.buildings.get(Vector2i(8, 7)) as SimTower
	_check(sn != null and sn.type == "sniper" and sn.ammo_item == SimBuilding.Item.FIRE_ARROW, "tier 3 unlocks the Sniper Tower, which fires magic arrows")
	var again := SimSave.from_dict(SimSave.to_dict(w))
	_check(again.tier == 3 and again.has_town_hall() and again.checksum() == w.checksum(), "tier and hall survive save and load")


## New buildings need a few seconds of work before they do anything.
func _test_construction_takes_time() -> void:
	var w := _w(20, 11)
	w.instant_build = false
	_build(w, SimGrid.Cell.TOWER, Vector2i(8, 4))
	w.step()
	var t: SimTower = w.buildings[Vector2i(8, 4)]
	_check(t.construction > 0 and t.construction == t.construction_total - 1, "a new tower is under construction")
	_check(not t.accept(t.ammo_item, Vector2i(7, 4)), "no ammo while it is being built")
	var built := false
	for i in int(SimWorld.DEFAULT_BUILD_SECONDS * SimWorld.TICK_RATE) + 2:
		w.step()
		for e in w.events:
			if e.type == "built":
				built = true
	_check(built and t.construction == 0 and t.accept(t.ammo_item, Vector2i(7, 4)), "after a few seconds it is done")


## A splitter dropped onto the corner of a belt line keeps items moving.
func _test_splitter_on_curve_keeps_flowing() -> void:
	var no_waves: Array[Dictionary] = []
	var w := _w(20, 11, no_waves)  # no monsters: they would smash the belts
	var C := SimGrid.Cell
	# East along y=5 to (6,5), then the corner (6,5) turns south: (6,5) dir 1, (6,6), (6,7).
	for x in range(3, 6):
		_build(w, C.BELT, Vector2i(x, 5), 0)
	_build(w, C.BELT, Vector2i(6, 5), 1)
	_build(w, C.BELT, Vector2i(6, 6), 1)
	_build(w, C.BELT, Vector2i(6, 7), 1)
	w.step()
	w.queue_command({"type": "build", "kind": C.SPLITTER, "cell": Vector2i(6, 5)})
	w.step()
	var arrived := 0
	for i in 600:
		var first: SimBelt = w.buildings[Vector2i(3, 5)]
		if first.item == SimBuilding.Item.NONE:
			first.accept(SimBuilding.Item.WOOD, Vector2i(2, 5))
		w.step()
		var last: SimBelt = w.buildings[Vector2i(6, 7)]
		if last.item != SimBuilding.Item.NONE and last.progress >= SimWorld.UNIT:
			arrived += 1
			last.item = SimBuilding.Item.NONE
	_check(arrived > 10, "items pass a splitter placed on a curve (%d arrived)" % arrived)


## A factory delivers through its output port (the front) only.
func _test_factory_outputs_to_side_belt() -> void:
	var w := _w(20, 11)
	var C := SimGrid.Cell
	_build(w, C.FACTORY, Vector2i(5, 5), 0)          # output east
	_build(w, C.BELT, Vector2i(5, 4), 3)             # north side, leading away
	_build(w, C.BELT, Vector2i(7, 5), 0)             # the output belt (the factory is 2×2)
	w.step()
	var f: SimFactory = w.buildings[Vector2i(5, 5)]
	f.output = 3
	w.step()
	_check((w.buildings[Vector2i(7, 5)] as SimBelt).item == SimBuilding.Item.ARROW, "products leave through the output port")
	_check((w.buildings[Vector2i(5, 4)] as SimBelt).item == SimBuilding.Item.NONE, "never out of a side")


## A splitter dropped into a running line, with side belts leading away, uses all three outputs.
func _test_splitter_in_line_uses_all_outputs() -> void:
	var w := _w(20, 11)
	w.prep_ticks = 1000000  # no monsters: the game must not end while items flow
	var C := SimGrid.Cell
	for y in range(9, 1, -1):  # a line going north along x = 6, from y = 9 to y = 2
		_build(w, C.BELT, Vector2i(6, y), 3)
	w.step()
	w.queue_command({"type": "build", "kind": C.SPLITTER, "cell": Vector2i(6, 5)})
	for x in [5, 4, 3]:
		_build(w, C.BELT, Vector2i(x, 5), 2)   # west, leading away
	for x in [7, 8, 9]:
		_build(w, C.BELT, Vector2i(x, 5), 0)   # east, leading away
	w.step()
	w.lives = 999  # the test monsters walking through must not end the game
	var ends := {Vector2i(6, 2): 0, Vector2i(3, 5): 0, Vector2i(9, 5): 0}
	for i in 1800:
		var first: SimBelt = w.buildings[Vector2i(6, 9)]
		if first.item == SimBuilding.Item.NONE:
			first.accept(SimBuilding.Item.WOOD, Vector2i(6, 10))
		w.step()
		for c in ends:
			var b: SimBelt = w.buildings[c]
			if b.item != SimBuilding.Item.NONE and b.progress >= SimWorld.UNIT:
				ends[c] += 1
				b.item = SimBuilding.Item.NONE
	var n: Array = ends.values()
	_check(n.min() >= 12 and n.max() - n.min() <= 2, "all three outputs get a fair share %s" % [n])



func _test_town_hall_removed_from_any_tile() -> void:
	var w := _w(20, 11)
	_build(w, SimGrid.Cell.TOWN_HALL, Vector2i(10, 6))
	w.step()
	w.queue_command({"type": "remove", "cell": Vector2i(11, 7)})
	w.step()
	var clear := true
	for f in SimTownHall.footprint_at(Vector2i(10, 6)):
		clear = clear and w.grid.get_cell(f) == SimGrid.Cell.EMPTY
	_check(clear and not w.has_town_hall(), "demolishing any tile removes the whole hall")


## The Armory covers two tiles, takes minerals + wood through either back input and its
## fire arrows are fired first by arrow towers, hitting harder.
func _test_armory_makes_special_ammo() -> void:
	var w := _w(20, 11)
	var C := SimGrid.Cell
	_build(w, C.ARMORY, Vector2i(6, 5), 0)  # output east; second tile south (6, 6)
	w.step()
	var a := w.building_at(Vector2i(6, 6)) as SimArmory
	_check(a != null and w.grid.get_cell(Vector2i(6, 6)) == C.ARMORY, "the armory covers two tiles")
	_check(a.accept(SimBuilding.Item.MINERAL, Vector2i(5, 5)) and a.accept(SimBuilding.Item.WOOD, Vector2i(5, 6)) \
		and a.accept(SimBuilding.Item.WOOD, Vector2i(5, 6)), "inputs at the back of both tiles")
	_check(not a.accept(SimBuilding.Item.WOOD, Vector2i(7, 5)), "not through the output")
	for i in SimRecipes.RECIPES.fire_arrows.ticks + 1:
		a.tick(w)
	_check(a.output == SimRecipes.RECIPES.fire_arrows.out_count, "1 mineral + 1 wood -> 2 fire arrows")
	var t := SimTower.new(99, Vector2i(9, 9), 0, "arrow")
	_check(t.accept(SimBuilding.Item.FIRE_ARROW, Vector2i(8, 9)) and t.special_ammo == 0, "a tower set to plain arrows uses up magic ones without loading them")
	t.ammo_pick = 1
	_check(t.accept(SimBuilding.Item.FIRE_ARROW, Vector2i(8, 9)) and t.special_ammo == 1, "arrow towers set to magic arrows take them")
	_check(not t.accept(SimBuilding.Item.HEAVY_BOULDER, Vector2i(8, 9)), "but not heavy boulders")
	# Aether energy: the Arcane Ammo Factory charges aether powder into the Storm Towers' ammo.
	var en := SimRecipes.RECIPES.aether_energy
	_check("aether_energy" in SimRecipes.ARMORY_ORDER and en.inputs.has(SimBuilding.Item.AETHER_GLASS) and en.out == SimBuilding.Item.AETHER_ENERGY,
		"the Arcane Ammo Factory makes aether energy from aether powder")
	var st := SimTower.new(98, Vector2i(9, 9), 0, "storm")
	_check(st.accept(SimBuilding.Item.AETHER_ENERGY, Vector2i(8, 9)) and st.ammo == 1 and not st.accept(SimBuilding.Item.AETHER_GLASS, Vector2i(8, 9)),
		"Storm Towers fire aether energy, not aether powder")
	w.queue_command({"type": "remove", "cell": Vector2i(6, 6)})
	w.step()
	_check(w.building_at(Vector2i(6, 5)) == null and w.grid.get_cell(Vector2i(6, 5)) == C.EMPTY, "removing either tile removes the armory")


## The War Academy: a node beside a known one can be researched, is paid from what the player has anywhere,
## takes its time and makes the towers better.
func _test_academy_research() -> void:
	var w := _w(20, 11, [] as Array[Dictionary])
	w.tier = 3  # the War Academy needs Town Hall tier 3
	w.reserve.clear()
	_build(w, SimGrid.Cell.TOWER, Vector2i(8, 4))
	_build(w, SimGrid.Cell.ACADEMY, Vector2i(14, 8))
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(15, 2))
	w.step()
	var t: SimTower = w.buildings[Vector2i(8, 4)]
	var base_damage := t.damage
	var sh: SimStorehouse = w.buildings[Vector2i(15, 2)]
	var ac: SimAcademy = w.academy()
	_check(not ac.accept(SimBuilding.Item.WOOD, Vector2i(13, 8)), "the academy takes nothing from belts")
	_check(SimAcademy.is_open("smith1", {}) and not SimAcademy.is_open("smith2", {}) and SimAcademy.is_open("smith2", {"smith1": 1}),
		"the net is researched from the middle outward")
	w.queue_command({"type": "research", "node": "smith2"})
	w.step()
	_check(ac.target == "", "what lies further out has to wait")
	w.queue_command({"type": "research", "node": "smith1"})
	w.step()
	_check(ac.target == "smith1", "the first step of a line is free")
	w.queue_command({"type": "research", "node": "bow1"})
	w.step()
	_check(ac.target == "smith1", "one thing at a time")
	var again := _again(w)
	_check(again.academy().target == "smith1" and again.academy().left == ac.left, "a saved game goes on with it")
	for i in SimAcademy.NODES.smith1.seconds * SimWorld.TICK_RATE:
		w.step()
	_check(w.research.get("smith1", 0) == 1 and ac.target == "" and t.damage == base_damage * 104 / 100, "and it takes its time (%d, %d)" % [base_damage, t.damage])
	w.queue_command({"type": "research", "node": "smith2"})
	w.step()
	_check(ac.target == "", "then they cost something")
	sh.stored = {SimBuilding.Item.IRON: 100}
	var slow := t.cooldown_ticks
	w.queue_command({"type": "research", "node": "smith2"})
	w.step()
	_check(ac.target == "smith2" and sh.stock(SimBuilding.Item.IRON) == 40, "which is taken from the storehouses")
	for i in SimAcademy.NODES.smith2.seconds * SimWorld.TICK_RATE:
		w.step()
	_check(t.cooldown_ticks <= slow and w.boons.speed == 5, "the boons add up")
	_check(_again(w).towers[0].damage == t.damage, "also in a saved game")


## The net as a whole: every node can be reached, no two lie on one another, each line starts with a free
## step, goes on with one kind of goods, and ends with several.
func _test_academy_net() -> void:
	var known := {}
	var grew := true
	while grew:
		grew = false
		for node: String in SimAcademy.NODES:
			if not known.has(node) and SimAcademy.is_open(node, known):
				known[node] = 1
				grew = true
	_check(known.size() == SimAcademy.NODES.size(), "every node can be reached")
	var places := {}
	for node: String in SimAcademy.NODES:
		var info: Dictionary = SimAcademy.NODES[node]
		places[ResearchNet.place(node)] = node
		_check(not SimAcademy.says(node).is_empty() and info.seconds > 0, "%s says what it does" % node)
	for a: Vector2 in places:
		for b: Vector2 in places:
			if a != b:
				_check(a.distance_to(b) > ResearchNet.NODE + 2.0, "%s and %s lie too close" % [places[a], places[b]]) if a.distance_to(b) <= ResearchNet.NODE + 2.0 else null
	for line in ["bow", "smith", "storm", "frost", "stone", "hearth"]:
		var kinds: Array = range(1, 6).map(func(i: int) -> int: return SimAcademy.NODES[line + str(i)].cost.size())
		_check(kinds[0] == 0 and kinds[1] == 1 and kinds[2] == 1 and kinds[4] == 3, "%s: free, one kind, then more %s" % [line, kinds])
	for node in SimAcademy.ENDLESS:
		_check(SimAcademy.is_open(node, known), "%s never ends" % node)
		for n in range(1, 24):
			for item: int in SimAcademy.cost(node, n):
				var much: int = SimAcademy.cost(node, n)[item]
				var last: int = SimAcademy.cost(node, n - 1)[item]
				_check(much % 10 == 0 and much > last * 1.2 and much < last * 1.5, "%s %d: %d, then %d" % [node, n, last, much])


## Demolishing gives the materials back to the storehouses.
func _test_demolish_refunds() -> void:
	var w := _w(20, 11)
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(15, 2))
	w.step()
	w.free_towers = false
	(w.buildings[Vector2i(15, 2)] as SimStorehouse).stored = {SimBuilding.Item.WOOD: 5, SimBuilding.Item.STONE: 2}
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(8, 4), "tower": "arrow"})
	w.queue_command({"type": "place_fence", "cell": Vector2i(10, 8)})
	w.step()
	_check(w.stock(SimBuilding.Item.WOOD) == 0 and w.stock(SimBuilding.Item.STONE) == 0, "both were paid for")
	w.queue_command({"type": "remove", "cell": Vector2i(8, 4)})
	w.queue_command({"type": "remove", "cell": Vector2i(10, 8)})
	w.step()
	_check(w.stock(SimBuilding.Item.WOOD) == 5 and w.stock(SimBuilding.Item.STONE) == 2, "demolishing refunds the tower and the wall")



## A real game: the first quests one by one, with Auto on so that the first one calls the wave.
## The Town Hall takes deliveries only once the monsters are here. Walls have no limit.
func _test_first_wave_waits_for_towers() -> void:
	var w := SimWorld.new(40, 30)
	w.quests = true
	w.free_towers = true
	w.instant_build = true
	for i in SimWaves.PREP_TICKS + 30:
		w.step()
	_check(w.waves_begin_tick < 0 and w.quest == 0, "no timer: no wave before the first quest is done")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWN_HALL, "cell": Vector2i(6, 10)})
	w.step()
	_check(not w.has_town_hall(), "no Town Hall before wave 3 is beaten")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.MINER, "cell": Vector2i(int(0.45 * 40), int(0.1 * 30))})
	w.step()
	w.step()
	_check(w.quest == 0, "a miner alone is not enough")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.HARVESTER, "cell": Vector2i(int(0.15 * 40), int(0.2 * 30))})
	w.step()
	w.step()
	_check(w.quest == 0, "what they bring shall be in a storehouse")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.STOREHOUSE, "cell": Vector2i(8, 12)})
	w.step()
	var store: SimStorehouse = w.buildings[Vector2i(8, 12)]
	store.stored[SimBuilding.Item.WOOD] = 30
	w.step()
	_check(w.quest == 0, "wood alone is not enough")
	store.stored[SimBuilding.Item.STONE] = 30
	w.step()
	_check(w.quest == 1, "a miner, a harvester and what they bring: the second quest (quest %d)" % w.quest)
	_check(w.waves_begin_tick > w.tick and w.waves_begin_tick - w.tick <= SimWaves.START_COUNTDOWN_TICKS,
		"with Auto on the monsters come a minute after the first quest")
	for cell in [Vector2i(13, 3), Vector2i(15, 3)]:
		w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": cell, "tower": "arrow"})
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(12, 3), "tower": "splash"})
	w.step()
	w.step()
	_check(w.quest == 1, "one splash tower is not enough")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(12, 6), "tower": "splash"})
	w.step()
	w.step()
	_check(w.quest == 1, "the towers alone are not enough: the road shall be longer")
	for y in range(8, 22):  # a wall across the road
		w.queue_command({"type": "place_fence", "cell": Vector2i(20, y)})
	w.step()
	w.step()
	_check(w.road_length() >= w.bare_road_length() + SimWorld.QUEST_ROAD and w.quest == 1, "towers without ammo are not enough")
	for t in w.towers:
		t.ammo = 1
	w.step()
	_check(w.quest == 2,
		"fed towers and a longer road (%d, from %d): beat wave 3 next (quest %d)" % [w.road_length(), w.bare_road_length(), w.quest])
	w.waves_cleared = 3
	w.beaten_tick = w.tick
	w.step()
	_check(w.quest == 3, "wave 3 beaten: build the Town Hall")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWN_HALL, "cell": Vector2i(6, 10)})
	w.step()
	w.step()
	_check(w.has_town_hall() and w.quest == 4, "the Town Hall is built: tier 2 is next (quest %d)" % w.quest)
	for i in SimWaves.START_COUNTDOWN_TICKS + 2:
		w.step()
	_check(w.town_hall().accept(SimBuilding.Item.WOOD, Vector2i(5, 10)), "once the monsters are here the hall takes deliveries")
	w.town_hall().stored = w.next_tier_cost().duplicate()
	w.queue_command({"type": "tier_up"})
	w.step()
	_check(w.tier == 1, "tier 2 waits for wave 4")
	w.waves_cleared = 4
	w.queue_command({"type": "tier_up"})
	w.step()
	w.step()
	_check(w.tier == 2 and w.quest == 5, "tier 2 done (quest %d)" % w.quest)
	var node := Vector2i(int(0.55 * 40), int(0.1 * 30))
	w.queue_command({"type": "build", "kind": SimGrid.Cell.MINER, "cell": node})
	w.step()
	w.step()
	_check(w.quest == 6, "a miner on the mineral node completes the next quest (quest %d)" % w.quest)
	var walls := SimWorld.new(40, 30)
	walls.quests = true
	walls.free_towers = true
	walls.instant_build = true
	for i in 80:
		walls.queue_command({"type": "place_fence", "cell": Vector2i(i % 38 + 1, 2 + 2 * (i / 38))})
	walls.step()
	_check(walls.wall_count() > 60, "there is no wall limit (got %d)" % walls.wall_count())


## The whole quest line, one quest after the other: none is done before its time, and each can be.
func _test_quest_line() -> void:
	var Q := SimWorld.QUESTS
	_check(Q.size() == SimWorld.QUEST_COUNT, "QUEST_COUNT is the number of quests")
	var w := SimWorld.new(40, 30)
	w.quests = true
	var put := func(b: SimBuilding) -> SimBuilding:
		w.buildings[b.cell] = b
		if b is SimTower:
			w.towers.append(b)
		return b
	var tower := func(type: String, x: int) -> SimTower:
		return put.call(SimTower.new(w._new_id(), Vector2i(x, 1), 0, type))
	var miner := func(item: int, x: int) -> void:
		var m := SimMiner.new(w._new_id(), Vector2i(x, 3), 0)
		m.item = item
		put.call(m)
	# Each step: the quest it completes, and what is done for it ("" = a part of it that isn't enough).
	var steps := [
		["", func(): miner.call(SimBuilding.Item.STONE, 1); put.call(SimHarvester.new(w._new_id(), Vector2i(3, 3), 0))],
		["miner_harvester", func(): w.reserve[SimBuilding.Item.WOOD] = 9; w.reserve[SimBuilding.Item.STONE] = 9],
		["", func(): for i in 4: tower.call(["arrow", "splash"][i % 2], 1 + i)],
		["", func(): w._bare_road = w.road_length() - SimWorld.QUEST_ROAD],
		["towers", func(): for t in w.towers: t.ammo = 1],
		["wave3", func(): w.waves_cleared = 3],
		["town_hall", func(): put.call(SimTownHall.new(w._new_id(), Vector2i(10, 5), 0))],
		["tier2", func(): w.tier = 2],
		["mineral_miner", func(): miner.call(SimBuilding.Item.MINERAL, 5)],
		["", func(): tower.call("slow", 6).ammo = 1; tower.call("slow", 7)],
		["slow_tower", func(): w.towers[-1].ammo = 1],
		["", func(): w.towers[0].set_type("ranger"); w.towers[1].set_type("rockfall")],
		["upgrade", func(): w.towers[2].set_type("volley")],
		["magic_ammo", func(): w.towers[0].special_ammo = 1],
		["tier3", func(): w.tier = 3],
		["", func(): tower.call("sniper", 8)],
		["sniper", func(): w.towers[-1].ammo = 1],
		["item_factory", func(): put.call(SimWorkshop.new(w._new_id(), Vector2i(14, 5), 0))],
		["equip_item", func(): w.towers[0].item = "power"],
		["research", func(): w.research.bow1 = 1],
		["tier4", func(): w.tier = 4],
		["aether_miner", func(): miner.call(SimBuilding.Item.AETHER, 7)],
		["pump", func(): put.call(SimPump.new(w._new_id(), Vector2i(18, 5), 0))],
		["", func(): tower.call("water", 9)],
		["water_cannon", func(): w.towers[-1].watered = true],
		["tier5", func(): w.tier = 5],
		["", func(): tower.call("storm", 10)],
		["storm_tower", func(): w.towers[-1].set_type("thunder"); w.towers[-1].ammo = 1],
		["tier6", func(): w.tier = 6],
		["", func(): for x in [22, 26]: put.call(SimTwinstone.new(w._new_id(), Vector2i(x, 15), 0))],
		["twinstones", func(): w._pair(w.buildings[Vector2i(22, 15)], w.buildings[Vector2i(26, 15)])],
		["portal", func(): put.call(SimPortal.new(w._new_id(), Vector2i(20, 15)))],
	]
	var done := 0
	for step: Array in steps:
		step[1].call()
		w._update_quests()
		w._update_quests()
		done += int(step[0] != "")
		_check(w.quest == done and (step[0] == "" or Q[done - 1] == step[0]), "quest %d (%s) after %s" % [w.quest, Q[mini(w.quest, Q.size() - 1)], step[0]])
	_check(done == Q.size(), "every quest is tried")
	_check(not SimTowerTypes.is_upgrade("sniper") and SimTowerTypes.is_upgrade("deadeye"), "a Sniper Tower is built, a Deadeye is an upgrade")


## Goods on a bridge never drop onto a line that runs across, and those on the ground never climb onto
## another line's bridge.
func _test_bridges_keep_lines_apart() -> void:
	var C := SimGrid.Cell
	# A bridge that ends beside a line that is already running: its goods wait up there.
	var w := _factory_world()
	for y in range(2, 9):
		_build(w, C.BELT, Vector2i(6, y), S)
	for x in range(2, 5):
		_build(w, C.BELT, Vector2i(x, 5), E)
	_build(w, C.BRIDGE, Vector2i(5, 5), E)
	w.step()
	(w.buildings[Vector2i(2, 5)] as SimBelt).item = SimBuilding.Item.IRON
	for i in 400:
		w.step()
	_check(w.bridges[Vector2i(5, 5)].item == SimBuilding.Item.IRON, "goods stay on a bridge that ends at a line running across")
	for y in range(2, 9):
		_check((w.buildings[Vector2i(6, y)] as SimBelt).item == SimBuilding.Item.NONE, "nothing drops onto the line across (%d)" % y)
	# A ground belt that runs into the side of a crossing with a bridge: nothing climbs, nothing mixes.
	w = _factory_world()
	for x in range(2, 9):
		if x != 5:
			_build(w, C.BELT, Vector2i(x, 5), E)
	for y in range(2, 9):
		_build(w, C.BELT, Vector2i(5, y), S)
	_build(w, C.BRIDGE, Vector2i(5, 5), E)
	w.step()
	(w.buildings[Vector2i(2, 5)] as SimBelt).item = SimBuilding.Item.MINERAL
	(w.buildings[Vector2i(5, 2)] as SimBelt).item = SimBuilding.Item.IRON
	for i in 400:
		w.step()
	_check((w.buildings[Vector2i(8, 5)] as SimBelt).item == SimBuilding.Item.MINERAL and (w.buildings[Vector2i(5, 8)] as SimBelt).item == SimBuilding.Item.IRON,
		"two lines that cross at a bridge keep their own goods")


## The two pictures of a player: a belt that ends at the side of a line with other goods, and a bridge
## that ends at a line running across. Nothing gets on, unless the line carries the same or leads to a taker.
func _test_goods_get_on_only_where_they_belong() -> void:
	var C := SimGrid.Cell
	var I := SimBuilding.Item
	for case in ["open end", "same goods", "smelter", "storehouse", "tower"]:
		var w := _factory_world()
		w.tier = 6
		for at: Vector2i in [Vector2i(2, 8), Vector2i(8, 2)]:
			w.grid.set_resource(at, SimGrid.Ore.IRON if at.x == 2 or case == "same goods" else SimGrid.Ore.AETHER)
			_build(w, C.MINER, at)
		for x in range(3, 13):
			_build(w, C.BELT, Vector2i(x, 8), E)
		for y in range(3, 8):
			_build(w, C.BELT, Vector2i(8, y), S)
		match case:
			"storehouse":
				_build(w, C.STOREHOUSE, Vector2i(13, 8))
			"tower":
				w.queue_command({"type": "place_tower", "cell": Vector2i(13, 8)})
			"smelter":
				_build(w, C.SMELTER, Vector2i(13, 8), E)
		w.step()
		var got_on := false
		var seen := {}
		for i in 900:
			w.step()
			var b: SimBelt = w.buildings[Vector2i(9, 8)]
			seen[b.item] = true
			got_on = got_on or (w.buildings[Vector2i(8, 7)] as SimBelt).flow.per_minute(w.tick) > 0
		_check(seen.has(I.IRON) and seen.has(I.AETHER) == (case == "storehouse"), "side of a line, %s: %s" % [case, seen.keys()])
		_check(got_on == (case in ["same goods", "storehouse"]), "side of a line, %s: gets on = %s" % [case, got_on])
		var again := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(w))))
		for i in 200:
			w.step()
			again.step()
		_check(again.checksum() == w.checksum(), "and goes on the same after a load")
	for same in [false, true]:
		var w := _factory_world()
		w.tier = 6
		w.grid.set_resource(Vector2i(2, 5), SimGrid.Ore.IRON)
		w.grid.set_resource(Vector2i(6, 1), SimGrid.Ore.IRON if same else SimGrid.Ore.STONE)
		_build(w, C.MINER, Vector2i(2, 5))
		_build(w, C.MINER, Vector2i(6, 1))
		for y in range(2, 11):
			_build(w, C.BELT, Vector2i(6, y), S)
		_build(w, C.BELT, Vector2i(3, 5), E)
		_build(w, C.BRIDGE, Vector2i(4, 5), E)
		_build(w, C.BRIDGE, Vector2i(5, 5), E)
		for i in 900:
			w.step()
		var iron := range(5, 11).any(func(y: int) -> bool: return (w.buildings[Vector2i(6, y)] as SimBelt).item == I.IRON)
		_check(iron == same, "a bridge that ends at a line running across: iron gets on = %s" % same)


## A raised line that turns to run along over another one: both go on, each its own way.
func _test_raised_line_turns_over_another() -> void:
	var C := SimGrid.Cell
	var w := _factory_world()
	for x in range(2, 10):
		_build(w, C.BELT, Vector2i(x, 5), E)
	for y in range(2, 5):
		_build(w, C.BELT, Vector2i(5, y), S)
	for x in range(5, 10):
		_build(w, C.BRIDGE, Vector2i(x, 5), E)
	_build(w, C.BELT, Vector2i(10, 5), S)
	for i in 60:
		w.step()
	(w.buildings[Vector2i(2, 5)] as SimBelt).item = SimBuilding.Item.WOOD
	(w.buildings[Vector2i(5, 2)] as SimBelt).item = SimBuilding.Item.STONE
	var above := {}
	var below := {}
	for i in 300:
		w.step()
		above[w.bridges[Vector2i(8, 5)].item] = true
		below[(w.buildings[Vector2i(8, 5)] as SimBelt).item] = true
	_check(above.has(SimBuilding.Item.STONE) and not above.has(SimBuilding.Item.WOOD), "the raised line turns and carries its own")
	_check(below.has(SimBuilding.Item.WOOD) and not below.has(SimBuilding.Item.STONE), "the line under it stays on the ground")


## A bridge over a splitter: what is on it passes, and the splitter shares out its own as before.
## Monsters walk over a belt but not over a splitter: where the belt is the only way through it stays.
func _test_splitter_leaves_the_road_open() -> void:
	var w := _w()
	w.instant_build = true
	w.free_towers = true
	for y in w.grid.height:
		if y != 5:
			w.grid.set_cell(Vector2i(10, y), SimGrid.Cell.ROCK)
	for x in [10, 15]:
		w.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(x, 5), "dir": 0})
		w.step()
		w.queue_command({"type": "build", "kind": SimGrid.Cell.SPLITTER, "cell": Vector2i(x, 5), "dir": 0})
		w.step()
	_check(w.building_at(Vector2i(10, 5)) is SimBelt and w.road_length() > 0, "a splitter never closes the monsters' only way")
	_check(w.building_at(Vector2i(15, 5)) is SimSplitter and not w.road().has(Vector2i(15, 5)), "elsewhere it takes the belt's place, and the road goes round it")


## A belt is worth what was paid for it, whatever takes its place and however fast its line runs.
func _test_what_was_paid_comes_back() -> void:
	var w := _w()
	w.instant_build = true
	w.tier = 6
	w.free_towers = false
	for item in SimBuilding.Item.values():
		w.reserve[item] = 1000
	var had := w.reserve.duplicate()
	var build := func(kind: int, x: int, what: String) -> void:
		w.queue_command({"type": "build", "kind": kind, "cell": Vector2i(x, 5), "dir": 0, "tower": what})
		w.step()
	build.call(SimGrid.Cell.BELT, 5, "t3")
	build.call(SimGrid.Cell.FENCE, 6, "")
	build.call(SimGrid.Cell.WALL_HOLE, 6, "")  # it runs as fast as the line, for nothing
	build.call(SimGrid.Cell.BELT, 8, "t2")
	build.call(SimGrid.Cell.SPLITTER, 8, "")
	build.call(SimGrid.Cell.BELT, 11, "t3")
	build.call(SimGrid.Cell.WALL_HOLE, 11, "")
	_check((w.buildings[Vector2i(6, 5)] as SimBelt).tier == 3, "the Wall hole follows its line")
	for x in [5, 6, 8, 11]:
		w.queue_command({"type": "remove", "cell": Vector2i(x, 5)})
	w.step()
	_check(w.reserve == had, "all that was paid comes back, and no more")


## The Tree of Life gives a life for a beaten wave, but not in the moment when the last one is lost.
func _test_the_last_life_is_the_last() -> void:
	for left in [1, 2]:
		var w := _w(40, 30, [{"name": "One", "hp": 100, "speed": 200, "count": 1, "interval": 10}, TEST_WAVE])
		w.tier = 6
		w.auto_waves = false
		w.queue_command({"type": "build", "kind": SimGrid.Cell.LIFE_TREE, "cell": Vector2i(10, 3)})
		w.queue_command({"type": "next_wave_now"})
		w.step()
		w.life_tree().points = 1 << 20
		w.lives = left
		while w.wave_running() and w.tick < 3000 and w.result == SimWorld.Result.PLAYING:
			w.step()
		_check((w.result == SimWorld.Result.LOST) == (left == 1) and w.lives == (0 if left == 1 else 2), "with %d left, the one who gets through ends the game: %s" % [left, left == 1])


## On these maps rock and water shut a node in, so that no belt could lead out of it.
func _test_every_node_can_be_reached() -> void:
	for map in [475141, 598897, 741439, 3302224]:
		var w := SimWorld.new(38, 56, SimWaves.default_waves(), map)
		var open := {}
		SimTerrain._spread(w.grid, w.exit_cell, open)
		var shut := 0
		for y in w.grid.height:
			for x in w.grid.width:
				if w.grid.get_resource(Vector2i(x, y)) != SimGrid.Ore.NONE and not open.has(Vector2i(x, y)):
					shut += 1
		_check(shut == 0, "every node on map %d can be reached (%d tiles can not)" % [map, shut])


## A world to build in: everything unlocked, the land lit, and plenty of all goods.
func _workshop_land(size := 24) -> SimWorld:
	var w := SimWorld.new(size, size)
	w.tier = 6
	w.fog = false
	w.instant_build = true
	w.free_towers = false
	for y in size:
		for x in size:
			w.grid.set_resource(Vector2i(x, y), SimGrid.Ore.NONE)
	for item in [SimBuilding.Item.WOOD, SimBuilding.Item.STONE, SimBuilding.Item.MINERAL, SimBuilding.Item.IRON, SimBuilding.Item.AETHER]:
		w.reserve[item] = 100000
	return w


func _give(w: SimWorld, cmds: Array) -> void:
	for cmd in cmds:
		w.queue_command(cmd)
	w.apply_commands()


func _test_the_last_stroke_can_be_undone() -> void:
	var C := SimGrid.Cell
	var w := _workshop_land()
	var at := Vector2i(4, 4)
	_give(w, [{"type": "build", "kind": C.TOWER, "cell": at, "tower": "arrow"}, {"type": "undo"}])
	_check(w.building_at(at) is SimTower, "what was built before the first stroke stays")
	var t := w.building_at(at) as SimTower
	t.kills = 70
	t.item = SimItems.ORDER[0]
	t.ammo = 5
	t.recompute()
	var funds := w.reserve.duplicate()
	_give(w, [{"type": "stroke"}, {"type": "remove", "cell": at}])
	_check(w.building_at(at) == null and w.ground_items.size() == 1, "the tower is gone and its item lies there")
	w.instant_build = false
	_give(w, [{"type": "undo"}])
	_check(w.building_at(at) == t and t in w.towers and t.kills == 70 and t.item == SimItems.ORDER[0] and w.ground_items.is_empty(),
		"it stands there again with its kills and its item")
	_check(t.construction > 0 and w.reserve == funds, "it takes its time to build and costs what was given back")
	w.instant_build = true
	t.construction = 0
	_give(w, [{"type": "undo"}])
	_check(w.building_at(at) == t and not w.events[0].ok, "there is nothing more to undo")

	# A whole line goes at once, and one that another was drawn over comes back.
	var line := range(3, 9).map(func(x: int) -> Dictionary: return {"type": "build", "kind": C.BELT, "cell": Vector2i(x, 10), "dir": 0, "tower": "t2"})
	_give(w, [{"type": "stroke"}] + line)
	_give(w, [{"type": "stroke"}, {"type": "build", "kind": C.SPLITTER, "cell": Vector2i(5, 10), "dir": 0}])
	_give(w, [{"type": "stroke"}, {"type": "build", "kind": C.WALL_HOLE, "cell": Vector2i(7, 10), "dir": 0}])
	_give(w, [{"type": "undo"}])
	_check(w.grid.get_cell(Vector2i(7, 10)) == C.BELT and not w.building_at(Vector2i(7, 10)).walled, "the wall round a belt goes, the belt stays")
	_give(w, [{"type": "undo"}])
	_check(w.building_at(Vector2i(5, 10)) is SimBelt and w.building_at(Vector2i(5, 10)).tier == 2, "the belt under the splitter is back")
	_give(w, [{"type": "undo"}])
	_check(range(3, 9).all(func(x: int) -> bool: return w.building_at(Vector2i(x, 10)) == null) and w.reserve == funds, "the line is gone, and paid back")

	# A tower that has been upgraded since is not taken away; a storehouse gives back what it holds.
	_give(w, [{"type": "stroke"}, {"type": "build", "kind": C.TOWER, "cell": Vector2i(12, 4), "tower": "arrow"}])
	(w.building_at(Vector2i(12, 4)) as SimTower).set_type(SimTowerTypes.TYPES.arrow.upgrades[0])
	_give(w, [{"type": "undo"}])
	_check(w.building_at(Vector2i(12, 4)) is SimTower, "an upgraded tower stays")
	_give(w, [{"type": "build", "kind": C.STOREHOUSE, "cell": Vector2i(14, 14)}])
	(w.building_at(Vector2i(14, 14)) as SimStorehouse).stored[SimBuilding.Item.WOOD] = 40
	var wood := w.stock(SimBuilding.Item.WOOD)
	_give(w, [{"type": "stroke"}, {"type": "remove", "cell": Vector2i(14, 14)}])
	_check(w.stock(SimBuilding.Item.WOOD) == wood, "what lay in a storehouse is not lost with it")
	_give(w, [{"type": "undo"}])
	_check(w.building_at(Vector2i(14, 14)) is SimStorehouse and w.stock(SimBuilding.Item.WOOD) == wood, "nor doubled")


## Whatever is built, turned and demolished in a stroke: undone, the land and the funds are as before.
func _test_undo_at_random() -> void:
	var C := SimGrid.Cell
	var kinds := [C.BELT, C.BELT, C.BELT, C.BELT, C.SPLITTER, C.BRIDGE, C.BRIDGE, C.FENCE, C.FENCE, C.WALL_HOLE, C.TOWER, C.FACTORY, C.STOREHOUSE,
		C.ARMORY, C.PIPE, C.TWINSTONE, C.SMELTER, C.WORKSHOP, C.LIFE_TREE, C.ACADEMY]
	var rng := RandomNumberGenerator.new()
	rng.seed = 97
	var wrong := 0
	var changed := 0
	var first := ""
	for world in 6:
		var w := _workshop_land(14)
		for stroke in 120:
			var before := _layout(w)
			var funds := w.reserve.duplicate()
			var cmds: Array = [{"type": "stroke"}]
			for i in rng.randi_range(1, 6):
				var c := Vector2i(rng.randi_range(1, 9), rng.randi_range(2, 10))
				var roll := rng.randf()
				if roll < 0.25:
					cmds.append({"type": "remove", "cell": c})
				elif roll < 0.35:
					cmds.append({"type": "rotate", "cell": c, "dir": rng.randi_range(0, 3), "bridge": rng.randf() < 0.3})
				else:
					cmds.append({"type": "build", "kind": kinds[rng.randi() % kinds.size()], "cell": c, "dir": rng.randi_range(0, 3),
						"tower": ["t1", "t2", "t3"][rng.randi() % 3] if roll < 0.85 else "arrow"})
			for cmd in cmds:
				if cmd.get("kind", -1) == C.TOWER:
					cmd.tower = "arrow"
			_give(w, cmds)
			if _layout(w) == before:
				continue
			changed += 1
			_give(w, [{"type": "undo"}])
			if _layout(w) != before or w.reserve != funds or not w.events.any(func(e: Dictionary) -> bool: return e.type == "undone" and e.ok):
				wrong += 1
				if first == "":
					first = "%s" % [cmds]
			_give(w, cmds)  # and on from there
	_check(changed > 400 and wrong == 0, "%d of %d strokes were not undone as they should (%s)" % [wrong, changed, first])


func _layout(w: SimWorld) -> Dictionary:
	var out := {}
	for y in w.grid.height:
		for x in w.grid.width:
			var c := Vector2i(x, y)
			var b := w.building_at(c)
			var up: SimBelt = w.bridges.get(c)
			out[c] = [w.grid.get_cell(c), b.dir if b != null else 0, b.cell if b != null else c, b.paid if b is SimBelt else 0,
				b is SimBelt and b.walled, b.twin if b is SimTwinstone else c, up != null, up.dir if up != null else 0]
	return out


func _test_sounds_have_their_names() -> void:
	var names := {}
	for f in ResourceLoader.list_directory(GameAudio.SFX_DIR):
		var base := f.get_basename()
		names[base] = true
		names[base.rsplit("_", true, 1)[0]] = true
	for sound: String in GameAudio.MIN_GAP.keys() + GameAudio.VOLUME.keys():
		_check(names.has(sound), "there is a sound that is called %s" % sound)
	for type: String in SimTowerTypes.TYPES:
		if type != "aura":
			var shot: String = GameAudio.SHOTS[type][0] if GameAudio.SHOTS.has(type) else "shot_" + SimTowerTypes.TYPES[type].base
			_check(names.has(shot), "the %s can be heard when it fires" % SimTowerTypes.TYPES[type].name)


func _test_waves_are_named() -> void:
	_check(WavePanel.plural({"name": "Ravager II", "count": 24}) == "Ravagers II" and WavePanel.plural({"name": "Colossus II", "count": 9}) == "Colossus II" \
		and WavePanel.plural({"name": "Crawler", "count": 12}) == "Crawlers" and WavePanel.plural({"name": "Warlord II", "count": 1}) == "Warlord II", "several of a kind, also when they come round again")


func _test_a_save_keeps_bursts_and_boosts() -> void:
	var w := _w()
	w.instant_build = true
	w.free_towers = true
	w.queue_command({"type": "place_tower", "cell": Vector2i(5, 5)})
	w.step()
	w.towers[0].burst_left = 1
	w.towers[0].boost = {"damage": 25}
	w.towers[0].recompute()
	var t := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(w)))).towers[0]
	_check(t.burst_left == 1 and t.damage == w.towers[0].damage, "a loaded tower goes on where it was, with the boost it had")


func _test_bridge_over_a_splitter() -> void:
	var C := SimGrid.Cell
	var I := SimBuilding.Item
	var w := _factory_world()
	for x in range(2, 9):
		_build(w, C.SPLITTER if x == 5 else C.BELT, Vector2i(x, 5), E)
	for y in [2, 3, 6, 7, 8]:
		_build(w, C.BELT, Vector2i(5, y), S)
	w.step()
	_check(w.can_build(Vector2i(5, 5), C.BRIDGE), "a bridge can stand over a splitter")
	for y in [4, 5]:
		_build(w, C.BRIDGE, Vector2i(5, y), S)
	for i in 60:
		w.step()
	(w.buildings[Vector2i(2, 5)] as SimBelt).item = I.WOOD
	(w.buildings[Vector2i(5, 2)] as SimBelt).item = I.STONE
	for i in 500:
		w.step()
	(w.buildings[Vector2i(2, 5)] as SimBelt).item = I.WOOD
	for i in 300:
		w.step()
	_check(w.buildings[Vector2i(5, 6)].item == I.NONE and w.buildings[Vector2i(5, 7)].item == I.NONE, "the splitter gives nothing to a line that comes down beside it")
	_check((w.buildings[Vector2i(8, 5)] as SimBelt).item == I.WOOD and (w.buildings[Vector2i(5, 8)] as SimBelt).item == I.STONE, "a line goes over a splitter, and the splitter's own goes through it")
	w.queue_command({"type": "remove", "cell": Vector2i(5, 5)})
	w.step()
	_check(not w.bridges.has(Vector2i(5, 5)) and w.buildings[Vector2i(5, 5)] is SimSplitter, "taking the bridge away leaves the splitter")


## A player's picture: a splitter feeds a line from the side, and another line climbs a bridge over that very tile.
func _test_splitter_feeds_the_line_under_a_bridge() -> void:
	var C := SimGrid.Cell
	var I := SimBuilding.Item
	for feeder: int in [C.SPLITTER, C.MINER]:
		var w := _factory_world()
		if feeder == C.SPLITTER:
			_build(w, C.BELT, Vector2i(3, 5), E)
		else:
			w.grid.set_resource(Vector2i(4, 5), SimGrid.Ore.STONE)
		_build(w, feeder, Vector2i(4, 5), E)
		_build(w, C.BELT, Vector2i(5, 5), S)  # round the corner, and away under the bridge
		_build(w, C.BELT, Vector2i(5, 6), E)
		_build(w, C.BELT, Vector2i(6, 6), E)
		_build(w, C.BELT, Vector2i(5, 3), S)
		_build(w, C.BELT, Vector2i(5, 4), S)
		_build(w, C.BRIDGE, Vector2i(5, 5), S)
		_build(w, C.BRIDGE, Vector2i(5, 6), S)
		_build(w, C.BELT, Vector2i(5, 7), S)
		for i in 60:
			w.step()
		_check(w.belt_starts_at(w.buildings[Vector2i(5, 5)], Vector2i(4, 5)), "the belt under a bridge still starts at the splitter or the mine beside it")
		_check(BeltShapes.shape_of(w, w.buildings[Vector2i(5, 5)]) != BeltShapes.STRAIGHT, "and is drawn round that corner")
		if feeder == C.SPLITTER:
			(w.buildings[Vector2i(3, 5)] as SimBelt).item = I.STONE
		(w.buildings[Vector2i(5, 3)] as SimBelt).item = I.MINERAL
		for i in 400:
			w.step()
		_check((w.buildings[Vector2i(6, 6)] as SimBelt).item == I.STONE and (w.buildings[Vector2i(5, 7)] as SimBelt).item == I.MINERAL,
			"its goods go on under the bridge, and the other line's over it")


## Raised belts go round corners, and stand over walls and water as over bare ground.
func _test_bridges_turn_and_stand_anywhere() -> void:
	var C := SimGrid.Cell
	var w := _factory_world()
	_build(w, C.BELT, Vector2i(2, 4), E)
	_build(w, C.FENCE, Vector2i(3, 4), E)
	w.step()
	w.grid.set_cell(Vector2i(4, 4), C.WATER)
	_check(w.can_build(Vector2i(3, 4), C.BRIDGE) and w.can_build(Vector2i(4, 4), C.BRIDGE), "a bridge goes over a wall and over water")
	_build(w, C.BRIDGE, Vector2i(3, 4), E)
	_build(w, C.BRIDGE, Vector2i(4, 4), S)
	_build(w, C.BRIDGE, Vector2i(4, 5), S)
	_build(w, C.BELT, Vector2i(4, 6), S)
	w.step()
	(w.buildings[Vector2i(2, 4)] as SimBelt).item = SimBuilding.Item.WOOD
	for i in 300:
		w.step()
	_check((w.buildings[Vector2i(4, 6)] as SimBelt).item == SimBuilding.Item.WOOD, "a raised line goes over a wall and round a corner over water")
	_check(w.belt_line(Vector2i(4, 6)).size() == 5, "the whole line is found, bridges and all")
	for c in [Vector2i(3, 4), Vector2i(4, 4), Vector2i(4, 5)]:
		w.queue_command({"type": "remove", "cell": c})
	w.step()
	_check(w.bridges.is_empty() and w.grid.get_cell(Vector2i(3, 4)) == C.FENCE and w.grid.get_cell(Vector2i(4, 4)) == C.WATER,
		"bridges can be taken away, also with nothing under them; what is under them stays")


## A full line carries what is said of it: 60, 90 and 120 a minute; else a tower that needs 60 would go short.
func _test_full_belts_keep_their_word() -> void:
	for tier in [1, 2, 3]:
		var w := _factory_world()
		w.tier = 6
		for x in range(2, 12):
			w.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(x, 5), "dir": E, "tower": "t%d" % tier})
		w.step()
		var through := 0
		for i in 90 * 30:
			w.buildings[Vector2i(2, 5)].accept(SimBuilding.Item.WOOD, Vector2i(1, 5))
			w.step()
			var last: SimBelt = w.buildings[Vector2i(11, 5)]
			if last.progress >= SimWorld.UNIT:
				last.item = SimBuilding.Item.NONE
				last.progress = 0
				through += int(i >= 30 * 30)
		_check(through >= 30 + 30 * tier, "a full Mk%d belt carries %d a minute" % [tier, through])


## What a tower carries stays there while the monsters come.
func _test_items_stay_during_a_wave() -> void:
	var w := _w(20, 11, [TEST_WAVE] as Array[Dictionary])
	w.auto_waves = false
	w.queue_command({"type": "place_tower", "cell": Vector2i(6, 4)})
	w.step()
	var t: SimTower = w.building_at(Vector2i(6, 4))
	w.inventory.assign(["haste", "power"])
	var put := {"type": "move_item", "from": "inventory", "from_cell": Vector2i.ZERO, "to": "tower", "to_cell": t.cell}
	_call_wave(w)
	w.queue_command(put)
	w.step()
	_check(t.item == "haste", "an item can be given to a tower during a wave")
	w.queue_command(put)
	w.queue_command({"type": "move_item", "from": "tower", "from_cell": t.cell, "to": "inventory", "to_cell": Vector2i.ZERO})
	w.step()
	_check(w.wave_running() and t.item == "haste" and w.inventory.size() == 1, "but not taken from it, or changed")


## Only belts fill a storehouse.
func _test_storehouse_only_from_belts() -> void:
	var w := _factory_world()
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(5, 5))
	_build(w, SimGrid.Cell.BELT, Vector2i(8, 8))
	w.step()
	var s := w.building_at(Vector2i(5, 5)) as SimStorehouse
	var held: int = SimStorehouse.ACCEPTS.reduce(func(n: int, item: int) -> int: return n + s.stock(item), 0)
	w._deposit({SimBuilding.Item.WOOD: 7, SimBuilding.Item.STEEL: 2})
	w.queue_command({"type": "remove", "cell": Vector2i(8, 8)})
	w.step()
	_check(SimStorehouse.ACCEPTS.reduce(func(n: int, item: int) -> int: return n + s.stock(item), 0) == held, "nothing comes into a storehouse but by belt")
	_check(w.reserve.get(SimBuilding.Item.WOOD, 0) >= 7 and w.reserve.get(SimBuilding.Item.STEEL, 0) == 2, "what is given back is kept")


func _test_clear_belt() -> void:
	var w := _factory_world()
	for x in range(2, 8):
		_build(w, SimGrid.Cell.BELT, Vector2i(x, 5), E)
	_build(w, SimGrid.Cell.BELT, Vector2i(2, 7), E)
	w.step()
	for b: SimBelt in w.buildings.values().filter(func(b: SimBuilding) -> bool: return b is SimBelt):
		b.item = SimBuilding.Item.WOOD
	w.queue_command({"type": "clear_belt", "cell": Vector2i(4, 5)})
	w.step()
	_check(range(2, 8).all(func(x: int) -> bool: return w.buildings[Vector2i(x, 5)].item == SimBuilding.Item.NONE), "clearing a belt empties its whole line")
	_check(w.buildings[Vector2i(2, 7)].item == SimBuilding.Item.WOOD, "and no other line")


## A raised belt over a crossing: the east line goes up a ramp, over and down; the south
## line passes underneath. Neither mixes into the other.
func _test_bridge_lets_lines_cross() -> void:
	var w := _factory_world()
	var C := SimGrid.Cell
	for x in range(2, 9):
		_build(w, C.BELT, Vector2i(x, 5), E)
	for y in range(2, 5):
		_build(w, C.BELT, Vector2i(5, y), S)
	for y in range(6, 9):
		_build(w, C.BELT, Vector2i(5, y), S)
	w.step()
	w.queue_command({"type": "remove", "cell": Vector2i(5, 5)})  # the crossing belt runs south
	w.step()
	_build(w, C.BELT, Vector2i(5, 5), S)
	w.step()
	_check(w.can_build(Vector2i(4, 4), C.BRIDGE), "a bridge can stand on empty ground")
	_build(w, C.BRIDGE, Vector2i(5, 5), E)
	w.step()
	_check(w.bridges.has(Vector2i(5, 5)) and w.buildings.get(Vector2i(5, 5)) is SimBelt, "the bridge sits on top of the belt")
	(w.buildings[Vector2i(2, 5)] as SimBelt).item = SimBuilding.Item.WOOD
	(w.buildings[Vector2i(5, 2)] as SimBelt).item = SimBuilding.Item.STONE
	for i in 400:
		w.step()
	_check((w.buildings[Vector2i(8, 5)] as SimBelt).item == SimBuilding.Item.WOOD, "the east line crosses over the bridge")
	_check((w.buildings[Vector2i(5, 8)] as SimBelt).item == SimBuilding.Item.STONE, "the south line passes underneath")
	var again := SimSave.from_dict(SimSave.to_dict(w))
	_check(again.bridges.has(Vector2i(5, 5)) and again.checksum() == w.checksum(), "bridges survive save and load")
	w.queue_command({"type": "remove", "cell": Vector2i(5, 5)})
	w.step()
	_check(not w.bridges.has(Vector2i(5, 5)) and w.buildings.get(Vector2i(5, 5)) is SimBelt, "demolishing takes the bridge, the belt stays")
	var t1 := _w(20, 11)
	t1.tier = 1
	t1.queue_command({"type": "build", "kind": C.BELT, "cell": Vector2i(3, 3), "dir": E})
	t1.step()
	_check(not t1.can_build(Vector2i(3, 3), C.BRIDGE), "bridges need Town Hall tier 2")


## A storehouse takes in from the back and sides and hands items out through its front.
func _test_storehouse_output() -> void:
	var w := _factory_world()
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(5, 5), E)
	_build(w, SimGrid.Cell.BELT, Vector2i(6, 5), E)
	w.step()
	var sh: SimStorehouse = w.buildings[Vector2i(5, 5)]
	_check(not sh.accept(SimBuilding.Item.WOOD, Vector2i(6, 5)) and sh.accept(SimBuilding.Item.WOOD, Vector2i(4, 5)),
		"nothing goes in through the storehouse's output")
	sh.stored[SimBuilding.Item.STONE] = 2
	w.step()
	_check((w.buildings[Vector2i(6, 5)] as SimBelt).item != SimBuilding.Item.NONE and sh.stock(SimBuilding.Item.WOOD) + sh.stock(SimBuilding.Item.STONE) == 2,
		"the storehouse puts an item on the belt in front")
	var t1 := _w(20, 11)
	t1.tier = 1
	t1.free_towers = false
	t1.grid.set_resource(Vector2i(3, 3), SimGrid.Ore.WOOD)
	t1.reserve[SimBuilding.Item.MINERAL] = 5
	_build(t1, SimGrid.Cell.HARVESTER, Vector2i(3, 3))
	t1.step()
	(t1.buildings[Vector2i(3, 3)] as SimMiner).buffer = 0
	t1.reserve[SimBuilding.Item.WOOD] = 100
	t1.queue_command({"type": "upgrade_miner", "cell": Vector2i(3, 3)})
	t1.step()
	_check((t1.buildings[Vector2i(3, 3)] as SimMiner).level == 1, "extractor upgrades need Town Hall tier 2")


## Every tower that can be built has two upgrade paths, and the Tremor Tower's pulse hurts.
func _test_two_upgrades_each() -> void:
	var ok := true
	for base in ["arrow", "splash", "sniper", "slow", "storm"]:
		var ups: Array = SimTowerTypes.TYPES[base].upgrades
		ok = ok and ups.size() == 2 and SimTowerTypes.TYPES.has(ups[0]) and SimTowerTypes.TYPES.has(ups[1])
	_check(ok, "every tower has two upgrades")
	var w := _w()
	w.tier = 6
	w.infinite_ammo = true
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(3, 14), "tower": "slow"})
	w.step()
	(w.buildings[Vector2i(3, 14)] as SimTower).set_type("tremor")
	w.monsters.clear()
	w.auto_waves = false
	var m := SimMonster.new(500, Vector2i(3, 15), 0, 5000)
	m.target = Vector2i(3, 15)
	w.monsters.append(m)
	for i in 60:
		w.step()
	_check(m.hp < 5000 and m.slow_pct > 0, "the Tremor Tower's pulse slows and hurts")
	# Aim and blind spot: the Sniper picks the toughest monster; a Trebuchet cannot hit up close.
	var o := SimWorld.cell_center(Vector2i(10, 10))
	var weak := SimMonster.new(600, Vector2i(12, 10), 0, 100)
	var tough := SimMonster.new(601, Vector2i(8, 10), 0, 900)
	w.monsters = [weak, tough]
	var picked := w._targets_in_range(o, 7500, 1, "strongest")
	_check(picked.size() == 1 and picked[0] == tough, "a tower aiming at the strongest picks the toughest monster")
	picked = w._targets_in_range(o, 7500, 2, "weakest")
	_check(picked == [weak, tough], "and one aiming at the lowest health the weakest, then the next")
	tough.hp = 50
	_check(w._targets_in_range(o, 7500, 1, "weakest") == [tough], "it goes by the health that is left")
	_check(w._targets_in_range(o, 8000, 1, "first", 2500).is_empty(), "a siege tower cannot hit monsters in its blind spot")
	# Difficulty: Hard gives the monsters 20 % more hit points, Brutal 40 %; an eighth of it in the first wave.
	var hard := _w()
	hard.waves = [TEST_WAVE.merged({"hp": 800}, true)]
	hard.difficulty = 1
	for i in 40:
		hard.step()
	_check(not hard.monsters.is_empty() and hard.monsters[0].max_hp == 820, "Hard begins gently")
	for i in 40:
		var more := [SimWaves.health(1000, i, 0), SimWaves.health(1000, i, 1), SimWaves.health(1000, i, 2)]
		_check(more == ([1000, 1000 + 25 * (i + 1), 1000 + 50 * (i + 1)] if i < 8 else [1000, 1200, 1400]), "the difficulty builds up over eight waves (%d: %s)" % [i + 1, more])
	var a_map := SimWorld.new(38, 56, SimWaves.default_waves(), 4711)
	var b_map := SimWorld.new(38, 56, SimWaves.default_waves(), 90210)
	_check(a_map.grid._cells != b_map.grid._cells, "different seeds make different maps")
	# Monsters smash ground belts they walk over.
	var tw := _w(20, 11)
	for x in range(2, 18):
		tw.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(x, 5), "dir": 0})
	for i in 600:
		tw.step()
	var left := 0
	for x in range(2, 18):
		if tw.buildings.get(Vector2i(x, 5)) is SimBelt:
			left += 1
	_check(left < 16, "monsters smash the ground belts they walk over (%d of 16 left)" % left)
	# A bridge can stand on bare ground; the monsters walk under it and leave it whole.
	var brw := _w(20, 11)
	brw.tier = 2
	brw.free_towers = true
	for x in range(2, 18):
		brw.queue_command({"type": "build", "kind": SimGrid.Cell.BRIDGE, "cell": Vector2i(x, 5), "dir": 0})
	for i in 600:
		brw.step()
	_check(brw.bridges.size() == 16 and not brw.can_build(Vector2i(4, 5), SimGrid.Cell.TOWER),
		"bridges stand on bare ground, monsters pass under them, and nothing but a belt fits beneath")
	# Smelter: iron and wood become an iron bar, slowly; it needs Town Hall tier 3.
	var sw := _factory_world()
	sw.tier = 2
	_check(not sw.can_build(Vector2i(5, 3), SimGrid.Cell.SMELTER), "the Smelter needs Town Hall tier 3")
	sw.tier = 3
	_build(sw, SimGrid.Cell.SMELTER, Vector2i(5, 3), 0)
	sw.step()
	var sm: SimSmelter = sw.buildings[Vector2i(5, 3)]
	sm.set_recipe("iron_bars")
	var made := 0
	var most := 0
	for i in 60 * 30 + 2:
		sm.inputs = {SimBuilding.Item.IRON: 2}
		sm.tick(sw)
		made += sm.output
		most = maxi(most, sm.output)
		sm.output = 0
	_check(made == 45 and most == 1, "the Smelter turns 90 iron into 45 iron bars a minute, and gives them one by one (%d)" % made)
	# Wall hole: a wall built on a belt keeps the belt (items still flow) but blocks monsters.
	var hw := _factory_world()
	hw.free_towers = true
	hw.tier = 3  # Wall holes come with Town Hall tier 3
	_build(hw, SimGrid.Cell.BELT, Vector2i(3, 6), 0)
	hw.step()
	_build(hw, SimGrid.Cell.FENCE, Vector2i(3, 6))
	hw.step()
	var hb := hw.buildings.get(Vector2i(3, 6)) as SimBelt
	_check(hb != null and hb.walled and hw.grid.get_cell(Vector2i(3, 6)) == SimGrid.Cell.WALL_HOLE and not hw.grid.is_walkable(Vector2i(3, 6)),
		"a wall on a belt makes a Wall hole: still a belt, but monsters can't pass")
	_build(hw, SimGrid.Cell.WALL_HOLE, Vector2i(3, 8), 0)
	hw.step()
	var hb2 := hw.buildings.get(Vector2i(3, 8)) as SimBelt
	_check(hb2 != null and hb2.walled and hb2.accept(SimBuilding.Item.WOOD, Vector2i(2, 8)), "a Wall hole built on its own carries items like a belt")
	_build(hw, SimGrid.Cell.FENCE, Vector2i(6, 6))
	hw.step()
	_build(hw, SimGrid.Cell.WALL_HOLE, Vector2i(6, 6), 1)
	hw.step()
	var hb3 := hw.buildings.get(Vector2i(6, 6)) as SimBelt
	_check(hb3 != null and hb3.walled and hw.grid.get_cell(Vector2i(6, 6)) == SimGrid.Cell.WALL_HOLE, "a Wall hole built on a wall turns it into one")
	# Tree of Life: once it has fed enough it blooms, and gives a life when the wave is beaten.
	var one := TEST_WAVE.merged({"count": 1}, true)
	var eat_w := _w(20, 11, [one, one, one] as Array[Dictionary])
	eat_w.auto_waves = false
	eat_w.tier = 2
	_check(not eat_w.can_build(Vector2i(10, 2), SimGrid.Cell.LIFE_TREE), "the Tree of Life needs Town Hall tier 3")
	eat_w.tier = 3
	_build(eat_w, SimGrid.Cell.LIFE_TREE, Vector2i(10, 2))
	eat_w.step()
	var eat := eat_w.buildings.get(Vector2i(10, 2)) as SimLifeTree
	var lives0 := eat_w.lives
	for i in SimLifeTree.FIRST * 3:
		_check(eat.accept(SimBuilding.Item.WOOD, Vector2i(9, 2)), "it never says no") if i % 200 == 0 else eat.accept(SimBuilding.Item.WOOD, Vector2i(9, 2))
	eat_w.step()
	_check(eat.in_bloom() and eat_w.lives == lives0, "it blooms, but a life takes a wave")
	_call_wave(eat_w)
	_beat_wave(eat_w)
	_check(eat_w.lives == lives0 + 1 and eat.points == 0 and eat.need() == SimLifeTree.FIRST + SimLifeTree.MORE, "one life, however much it was fed, and the next takes more")
	_call_wave(eat_w)
	_beat_wave(eat_w)
	_check(eat_w.lives == lives0 + 1, "without food there is no fruit")
	var all_tiles := true
	for t in [Vector2i(10, 2), Vector2i(11, 2), Vector2i(10, 3), Vector2i(11, 3)]:
		all_tiles = all_tiles and eat_w.building_at(t) == eat
	_check(all_tiles, "the Tree of Life covers 2×2 tiles")
	_check(not eat_w.can_build(Vector2i(14, 2), SimGrid.Cell.LIFE_TREE), "there is only one")
	eat.accept(SimBuilding.Item.IRON, Vector2i(12, 3))
	var eat2 := _again(eat_w).buildings.get(Vector2i(10, 2)) as SimLifeTree
	_check(eat2 != null and eat2.points == 4 and eat2.fruits == 1, "the Tree of Life is the same in a saved game")
	# A Wall hole takes the tier of the belt running into it.
	_build(hw, SimGrid.Cell.WALL_HOLE, Vector2i(8, 8), 0)
	hw.step()
	hw.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(7, 8), "dir": 0, "tower": "t2"})
	hw.step()
	_check((hw.buildings.get(Vector2i(8, 8)) as SimBelt).tier == 2, "a Wall hole fed by a Mk2 belt becomes Mk2")
	_build(hw, SimGrid.Cell.WALL_HOLE, Vector2i(9, 8), 0)
	hw.step()
	hw.tier = 4  # Mk3 belts need Town Hall tier 4
	hw.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(7, 8), "dir": 0, "tower": "t3"})
	hw.step()
	_check((hw.buildings.get(Vector2i(9, 8)) as SimBelt).tier == 3, "two Wall holes in a row both follow the belt's tier")
	# A splitter right at a big factory's output takes what it makes (the factory hands it
	# over from the tile next to the splitter, not from its far corner).
	var fw := _factory_world()
	_build(fw, SimGrid.Cell.FACTORY, Vector2i(5, 3), 0)
	fw.step()
	var fac: SimFactory = fw.buildings[Vector2i(5, 3)]
	_build(fw, SimGrid.Cell.SPLITTER, fac.front(), 0)
	fw.step()
	fac.set_recipe("arrows")
	fac.output = 1
	fac.tick(fw)
	_check((fw.buildings[fac.front()] as SimSplitter).item == SimBuilding.Item.ARROW, "a splitter at a factory's output receives its ammo")
	# Belt tiers: a stone belt laid over a wooden one upgrades it in place and runs faster.
	var bw := _factory_world()
	bw.free_towers = true
	_build(bw, SimGrid.Cell.BELT, Vector2i(3, 3), 0)
	bw.step()
	bw.queue_command({"type": "build", "kind": SimGrid.Cell.BELT, "cell": Vector2i(3, 3), "dir": 0, "tower": "t2"})
	bw.step()
	var ub: SimBelt = bw.buildings[Vector2i(3, 3)]
	_check(ub.tier == 2 and ub.speed() > SimBelt.SPEED, "a stone belt replaces a wooden one and is faster")
	# Aura Tower: towers in its range get its boost; it never fires itself.
	var aw := _w()
	aw.tier = 6
	aw.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(10, 10), "tower": "arrow"})
	aw.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(12, 10), "tower": "aura"})
	aw.step()
	aw.queue_command({"type": "aura_focus", "cell": Vector2i(12, 10), "focus": "range"})
	for i in 31:
		aw.step()
	var boosted: SimTower = aw.buildings[Vector2i(10, 10)]
	_check(boosted.range_units > SimTowerTypes.TYPES.arrow.range, "an Aura Tower set to range makes nearby towers reach further")
	# A mine only feeds belts that start at it, never one that runs past.
	var pw := _factory_world()
	pw.grid.set_resource(Vector2i(5, 5), SimGrid.Ore.WOOD)
	_build(pw, SimGrid.Cell.HARVESTER, Vector2i(5, 5), 0)
	for x in range(3, 9):
		_build(pw, SimGrid.Cell.BELT, Vector2i(x, 4), 0)  # runs past, north of the harvester
	pw.step()
	for i in 200:
		pw.step()
	var past_items := 0
	for x in range(3, 9):
		if (pw.buildings[Vector2i(x, 4)] as SimBelt).item != SimBuilding.Item.NONE:
			past_items += 1
	_check(past_items == 0, "a harvester puts nothing on a belt that only runs past it")
	_build(pw, SimGrid.Cell.BELT, Vector2i(5, 6), 1)  # starts at it, heading south
	_build(pw, SimGrid.Cell.BELT, Vector2i(5, 7), 1)
	for i in 200:
		pw.step()
	_check((pw.buildings[Vector2i(5, 7)] as SimBelt).item == SimBuilding.Item.WOOD, "but it feeds a belt that starts at it")
	# Cheat codes from the chat box.
	var cw := _factory_world()
	cw.tier = 1
	cw.queue_command({"type": "cheat", "code": "greedisgood"})
	cw.queue_command({"type": "cheat", "code": "unlocktier3"})
	cw.step()
	_check(cw.stock(SimBuilding.Item.STONE) >= 1000000 and cw.tier == 3, "greedisgood gives resources, unlocktier3 unlocks tier 3")
	var gw := SimWorld.new(38, 56, SimWaves.default_waves(), 7)
	gw.queue_command({"type": "cheat", "code": "givemeeverything"})
	gw.step()
	gw.step()
	_check(gw.tier == SimTownHall.MAX_TIER and gw.waves_cleared == 15 and gw.stock(SimBuilding.Item.AETHER) >= 1000000,
		"givemeeverything: top tier, all resources, 15 waves beaten (cleared %d)" % gw.waves_cleared)
	var ew := SimWorld.new(38, 56, SimWaves.default_waves(), 7)
	ew.endless = true
	for i in 32:
		ew.wave_starts.append(0)
	ew.step()
	_check(ew.waves.size() >= 34 and ew.waves[30].hp > ew.waves[0].hp * 2, "endless: new, tougher waves are made as needed")
	var pw2 := _w()
	pw2.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(10, 10), "tower": "arrow"})
	pw2.step()
	pw2.queue_command({"type": "set_aim", "cell": Vector2i(10, 10), "aim": "nearest"})
	pw2.step()
	_check((pw2.buildings[Vector2i(10, 10)] as SimTower).aim == "nearest", "a tower's priority can be set")
	for aim: String in SimTower.AIMS:
		pw2.queue_command({"type": "set_aim", "cell": Vector2i(10, 10), "aim": aim})
		pw2.step()
		_check((pw2.buildings[Vector2i(10, 10)] as SimTower).aim == aim, "priority %s" % aim)
	var vt := SimTower.new(1, Vector2i(1, 1), 0, "volley")
	var rt := SimTower.new(2, Vector2i(1, 1), 0, "ranger")
	_check(vt.dps() * 2 > rt.dps() and vt.dps() < rt.dps(), "the Volley beats the Ranger against two monsters, not against one (%.0f vs %.0f)" % [vt.dps(), rt.dps()])
	var kw := _w()
	for i in 100:
		kw.step()
	kw.queue_command({"type": "cheat", "code": "killall"})
	for i in 200:
		kw.step()
	_check(kw.monsters.is_empty() and kw.result == SimWorld.Result.WON, "killall kills the wave and no more of it come")
	var forge := SimWorkshop.footprint_at(Vector2i(5, 5), 0)
	_check(forge.size() == 4 and Vector2i(6, 6) in forge, "the Item Forger covers 2×2 tiles")


## The War Academy needs Town Hall tier 2.
func _test_academy_needs_tier2() -> void:
	var t1 := _w(20, 11)
	t1.tier = 2
	_check(not t1.can_build(Vector2i(5, 5), SimGrid.Cell.ACADEMY), "the War Academy needs Town Hall tier 3")


## The Item Factory forges an item from a big pile of resources; it stays in the factory
## until it is put on a tower, where it changes the tower's stats, and can lie on the ground.
func _test_item_factory_and_tower_items() -> void:
	var w := _factory_world()
	w.tier = 3  # the Item Forger comes with Town Hall tier 3
	var C := SimGrid.Cell
	_build(w, C.WORKSHOP, Vector2i(8, 5))
	w.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(3, 3), "tower": "arrow"})
	w.queue_command({"type": "set_recipe", "cell": Vector2i(8, 5), "recipe": "power"})
	w.queue_command({"type": "set_recipe", "cell": Vector2i(8, 5), "recipe": "crit"})  # tier 4: refused
	w.step()
	var ws := w.buildings.get(Vector2i(8, 5)) as SimWorkshop
	_check(ws != null and ws.recipe == "power", "the Item Factory forges the chosen item (aether items need tier 4)")
	_check(ws.accept(SimBuilding.Item.STONE, Vector2i(7, 5)), "it takes stone at the back")
	ws.inputs[SimBuilding.Item.STONE] = 120
	ws.inputs[SimBuilding.Item.MINERAL] = 60
	w.step()
	_check(ws.accept(SimBuilding.Item.STONE, Vector2i(7, 5)) and ws.stock(SimBuilding.Item.STONE) == 120 and not ws.accept(SimBuilding.Item.WOOD, Vector2i(7, 5)),
		"while it forges it uses up what comes, so the belt never stops; what it has no use for stays out")
	for i in 120 * 30 + 2:
		w.step()
	_check(w.inventory.size() == 1 and w.inventory[0] == "power" and ws.held == "" and ws.stock(SimBuilding.Item.STONE) == 0, "after two minutes the item goes to the inventory")
	var t := w.buildings.get(Vector2i(3, 3)) as SimTower
	var dmg := t.damage
	w.queue_command({"type": "move_item", "from": "inventory", "from_cell": Vector2i.ZERO, "to": "tower", "to_cell": Vector2i(3, 3)})
	w.step()
	_check(t.item == "power" and w.inventory.is_empty() and t.damage == dmg * 2, "Titan's Heart doubles the tower's damage")
	w.queue_command({"type": "move_item", "from": "tower", "from_cell": Vector2i(3, 3), "to": "ground", "to_cell": Vector2i(5, 8)})
	w.step()
	_check(t.item == "" and t.damage == dmg and w.ground_items.get(Vector2i(5, 8)) == "power", "taken off and put down on the ground")
	_check(not w.can_build(Vector2i(5, 8), C.FENCE), "nothing is built on an item")
	w.ground_items[Vector2i(6, 8)] = "wisdom"
	w.queue_command({"type": "move_item", "from": "ground", "from_cell": Vector2i(6, 8), "to": "tower", "to_cell": Vector2i(3, 3)})
	w.step()
	_check(t.level() == t.base_level() + SimItems.WISDOM_LEVELS, "the Stone of Wisdom adds three levels")
	w.queue_command({"type": "move_item", "from": "ground", "from_cell": Vector2i(5, 8), "to": "tower", "to_cell": Vector2i(3, 3)})
	w.step()
	_check(t.item == "power" and w.ground_items.get(Vector2i(5, 8)) == "wisdom", "one item per tower: the old one swaps out")
	var again := SimSave.from_dict(SimSave.to_dict(w))
	_check(again.checksum() == w.checksum() and (again.buildings[Vector2i(3, 3)] as SimTower).item == "power", "items survive save and load")
	w.queue_command({"type": "remove", "cell": Vector2i(3, 3)})
	w.step()
	_check(w.ground_items.get(Vector2i(3, 3)) == "power", "a demolished tower drops its item")
	# The inventory: picked up from the ground, then dragged onto a tower.
	w.queue_command({"type": "move_item", "from": "ground", "from_cell": Vector2i(3, 3), "to": "inventory", "to_cell": Vector2i.ZERO})
	w.step()
	_check(w.inventory.size() == 1 and w.inventory[0] == "power" and not w.ground_items.has(Vector2i(3, 3)), "picked up into the inventory")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(3, 3), "tower": "arrow"})
	for i in 5:
		w.step()
	w.queue_command({"type": "move_item", "from": "inventory", "from_cell": Vector2i.ZERO, "to": "tower", "to_cell": Vector2i(3, 3)})
	w.step()
	_check(w.inventory.is_empty() and (w.buildings[Vector2i(3, 3)] as SimTower).item == "power", "from the inventory onto a tower")


## Spell items: the tower casts a spell of its own on top of its shots, without ammo.
func _test_spell_items() -> void:
	var results := {}
	for spell in ["frostwave", "meteor", "plague"]:
		var w := _w()
		w.tier = 6
		w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(3, 14), "tower": "arrow"})
		for i in 5:
			w.step()
		var t := w.buildings.get(Vector2i(3, 14)) as SimTower
		w.monsters.clear()
		w.auto_waves = false
		t.item = spell
		var mine: Array[SimMonster] = []
		for i in 3:
			var m := SimMonster.new(100 + i, Vector2i(4 + i, 14), 0, 50000)
			m.target = m.from_cell
			w.monsters.append(m)
			mine.append(m)
		for i in 130:
			w.step()
		var hurt := mine.filter(func(m): return m.hp < 50000).size()
		results[spell] = hurt
		if spell == "frostwave":
			_check(mine[2].slow_ticks > 0 or mine[2].hp < 50000, "the frost wave slows what it rolls over")
		var again := SimSave.from_dict(SimSave.to_dict(w))
		_check(again.checksum() == w.checksum(), "%s: spells in flight survive save and load" % spell)
	_check(results.frostwave == 3 and results.meteor == 3 and results.plague >= 2, "every spell hits the monsters around its target without ammo (%s)" % results)


## Without Auto, waves only come when the player starts them.
func _test_manual_waves() -> void:
	var w := _w(40, 30, [TEST_WAVE, TEST_WAVE, TEST_WAVE] as Array[Dictionary])
	w.auto_waves = false
	w.lives = 1000  # nothing defends: every monster leaks
	for i in 200:
		w.step()
	_check(w.waves_started() == 0 and w.ticks_to_next_wave() == -1, "no wave until the player starts one")
	w.queue_command({"type": "next_wave_now"})
	w.step()
	_check(w.waves_started() == 1 and w.spawned == 1, "the button starts the wave at once")
	for i in SimWaves.WAVE_GAP_TICKS + 10:
		w.step()
	_check(w.waves_started() == 1, "the next one waits for the button too")
	w.queue_command({"type": "auto_waves", "on": true})
	w.step()
	_check(w.waves_started() == 2, "Auto starts the overdue wave")
	for i in 3000:
		w.step()
		if w.monsters.is_empty() and w.waves_cleared > 0:
			break
	_check(w.waves_cleared >= 1, "a wave with no monsters left counts as beaten")


## The Slow Tower slows everything near it; the Storm Tower's lightning hits several monsters.
func _test_slow_and_storm_towers() -> void:
	var w := _w()
	w.tier = 6
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(3, 14), "tower": "slow"})
	w.step()
	w.monsters.clear()
	w.auto_waves = false
	var mine: Array[SimMonster] = []
	for i in 3:
		var m := SimMonster.new(100 + i, Vector2i(2 + i, 15), 50, 5000)
		m.target = Vector2i(3 + i, 15)
		w.monsters.append(m)
		mine.append(m)
	w.step()
	_check(mine[0].slow_ticks > 0 and mine[0].slow_pct == 30, "the pulse slows the monsters")
	var p0 := mine[0].progress
	w.step()
	_check(mine[0].progress - p0 == 50 * 70 / 100, "slowed monsters walk 30 % slower")
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(4, 13), "tower": "thunder"})
	w.step()
	w.step()
	var hurt := 0
	for m in w.monsters:
		if m.hp < 5000:
			hurt += 1
	_check(hurt == 3, "chain lightning hits every monster nearby (%d)" % hurt)
	# The Storm Tower's tornado runs in a line to its target and hits what is on the way.
	var tw := _w()
	var torn_ok := false
	if true:
		tw.tier = 6
		tw.free_towers = true
		tw.infinite_ammo = true
		var mons: Array = []
		for k in 3:
			var tm := SimMonster.new(900 + k, Vector2i(5, 5), 50, 5000)
			tm.id = 900 + k
			tm.hp = 5000
			tm.max_hp = 5000
			tm.pos = Vector2i(5000 + k * 1000, 5500)  # in a row, east of the tower
			mons.append(tm)
			tw.monsters.append(tm)
		tw._tornado(Vector2i(4500, 5500), mons[2], 5, 100, 1)
		torn_ok = mons.all(func(m): return m.hp < 5000)
		torn_ok = torn_ok and tw.events.any(func(ev): return ev.type == "tornado")
	_check(torn_ok, "the tornado hits every monster along its track")


## Every fifth wave beaten offers three different tower items as cards; one is kept.
func _test_cards_every_five_waves() -> void:
	var w := _w()
	w.waves_cleared = 4
	w._update_cleared()
	_check(w.card_offer.is_empty(), "no cards before wave 5")
	w.waves_cleared = 5
	w._update_cleared()
	_check(w.card_offer.size() == 3, "three cards after wave 5")
	var uniq := {}
	for c in w.card_offer:
		uniq[c] = true
	_check(uniq.size() == 3 and w.card_offer.all(func(c): return c in SimRecipes.WORKSHOP_ORDER), "three different forgeable items")
	var pick := w.card_offer[1]
	_check(w.pick_card(1) and w.inventory == [pick] and w.card_offer.is_empty(), "the picked item goes to the inventory")
	w._update_cleared()
	_check(w.card_offer.is_empty(), "only one pick per five waves")


## A pump next to water fills the pipes joined to it; buildings next to them work faster.
func _test_water_speeds_up_buildings() -> void:
	var w := _w(20, 11, [] as Array[Dictionary])
	w.tier = 4
	w.grid.set_cell(Vector2i(2, 2), SimGrid.Cell.WATER)
	var C := SimGrid.Cell
	_check(not w.can_build(Vector2i(6, 6), C.PUMP), "a pump must stand next to water")
	_build(w, C.PUMP, Vector2i(3, 2), 1)  # the house at (3, 2), the wheel in the water at (2, 2)
	_build(w, C.PIPE, Vector2i(4, 2))
	_build(w, C.PIPE, Vector2i(5, 2))
	_build(w, C.FACTORY, Vector2i(6, 2))
	w.step()
	var f := w.buildings[Vector2i(6, 2)] as SimFactory
	_check(f.watered and w.water.has(Vector2i(5, 2)), "the factory next to the pipe has water")
	f.inputs[SimBuilding.Item.WOOD] = 10
	for i in 40:
		w.step()
	_check(f.output + (1 if f.progress > 0 else 0) >= 1 and f.progress + f.output * 60 >= 59, "watered, it works 50 % faster")
	var t3 := _w(20, 11, [] as Array[Dictionary])
	t3.tier = 3
	t3.grid.set_cell(Vector2i(2, 2), SimGrid.Cell.WATER)
	_check(not t3.can_build(Vector2i(3, 2), C.PUMP), "pumps need Town Hall tier 4")


func _test_sniper_takes_magic_arrows() -> void:
	var t := SimTower.new(1, Vector2i(1, 1), 0, "sniper")
	_check(t.accept(SimBuilding.Item.FIRE_ARROW, Vector2i(0, 1)) and not t.accept(SimBuilding.Item.ARROW, Vector2i(0, 1)),
		"the Sniper Tower takes magic arrows, not plain ones")
	for i in 10:
		t.accept(SimBuilding.Item.FIRE_ARROW, Vector2i(0, 1))
	_check(t.ammo == SimTower.AMMO_MAX and SimTower.AMMO_MAX <= 4, "towers are no stores: a few rounds and no more")


## A belt with splitters, a tower beside each: a loaded tower is passed by, so all of them fire.
func _test_long_lines_feed_every_tower() -> void:
	var w := _factory_world()
	w.instant_build = true
	w.free_towers = true
	var C := SimGrid.Cell
	for x in range(2, 16):
		if x % 3 == 0:
			w.queue_command({"type": "build", "kind": C.SPLITTER, "cell": Vector2i(x, 5), "dir": 0})
			w.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(x, 4), "tower": "arrow"})
		else:
			w.queue_command({"type": "build", "kind": C.BELT, "cell": Vector2i(x, 5), "dir": 0})
	w.step()
	var first: SimBelt = w.buildings[Vector2i(2, 5)]
	var sent := 0
	for i in 30 * 30:
		if first.accept(SimBuilding.Item.ARROW, Vector2i(1, 5)):
			sent += 1
		w.step()
	var loaded := w.towers.filter(func(t: SimTower) -> bool: return t.has_ammo()).size()
	_check(w.towers.size() == 5 and loaded == 5, "every tower along the line has its ammo (%d of %d)" % [loaded, w.towers.size()])
	# With all of them loaded the last ones use up what still comes: the belts never stop.
	sent = 0
	for i in 30 * 30:
		if first.accept(SimBuilding.Item.ARROW, Vector2i(1, 5)):
			sent += 1
		w.step()
	_check(sent >= 28, "a line of loaded towers does not stop (%d rounds in half a minute)" % sent)


## Splitters and bridges in a Mk2 or Mk3 line carry as much as its belts, also after a save.
func _test_fast_lines_stay_fast() -> void:
	for tier in [1, 2, 3]:
		var w := _factory_world()
		w.instant_build = true
		w.tier = 6
		w.queue_command({"type": "cheat", "code": "greedisgood"})
		w.step()
		var mark := "t%d" % tier if tier > 1 else ""
		for x in range(2, 14):
			var kind := SimGrid.Cell.SPLITTER if x in [5, 6] else (SimGrid.Cell.BRIDGE if x in [9, 10] else SimGrid.Cell.BELT)
			w.queue_command({"type": "build", "kind": kind, "cell": Vector2i(x, 5), "dir": 0, "tower": mark if kind == SimGrid.Cell.BELT else ""})
			w.step()
		var through := 0
		for half in 2:  # the second half after a save
			var first: SimBelt = w.buildings[Vector2i(2, 5)]
			var last: SimBelt = w.buildings[Vector2i(13, 5)]
			through = 0
			for i in 30 * 40:
				first.accept(SimBuilding.Item.WOOD, Vector2i(1, 5))
				w.step()
				if last.item != SimBuilding.Item.NONE and last.progress >= SimWorld.UNIT:
					last.item = SimBuilding.Item.NONE
					through += int(i >= 30 * 10)
			_check(through >= [0, 28, 42, 56][tier], "a Mk%d line carries %d items in half a minute past splitters and bridges%s" % [tier, through, " after a save" if half else ""])
			if half == 0:
				var again := SimSave.from_dict(SimSave.to_dict(w))
				_check(again.checksum() == w.checksum(), "the pace of splitters and bridges is saved (Mk%d)" % tier)
				w = again
		_check((w.bridges[Vector2i(10, 5)] as SimBelt).tier == tier, "a bridge follows the line that feeds it (Mk%d)" % tier)


## From wave 9 on the monsters keep growing, also after the written waves: the game never gets
## easier than it was ten waves before.
func _test_waves_keep_growing() -> void:
	var whole := func(i: int) -> float:
		return SimWaves.whole(SimWaves.endless_wave(i))
	var written := SimWaves.default_waves().size()
	for i in range(8, 90):
		_check(whole.call(i + 10) > whole.call(i) * 1.8, "wave %d is much tougher than wave %d" % [i + 11, i + 1])
	for i in range(written, 90):
		var wv := SimWaves.endless_wave(i)
		_check(wv.get("boss", false) == ((i + 1) % 10 == 0), "every tenth wave is a boss, also after the written ones (wave %d)" % (i + 1))
	_check(SimWaves.endless_wave(written).name == "%s II" % SimWaves.default_waves()[10].name, "the waves come back as II, III ...")


## Each tier's towers are a step up from those before it.
func _test_towers_grow_with_the_tiers() -> void:
	var one := func(type: String, magic := false) -> float:  # damage a second to a single monster
		var t := SimTower.new(1, Vector2i.ZERO, 0, type)
		return t.dps() * (SimRecipes.ammo_damage_pct(1) / 100.0 if magic else 1.0)
	var steps := [one.call("arrow"), one.call("ranger"), one.call("ranger", true), one.call("sniper"), one.call("deadeye"), one.call("tempest")]
	for i in range(1, steps.size()):
		_check(steps[i] > steps[i - 1] * 1.25, "better towers come with every tier (%s)" % [steps])
	for tier in range(2, SimTownHall.MAX_TIER + 1):
		var gives := BuildCatalog.unlocks(tier)
		_check((gives.size() >= 7 and gives.any(func(u: Dictionary) -> bool: return SimTowerTypes.TYPES.has(u.icon))) or (tier == SimTownHall.MAX_TIER and gives.size() == 2),
			"tier %d gives new things, towers among them (%d)" % [tier, gives.size()])


## The road as it would run with a wall somewhere is the road one gets by building it.
func _test_road_is_foreseen() -> void:
	var w := _w(20, 11)
	var at: Vector2i = w.flow.path_from(w.spawn_cell)[6]
	var walls: Array[Vector2i] = [at, at + Vector2i(0, -1), at + Vector2i(0, 1)]
	var before := w.checksum()
	var seen: Array = w.roads_if(walls, true)[0]
	_check(w.checksum() == before and w.road_length() == 20, "looking ahead changes nothing")
	for c in walls:
		w.queue_command({"type": "place_fence", "cell": c})
	w.step()
	_check(seen == w.flow.path_from(w.spawn_cell) and w.road_length() == 24, "the foreseen road is the one that comes (%d tiles)" % w.road_length())
	_check(w.roads_if(walls, false)[0].size() == 20 and w.bare_road_length() == 20, "with the walls gone the road is as the land made it")
	var across: Array[Vector2i] = []
	for y in 11:
		across.append(Vector2i(12, y))
	_check(w.roads_if(across, true)[0].is_empty(), "a wall all the way across leaves no road")


## A straight road of 30 tiles, and beside it a Water Cannon with a filled pipe.
func _cannon_world(wave: Dictionary) -> SimWorld:
	var w := _w(30, 11, [wave] as Array[Dictionary])
	w.infinite_ammo = false
	w.tier = 4
	w.grid.set_cell(Vector2i(14, 0), SimGrid.Cell.WATER)
	_build(w, SimGrid.Cell.PUMP, Vector2i(14, 1), 2)  # its wheel to the north, its outlet to the south
	_build(w, SimGrid.Cell.PIPE, Vector2i(14, 2))
	w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(14, 3), "tower": "water"})
	return w


## How far the wave's first monster has come at every tick, in tiles.
func _track(w: SimWorld, ticks: int) -> Array[float]:
	var out: Array[float] = []
	for i in ticks:
		w.step()
		if not w.monsters.is_empty():
			out.append(29.0 - w.remaining_distance(w.monsters[0]) / 1000.0)
	return out


## The furthest that a monster is carried back at one go, in tiles, and how often.
static func _carried(track: Array[float]) -> Array:
	var most := 0.0
	var times := 0
	var top := 0.0
	var falls := false
	for i in range(1, track.size()):
		if track[i] < track[i - 1] - 0.0001:
			times += int(not falls)
			top = track[i - 1] if not falls else top
			falls = true
			most = maxf(most, top - track[i])
		else:
			falls = false
	return [most, times]


func _test_water_cannon() -> void:
	var one := {"name": "One", "hp": 1000, "speed": 60, "count": 1, "interval": 30}
	var w := _cannon_world(one)
	w.step()
	var t := w.buildings.get(Vector2i(14, 3)) as SimTower
	_check(t != null and t.type == "water" and t.watered and t.has_ammo(), "a Water Cannon beside a filled pipe is loaded")
	var washed := _carried(_track(w, 1300))
	_check(absf(washed[0] - 2.5) < 0.2, "its jet carries a monster two and a half tiles back (%.2f)" % washed[0])
	_check(washed[1] >= 2 and washed[1] <= 5 and w.leaked == 1, "a few times on its way, and then it gets past (%d)" % washed[1])

	var dry := _cannon_world(one)
	dry.step()
	dry.queue_command({"type": "remove", "cell": Vector2i(14, 2)})
	_check(_carried(_track(dry, 700))[1] == 0 and not (dry.buildings[Vector2i(14, 3)] as SimTower).has_ammo(), "without water nothing happens")

	var immune := _cannon_world(one.merged({"traits": ["immune"]}))
	_check(_carried(_track(immune, 700))[1] == 0, "an Immune monster walks on through it")
	for heavy in [{"boss": true}, {"traits": ["armored"]}]:
		var half := _carried(_track(_cannon_world(one.merged(heavy)), 700))
		_check(half[1] >= 1 and absf(half[0] - 1.25) < 0.2, "%s gives way half as far (%.2f)" % [heavy, half[0]])

	# Any number of them only delays: ten in a row, a slow monster, and still it comes out at the end.
	var many := _cannon_world(one.merged({"speed": 25}))
	for x in 10:
		many.queue_command({"type": "build", "kind": SimGrid.Cell.PIPE, "cell": Vector2i(9 + x, 2)})
		many.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": Vector2i(9 + x, 3), "tower": "water"})
	var walked := _track(many, 30 * 240)
	_check(many.leaked == 1 and many.towers.size() == 10, "ten Water Cannons cannot hold a slow monster for ever (%d s)" % (walked.size() / 30))

	# Round corners it goes back the way it came, never through a wall, and not beyond the start.
	var bend := _cannon_world(one.merged({"count": 6, "interval": 12}))
	for y in range(1, 11):
		bend.queue_command({"type": "place_fence", "cell": Vector2i(17, y)})
	for y in range(4, 10):
		bend.queue_command({"type": "place_fence", "cell": Vector2i(11, y)})
	var strayed := 0
	var backward := 0
	for i in 900:
		bend.step()
		for m in bend.monsters:
			strayed += int(not bend.grid.is_walkable(m.cell()) or (m.target - m.from_cell).length_squared() > 1)
			backward += int(m.wash > 0)
	_check(strayed == 0 and backward > 50, "washed back round corners it stays on the road (%d ticks)" % backward)

	# Saved in the middle of it, the game goes on just the same.
	var a := _cannon_world(one.merged({"count": 5, "interval": 20}))
	while a.monsters.is_empty() or a.monsters[0].wash == 0:
		a.step()
	var b := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(a))))
	for i in 300:
		a.step()
		b.step()
	_check(a.checksum() == b.checksum() and b.monsters.size() == a.monsters.size(), "a save goes on while a monster is washed back")

	var low := _cannon_world(one)
	low.tier = 3
	low.step()
	_check(low.towers.is_empty(), "the Water Cannon needs Town Hall tier 4")
	for item in SimItems.ORDER:
		var works: bool = item in ["haste", "range", "frostwave", "meteor", "plague"]
		_check(SimItems.works_on(item, "water") == works, "%s on a Water Cannon" % item)
		if not SimItems.is_spell(item):
			continue
		var spell := _cannon_world(one)
		spell.step()
		(spell.buildings[Vector2i(14, 3)] as SimTower).item = item
		var cast := 0
		for i in 700:
			spell.step()
			cast += spell.events.filter(func(e: Dictionary) -> bool: return e.type == item).size()
		_check(cast > 0, "%s is cast from a Water Cannon (%d)" % [item, cast])


func _test_portal() -> void:
	var C := SimGrid.Cell
	var E := SimBuilding.Item.AETHER_ENERGY
	var one := {"name": "One", "hp": 1000, "speed": 60, "count": 1, "interval": 30}
	var three := one.merged({"name": "Three", "count": 3}, true)
	var w := _w(20, 11, [three, one] as Array[Dictionary])
	w.infinite_ammo = false
	w.tier = 4
	_check(not w.can_build(Vector2i(15, 5), C.PORTAL), "the Portal needs Town Hall tier 5")
	w.tier = 6
	_check(w.can_build(Vector2i(15, 5), C.PORTAL) and not w.can_build(Vector2i(15, 7), C.PORTAL)
		and not w.can_build(w.spawn_cell, C.PORTAL) and not w.can_build(w.exit_cell, C.PORTAL), "it stands on the road, between its ends")
	_build(w, C.PORTAL, Vector2i(15, 5))
	w.step()
	var p := w.portal()
	_check(p != null and w.road_length() == 20 and not w.can_build(Vector2i(10, 5), C.PORTAL), "the road runs over it, and there is only one")
	_check(not p.accept(SimBuilding.Item.AETHER, Vector2i(15, 6)) and p.accept(E, Vector2i(15, 6)), "it takes aether energy and nothing else")
	p.energy = SimPortal.ENERGY_MAX - 1
	w.step()
	_check(not p.open and p.accept(E, Vector2i(15, 6)) and not p.accept(E, Vector2i(15, 6)), "it is closed until it is full, and then a belt waits")
	w.step()
	_check(p.open and w.events.any(func(e: Dictionary) -> bool: return e.type == "portal_open"), "full, it opens by itself")

	# The first of the wave's three goes back, and the Portal stays closed for the others.
	var hurt := false
	var back := 0
	while w.waves_cleared == 0 and w.tick < 2000:
		w.step()
		if not w.monsters.is_empty() and not hurt and w.monsters[0].cell().x == 10:
			w.monsters[0].hp = 400
			hurt = true
		for e in w.events:
			if e.type == "sent_back":
				back += 1
				_check(w.monsters[0].cell() == w.spawn_cell and w.monsters[0].hp == 400, "the monster stands at the start again, still wounded")
				_check(not p.open and p.energy == 0, "it closes, and its energy is used up")
				p.energy = SimPortal.ENERGY_MAX
		if back > 0 and w.waves_cleared == 0:
			_check(not p.open, "it stays closed while the wave is there, full or not") if p.open else null
	_check(back == 1 and w.leaked == 3 and w.waves_cleared == 1, "one monster a wave goes back, and only once (%d, %d leaked)" % [back, w.leaked])
	w.step()
	_check(p.open, "it opens by itself for the next wave")
	w.queue_command({"type": "next_wave_now"})
	while w.waves_cleared == 1 and w.tick < 4000:
		w.step()
		back += w.events.filter(func(e: Dictionary) -> bool: return e.type == "sent_back").size()
	_check(back == 2 and w.leaked == 4, "and takes one of that one (%d)" % back)

	# A wave that comes by itself before the last one is over opens it too.
	var close := _w(20, 11, [one, one] as Array[Dictionary])
	close.tier = 6
	close.wave_gap_ticks = 60
	_build(close, C.PORTAL, Vector2i(15, 5))
	close.step()
	close.step()
	close.portal().close(close.wave_starts.size())
	close.step()
	_check(close.wave_starts.size() == 1 and not close.portal().open, "used in this wave, it is closed")
	for i in 60:
		close.step()
	_check(close.wave_starts.size() == 2 and close.waves_cleared == 0 and close.portal().open, "a new wave opens it, though the last one is not over")

	var few := _w(20, 11, [one, one] as Array[Dictionary])
	few.tier = 6
	few.infinite_ammo = false
	few.wave_gap_ticks = 1000
	_build(few, C.PORTAL, Vector2i(15, 5))
	few.step()
	few.portal().energy = SimPortal.ENERGY_MAX - 1
	for i in 400:
		few.step()
	_check(few.leaked == 1 and few.portal().energy == SimPortal.ENERGY_MAX - 1, "too little energy is of no use")
	few.portal().energy = 80
	few.portal().used_in = 1
	var d: Dictionary = str_to_var(var_to_str(SimSave.to_dict(few)))
	var again := SimSave.from_dict(d)
	_check(again.portal().energy == 80 and again.portal().used_in == 1 and not again.portal().open and again.road_length() == 20, "the Portal is saved")
	few.portal().energy = 100
	few.step()
	_check(few.portal().open and SimSave.from_dict(SimSave.to_dict(few)).portal().open, "an open one is saved open")
	# Belts bring the energy, through a wall beside the road.
	var line := _w(20, 11, [] as Array[Dictionary])
	line.tier = 6
	line.infinite_ammo = false
	_build(line, C.PORTAL, Vector2i(15, 5))
	for y in range(6, 10):
		_build(line, C.BELT, Vector2i(15, y), 3)
	line.queue_command({"type": "build", "kind": C.WALL_HOLE, "cell": Vector2i(15, 6), "dir": 3})
	line.step()
	for i in 200:
		var first: SimBelt = line.buildings[Vector2i(15, 9)]
		first.accept(E, Vector2i(15, 10))
		line.step()
	_check(line.portal().energy >= 3, "belts load it (%d)" % line.portal().energy)


## Two stones far apart: what goes in at one comes out at the other.
func _test_twinstones() -> void:
	var C := SimGrid.Cell
	var I := SimBuilding.Item
	var w := _w(30, 16, [] as Array[Dictionary])
	w.infinite_ammo = false
	w.tier = 4
	_check(not w.can_build(Vector2i(6, 3), C.TWINSTONE), "Twinstones need Town Hall tier 5")
	w.tier = 6
	# A belt runs into the first; the second stands between two towers.
	var at := Vector2i(6, 3)
	var to := Vector2i(24, 12)
	for x in range(2, 6):
		_build(w, C.BELT, Vector2i(x, 3), E)
	_build(w, C.TWINSTONE, at)
	w.step()
	var a: SimTwinstone = w.buildings[at]
	_check(a.twin == SimTwinstone.NOWHERE and w.lone_twinstone() == a and not a.accept(I.ARROW, Vector2i(5, 3)), "alone it takes nothing")
	_check(not w.grid.is_walkable(at), "it stands in the monsters' way, as a wall does")
	for y in [11, 13]:
		w.queue_command({"type": "build", "kind": C.TOWER, "cell": Vector2i(24, y), "tower": "arrow"})
	_build(w, C.TWINSTONE, to)
	w.step()
	var b: SimTwinstone = w.buildings[to]
	_check(a.twin == to and b.twin == at and w.lone_twinstone() == null, "the next one built is its twin")
	_check(w.events.any(func(e: Dictionary) -> bool: return e.type == "paired"), "and that can be seen")
	_check(w.gives_out(b) and not w.gives_out(a), "a belt ends at the first, so goods will come out at the second")
	for i in 600:
		(w.buildings[Vector2i(2, 3)] as SimBelt).accept(I.ARROW, Vector2i(1, 3))
		w.step()
	var fed := w.towers.map(func(t: SimTower) -> int: return t.ammo + t.credit)
	_check(fed.min() > 0, "both towers beside it get arrows (%s)" % [fed])
	_check(a.coming == I.NONE and a.going != I.BOULDER, "nothing comes back")

	# The best mine's 180 a minute go through, whichever of the stones is older.
	for old_first in [true, false]:
		var m := _w(30, 16, [] as Array[Dictionary])
		m.tier = 6
		for c: Vector2i in ([at, to] if old_first else [to, at]):
			_build(m, C.TWINSTONE, c)
		_build(m, C.STOREHOUSE, to + Vector2i(1, 0))
		m.step()
		var mine := SimMiner.new(m._new_id(), at + Vector2i(0, 1), 0)
		mine.item = I.STONE
		mine.level = 2
		m.buildings[mine.cell] = mine
		for i in 100:
			m.step()
		var before := m.stock(I.STONE)
		for i in 900:
			m.step()
		_check(m.stock(I.STONE) - before == mini(90, SimStorehouse.CAPACITY - before), "a mine's 180 a minute go through (%d in half a minute)" % (m.stock(I.STONE) - before))
		_check(m.gives_out(m.buildings[to]), "the mine beside the first shows which way")

	# A splitter shares out what comes, and goods go both ways at once.
	var s := _w(30, 16, [] as Array[Dictionary])
	s.tier = 6
	s.infinite_ammo = false
	_build(s, C.TWINSTONE, at)
	_build(s, C.TWINSTONE, to)
	_build(s, C.SPLITTER, to + Vector2i(1, 0))
	for d in [Vector2i(1, -1), Vector2i(1, 1), Vector2i(0, 1)]:
		s.queue_command({"type": "build", "kind": C.TOWER, "cell": to + d, "tower": "arrow"})
	_build(s, C.STOREHOUSE, at + Vector2i(0, -1))
	s.step()
	var near: SimTwinstone = s.buildings[at]
	var far: SimTwinstone = s.buildings[to]
	for i in 400:
		near.accept(I.ARROW, at + Vector2i(-1, 0))
		far.accept(I.WOOD, to + Vector2i(-1, 0))
		s.step()
	fed = s.towers.map(func(t: SimTower) -> int: return t.ammo + t.credit)
	_check(fed.min() > 0, "two towers at the splitter and one at the stone are fed (%s)" % [fed])
	_check(s.stock(I.WOOD) > 30, "wood goes the other way meanwhile (%d)" % s.stock(I.WOOD))
	_check(s.gives_out(near) and s.gives_out(far), "goods come out at both")
	_check(w.gives_out(b) and s.checksum() == SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(s)))).checksum(), "a pair is saved with what is under way")
	var d := SimSave.to_dict(s)
	var again := SimSave.from_dict(d)
	for i in 200:
		s.step()
		again.step()
	_check(s.checksum() == again.checksum(), "and goes on as if nothing had happened")

	# One to one: a third stone takes over, and the one left alone waits for the next.
	var third := Vector2i(12, 12)
	_build(w, C.TWINSTONE, third)
	w.step()
	var c3: SimTwinstone = w.buildings[third]
	_check(c3.twin == SimTwinstone.NOWHERE, "a third has nobody")
	b.coming = I.ARROW
	w.queue_command({"type": "pair", "cell": at, "with": third})
	w.step()
	_check(a.twin == third and c3.twin == at and b.twin == SimTwinstone.NOWHERE, "it can be paired with the first, and the second is alone")
	_check(b.coming == I.NONE and w.lone_twinstone() == b, "nothing is left between the old pair")
	w.queue_command({"type": "pair", "cell": at, "with": at})
	w.queue_command({"type": "pair", "cell": at, "with": Vector2i(24, 11)})
	w.step()
	_check(a.twin == third, "neither with itself nor with a tower")
	w.queue_command({"type": "remove", "cell": third})
	w.step()
	_check(a.twin == SimTwinstone.NOWHERE and not a.accept(I.ARROW, Vector2i(5, 3)), "when one is demolished the other is alone")
	_build(w, C.TWINSTONE, third)
	w.step()
	_check((w.buildings[third] as SimTwinstone).twin == to and a.twin == SimTwinstone.NOWHERE, "a new one takes the last built of those that wait")

	# Side by side they do not pass the same thing to and fro.
	var n := _w(30, 16, [] as Array[Dictionary])
	n.tier = 6
	_build(n, C.TWINSTONE, at)
	_build(n, C.TWINSTONE, at + Vector2i(1, 0))
	n.step()
	(n.buildings[at] as SimTwinstone).accept(I.WOOD, at + Vector2i(-1, 0))
	for i in 60:
		n.step()
	var next_to: SimTwinstone = n.buildings[at + Vector2i(1, 0)]
	_check(next_to.coming == I.WOOD and next_to.going == I.NONE, "a stone never hands back to its own twin")

	# Not finished: nothing goes through yet.
	var slow := _w(30, 16, [] as Array[Dictionary])
	slow.tier = 6
	slow.instant_build = false
	_build(slow, C.TWINSTONE, at)
	for i in 100:
		slow.step()
	_build(slow, C.TWINSTONE, to)
	slow.step()
	var ready: SimTwinstone = slow.buildings[at]
	_check(ready.twin == to and ready.accept(I.WOOD, at + Vector2i(-1, 0)), "one that is still being built is paired already")
	for i in 60:
		slow.step()
	_check(ready.going == I.WOOD and not ready.accept(I.WOOD, at + Vector2i(-1, 0)), "but goods wait until it stands")
	for i in 60:
		slow.step()
	_check((slow.buildings[to] as SimTwinstone).coming == I.WOOD, "then they come")

	# What the player gets to see: which way it goes, what and how much, where from and where to.
	var v := _w(30, 16, [] as Array[Dictionary])
	v.tier = 6
	v.infinite_ammo = false
	_build(v, C.TWINSTONE, at)
	_build(v, C.TWINSTONE, to)
	_build(v, C.SPLITTER, to + Vector2i(1, 0), E)
	v.queue_command({"type": "build", "kind": C.TOWER, "cell": to + Vector2i(1, 1), "tower": "arrow"})
	v.queue_command({"type": "build", "kind": C.TOWER, "cell": to + Vector2i(3, 0), "tower": "arrow"})
	_build(v, C.BELT, to + Vector2i(2, 0), E)
	_build(v, C.STOREHOUSE, to + Vector2i(0, -1), N)
	_build(v, C.FACTORY, at + Vector2i(-4, 0), E)  # two tiles long
	for x in [-2, -1]:
		_build(v, C.BELT, at + Vector2i(x, 0), E)
	v.step()
	var from: SimTwinstone = v.buildings[at]
	var into: SimTwinstone = v.buildings[to]
	_check(v.flow_from(from) == 1 and v.flow_from(into) == -1, "it goes from the stone at the belt's end to the other")
	_check(from.traffic(v.tick) == {"goods": [], "rate": 0.0}, "nothing has gone yet")
	var names := func(list: Array[SimBuilding]) -> Array: return list.map(func(x: SimBuilding) -> Vector2i: return x.cell - to if x.cell.x > 15 else x.cell - at)
	_check(names.call(from.ends(v, false)) == [Vector2i(-4, 0)], "it comes from the factory at the start of the belt")
	var reached: Array = names.call(into.ends(v, true))
	reached.sort()
	_check(reached == [Vector2i(0, -1), Vector2i(1, 1), Vector2i(3, 0)], "and reaches the storehouse and both towers, one of them along a belt (%s)" % [reached])
	for i in 600:
		if i % 60 == 0:
			(v.buildings[at + Vector2i(-2, 0)] as SimBelt).accept(I.ARROW, at + Vector2i(-3, 0))
		v.step()
	var seen := from.traffic(v.tick)
	_check(seen.goods == [I.ARROW] and absf(seen.rate - 30.0) < 1.5, "one arrow every other second is thirty a minute (%s)" % [seen])
	_check(into.traffic(v.tick).goods.is_empty(), "nothing the other way")
	for i in 300:
		v.step()
	_check(from.traffic(v.tick).rate < 24.0, "when it stops the figure sinks (%.1f)" % from.traffic(v.tick).rate)
	for i in 900:
		v.step()
	_check(from.traffic(v.tick) == {"goods": [], "rate": 0.0} and from.sent.size() < 40, "until nothing is left of it")

	# The Portal has no outlet either: a splitter feeds it from the side it "faces" too.
	var p := _w(20, 11, [] as Array[Dictionary])
	p.tier = 6
	_build(p, C.PORTAL, Vector2i(15, 5))
	_build(p, C.SPLITTER, Vector2i(16, 5))
	p.step()
	for i in 200:
		(p.buildings[Vector2i(16, 5)] as SimSplitter).accept(I.AETHER_ENERGY, Vector2i(17, 5))
		p.step()
	_check(p.portal().energy > 2, "a splitter feeds the Portal from the east (%d)" % p.portal().energy)


## In a game where nothing is free: whatever a price asks for can be put in store.
func _test_every_price_can_be_paid() -> void:
	var C := SimGrid.Cell
	var I := SimBuilding.Item
	var w := _w(24, 16, [] as Array[Dictionary])
	w.tier = 6
	_build(w, C.STOREHOUSE, Vector2i(2, 2))
	_build(w, C.STOREHOUSE, Vector2i(2, 4))
	w.step()
	w.free_towers = false
	var a: SimStorehouse = w.buildings[Vector2i(2, 2)]
	var b: SimStorehouse = w.buildings[Vector2i(2, 4)]
	var prices := {"Mk2 belt": w.cost_of(C.BELT, "t2"), "Mk3 belt": w.cost_of(C.BELT, "t3")}
	for name: String in C:
		prices[name] = w.cost_of(C[name])
	for type: String in SimTowerTypes.TYPES:
		prices[type + " tower"] = w.cost_of(C.TOWER, type)
		prices[type] = w.upgrade_cost(type)
	for name: String in prices:
		for item: int in prices[name]:
			_check(SimStorehouse.ACCEPTS.has(item), "a storehouse takes what a %s costs (item %d)" % [name, item])
	# A price may be spread over storehouses, some of which have none of it.
	a.stored = {I.WOOD: 5}
	b.stored = {I.AETHER: 60, I.AETHER_GLASS: 45}
	w._pay({I.AETHER: 50, I.AETHER_GLASS: 40, I.WOOD: 5})
	_check(w.stock(I.AETHER) == 10 and w.stock(I.AETHER_GLASS) == 5 and w.stock(I.WOOD) == 0, "all of it is paid")

	# The Portal costs more than a storehouse holds. Storehouses in a row pass on what they get.
	var price := w.cost_of(C.PORTAL)
	_check(price.values().max() > SimStorehouse.CAPACITY and not w.can_afford(C.PORTAL), "the Portal is dear")
	var y := 6
	for item: int in price:
		var row: int = ceili(price[item] / float(SimStorehouse.CAPACITY))
		for x in row:
			_build(w, C.STOREHOUSE, Vector2i(4 + x, y))
		w.step()
		var first: SimStorehouse = w.buildings[Vector2i(4, y)]
		for i in price[item] + 60:
			first.accept(item, Vector2i(3, y))
			w.step()
		_check(w.stock(item) >= price[item], "%d storehouses in a row hold %d of item %d" % [row, w.stock(item), item])
		y += 2
	var had := {}
	for item: int in price:
		had[item] = w.stock(item)
	var spot := w.flow.path_from(w.spawn_cell)[3]
	_check(w.can_afford(C.PORTAL) and w.can_build(spot, C.PORTAL), "then it can be built")
	_build(w, C.PORTAL, spot)
	w.step()
	for item: int in price:
		_check(w.portal() != null and w.stock(item) == had[item] - price[item], "and it is paid for (item %d)" % item)
	w.queue_command({"type": "remove", "cell": spot})
	w.step()
	for item: int in price:
		_check(w.portal() == null and w.stock(item) == had[item], "demolishing gives back what it cost (item %d)" % item)


## Starts the next wave, as the button does.
func _call_wave(w: SimWorld) -> void:
	w.queue_command({"type": "next_wave_now"})
	w.step()


## As if all of a wave with a single monster had been killed.
func _beat_wave(w: SimWorld) -> void:
	w.monsters.clear()
	w.step()


## Whoever calls a wave soon after the last one gets something for it, that is worth more and more.
func _test_early_start_pays() -> void:
	var one := TEST_WAVE.merged({"count": 1}, true)
	var many: Array[Dictionary] = []
	for i in 32:
		many.append(one)
	var w := _w(20, 11, many)
	w.auto_waves = false
	w.step()
	_check(w.early_offer().is_empty(), "the first wave brings nothing")
	_call_wave(w)
	_check(w.early_paid.is_empty(), "however soon it is called")
	_beat_wave(w)
	_check(w.early_offer().is_empty(), "without a Town Hall there is nothing to get")
	_build(w, SimGrid.Cell.STOREHOUSE, Vector2i(2, 2))
	_build(w, SimGrid.Cell.TOWN_HALL, Vector2i(5, 2))
	w.step()
	w.beaten_tick = w.tick
	var W := SimBuilding.Item.WOOD
	var before := w.stock(W)
	_check(w.early_offer().what == W and w.early_offer().count == SimWaves.early_prize(2)[1], "just after a wave the next one brings the most (%s)" % w.early_offer())
	_call_wave(w)
	_check(w.stock(W) == before + 20 and w.early_paid.count == 20 and w.events.any(func(e: Dictionary) -> bool: return e.type == "early"),
		"the wood is in store at once (%d)" % (w.stock(W) - before))
	_check((w.buildings[Vector2i(2, 2)] as SimStorehouse).stock(W) == 0 and w.reserve[W] == before + 20 and w.town_hall().stock(W) == 0,
		"the Town Hall keeps it, not the Storehouse, and it is free to spend")
	_beat_wave(w)
	for i in SimWaves.EARLY_FULL_TICKS - 1:
		w.step()
	_check(w.early_offer().count == SimWaves.early_prize(3)[1], "for ten seconds it is as much")
	var last: int = w.early_offer().count
	var rose := false
	while w.tick - w.beaten_tick < SimWaves.EARLY_GONE_TICKS:
		var now: int = w.early_offer().get("count", 0)
		_check(now > 0, "until it runs out there is something left") if now <= 0 else null
		rose = rose or now > last
		last = now
		w.step()
	_check(not rose and w.early_offer().is_empty(), "then it runs out")
	_call_wave(w)
	_check(w.early_paid.is_empty() and w.waves_started() == 3, "who waits may, and gets nothing")
	_beat_wave(w)
	w.step()
	_check(_again(w).early_offer() == w.early_offer() and not w.early_offer().is_empty(), "a saved game remembers how long it was")
	# Late in the game it is an item, and at last a life.
	var items := w.inventory.size()
	var lives := w.lives
	var got := {}
	while w.waves_started() < 30:
		_call_wave(w)
		got[w.early_paid.what] = true
		_beat_wave(w)
	_check(got.has(SimWaves.ITEM) and w.inventory.size() > items, "items come into the inventory (%d)" % w.inventory.size())
	_check(got.has(SimWaves.LIFE) and w.lives == lives + 1, "the thirtieth brings a life")
	for n in range(2, 80):
		_check(SimWaves.early_prize(n)[1] > 0, "wave %d brings something" % n) if SimWaves.early_prize(n)[1] <= 0 else null


## A tower that gets as much ammo as its panel says, and no more, never misses a shot and never warns,
## whether the rounds come one by one or by twos.
func _test_just_enough_ammo_is_enough() -> void:
	var still := {"name": "Post", "hp": 1000000000, "speed": 0, "count": 1, "interval": 30}
	for type: String in SimTowerTypes.TYPES:
		if SimTowerTypes.TYPES[type].ammo_item == SimBuilding.Item.NONE:
			continue
		for how in [[1, false], [2, false], [2, true]]:
			var bunch: int = how[0]
			var w := _w(20, 11, [still] as Array[Dictionary])
			w.infinite_ammo = false
			w.tier = 6
			w.queue_command({"type": "place_tower", "cell": Vector2i(6, 4)})
			w.step()
			var t: SimTower = w.building_at(Vector2i(6, 4))
			t.set_type(type)
			var needs := t.ammo_per_minute()
			if how[1]:  # it shoots much faster now, with the same ammo
				t.boons = {"speed": 40}
				t.boost = {"speed": 50}
				t.item = "haste"
				t.recompute()
				_check(t.cooldown_ticks * 3 <= int(SimTowerTypes.TYPES[type].cooldown) + 3 and t.ammo_per_minute() == needs,
					"%s: a faster tower needs no more ammo a minute" % type)
			for i in 90:
				w.step()
			_check(w.monsters.size() == 1, "there is something to shoot at")
			t.range_units = 40000
			t.min_range = 0
			var due := 0.0
			var missed := 0
			var before := 0
			for i in 135 * 30:  # it begins empty: the first 45 s are for its reserve
				due += t.ammo_per_minute() / 1800.0
				if due >= bunch:
					due -= bunch
					for n in bunch:
						t.accept(t.ammo_item, Vector2i(5, 4))
				w.step()
				if i == 45 * 30:
					before = t.attacks
				if i >= 45 * 30:
					missed += int(t.out_of_ammo())
			var cycle := t.cooldown_ticks + 1 + (t.burst_gap + 1) * (t.burst - 1)
			var should := 90 * 30 * t.burst / cycle
			_check(missed == 0 and absi(t.attacks - before - should) <= t.burst,
				"%s with just enough ammo, %d at a time%s: %d ticks without, %d shots of %d" % [type, bunch, ", faster" if how[1] else "", missed, t.attacks - before, should])
	# And for real: an Ammo Factory's 60 arrows a minute are just enough for four Arrow Towers in a line.
	var w := _factory_world()
	w.grid.set_resource(Vector2i(1, 5), SimGrid.Ore.WOOD)
	_build(w, SimGrid.Cell.HARVESTER, Vector2i(1, 5))
	_build(w, SimGrid.Cell.BELT, Vector2i(2, 5))
	_build(w, SimGrid.Cell.FACTORY, Vector2i(3, 5))
	for x in range(5, 13):
		_build(w, SimGrid.Cell.SPLITTER if x % 2 == 0 else SimGrid.Cell.BELT, Vector2i(x, 5))
	for x in [6, 8, 10, 12]:
		w.queue_command({"type": "place_tower", "cell": Vector2i(x, 4)})
	for i in 40 * 30:
		w.step()
	var missed := 0
	for i in 120 * 30:
		w.step()
		for t in w.towers:  # as if each of them fired whenever it can
			if t.cooldown > 0:
				continue
			if t.has_ammo():
				t.use_ammo()
				t.cooldown = t.cooldown_ticks
			else:
				missed += 1
	_check(w.towers.size() == 4 and missed == 0, "four towers live on one factory (%d towers, %d ticks without)" % [w.towers.size(), missed])


## Splitters halve and third. So whatever takes or makes goods has to do it at a rate that a mine's 120 a
## minute, or the 180 of a watered one, comes to in that way: 90, 60, 45, 40, 30, 20, 15 …
func _test_rates_can_be_split() -> void:
	var splits := func(rate: float) -> bool:
		for mine in [120.0, 180.0]:
			for halves in 6:
				for thirds in 4:
					if is_equal_approx(rate, mine / (1 << halves) / pow(3, thirds)):
						return true
		return false
	_check(splits.call(45.0) and splits.call(40.0) and not splits.call(16.0) and not splits.call(50.0), "45 can be made with splitters, 16 cannot")
	for type: String in SimTowerTypes.TYPES:
		if SimTowerTypes.TYPES[type].ammo_item != SimBuilding.Item.NONE:
			var rate := SimTower.new(1, Vector2i.ZERO, 0, type).ammo_per_minute()
			_check(splits.call(rate), "%s takes %.1f a minute" % [type, rate])
	for id: String in SimRecipes.ORDER + SimRecipes.ARMORY_ORDER + SimRecipes.SMELTER_ORDER:
		var r: Dictionary = SimRecipes.RECIPES[id]
		for n: int in r.inputs.values() + [r.out_count]:
			_check(splits.call(1800.0 * n / r.ticks), "%s: %.1f a minute" % [id, 1800.0 * n / r.ticks])


## After a wave one is told which towers lacked ammo, and for how long.
func _test_hungry_towers_are_told() -> void:
	var one := TEST_WAVE.merged({"count": 1, "hp": 1000000}, true)
	var w := _w(30, 11, [one, one, one] as Array[Dictionary])
	w.auto_waves = false
	w.infinite_ammo = false
	w.queue_command({"type": "place_tower", "cell": Vector2i(15, 4)})  # by the road, without ammo
	w.queue_command({"type": "place_tower", "cell": Vector2i(20, 4)})  # by the road, with ammo
	w.queue_command({"type": "place_tower", "cell": Vector2i(15, 10)})  # so far off that nothing comes near
	w.step()
	var dry: SimTower = w.building_at(Vector2i(15, 4))
	var fed: SimTower = w.building_at(Vector2i(20, 4))
	var far: SimTower = w.building_at(Vector2i(15, 10))
	far.range_units = 1000
	_check(w.hungry_towers().is_empty(), "before the first wave there is nothing to tell")
	_call_wave(w)
	var near := 0
	while w.leaked == 0 and w.tick < 2000:
		fed.ammo = SimTower.AMMO_MAX
		w.step()
		for m in w.monsters:
			near += int((m.pos - SimWorld.cell_center(dry.cell)).length() <= dry.range_units)
		_check(w.hungry_towers().is_empty(), "nothing is told while the wave is there") if not w.hungry_towers().is_empty() and w.wave_running() else null
	var told := w.hungry_towers()
	_check(told.size() == 1 and told[0] == dry, "the tower without ammo is told of, and no other (%d)" % told.size())
	_check(absi(dry.hungry - near) <= 2 * SimWorld.HUNGER_EVERY, "for as long as it had something to shoot at (%d ticks, was %d)" % [dry.hungry, near])
	var again := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(w))))
	_check(again.hungry_towers().size() == 1 and again.hungry_towers()[0].hungry == dry.hungry, "a saved game tells the same")
	_call_wave(w)
	_check(dry.hungry == 0 and w.hungry_towers().is_empty(), "with the next wave it begins again")
	dry.ammo = SimTower.AMMO_MAX
	w.leaked = 0
	while w.leaked == 0 and w.tick < 4000:
		dry.ammo = SimTower.AMMO_MAX
		fed.ammo = SimTower.AMMO_MAX
		w.step()
	_check(w.hungry_towers().is_empty(), "when all had ammo nothing is told")


## Those that split leave two smaller ones where they die, and these no more.
func _test_some_split() -> void:
	var wave := TEST_WAVE.merged({"count": 2, "hp": 1000, "interval": 200, "traits": ["split", "armored"]}, true)
	var w := _w(20, 11, [wave, wave] as Array[Dictionary])
	w.auto_waves = false
	_call_wave(w)
	while w.monsters[0].cell().x < 6:
		w.step()
	var old := w.monsters[0]
	old.hp = 0
	w.step()
	var young := w.monsters.filter(func(m: SimMonster) -> bool: return m.young)
	_check(young.size() == 2 and w.killed == 1 and not w.monsters.has(old), "two go on where one died (%d)" % young.size())
	for m: SimMonster in young:
		_check(m.max_hp == 350 and m.speed == 72 and m.wave == 0 and (m.pos - old.pos).length() < 700 and m.traits == ["armored"],
			"smaller and faster, and what else they were (%s, %d hp, speed %d)" % [m.traits, m.max_hp, m.speed])
	_check(w.events.any(func(e: Dictionary) -> bool: return e.type == "split" and e.into.size() == 2), "it can be seen and heard")
	var a := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(w))))
	_check(a.monsters.filter(func(m: SimMonster) -> bool: return m.young and m.traits == ["armored"]).size() == 2, "saved, the young are still young")
	for i in 100:
		w.step()
		a.step()
	_check(a.checksum() == w.checksum(), "and the game goes on just the same")
	for m: SimMonster in w.monsters:
		if m.young:
			m.hp = 0
	w.step()
	_check(w.monsters.all(func(m: SimMonster) -> bool: return not m.young) and w.killed == 3 and w.waves_cleared == 0, "the young do not split")
	while w.spawned < 2:
		w.step()
	w.monsters[0].hp = 0
	w.step()
	_check(w.monsters.size() == 2 and w.waves_cleared == 0, "the wave is not beaten before the young are")
	while w.waves_cleared == 0 and w.tick < 4000:
		w.step()
	_check(w.leaked == 2 and w.waves_cleared == 1 and w.killed == 4, "each that gets through is one that got through (%d)" % w.leaked)
	for wv in SimWaves.default_waves():
		if "split" in wv.get("traits", []):
			_check(wv.hp * SimTraits.SPLIT_HP / 100 > 120 * 2 and not wv.get("boss", false), "one stone kills neither the old nor the young (%s)" % wv.name)


func _boss_world(tricks: Array, more := {}) -> SimWorld:
	var w := _w(30, 11, [TEST_WAVE.merged({"count": 1, "hp": 100000, "speed": 20, "boss": true, "lives": 5, "traits": tricks}, true).merged(more, true)] as Array[Dictionary])
	w.auto_waves = false
	return w


func _again(w: SimWorld) -> SimWorld:
	return SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(w))))


func _count(w: SimWorld, type: String) -> int:
	return w.events.filter(func(e: Dictionary) -> bool: return e.type == type).size()


## A roar silences the towers near the boss for a while, and no others.
func _test_boss_roars() -> void:
	var w := _boss_world(["armored", "roar"])
	_build(w, SimGrid.Cell.TOWER, Vector2i(4, 4))
	_build(w, SimGrid.Cell.TOWER, Vector2i(16, 4))
	w.step()
	var near: SimTower = w.buildings[Vector2i(4, 4)]
	var far: SimTower = w.buildings[Vector2i(16, 4)]
	near.item = "haste"
	near.recompute()
	_call_wave(w)
	var breath := -1
	for i in SimTraits.ROAR_EVERY + 5:
		w.events.clear()
		w.step()
		if _count(w, "breath") == 1:
			breath = w.tick
		if _count(w, "roar") == 1:
			break
	_check(breath > 0 and w.tick - breath == SimTraits.ROAR_BREATH, "it draws breath before it roars (%d ticks)" % (w.tick - breath))
	_check(near.silent > 0 and far.silent == 0, "the tower near it falls silent, the one far off does not")
	var shots := near.attacks
	var a := _again(w)
	for i in SimTraits.ROAR_TICKS - 2:
		w.step()
		a.step()
	_check(near.attacks == shots and near.silent > 0, "it does not shoot until that is over")
	_check(a.checksum() == w.checksum(), "a saved game goes on just the same")
	for i in 30:
		w.step()
	_check(near.silent == 0 and near.attacks > shots, "then it shoots again")
	var horn := SimTower.new(901, Vector2i(5, 4), 0, "aura")  # what helps others falls silent too
	w.towers.append(horn)
	for i in 16:
		w.step()
	var helped := not near.boost.is_empty()
	horn.silent = 60
	for i in 16:
		w.step()
	_check(helped and near.boost.is_empty(), "a silent Aura Tower helps nobody (%s, %s)" % [helped, near.boost])
	w.towers.erase(horn)
	w.monsters[0].roar_in = 5
	w.monsters[0].stun_ticks = 20
	var early := 0
	for i in 15:
		w.step()
		early += _count(w, "roar")
	_check(early == 0, "stunned it does not roar")
	var roars := 0
	for i in 20:
		w.step()
		roars += _count(w, "roar")
	_check(roars == 1, "but as soon as it can")


## It calls its young by its wounds. They are weak, cost one life each and leave the Portal alone.
func _test_boss_calls_its_young() -> void:
	var w := _boss_world(["regen", "brood"], {"speed": 40})
	_call_wave(w)
	while w.monsters.is_empty() or w.monsters[0].cell().x < 6:
		w.step()
	var boss := w.monsters[0]
	_check(boss.boss and w.monsters.size() == 1, "at first it is alone")
	boss.hp = 79000
	w.step()
	var young := w.monsters.filter(func(m: SimMonster) -> bool: return m.young)
	_check(young.size() == SimTraits.BROOD_SIZE and boss.broods == 1, "wounded it calls them (%d)" % young.size())
	for m: SimMonster in young:
		_check(m.max_hp == 1000 * SimTraits.BROOD_HP and m.speed >= 40 * 2 and m.speed <= 40 * 3 and m.traits.is_empty() and not m.boss
			and (m.pos - boss.pos).length() < 1000, "small, fast and with no trait of their own (%s, %d hp, speed %d)" % [m.traits, m.max_hp, m.speed])
	boss.hp = 100000
	w.step()
	boss.hp = 79000
	for i in 5:
		w.step()
	_check(boss.broods == 1, "healed and wounded again it does not call more")
	var a := _again(w)
	_check(a.monsters.filter(func(m: SimMonster) -> bool: return m.young and m.traits.is_empty()).size() == SimTraits.BROOD_SIZE, "saved, they are still young")
	for i in 60:
		w.step()
		a.step()
	_check(a.checksum() == w.checksum(), "and the game goes on just the same")
	boss.hp = 1000
	for i in 6:
		w.step()
	_check(boss.broods == SimTraits.BROOD_TIMES and w.monsters.size() == 1 + SimTraits.BROOD_TIMES * SimTraits.BROOD_SIZE, "all of them, once (%d)" % w.monsters.size())
	boss.hp = 0
	w.step()
	_check(w.waves_cleared == 0 and not w.monsters.is_empty(), "the wave is not beaten before the young are")
	w.lives = 100
	var many := w.monsters.size()
	while w.waves_cleared == 0 and w.tick < 6000:
		w.step()
	_check(w.lives == 100 - many and w.leaked == many, "each that gets through costs one life (%d for %d)" % [100 - w.lives, many])

	var p := _boss_world(["brood"], {"speed": 40})
	p.grid.set_cell(Vector2i(12, 5), SimGrid.Cell.PORTAL)
	var portal := SimPortal.new(900, Vector2i(12, 5))
	portal.energy = SimPortal.ENERGY_MAX
	portal.open = true
	p.buildings[Vector2i(12, 5)] = portal
	p._recompute_flow()
	_call_wave(p)
	while p.monsters.is_empty() or p.monsters[0].cell().x < 6:
		p.step()
	p.monsters[0].hp = 70000
	while p.tick < 3000 and portal.open:
		p.step()
	var passed := p.monsters.filter(func(m: SimMonster) -> bool: return m.young and m.cell().x > 12 and not m.sent_back).size()
	_check(passed == SimTraits.BROOD_SIZE and p.monsters[0].boss and p.monsters[0].sent_back, "the Portal lets the young pass and takes the boss (%d passed)" % passed)


## A shell on which only the number of hits counts.
func _test_boss_is_warded() -> void:
	var w := _boss_world(["regen", "ward"])
	_build(w, SimGrid.Cell.TOWER, Vector2i(8, 9))
	_call_wave(w)
	while w.monsters.is_empty() or w.monsters[0].cell().x < 2:
		w.step()
	var tower: SimTower = w.towers[0]
	tower.silent = 100000
	var boss := w.monsters[0]
	w._damage(boss, 24000, tower.id)
	w.step()
	_check(boss.ward == 0 and boss.wards == 0, "it has none before a quarter is gone")
	w._damage(boss, 30000, tower.id)
	w.step()
	_check(boss.ward == SimTraits.WARD_HITS and boss.ward_full == boss.ward and boss.wards == 1, "then one closes round it (%d hits)" % boss.ward)
	var hp := boss.hp
	for i in SimTraits.WARD_HITS - 1:
		w._damage(boss, 90000 if i == 0 else 1, tower.id)
	_check(boss.ward == 1 and boss.hp == hp, "big or small, a hit is a hit, and does no harm")
	_check(_again(w).monsters[0].ward == 1, "a saved game knows how many are left")
	w._damage(boss, 1, tower.id)
	_check(boss.ward == 0 and _count(w, "ward_broken") == 1, "the last breaks it")
	w._damage(boss, 100, tower.id)
	_check(boss.hp == hp - 100, "and now it can be hurt")
	w.step()
	_check(boss.ward > 0 and boss.wards == 2, "one blow over two quarters: the second shell comes after the first")
	for i in 3:
		for k in SimTraits.WARD_HITS:
			w._damage(boss, 1, tower.id)
		boss.hp = 20000
		w.step()
	_check(boss.wards == SimTraits.WARD_TIMES and boss.ward == 0, "it has %d in all" % SimTraits.WARD_TIMES)


## Every boss has a trick, and those that come back have more.
func _test_bosses_learn() -> void:
	var tricks := func(n: int) -> Array: return SimWaves.endless_wave(n - 1).traits.filter(func(t: String) -> bool: return t in SimTraits.TRICKS)
	_check([10, 20, 30, 40, 50, 60, 70, 90].map(tricks) == [["roar"], ["brood"], ["ward"], ["roar", "brood"], ["brood", "ward"],
		["roar", "brood", "ward"], ["roar", "brood", "ward"], ["roar", "brood", "ward"]], "the tricks of the bosses (%s)" % [[10, 20, 30, 40, 50, 60, 70, 90].map(tricks)])
	for i in 70:
		var wv := SimWaves.endless_wave(i)
		if not wv.get("boss", false):
			_check(not wv.get("traits", []).any(func(t: String) -> bool: return t in SimTraits.TRICKS), "only bosses have tricks (%s)" % wv.name)
		elif i >= 39:
			_check(SimWaves.whole(wv) > SimWaves.whole(SimWaves.endless_wave(i - 10)), "a boss is more than the last one was (%s)" % wv.name)
	_check(SimWaves.default_waves()[19].traits == ["armored", "regen", "brood"], "and learning changes nothing for the first ones")


## Healers heal those around them, but not each other, nor what burns.
func _test_some_heal() -> void:
	var wave := TEST_WAVE.merged({"count": 8, "hp": 1000, "speed": 0, "interval": 1, "traits": ["mend", "regen"]}, true)
	var w := _w(20, 11, [wave] as Array[Dictionary])
	w.auto_waves = false
	_call_wave(w)
	for i in 10:
		w.step()
	var healers := w.monsters.filter(func(m: SimMonster) -> bool: return m.healer)
	_check(healers.size() == SimWaves.healers(wave) and healers.size() == 2, "some of them heal (%d)" % healers.size())
	_check(healers.all(func(m: SimMonster) -> bool: return m.max_hp == 10 * SimTraits.HEALER_HP and "mend" in m.traits)
		and w.monsters.all(func(m: SimMonster) -> bool: return m.healer or not "mend" in m.traits), "and only they have the trait")
	for m in w.monsters:
		m.traits = []
		m.hp = 500
	var burning := w.monsters[0]
	var away := w.monsters[1]
	away.pos += Vector2i(SimTraits.MEND_RANGE + 1000, 0)
	var near := w.monsters[3]
	for i in SimTraits.MEND_EVERY:
		burning.burn_ticks = 10
		w._mend()
		w.tick += 1
	_check(near.hp == 500 + 10 * SimTraits.MEND_PCT, "a pulse heals once, however many healers are there (%d)" % near.hp)
	_check(burning.hp == 500 and away.hp == 500, "not what burns, nor what is far off")
	_check(healers.all(func(m: SimMonster) -> bool: return m.hp == 500), "nor each other")
	for m: SimMonster in healers:
		m.stun_ticks = 1000
	for i in SimTraits.MEND_EVERY:
		w._mend()
		w.tick += 1
	_check(near.hp == 500 + 10 * SimTraits.MEND_PCT, "a stunned one heals nobody")
	# What a Burn tower strikes burns, also in a wave without Regen; another tower's hit does not do that.
	var fire := SimTower.new(9001, Vector2i(3, 1), 0, "tremor")
	var bow := SimTower.new(9002, Vector2i(4, 1), 0, "arrow")
	w.towers.append_array([fire, bow])
	burning.burn_ticks = 0
	w._damage(burning, 1, bow.id)
	_check(burning.burn_ticks == 0, "a plain arrow does not burn")
	w._damage(burning, 1, fire.id)
	_check(burning.burn_ticks > 0, "a Burn tower stops the healing of any monster")
	w.towers.erase(fire)
	w.towers.erase(bow)
	# A tower can be told to shoot them first.
	w.queue_command({"type": "place_tower", "cell": Vector2i(1, 4)})
	w.step()
	var t: SimTower = w.building_at(Vector2i(1, 4))
	w.queue_command({"type": "set_aim", "cell": t.cell, "aim": "healers"})
	w.step()
	var first := w._targets_in_range(SimWorld.cell_center(t.cell), t.range_units, 1, t.aim)
	_check(t.aim == "healers" and first.size() == 1 and first[0].healer, "a tower can aim at the healers")
	var again := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(w))))
	_check(again.checksum() == w.checksum() and again.monsters.filter(func(m: SimMonster) -> bool: return m.healer).size() == 2
		and (again.building_at(t.cell) as SimTower).aim == "healers", "a saved game keeps them")
	for wv in SimWaves.default_waves():
		if "mend" in wv.get("traits", []):
			_check(SimWaves.healers(wv) >= 2 and SimWaves.healers(wv) * 2 < wv.count, "a few heal many (%s: %d of %d)" % [wv.name, SimWaves.healers(wv), wv.count])


## A small bare world with a second gate on its northern edge, right before wave n.
func _two_gates(n: int, w := 30, h := 21) -> SimWorld:
	var world := _w(w, h, SimWaves.default_waves())
	world.auto_waves = false
	world.endless = true
	world.lives = 1000
	world.gates.append(Vector2i(8, 0))
	world._recompute_flow()
	world.skip_to_wave(n)
	return world


func _test_second_gate() -> void:
	var gate := Vector2i(8, 0)
	var w := _two_gates(1)
	_check(w.gates_known() == 1 and w.second_gate() == 0.0 and w.road(1)[0] == gate and not w.on_road(Vector2i(8, 3)), "at first it sleeps")
	_check(not w.can_build(gate) and w.can_build(Vector2i(8, 3)), "but nothing can stand on it")
	# Its road goes straight down, and then along the first one.
	var first := w.road(0)
	var second := w.road(1)
	_check(second.slice(0, 11).all(func(c: Vector2i) -> bool: return c.x == 8) and second[-1] == w.exit_cell
		and second.slice(second.find(Vector2i(8, 10))) == first.slice(first.find(Vector2i(8, 10))), "its road comes straight down and goes on along the first")
	# It can't be walled in.
	for c in [Vector2i(7, 0), Vector2i(7, 1), Vector2i(8, 2)]:
		w.queue_command({"type": "place_fence", "cell": c})
	w.step()
	_check(not w.can_build(Vector2i(9, 1)) or not w.can_build(Vector2i(9, 0)) or w.flow.reachable(gate), "there is always a way out of it")
	for c in [Vector2i(9, 1), Vector2i(9, 0)]:
		w.queue_command({"type": "place_fence", "cell": c})
		w.step()
	_check(w.flow.reachable(gate), "whatever is built round it")

	var steps: Array[float] = []
	for n in range(17, 23):
		steps.append(_two_gates(n).second_gate())
	_check(steps[0] == 0.0 and steps[1] > 0.0 and steps[4] < 1.0 and steps[5] == 1.0, "it opens little by little (%s)" % [steps])
	for i in range(1, steps.size()):
		_check(steps[i] >= steps[i - 1], "and does not close again")

	var came := func(n: int) -> Array:  # how many of wave n come out of each gate
		var x := _two_gates(n)
		_call_wave(x)
		var out := [0, 0]
		var seen := {}
		while x.wave_running() and x.tick < 60000:
			for m in x.monsters:
				if not seen.has(m.id):
					seen[m.id] = true
					out[m.gate] += 1
					_check(m.from_cell == x.gates[m.gate], "a monster comes out of its own gate") if m.from_cell != x.gates[m.gate] else null
			if x.spawned == x.waves[n - 1].count:
				break
			x.step()
		return out
	_check(came.call(20) == [1, 0] and came.call(19)[1] == 0, "to wave 20 all come the old way")
	var scouts: Array = came.call(21)
	_check(scouts[1] > 0 and scouts[1] * 2 < SimWorld.START_LIVES, "in wave 21 a few take the new one (%s)" % [scouts])
	var both: Array = came.call(23)
	_check(absi(both[0] - both[1]) <= 1, "then every other (%s)" % [both])
	_check(came.call(30) == [1, 0], "a boss comes the old way")

	# A wall is weighed against both roads, and both can be asked for.
	var known := _two_gates(18)
	_check(known.gates_known() == 2 and known.on_road(Vector2i(8, 3)) and not known.on_road(gate), "when it begins to open its road counts")
	var roads := known.roads_if([Vector2i(8, 3)] as Array[Vector2i], true)
	_check(roads.size() == 2 and roads[0] == known.road(0) and roads[1] != known.road(1) and roads[1][-1] == known.exit_cell, "a wall there moves the second road and not the first")
	known.queue_command({"type": "place_fence", "cell": Vector2i(8, 3)})
	known.step()
	_check(known.road(1) == roads[1] and known.road(0) == roads[0], "as foreseen")

	# The Portal sends a monster back to the gate it came from, and so does water.
	var back := _two_gates(23)
	_call_wave(back)
	while not back.monsters.any(func(m: SimMonster) -> bool: return m.gate == 1 and m.cell().y > 6):
		back.step()
	var m: SimMonster = back.monsters.filter(func(m: SimMonster) -> bool: return m.gate == 1)[0]
	var strayed := false
	m.wash = 3000
	for i in 60:
		back._wash_back(m)
		strayed = strayed or m.cell().x != 8
	_check(not strayed and m.cell().y < 7, "water carries it back the way it came")
	var portal := SimPortal.new(back._new_id(), m.target)
	portal.open = true
	back.buildings[m.target] = portal
	_check(back._send_back(m) and m.cell() == gate, "the Portal puts it back where it came in (%s)" % [m.cell()])
	back.buildings.erase(portal.cell)
	var copy := SimSave.from_dict(str_to_var(var_to_str(SimSave.to_dict(back))))
	_check(copy.gates == back.gates and copy.checksum() == back.checksum(), "a saved game has both gates")
	for i in 400:
		back.step()
		copy.step()
	_check(copy.checksum() == back.checksum(), "and goes on just the same")


## Every real map has one, with room round it, and the land is as it was before there was any.
func _test_second_gate_on_every_map() -> void:
	var xs := {}
	for s: int in [1337, 1, 22, 333, 4444, 55555]:
		var w := SimWorld.new(38, 56, SimWaves.default_waves(), s)
		_check(w.gates.size() == 2 and w.gates[1].y == 0 and w.flow.reachable(w.gates[1]), "map %d has a second gate" % s)
		if w.gates.size() < 2:
			continue
		var gate := w.gates[1]
		xs[gate.x] = true
		var rough := 0
		for y in SimTerrain.GATE_ROOM:
			for x in range(-SimTerrain.GATE_ROOM, SimTerrain.GATE_ROOM + 1):
				if x * x + y * y <= SimTerrain.GATE_ROOM * SimTerrain.GATE_ROOM:
					rough += int(w.grid.is_terrain(gate + Vector2i(x, y)))
		_check(rough == 0 and w.grid.get_resource(gate) == SimGrid.Ore.NONE, "with no rock or water round it")
		_check(w.road(1)[-1] == w.exit_cell and w.road_length(1) >= 35, "and a road of its own (%d)" % w.road_length(1))
	_check(xs.size() >= 3, "not in the same place on all of them (%s)" % [xs.keys()])


## An update runs in the app that a player once downloaded, with the project settings of that one: the
## shaders may ask for no global that 0.4.0 does not have (docs/DESIGN.md, "Versions").
func _test_old_apps_know_the_shaders() -> void:
	const KNOWN := ["dark", "wet", "lamps", "lamp_map", "map_size"]
	var pattern := RegEx.create_from_string("global\\s+uniform\\s+\\w+\\s+(\\w+)")
	var asked := {}
	for dir: String in ["res://view/shaders/", "res://game/ui/shaders/"]:
		for file in DirAccess.get_files_at(dir):
			if file.get_extension() in ["gdshader", "gdshaderinc"]:
				for found in pattern.search_all(FileAccess.get_file_as_string(dir + file)):
					asked[found.get_string(1)] = true
	_check(asked.size() == KNOWN.size() and KNOWN.all(func(name: String) -> bool: return asked.has(name)),
		"the shaders ask for the globals that every app has (%s)" % [asked.keys()])
