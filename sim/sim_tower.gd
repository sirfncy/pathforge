class_name SimTower
extends SimBuilding
## A tower of a given type (see SimTowerTypes). Accepts its own kind of ammo from belts
## on all sides and fires one projectile per ammo at the monster closest to the exit.
## Without ammo it does not fire. It can be upgraded (keeping its ammo and kills) and it
## levels up from kills: every level adds LEVEL_DAMAGE_PCT % damage.

## Towers are no stores: they keep only the few rounds that even out how ammo comes, by twos from a factory
## or by turns from a splitter. With fewer, one that gets just what it uses would still miss shots.
const AMMO_MAX := 4
## Each ammo item is worth CHARGE units; an attack costs shot_cost units. In SimTowerTypes an item is worth 12, so
## an arrow tower (3) gets 4 shots from an arrow, and a splash tower's boulder (15) costs 1.25. Here everything is
## PARTS times finer: a tower that shoots faster pays less for each shot, and needs as much a minute as before.
const PARTS := 100
const CHARGE := 12 * PARTS
const LEVEL_DAMAGE_PCT := 20  ## extra damage per level above 1 ...
const LEVEL_SPEED_EVERY := 5  ## ... and at every fifth level it shoots faster too ...
const LEVEL_SPEED_PCT := 10   ## ... by this much
## Which monster it shoots: the one furthest along the road, the one with the most hit points left or
## with the fewest, the one closest to the tower, or healers before all others.
const AIMS: Array[String] = ["first", "strongest", "weakest", "nearest", "healers"]
const LEVEL_KILLS := 5   ## kills for level L: LEVEL_KILLS·L·(L−1) → 10, 30, 60, 100, …

var type: String = "arrow"
var ammo_item: int
var range_units: int
var damage: int
var cooldown_ticks: int
var projectile_speed: int
var splash: int          ## radius of area damage, 0 = target only
var volley: int = 1      ## projectiles per attack (the attack costs shot_cost once)
var shot_cost: int = CHARGE  ## ammo units per attack (see CHARGE)
var credit: int = 0      ## ammo units left over from items already taken from the magazine
var cooldown: int = 0    ## ticks left until the next shot
var ammo: int = 0
var kills: int = 0
var special_ammo: int = 0  ## fire arrows / heavy boulders: fired first, hit harder
var boons: Dictionary = {}    ## what the academy's research gives (SimWorld.boons, shared), applied in recompute()
var special_credit: int = 0  ## like credit, for special ammo
var aether_ammo: int = 0     ## aether arrows / boulders: fired before everything else
var aether_credit: int = 0
var item := ""               ## the tower item it carries (SimItems), "" = none
var attacks: int = 0         ## attacks made (the Storm Shiv strikes on every 3rd)
var silent: int = 0          ## ticks left in which a boss's roar keeps it from doing anything
var hungry := 0              ## ticks of the last wave in which it had monsters in range and no ammo
var fought := 0              ## ticks of it in which it was shooting
var spell_cd: int = 0        ## ticks until a spell item (SimItems.SPELLS) can be cast again
var pulse := false           ## Slow Tower: a pulse instead of shots
var slow_pct: int = 0
var slow_ticks: int = 0
var chain: int = 0           ## Storm Tower: lightning through this many monsters
var wash: int = 0            ## Water Cannon: how far its jet carries monsters back, in units
var soak_pct: int = 0        ## Tide Cannon: how much more those it has drenched are hurt ...
var soak_ticks: int = 0      ## ... and for how long
var hits: int = 1            ## monsters hit by each attack (Volley: 2)
var aim := "first"           ## one of AIMS
var aim_choice := ""         ## the player's pick (overrides the type's default), "" = the default
var ammo_pick := 0           ## which ammo it takes from belts: 0 plain, 1 magic (more damage), 2 aether
var burst: int = 1           ## shots per burst (Volley: 2), burst_gap ticks apart, then the cooldown
var burst_gap: int = 0
var burst_left: int = 0      ## shots fired so far in the current burst
var min_range: int = 0       ## dead zone: monsters closer than this cannot be hit (siege towers)
var aura_focus := "damage"   ## Aura Tower: the stat it boosts ("damage", "speed" or "range")
var boost := {}              ## boosts from Aura Towers in range: stat -> percent (set by the world)
const AURA_PCT := {"damage": 25, "speed": 25, "range": 15}


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0, p_type: String = "arrow") -> void:
	super(p_id, p_cell, p_dir)
	set_type(p_type)


