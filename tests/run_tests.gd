extends SceneTree
## Kör: godot --headless --path . --script res://tests/run_tests.gd

var _failures := 0


func _init() -> void:
	_test_tick_advances()
	_test_commands_apply_on_next_tick()
	_test_out_of_bounds_ignored()
	_test_determinism()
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
