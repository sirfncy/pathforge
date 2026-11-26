extends SceneTree
## Balansbot: spelar alla tio vågor i simuleringen utan grafik och skriver ut hur det går.
## Kör: godot --headless --path . --script res://tests/balance.gd
##
## Förenkling: boten bygger inga band. I stället räknas varje gruva som att den levererar
## sina råvaror (SimMiner-takten) till en gemensam kassa, och kassan betalar torn och ammo
## enligt de riktiga recepten. Strid, vägar, vågor, kostnader och takter är simuleringens egna.

const STRATEGIES := [
	# namn, labyrint (staketväggar), gruvor vid start, nya gruvor per våg, max gruvor, metallgruvor från våg
	{"name": "Stark", "maze": true, "miners0": 4, "miners_per_wave": 3, "max_miners": 28, "metal_from": 3},
	{"name": "Medel", "maze": true, "miners0": 3, "miners_per_wave": 2, "max_miners": 12, "metal_from": 5},
	{"name": "Svag", "maze": false, "miners0": 2, "miners_per_wave": 1, "max_miners": 6, "metal_from": 99},
]


## Ammo som får plats på bandet framför ett torn (ungefär ett kort band).
const BELT_QUEUE := 5


## Lägg ammo i magasinet först, resten i bandkön.
func _deliver(t: SimTower, amount: int, belt_queue: Dictionary) -> void:
	var into_mag := mini(amount, SimTower.AMMO_MAX - t.ammo)
	t.ammo += into_mag
	belt_queue[t.id] = mini(BELT_QUEUE, belt_queue.get(t.id, 0) + amount - into_mag)


func _init() -> void:
	for s in STRATEGIES:
		_run(s)
	quit()


func _run(s: Dictionary) -> void:
	var w := SimWorld.new(40, 30)
	w.free_towers = true  # boten betalar själv ur sin kassa
	if s.maze:
		_build_maze(w)
	w.step()
	var path_len := w.flow.distance(w.spawn_cell) / 10.0
	var candidates := _tower_spots(w)
	var minerals := 0.0
	var metal := 0.0
	var spent_towers := 0
	var leaked_by_wave := {}
	var last_leaked := 0
	var towers_at_wave := {}
	var belt_queue := {}  # torn-id -> ammo som köar på bandet framför tornet
	var starved := {}   # våg -> max antal torn utan ammo
	var starved_c := {} # våg -> max antal kanontorn utan granater
	var ammo_per_mineral: int = SimRecipes.RECIPES.ammo.out_count
	var shells_per_set: int = SimRecipes.RECIPES.shell.out_count
	var mine_rate := 1.0 / SimMiner.INTERVAL   # råvaror per tick och gruva
	while w.result == SimWorld.Result.PLAYING and w.tick < 60 * 60 * SimWorld.TICK_RATE:
		var wave := w.waves_started()
		var miners: int = mini(s.max_miners, s.miners0 + s.miners_per_wave * wave)
		var metal_miners := 0
		if wave >= s.metal_from:
			metal_miners = mini(6 if s.max_miners > 20 else 4, wave - s.metal_from + 1)
			miners = maxi(miners - metal_miners, 1)
		minerals += miners * mine_rate
		metal += metal_miners * mine_rate
		# Bandkön framför varje torn fyller på magasinet i takt med att tornet skjuter.
		for t in w.towers:
			var q: int = belt_queue.get(t.id, 0)
			var take := mini(q, SimTower.AMMO_MAX - t.ammo)
			t.ammo += take
			belt_queue[t.id] = q - take
		# Fyll på ammo (magasin + bandkö) från kassan.
		for t in w.towers:
			var need: int = SimTower.AMMO_MAX - t.ammo + BELT_QUEUE - belt_queue.get(t.id, 0)
			if need <= 0:
				continue
			if t.type == "cannon":
				var sets := mini(ceili(need / float(shells_per_set)), mini(int(minerals), int(metal)))
				_deliver(t, sets * shells_per_set, belt_queue)
				minerals -= sets
				metal -= sets
			else:
				var mins := mini(ceili(need / float(ammo_per_mineral)), int(minerals))
				_deliver(t, mins * ammo_per_mineral, belt_queue)
				minerals -= mins
		# Köp torn när kassan räcker (behåll en buffert till ammo).
		var low_ammo := 0
		for t in w.towers:
			if t.ammo < 4:
				low_ammo += 1
		# En vettig spelare köper inte fler torn än gruvorna kan förse med ammo.
		if not candidates.is_empty() and low_ammo == 0:
			var cannons := 0
			for t in w.towers:
				if t.type == "cannon":
					cannons += 1
			# Varje metallgruva räcker till ungefär två kanontorn.
			var want_cannon: bool = metal >= SimTowerTypes.TYPES.cannon.cost.get(SimBuilding.Item.METAL, 0) \
				and cannons < metal_miners * 2 and w.towers.size() % 3 == 2
			var type := "cannon" if want_cannon else "gun"
			var cost: Dictionary = SimTowerTypes.TYPES[type].cost
			var need_min: int = cost.get(SimBuilding.Item.MINERAL, 0) + 6
			var need_met: int = cost.get(SimBuilding.Item.METAL, 0)
			if minerals >= need_min and metal >= need_met:
				var c: Vector2i = candidates.pop_front()
				if w.can_build(c, SimGrid.Cell.TOWER):
					w.queue_command({"type": "build", "kind": SimGrid.Cell.TOWER, "cell": c, "tower": type})
					minerals -= cost.get(SimBuilding.Item.MINERAL, 0)
					metal -= need_met
					spent_towers += 1
		var wave_of := {}
		for m in w.monsters:
			wave_of[m.id] = m.wave + 1
		w.step()
		for e in w.events:
			if e.type == "leak":
				var mw: int = wave_of.get(e.id, wave)
				leaked_by_wave[mw] = leaked_by_wave.get(mw, 0) + 1
		towers_at_wave[wave] = w.towers.size()
		if w.tick % (5 * SimWorld.TICK_RATE) == 0 and not w.towers.is_empty():
			var empty := 0
			var empty_c := 0
			for t in w.towers:
				if t.ammo == 0:
					empty += 1
					if t.type == "cannon":
						empty_c += 1
			starved[wave] = maxi(starved.get(wave, 0), empty)
			starved_c[wave] = maxi(starved_c.get(wave, 0), empty_c)
	var parts := []
	for i in range(1, w.waves.size() + 1):
		parts.append("v%d:%d(%dt,%d/%dtom)" % [i, leaked_by_wave.get(i, 0), towers_at_wave.get(i, 0), starved.get(i, 0), starved_c.get(i, 0)])
	var res := "VINST" if w.result == SimWorld.Result.WON else ("FÖRLUST i våg %d" % w.waves_started())
	print("%-6s väg %.0f  %s  liv kvar %d  dödade %d  |  läckor per våg (torn): %s" % [
		s.name, path_len, res, w.lives, w.killed, " ".join(parts)])


