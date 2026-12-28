class_name SimSave
extends RefCounted
## Saving and loading the whole simulation. A saved world continues exactly as if it
## had never been interrupted: every field that affects the game is stored, and buildings
## are restored in their original order (the update order is part of determinism).
##
## The format is a Dictionary written with Godot's var_to_str, which keeps Vector2i and
## packed arrays intact. FORMAT_VERSION is bumped whenever the layout changes.

const FORMAT_VERSION := 25  # 25: bosses with tricks, research that goes on; 24: Twinstones and their quest; 23: a second gate, healers and those that split, towers that went hungry; 22: more quests; 21: the Portal opens and closes; 20: more mineral nodes, the Water Cannon and the Portal; 19: which version of the game wrote it; 18: two-tile ammo factory, wall holes, resource eater, ammo pick; 2: wood/stone/storehouses, tower kills, upgrades; 3: tower levels; 4: splitters; 5: town hall and tier; 6: construction, harvesters; 7: armory, academy, special ammo; 8: miner levels; 9: mineral reserve; 10: bridges; 11: academy store; 12: storehouse output; 13: town hall store; 14: quests; 15: factory (timber frames), tier 3; 16: wave starts, tower items, aether, water; 17: item inventory
const OLDEST_FORMAT := 18     ## what the older ones lack is given when they are read
## The quests and their order until format 21.
const QUESTS_21: Array[String] = ["miner_harvester", "towers", "wave3", "town_hall", "tier2", "mineral_miner", "slow_tower", "tier3",
	"item_factory", "equip_item", "sniper", "tier4", "aether_miner", "pump", "water_cannon", "tier5", "storm_tower", "portal"]
const DEFAULT_PATH := "user://savegame.save"  ## the old single save (still listed)
const SAVE_DIR := "user://saves/"            ## every save is its own file here
## The game saves by itself too: "auto_<which game>_<when>.save". Of the game that is played the last few are
## kept, of each other game the last one, and of the player's own saves the newest.
const AUTO := "auto_"
const TIME := len("2026-12-27T12-00-00.save")
const KEEP_AUTO := 3
const KEEP_OTHER_GAMES := 7
const KEEP_OWN := 30