## Switch to another tower type (used for upgrades). Ammo, kills and level are kept.
func set_type(p_type: String) -> void:
	type = p_type if SimTowerTypes.TYPES.has(p_type) else "arrow"
	recompute()


## What research gives to its family and to all towers.
func boon(stat: String) -> int:
	return boons.get(stat, 0) + boons.get("%s_%s" % [stat, SimTowerTypes.TYPES[type].base], 0)


## Stats from the tower type.
func recompute() -> void:
	var t: Dictionary = SimTowerTypes.TYPES[type]
	ammo_item = t.ammo_item
	range_units = t.range
	damage = t.damage
	cooldown_ticks = t.cooldown
	projectile_speed = t.projectile_speed
	splash = t.splash
	volley = t.get("volley", 1)
	damage = damage * (100 + boon("damage")) / 100
	cooldown_ticks = maxi(2, cooldown_ticks * 100 / (100 + boon("speed")))
	cooldown_ticks = maxi(2, cooldown_ticks * 100 / (100 + LEVEL_SPEED_PCT * (level() / LEVEL_SPEED_EVERY)))
	range_units += boon("range")
	splash = splash * (100 + (boon("splash") if t.base == "splash" else 0)) / 100
	pulse = t.get("pulse", false)
	slow_pct = t.get("slow_pct", 0)
	if slow_pct > 0:
		slow_pct = mini(slow_pct + boon("slow"), 80)
	slow_ticks = t.get("slow_ticks", 0)
	chain = t.get("chain", 0)
	if chain > 0:
		chain += boon("chain")
	wash = t.get("wash", 0)
	soak_pct = t.get("soak_pct", 0)
	soak_ticks = t.get("soak_ticks", 0)
	hits = t.get("hits", 1) + boon("hits")
	burst = t.get("burst", 1)
	burst_gap = t.get("burst_gap", 0)
	aim = aim_choice if aim_choice != "" else t.get("aim", "first")
	min_range = t.get("min_range", 0)
	damage = damage * (100 + boost.get("damage", 0)) / 100
	cooldown_ticks = maxi(2, cooldown_ticks * 100 / (100 + boost.get("speed", 0)))
	range_units = range_units * (100 + boost.get("range", 0)) / 100
	match item:
		"haste": cooldown_ticks = maxi(2, cooldown_ticks * 100 / (100 + SimItems.HASTE_PCT))
		"power": damage = damage * (100 + SimItems.POWER_PCT) / 100
		"range": range_units = range_units * (100 + SimItems.RANGE_PCT) / 100
	var pauses := burst_gap * (burst - 1)
	shot_cost = int(t.get("shot_cost", 12) * PARTS) * (cooldown_ticks + pauses) / (t.cooldown + pauses)


## Monsters hit by each attack.
func targets() -> int:
	return hits + SimItems.MULTI_TARGETS - 1 if item == "multishot" else hits


func aether_item() -> int:
	return SimRecipes.AETHER_OF.get(ammo_item, Item.NONE)


func special_item() -> int:
	return SimRecipes.SPECIAL_OF.get(ammo_item, Item.NONE)


func is_aura() -> bool:
	return SimTowerTypes.TYPES[type].get("aura", false)


func has_ammo() -> bool:
	if is_aura():
		return true  # needs none
	if wash > 0:
		return watered  # its ammo comes through a pipe
	return ammo > 0 or special_ammo > 0 or aether_ammo > 0 or credit >= shot_cost or special_credit >= shot_cost or aether_credit >= shot_cost


## Would it shoot now if it had something to shoot with? Between two shots it lacks nothing.
func out_of_ammo() -> bool:
	return construction <= 0 and cooldown <= 0 and not has_ammo()


## Ammo items used per minute when firing non-stop. Research, items and Aura Towers do not change it: it is
## always a number that splitters can make of a mine's 120.
func ammo_per_minute() -> float:
	var t: Dictionary = SimTowerTypes.TYPES[type]
	return 60.0 * SimWorld.TICK_RATE * burst / float(t.cooldown + burst_gap * (burst - 1)) * t.get("shot_cost", 12) / 12