## Ormlabyrint: lodräta staketväggar var fjärde kolumn med omväxlande lucka uppe/nere.
## Noder och staket som skulle stänga vägen hoppas över, precis som för en spelare.
func _build_maze(w: SimWorld) -> void:
	var gap_top := true
	for x in range(3, w.grid.width - 2, 4):
		for y in w.grid.height:
			var in_gap := (y <= 1) if gap_top else (y >= w.grid.height - 2)
			var c := Vector2i(x, y)
			if not in_gap and w.can_build(c, SimGrid.Cell.FENCE):
				w.grid.set_cell(c, SimGrid.Cell.FENCE)  # direkt, så att can_build ser hela väggen
		gap_top = not gap_top
	w.grid.set_cell(w.spawn_cell, SimGrid.Cell.EMPTY)
	w.queue_command({"type": "remove", "cell": Vector2i(-1, -1)})
	w._recompute_flow()


## Tornplatser: lediga rutor intill vägen, sorterade efter hur mycket väg de täcker.
func _tower_spots(w: SimWorld) -> Array:
	var path := w.flow.path_from(w.spawn_cell)
	var on_path := {}
	for c in path:
		on_path[c] = true
	var scored := []
	var r: float = SimTowerTypes.TYPES.gun.range / float(SimWorld.UNIT)
	for y in w.grid.height:
		for x in w.grid.width:
			var c := Vector2i(x, y)
			if on_path.has(c) or w.grid.get_cell(c) != SimGrid.Cell.EMPTY or w.grid.get_resource(c) != SimGrid.Ore.NONE:
				continue
			var cover := 0
			for p in path:
				if Vector2(p - c).length() <= r:
					cover += 1
			if cover > 0:
				scored.append([cover, c])
	scored.sort_custom(func(a, b): return a[0] > b[0])
	var out := []
	for s in scored:
		out.append(s[1])
	return out
