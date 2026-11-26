extends SceneTree
## Kör: godot --headless --path . --script res://tests/run_tests.gd

var _failures := 0


func _init() -> void:
	_test_tick_advances()
	_test_commands_apply_on_next_tick()
	_test_out_of_bounds_ignored()
	_test_determinism()
	_test_open_field_path()
	_test_fence_lengthens_path()
	_test_cannot_fully_block()
	_test_cannot_fence_spawn_exit_or_monster()
	_test_monsters_leak()
	_test_monsters_follow_maze()
	_test_diagonal_cost()
	_test_no_corner_cutting()
	_test_cannot_fence_diagonal_corner()
	_test_isqrt()
	_test_tower_blocks_path()
	_test_tower_kills_monster()
	_test_tower_targets_closest_to_exit()
	_test_projectile_fizzles_without_target()
	_test_remove_tower()
	_test_determinism_with_towers()
	if _failures == 0:
		print("ALLA TESTER OK")
	else:
		print("%d TEST(ER) MISSLYCKADES" % _failures)
	quit(1 if _failures > 0 else 0)


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures += 1
		print("FEL: ", msg)


func _test_tick_advances() -> void:
	var w := SimWorld.new()
	for i in 10:
		w.step()
	_check(w.tick == 10, "tick ska vara 10 efter 10 steg")


func _test_commands_apply_on_next_tick() -> void:
	var w := SimWorld.new()
	var c := Vector2i(3, 4)
	w.queue_command({"type": "place_fence", "cell": c})
	_check(w.grid.get_cell(c) == SimGrid.Cell.EMPTY, "kommando ska inte verkställas före step()")
	w.step()
	_check(w.grid.get_cell(c) == SimGrid.Cell.FENCE, "staket ska finnas efter step()")
	w.queue_command({"type": "remove", "cell": c})
	w.step()
	_check(w.grid.get_cell(c) == SimGrid.Cell.EMPTY, "staket ska vara borta efter remove")


func _test_out_of_bounds_ignored() -> void:
	var w := SimWorld.new(5, 5)
	w.queue_command({"type": "place_fence", "cell": Vector2i(10, 10)})
	w.step()
	_check(w.tick == 1, "kommando utanför banan ska ignoreras utan krasch")


func _test_determinism() -> void:
	var a := SimWorld.new()
	var b := SimWorld.new()
	for w in [a, b]:
		for i in 100:
			if i % 7 == 0:
				w.queue_command({"type": "place_fence", "cell": Vector2i(i % 40, i % 30)})
			w.step()
	_check(a.checksum() == b.checksum(), "samma kommandon ska ge samma tillstånd")


func _test_open_field_path() -> void:
	var w := SimWorld.new(40, 30)
	var path := w.flow.path_from(w.spawn_cell)
	_check(path.size() == 40, "rak väg över tom bana ska vara 40 rutor, var %d" % path.size())
	_check(path[-1] == w.exit_cell, "vägen ska sluta vid utgången")


func _test_fence_lengthens_path() -> void:
	var w := SimWorld.new(40, 30)
	var before := w.flow.distance(w.spawn_cell)
	for y in range(5, 25):
		w.queue_command({"type": "place_fence", "cell": Vector2i(20, y)})
	w.step()
	var after := w.flow.distance(w.spawn_cell)
	_check(after > before, "en vägg ska förlänga vägen (%d -> %d)" % [before, after])


func _test_cannot_fully_block() -> void:
	var w := SimWorld.new(10, 10)
	for y in 9:
		w.queue_command({"type": "place_fence", "cell": Vector2i(5, y)})
	w.step()
	_check(w.grid.get_cell(Vector2i(5, 8)) == SimGrid.Cell.FENCE, "nästan hel vägg ska gå att bygga")
	_check(not w.can_build(Vector2i(5, 9)), "sista luckan ska inte gå att stänga")
	w.queue_command({"type": "place_fence", "cell": Vector2i(5, 9)})
	w.step()
	_check(w.grid.get_cell(Vector2i(5, 9)) == SimGrid.Cell.EMPTY, "kommandot ska ignoreras")
	_check(w.flow.reachable(w.spawn_cell), "vägen ska finnas kvar")


func _test_cannot_fence_spawn_exit_or_monster() -> void:
	var w := SimWorld.new(10, 10)
	_check(not w.can_build(w.spawn_cell), "inte på ingången")
	_check(not w.can_build(w.exit_cell), "inte på utgången")
	w.step()  # första monstret spawnar
	var m: SimMonster = w.monsters[0]
	_check(not w.can_build(m.target), "inte där ett monster är på väg")


func _test_monsters_leak() -> void:
	var w := SimWorld.new(40, 30)
	for i in 2000:
		w.step()
	_check(w.spawned == SimWorld.DEBUG_SPAWN_COUNT, "alla testmonster ska ha spawnat")
	_check(w.monsters.size() == SimWorld.DEBUG_SPAWN_COUNT - SimWorld.LEAK_LIMIT, "resten ska stå kvar när spelet är förlorat")
	_check(w.leaked == SimWorld.LEAK_LIMIT, "läckage ska stanna vid gränsen")
	_check(w.game_over, "spelet ska vara förlorat")


func _test_monsters_follow_maze() -> void:
	# Ett monster ska aldrig stå på ett staket, även när vi bygger medan de går.
	var w := SimWorld.new(20, 12)
	var ok := true
	for i in 1200:
		if i % 40 == 5:
			w.queue_command({"type": "place_fence", "cell": Vector2i(4 + (i / 40) % 12, (i * 7) % 12)})
		w.step()
		for m in w.monsters:
			if not w.grid.is_walkable(m.cell()):
				ok = false
	_check(ok, "monster ska aldrig hamna på ett staket")