static func to_dict(w: SimWorld) -> Dictionary:
	var buildings := []
	for b in w.buildings.values():
		var e := {"id": b.id, "cell": b.cell, "dir": b.dir, "construction": b.construction, "construction_total": b.construction_total}
		if b is SimTower:
			e.merge({"kind": "tower", "type": b.type, "cooldown": b.cooldown, "ammo": b.ammo, "kills": b.kills, "special": b.special_ammo, "credit": b.credit, "special_credit": b.special_credit,
				"aether": b.aether_ammo, "aether_credit": b.aether_credit, "item": b.item, "attacks": b.attacks, "spell_cd": b.spell_cd, "aura_focus": b.aura_focus, "aim_choice": b.aim_choice, "ammo_pick": b.ammo_pick, "hungry": b.hungry, "fought": b.fought, "silent": b.silent})
		elif b is SimBelt:
			e.merge({"kind": "belt", "item": b.item, "progress": b.progress, "tier": b.tier, "walled": b.walled})
		elif b is SimMiner:
			e.merge({"kind": "harvester" if b is SimHarvester else "miner", "item": b.item, "buffer": b.buffer, "timer": b.timer, "next_side": b.next_side, "level": b.level})
		elif b is SimAcademy:
			e.merge({"kind": "academy", "stored": b.stored.duplicate(), "target": b.target, "target_cost": b.target_cost.duplicate()})
		elif b is SimTownHall:
			e.merge({"kind": "town_hall", "stored": b.stored.duplicate()})
		elif b is SimSplitter:
			e.merge({"kind": "splitter", "item": b.item, "from_side": b.from_side, "next_out": b.next_out, "progress": b.progress, "waited": b.waited, "closed": b.closed, "pace": b.pace})
		elif b is SimStorehouse:
			e.merge({"kind": "storehouse", "stored": b.stored.duplicate(), "next_item": b.next_item})
		elif b is SimFactory:
			if b is SimWorkshop:
				e["held"] = b.held
			e.merge({"kind": "workshop" if b is SimWorkshop else "armory" if b is SimArmory else "smelter" if b is SimSmelter else "factory", "recipe": b.recipe, "inputs": b.inputs.duplicate(),
				"output": b.output, "progress": b.progress})
		elif b is SimPump or b is SimPipe:
			e["kind"] = "pump" if b is SimPump else "pipe"
		elif b is SimEater:
			e.merge({"kind": "eater", "points": b.points})
		elif b is SimPortal:
			e.merge({"kind": "portal", "energy": b.energy, "open": b.open, "used_in": b.used_in})
		elif b is SimTwinstone:
			e.merge({"kind": "twinstone", "twin": b.twin, "going": b.going, "sunk": b.sunk, "from_side": b.from_side, "coming": b.coming, "risen": b.risen,
				"next_side": b.next_side, "fed": b.fed})
		buildings.append(e)
	var bridges := []
	for br in w.bridges.values():
		bridges.append({"id": br.id, "cell": br.cell, "dir": br.dir, "tier": br.tier, "item": br.item, "progress": br.progress,
			"construction": br.construction, "construction_total": br.construction_total})
	var monsters := []
	for m in w.monsters:
		monsters.append({"id": m.id, "from": m.from_cell, "target": m.target, "progress": m.progress,
			"speed": m.speed, "wave": m.wave, "hp": m.hp, "max_hp": m.max_hp, "pos": m.pos, "prev": m.prev_pos,
			"slow_ticks": m.slow_ticks, "slow_pct": m.slow_pct, "burn_ticks": m.burn_ticks, "stun_ticks": m.stun_ticks,
			"wash": m.wash, "washed_at": m.washed_at, "sent_back": m.sent_back, "gate": m.gate, "healer": m.healer, "young": m.young, "mended": m.mended,
			"boss": m.boss, "roar_in": m.roar_in, "broods": m.broods, "wards": m.wards, "ward": m.ward, "ward_full": m.ward_full})
	var projectiles := []
	for p in w.projectiles:
		projectiles.append({"id": p.id, "target": p.target_id, "damage": p.damage, "speed": p.speed,
			"splash": p.splash, "source": p.source_id, "spread": p.spread, "pos": p.pos, "prev": p.prev_pos,
			"magic": p.magic, "crit": p.crit, "electric": p.electric, "stun": p.stun, "bounces": p.bounces})
	return {
		"version": FORMAT_VERSION,
		"width": w.grid.width, "height": w.grid.height,
		"cells": w.grid._cells, "resources": w.grid._resources,
		"spawn": w.spawn_cell, "gates": w.gates.duplicate(), "exit": w.exit_cell,
		"tick": w.tick, "next_id": w._next_id,
		"waves": w.waves, "endless": w.endless, "prep_ticks": w.prep_ticks, "wave_gap_ticks": w.wave_gap_ticks,
		"wave_starts": w.wave_starts.duplicate(), "auto_waves": w.auto_waves, "waves_cleared": w.waves_cleared, "beaten_tick": w.beaten_tick,
		"ground_items": w.ground_items.duplicate(), "inventory": w.inventory.duplicate(), "card_offer": w.card_offer.duplicate(), "cards_given": w.cards_given, "waves_begin_tick": w.waves_begin_tick,
		"fences_built": w.fences_built, "belts_built": w.belts_built,
		"tier": w.tier, "difficulty": w.difficulty, "map_seed": w.map_seed, "fog": w.fog, "revealed": Array(w.revealed), "quests": w.quests, "quest": w.quest, "research": w.research.duplicate(), "reserve": w.reserve.duplicate(), "lives": w.lives, "result": w.result, "spawned": w.spawned, "leaked": w.leaked, "killed": w.killed,
		"infinite_ammo": w.infinite_ammo, "instant_build": w.instant_build, "free_towers": w.free_towers,
		"buildings": buildings, "bridges": bridges, "monsters": monsters, "projectiles": projectiles,
		"spells": w.spells.duplicate(true),
	}