## Pays for one attack: aether ammo first (returns 2), then magic (1), then normal (0).
func use_ammo() -> int:
	if aether_ammo > 0 or aether_credit >= shot_cost:
		while aether_credit < shot_cost and aether_ammo > 0:
			aether_ammo -= 1
			aether_credit += CHARGE
		aether_credit = maxi(aether_credit - shot_cost, 0)
		return 2
	if special_ammo > 0 or special_credit >= shot_cost:
		while special_credit < shot_cost and special_ammo > 0:
			special_ammo -= 1
			special_credit += CHARGE
		special_credit = maxi(special_credit - shot_cost, 0)
		return 1
	while credit < shot_cost and ammo > 0:
		ammo -= 1
		credit += CHARGE
	credit = maxi(credit - shot_cost, 0)
	return 0


static func kills_for_level(level: int) -> int:
	return LEVEL_KILLS * level * (level - 1)


## Level 1 when built; rises with kills.
func base_level() -> int:
	var l := 1
	while kills >= kills_for_level(l + 1):
		l += 1
	return l


## The level it fights at: a Stone of Wisdom adds levels while it is equipped.
func level() -> int:
	return base_level() + (SimItems.WISDOM_LEVELS if item == "wisdom" else 0)


## Extra damage per second from levels.
## Damage per hit at the tower's level.
func shot_damage() -> int:
	return damage * (100 + (LEVEL_DAMAGE_PCT + boon("level")) * (level() - 1)) / 100


## … with ammo of that kind (see use_ammo).
func hit_with(kind: int) -> int:
	var dmg := shot_damage() * SimRecipes.ammo_damage_pct(kind) / 100
	return dmg * (100 + boon("magic")) / 100 if kind > 0 or ammo_item in SimRecipes.SPECIAL_OF.values() else dmg


## How many monsters one attack can strike, each with its full damage.
func most_struck() -> int:
	return maxi(targets(), chain)


## Damage per second to each monster it strikes, when firing non-stop (every boulder of a volley counted).
func dps() -> float:
	var crit := (100 + SimItems.CRIT_CHANCE * (SimItems.CRIT_MULT - 1)) / 100.0 if item == "crit" else 1.0
	var cycle := float(cooldown_ticks + burst_gap * (burst - 1))  # ticks per burst
	return shot_damage() * volley * crit * burst * SimWorld.TICK_RATE / cycle


## The kind of ammo that the player chose for it.
func picked_ammo() -> int:
	return [ammo_item, special_item(), aether_item()][clampi(ammo_pick, 0, 2)]


## The rounds of that kind that it has.
func rounds() -> int:
	return [ammo, special_ammo, aether_ammo][clampi(ammo_pick, 0, 2)]


## Would this round be loaded, and not just used up (see accept)?
func needs(p_item: int) -> bool:
	if construction > 0 or p_item == Item.NONE or p_item != picked_ammo():
		return false
	return rounds() < AMMO_MAX


## How much of the chosen ammo reaches it. Only for the player to read: no part of the game's state.
var arriving := SimFlow.new()
var _came := 0


func count_arrivals(now: int) -> void:
	for i in _came:
		arriving.note(now)
	_came = 0


func accept(p_item: int, _from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	var kinds := [ammo_item, special_item(), aether_item()]
	if p_item == Item.NONE or not p_item in kinds:
		return false  # not ammo for this tower
	# Ammo always goes in, so the belts never stop: the kind the player picked loads the
	# breech; anything else, or a round when the breech is full, is used up all the same.
	if p_item != kinds[clampi(ammo_pick, 0, 2)]:
		return true
	_came += 1
	if p_item == ammo_item:
		ammo = mini(ammo + 1, AMMO_MAX)
	elif p_item == special_item():
		special_ammo = mini(special_ammo + 1, AMMO_MAX)
	else:
		aether_ammo = mini(aether_ammo + 1, AMMO_MAX)
	return true


func state() -> Array:
	return [id, cell, type, cooldown, ammo, special_ammo, kills, credit, special_credit, aether_ammo, aether_credit, item, attacks, spell_cd, silent]


## Damage of a spell item's hit: a multiple of the tower's own hit, never below the floor.
func spell_damage(mult_pct: int, floor_dmg: int) -> int:
	return maxi(floor_dmg, shot_damage() * mult_pct / 100)
