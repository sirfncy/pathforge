class_name DevScenes
extends RefCounted
## Developer aids: ready-made bases and fights, to look at and to measure:
## `godot --path . -- --maze` (more flags: _dev_aids in main.gd).

const ALL := ["demo-maze", "monster-gallery", "tower-lineup", "battle", "maze"]
## Along the path of the staged battle, so that every look shows up.
const TOWER_SHOWCASE := ["sniper", "deadeye", "bombard", "ranger", "frost", "tremor", "tempest", "thunder",
	"arrow", "splash", "trebuchet", "volley", "rockfall"]


static func build(scene: String, world: SimWorld, main: Node) -> void:
	match scene:
		"demo-maze": _demo(world)
		"monster-gallery": _gallery(world)
		"tower-lineup": _lineup(world, main)
		"battle": _battle(world)
		"maze": _maze(world)


## Test maze with two ready-made production chains (node -> mine -> belt -> factory -> belt -> tower).
static func _demo(world: SimWorld) -> void:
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
	world.tier = SimTownHall.MAX_TIER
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


## Every tower type in three rows on open ground, seen close up from the front.
static func _lineup(world: SimWorld, main: Node) -> void:
	rules(world, 1)
	var types: Array = ["arrow", "volley", "ranger", "splash", "trebuchet", "rockfall", "sniper",
		"deadeye", "bombard", "slow", "frost", "tremor", "storm", "tempest", "thunder"]
	const PER_ROW := 5
	const GAP := 3
	for y in range(2, world.grid.height - 3 * GAP):
		for x0 in range(1, world.grid.width - PER_ROW * GAP):
			var ok := true
			for i in PER_ROW * GAP * 3 * GAP:  # nothing may stand between them
				ok = ok and world.grid.get_cell(Vector2i(x0 + i % (PER_ROW * GAP), y + i / (PER_ROW * GAP))) == SimGrid.Cell.EMPTY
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
				main.add_child(label)
			world.step()
			var cam := Camera3D.new()
			cam.fov = 40
			main.add_child(cam)
			var mid := Vector3(x0 + (PER_ROW - 1) * GAP / 2.0 + 0.5, 0.8, y + GAP + 0.5)
			cam.position = mid + Vector3(0, 15.0, 11.0)  # steep, so the rows do not hide each other
			cam.look_at(mid, Vector3.UP)
			main.get_tree().create_timer(0.3).timeout.connect(func():  # after the camera rig took over
				cam.make_current()
				main._hud.visible = false)
			return


## A battle on the real map, with towers on good spots along the path and monsters
## from many waves on it.
static func _battle(world: SimWorld) -> void:
	rules(world, 25)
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
	world.wave_gap_ticks = 300


## Everything free, built at once and in full view, with tougher monsters so that the path
## stays crowded.
static func rules(world: SimWorld, hp_factor: int) -> void:
	world.instant_build = true
	world.infinite_ammo = true
	world.free_towers = true
	world.tier = SimTownHall.MAX_TIER  # every tower look may be shown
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


## A finished maze on the standard map (seed 1337), the way a good player builds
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
	Vector2i(9, 20): "arrow", Vector2i(9, 23): "volley", Vector2i(9, 26): "ranger", Vector2i(12, 24): "water",
	Vector2i(12, 27): "arrow", Vector2i(12, 30): "splash", Vector2i(15, 21): "tempest", Vector2i(20, 24): "thunder",
	Vector2i(20, 27): "bombard", Vector2i(20, 30): "deadeye", Vector2i(23, 20): "storm", Vector2i(23, 23): "arrow",
	Vector2i(23, 26): "volley", Vector2i(6, 24): "arrow", Vector2i(6, 28): "trebuchet", Vector2i(6, 32): "splash",
	Vector2i(8, 32): "arrow", Vector2i(11, 32): "arrow", Vector2i(14, 32): "volley", Vector2i(17, 32): "slow",
	Vector2i(8, 18): "arrow", Vector2i(13, 18): "sniper", Vector2i(18, 18): "frost", Vector2i(22, 32): "splash",
}
## Twinstones, each before its twin: at a splitter or a factory outside, and in a wall beside the tower it feeds.
const MAZE_STONES: Array[Vector2i] = [Vector2i(14, 34), Vector2i(23, 24), Vector2i(6, 35), Vector2i(12, 29)]


static func _maze(world: SimWorld) -> void:
	rules(world, 9)
	world.quest = SimWorld.QUESTS.find("town_hall")  # so that it may be built
	for c in MAZE_TOWERS:
		world.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": MAZE_TOWERS[c]})
	for run in MAZE_WALLS:
		var step: Vector2i = (run[1] - run[0]).sign()
		var c: Vector2i = run[0]
		while true:
			if not MAZE_TOWERS.has(c) and not c in MAZE_STONES:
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
		# Stone -> boulders, which a Twinstone sends into the maze.
		[C.MINER, 6, 40, 3], [C.BELT, 6, 39, 3], [C.BELT, 6, 38, 3], [C.FACTORY, 6, 37, 3],
		# Wood and stone to a storehouse, and the base round it.
		[C.HARVESTER, 13, 36, 0], [C.BELT, 14, 36, 0], [C.BELT, 15, 36, 0], [C.BELT, 16, 36, 1], [C.BELT, 16, 37, 1],
		[C.STOREHOUSE, 16, 38, 1], [C.MINER, 7, 41, 0], [C.BELT, 8, 41, 0], [C.BELT, 9, 41, 0], [C.BELT, 10, 41, 0],
		[C.BELT, 11, 41, 0], [C.BELT, 12, 41, 0], [C.BELT, 13, 41, 0], [C.BELT, 14, 41, 0], [C.BELT, 15, 41, 0],
		[C.BELT, 16, 41, 3], [C.BELT, 16, 40, 3], [C.BELT, 16, 39, 3],
		[C.TOWN_HALL, 20, 37, 0], [C.ACADEMY, 10, 37, 0], [C.ARMORY, 20, 41, 0], [C.SMELTER, 11, 43, 0],
		# Water from the pond to the Water Cannon, and a Portal where the road leaves the maze.
		[C.PUMP, 14, 24, 3], [C.PIPE, 13, 24, 0], [C.PORTAL, 24, 30, 0],
	]:
		world.queue_command({"type": "build", "kind": b[0], "cell": Vector2i(b[1], b[2]), "dir": b[3]})
	for c in MAZE_STONES:
		world.queue_command({"type": "build", "kind": C.TWINSTONE, "cell": c})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(10, 35), "recipe": "arrows"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(6, 37), "recipe": "boulders"})
	world.queue_command({"type": "set_recipe", "cell": Vector2i(20, 41), "recipe": "fire_arrows"})
	world.step()
	world.instant_build = false
	for i in 30 * 55:  # monsters all the way through the maze
		if i % 130 == 0 and world.wave_starts.size() < 9:
			world.wave_starts.append(world.tick)
		world.step()


## All ten monster types standing still in a row, for reviewing their looks.
static func _gallery(world: SimWorld) -> void:
	world.prep_ticks = 1 << 30  # no waves
	for i in world.waves.size():
		var m := SimMonster.new(100000 + i, Vector2i(14 + i * 2 - (i / 5) * 10, 13 + (i / 5) * 4), 0, 100)
		m.wave = i
		m.hp = 60  # shows the HP bar
		world.monsters.append(m)