static func from_dict(d: Dictionary) -> SimWorld:
	var waves: Array[Dictionary] = []
	var base := SimWaves.default_waves()
	for wave in d.waves:
		# Saves from before monster traits: the waves get the traits they have now.
		var def: Dictionary = base[waves.size() % base.size()]
		if not wave.has("traits") and def.has("traits") and str(wave.name).begins_with(def.name):
			wave.traits = def.traits
		waves.append(wave)
	var w := SimWorld.new(d.width, d.height, waves)
	w.grid._cells = d.cells
	w.grid._resources = d.resources
	w.gates.assign(d.get("gates", [d.spawn]))
	w.exit_cell = d.exit
	w.tick = d.tick
	w._next_id = d.next_id
	w.prep_ticks = d.prep_ticks
	w.wave_gap_ticks = d.wave_gap_ticks
	w.wave_starts.assign(d.wave_starts)
	w.auto_waves = d.auto_waves
	w.waves_cleared = d.waves_cleared
	w.beaten_tick = d.get("beaten_tick", -1)
	w.endless = d.get("endless", false)
	w.ground_items = d.ground_items.duplicate()
	w.inventory.assign(d.inventory)
	w.card_offer.assign(d.get("card_offer", []))
	w.cards_given = d.get("cards_given", w.waves_cleared / SimWorld.CARD_EVERY)
	w.waves_begin_tick = d.waves_begin_tick
	w.fences_built = d.fences_built
	w.belts_built = d.belts_built
	w.tier = d.tier
	w.difficulty = d.get("difficulty", 0)
	w.map_seed = d.get("map_seed", 0)
	w.fog = d.get("fog", false)
	w.revealed = PackedByteArray(d.get("revealed", []))
	if w.fog and w.revealed.size() != w.grid.width * w.grid.height:
		w.fog = false  # an old save without fog data
	w.quests = d.quests
	w.quest = d.quest
	if d.version < 20 and w.quest > QUESTS_21.find("pump"):
		w.quest += 1  # there was no quest for the Water Cannon
	if d.version < 22:
		w.quest = SimWorld.QUESTS.find(QUESTS_21[w.quest]) if w.quest < QUESTS_21.size() else SimWorld.QUEST_COUNT
	elif d.version < 24 and w.quest >= SimWorld.QUESTS.find("twinstones"):
		w.quest += 1  # nor one for the Twinstones
	w.research = d.research.duplicate()
	w.reserve = d.reserve.duplicate()
	for e in d.bridges:
		var br := SimBelt.new(e.id, e.cell, e.dir)
		br.elevated = true
		br.tier = e.get("tier", 1)
		br.item = e.item
		br.progress = e.progress
		br.construction = e.construction
		br.construction_total = e.construction_total
		w.bridges[e.cell] = br
	w.lives = d.lives
	w.result = d.result
	w.spawned = d.spawned
	w.leaked = d.leaked
	w.killed = d.killed
	w.infinite_ammo = d.infinite_ammo
	w.instant_build = d.instant_build
	w.free_towers = d.free_towers
	w.buildings = {}
	w.towers = []
	for e in d.buildings:
		var b: SimBuilding
		match e.kind:
			"tower":
				var t := SimTower.new(e.id, e.cell, e.dir, e.type)
				t.cooldown = e.cooldown
				t.ammo = e.ammo
				t.credit = e.get("credit", 0)
				t.kills = e.kills
				t.special_credit = e.get("special_credit", 0)
				t.special_ammo = e.special
				t.aether_ammo = e.aether
				t.aether_credit = e.aether_credit
				t.item = e.item
				t.attacks = e.attacks
				t.spell_cd = e.get("spell_cd", 0)
				t.aura_focus = e.get("aura_focus", "damage")
				t.aim_choice = e.get("aim_choice", "")
				t.ammo_pick = e.get("ammo_pick", 0)
				t.hungry = e.get("hungry", 0)
				t.fought = e.get("fought", 0)
				t.silent = e.get("silent", 0)
				t.research = w.research
				t.recompute()
				w.towers.append(t)
				b = t
			"belt":
				var belt := SimBelt.new(e.id, e.cell, e.dir)
				belt.item = e.item
				belt.progress = e.progress
				belt.tier = e.get("tier", 1)
				belt.walled = e.get("walled", false)
				b = belt
			"miner", "harvester":
				var m: SimMiner = SimHarvester.new(e.id, e.cell, e.dir) if e.kind == "harvester" else SimMiner.new(e.id, e.cell, e.dir)
				m.item = e.item
				m.buffer = e.buffer
				m.timer = e.timer
				m.next_side = e.get("next_side", 0)
				m.level = e.level
				b = m
			"town_hall":
				var th := SimTownHall.new(e.id, e.cell, e.dir)
				th.stored = e.stored.duplicate()
				th.wants = SimTownHall.TIER_COSTS.get(w.tier + 1, {})
				b = th
			"splitter":
				var sp := SimSplitter.new(e.id, e.cell, e.dir)
				sp.item = e.item
				sp.next_out = e.next_out
				sp.from_side = e.from_side
				sp.progress = e.progress
				sp.waited = e.waited
				sp.closed = e.get("closed", 0)
				sp.pace = e.get("pace", SimBelt.SPEED)
				b = sp
			"storehouse":
				var sh := SimStorehouse.new(e.id, e.cell, e.dir)
				sh.stored = e.stored.duplicate()
				sh.next_item = e.get("next_item", 0)
				b = sh
			"academy":
				var ac := SimAcademy.new(e.id, e.cell, e.dir)
				ac.stored = e.stored.duplicate()
				ac.target = e.get("target", "")
				ac.target_cost = e.get("target_cost", {}).duplicate()
				b = ac
			"factory", "armory", "workshop", "smelter":
				var f: SimFactory = SimWorkshop.new(e.id, e.cell, e.dir) if e.kind == "workshop" \
					else SimArmory.new(e.id, e.cell, e.dir) if e.kind == "armory" \
					else SimSmelter.new(e.id, e.cell, e.dir) if e.kind == "smelter" else SimFactory.new(e.id, e.cell, e.dir)
				f.recipe = e.recipe
				f.inputs = e.inputs.duplicate()
				f.output = e.output
				f.progress = e.progress
				if f is SimWorkshop:
					f.held = e.held
				b = f
			"pump":
				b = SimPump.new(e.id, e.cell, e.dir)
			"pipe":
				b = SimPipe.new(e.id, e.cell, e.dir)
			"eater":
				var ea := SimEater.new(e.id, e.cell, e.dir)
				ea.points = e.get("points", 0)
				b = ea
			"portal":
				var po := SimPortal.new(e.id, e.cell, e.dir)
				po.energy = e.energy
				po.open = e.get("open", false)
				po.used_in = e.get("used_in", 0)
				b = po
			"twinstone":
				var ts := SimTwinstone.new(e.id, e.cell, e.dir)
				for field: String in ["twin", "going", "sunk", "from_side", "coming", "risen", "next_side", "fed"]:
					ts.set(field, e[field])
				b = ts
		b.construction = e.construction
		b.construction_total = e.construction_total
		w.buildings[e.cell] = b
	w.monsters = []
	for e in d.monsters:
		var m := SimMonster.new(e.id, e.from, e.speed, e.max_hp)
		m.target = e.target
		m.progress = e.progress
		m.wave = e.wave
		m.hp = e.hp
		m.pos = e.pos
		m.prev_pos = e.prev
		m.slow_ticks = e.slow_ticks
		m.slow_pct = e.slow_pct
		m.burn_ticks = e.get("burn_ticks", 0)
		m.stun_ticks = e.get("stun_ticks", 0)
		m.wash = e.get("wash", 0)
		m.washed_at = e.get("washed_at", 0)
		m.sent_back = e.get("sent_back", false)
		m.gate = e.get("gate", 0)
		m.healer = e.get("healer", false)
		m.young = e.get("young", false)
		m.mended = e.get("mended", m.mended)
		m.boss = e.get("boss", m.wave < waves.size() and waves[m.wave].get("boss", false))
		for field: String in ["roar_in", "broods", "wards", "ward", "ward_full"]:
			m.set(field, e.get(field, m.get(field)))
		m.traits = SimWaves.traits_of(waves[m.wave], m.healer, m.young) if m.wave < waves.size() else []
		w.monsters.append(m)
	w.projectiles = []
	for e in d.projectiles:
		var p := SimProjectile.new(e.id, e.pos, e.target, e.damage, e.speed)
		p.splash = e.splash
		p.source_id = e.source
		p.spread = e.get("spread", 0)
		p.prev_pos = e.prev
		p.magic = e.magic
		p.crit = e.crit
		p.electric = e.electric
		p.stun = e.get("stun", false)
		p.bounces = e.bounces
		w.projectiles.append(p)
	w.spells.assign(d.get("spells", []))
	w.rebuild_footprints()
	if d.version < 20:
		w.add_minerals()
	w._recompute_flow()
	return w