func _test_diagonal_cost() -> void:
	var g := SimGrid.new(5, 5)
	var f := SimFlowField.new()
	f.compute(g, Vector2i(4, 4))
	_check(f.distance(Vector2i(0, 0)) == 56, "4 diagonala steg = 56, var %d" % f.distance(Vector2i(0, 0)))
	_check(f.path_from(Vector2i(0, 0)).size() == 5, "diagonal väg ska vara 5 rutor")


func _test_no_corner_cutting() -> void:
	var g := SimGrid.new(3, 3)
	g.set_cell(Vector2i(1, 2), SimGrid.Cell.FENCE)
	var f := SimFlowField.new()
	f.compute(g, Vector2i(2, 2))
	_check(f.distance(Vector2i(1, 1)) == 20, "ett staket i hörnet ska tvinga två raka steg")
	g.set_cell(Vector2i(2, 1), SimGrid.Cell.FENCE)
	f.compute(g, Vector2i(2, 2))
	_check(not f.reachable(Vector2i(1, 1)), "två staket snett ska inte gå att smita mellan")


func _test_cannot_fence_diagonal_corner() -> void:
	var w := SimWorld.new(10, 10)
	var m := SimMonster.new(99, Vector2i(2, 2), 10)
	m.target = Vector2i(3, 3)
	w.monsters.append(m)
	_check(not w.can_build(Vector2i(3, 2)), "inte på hörnrutan medan ett monster går diagonalt")
	_check(not w.can_build(Vector2i(2, 3)), "inte på den andra hörnrutan heller")


func _test_isqrt() -> void:
	var ok := true
	for n in [0, 1, 2, 3, 4, 15, 16, 17, 999999, 1000000, 2000000, 12250000]:
		var r := SimWorld.isqrt(n)
		if not (r * r <= n and (r + 1) * (r + 1) > n):
			ok = false
	_check(ok, "isqrt ska vara exakt")


func _test_tower_blocks_path() -> void:
	var w := SimWorld.new(10, 10)
	var before := w.flow.distance(w.spawn_cell)
	w.queue_command({"type": "place_tower", "cell": Vector2i(4, 5)})
	w.step()
	_check(w.towers.size() == 1, "tornet ska finnas")
	_check(w.flow.distance(w.spawn_cell) > before, "tornet ska blockera vägen")
	for y in 10:
		if y != 5:
			w.queue_command({"type": "place_tower", "cell": Vector2i(6, y)})
	w.step()
	_check(w.towers.size() == 9 or w.towers.size() == 10, "nästan hel tornvägg ska gå att bygga")
	_check(w.flow.reachable(w.spawn_cell), "torn ska inte kunna stänga vägen")


func _test_tower_kills_monster() -> void:
	var w := SimWorld.new(40, 30)
	# Tre torn längs vägen. 100 HP / 25 skada = 4 träffar per monster.
	for x in [6, 14, 22, 30]:
		w.queue_command({"type": "place_tower", "cell": Vector2i(x, 14)})
	for i in 2000:
		w.step()
	_check(w.killed > 0, "tornen ska döda monster, dödade %d" % w.killed)
	_check(w.killed + w.leaked == SimWorld.DEBUG_SPAWN_COUNT, "varje monster ska antingen dö eller läcka (%d+%d)" % [w.killed, w.leaked])


func _test_tower_targets_closest_to_exit() -> void:
	var w := SimWorld.new(20, 11)
	w.queue_command({"type": "place_tower", "cell": Vector2i(8, 4)})
	w.step()
	var far := SimMonster.new(500, Vector2i(6, 5), 0)
	var near := SimMonster.new(501, Vector2i(9, 5), 0)
	w.monsters = [far, near]
	w.towers[0].cooldown = 0
	w._fire_towers()
	_check(w.projectiles.size() == 1, "ett skott ska avfyras")
	_check(w.projectiles[0].target_id == 501, "tornet ska sikta på monstret närmast utgången")


func _test_projectile_fizzles_without_target() -> void:
	var w := SimWorld.new(20, 11)
	w.projectiles.append(SimProjectile.new(900, Vector2i(500, 500), 12345, 10, 100))
	w._move_projectiles()
	_check(w.projectiles.is_empty(), "skott utan mål ska försvinna")


func _test_remove_tower() -> void:
	var w := SimWorld.new(10, 10)
	w.queue_command({"type": "place_tower", "cell": Vector2i(3, 3)})
	w.step()
	w.queue_command({"type": "remove", "cell": Vector2i(3, 3)})
	w.step()
	_check(w.towers.is_empty(), "tornet ska tas bort")
	_check(w.grid.get_cell(Vector2i(3, 3)) == SimGrid.Cell.EMPTY, "rutan ska vara tom")


func _test_determinism_with_towers() -> void:
	var a := SimWorld.new()
	var b := SimWorld.new()
	for w in [a, b]:
		for i in 900:
			if i % 23 == 0:
				w.queue_command({"type": "place_tower", "cell": Vector2i(3 + (i * 3) % 34, (i * 5) % 30)})
			w.step()
	_check(a.killed > 0 or a.leaked > 0, "något ska ha hänt")
	_check(a.checksum() == b.checksum(), "samma kommandon med torn ska ge samma tillstånd")