## Writes the world (plus optional view data such as the camera) to a file. `game` is the version of
## the game it was made in: a save goes on in that one (Versions). `run` names a game that saves by itself.
static func save_file(w: SimWorld, extra := {}, path := "", game := "", run := "") -> bool:
	if path == "":  # a new file each time, named after the moment
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SAVE_DIR))
		path = SAVE_DIR + "%s%s.save" % ["save_" if run == "" else AUTO + run + "_", Time.get_datetime_string_from_system().replace(":", "-")]
	# Written beside it first: if the computer stops halfway there is no broken save.
	var f := FileAccess.open(path + ".part", FileAccess.WRITE)
	if f == null:
		return false
	var d := to_dict(w)
	d["extra"] = extra
	d["game"] = game
	d["saved_at"] = Time.get_datetime_string_from_system()
	d["summary"] = {"wave": w.waves_started(), "tier": w.tier, "seed": w.map_seed}
	var whole := f.store_string(var_to_str(d))
	f.close()
	if whole and FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return whole and DirAccess.rename_absolute(path + ".part", path) == OK


## Removes the saves that are too old to keep. `run` is the game that is played now.
static func tidy(run: String) -> void:
	for file in outdated(DirAccess.get_files_at(SAVE_DIR), run):
		DirAccess.remove_absolute(SAVE_DIR + file)


## Which of these files may go. Told by their names alone, which end with the time.
static func outdated(files: PackedStringArray, run: String) -> Array[String]:
	var saves := Array(files).filter(func(f: String) -> bool:
		return f.ends_with(".save") and (f.begins_with(AUTO) or f.begins_with("save_")))
	saves.sort_custom(func(a: String, b: String) -> bool: return a.right(TIME) > b.right(TIME))
	var out: Array[String] = []
	var own := 0
	var games := {}
	for f: String in saves:
		var keep := false
		if f.begins_with(AUTO):
			var which := f.trim_prefix(AUTO).left(-TIME - 1)
			games[which] = games.get(which, 0) + 1
			if which == run:
				keep = games[which] <= KEEP_AUTO
			else:
				keep = games[which] == 1 and games.size() - int(games.has(run)) <= KEEP_OTHER_GAMES
		else:
			own += 1
			keep = own <= KEEP_OWN
		if not keep:
			out.append(f)
	return out


## Reads a save; returns {} if there is none or it can't be read.
static func read_file(path := DEFAULT_PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var d = str_to_var(f.get_as_text())
	return d if d is Dictionary and _readable(d) else {}


## Which game a save belongs to. Those from before 0.8.6 do not say: then the map tells.
static func run_of(d: Dictionary) -> String:
	return str(d.get("extra", {}).get("run", "map%d-%d" % [d.get("map_seed", 0), d.get("difficulty", 0)]))


static func _readable(d: Dictionary) -> bool:
	return d.get("version", 0) >= OLDEST_FORMAT and d.get("version", 0) <= FORMAT_VERSION


## Every save file, newest first: {path, version (of the format), ok (this code can read it),
## game (the version it was made in, "" if unknown), saved_at, wave, tier, auto (the game saved it by itself),
## run (which game it is)}.
static func list_saves() -> Array:
	var paths: Array = []
	var dir := DirAccess.open(SAVE_DIR)
	if dir != null:
		for fn in dir.get_files():
			if fn.ends_with(".save"):
				paths.append(SAVE_DIR + fn)
	if FileAccess.file_exists(DEFAULT_PATH):
		paths.append(DEFAULT_PATH)
	var out: Array = []
	for p in paths:
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var d = str_to_var(f.get_as_text())
		if not (d is Dictionary):
			continue
		var sm: Dictionary = d.get("summary", {})
		out.append({"path": p, "version": int(d.get("version", 0)), "ok": _readable(d), "game": str(d.get("game", "")),
			"saved_at": str(d.get("saved_at", "")), "wave": int(sm.get("wave", d.get("waves_cleared", 0))), "tier": int(sm.get("tier", d.get("tier", 1))),
			"auto": p.get_file().begins_with(AUTO), "run": run_of(d)})
	out.sort_custom(func(a, b): return a.saved_at > b.saved_at)
	return out
