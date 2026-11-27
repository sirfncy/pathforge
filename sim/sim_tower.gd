class_name SimTower
extends SimBuilding
## A tower of a given type (see SimTowerTypes). Accepts its own kind of ammo from belts
## on all sides and fires one projectile per ammo at the monster closest to the exit.
## Without ammo it does not fire. It can be upgraded (keeping its ammo and kills) and it
## levels up from kills: every level adds LEVEL_DAMAGE_PCT % damage.

const AMMO_MAX := 10  ## the tower's own magazine; the rest queues on the belt
## Each ammo item is worth CHARGE units; an attack costs shot_cost units. So an arrow tower
## (shot_cost 6) gets 2 shots from an arrow, and a splash volley (15) costs 1.25 boulders.
const CHARGE := 12
const LEVEL_DAMAGE_PCT := 15  ## extra damage per level above 1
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
var research: Dictionary = {}  ## the world's global upgrades (shared dict), applied in recompute()
var special_credit: int = 0  ## like credit, for special ammo


func _init(p_id: int, p_cell: Vector2i, p_dir: int = 0, p_type: String = "arrow") -> void:
	super(p_id, p_cell, p_dir)
	set_type(p_type)


## Switch to another tower type (used for upgrades). Ammo, kills and level are kept.
func set_type(p_type: String) -> void:
	type = p_type if SimTowerTypes.TYPES.has(p_type) else "arrow"
	recompute()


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
	shot_cost = t.get("shot_cost", CHARGE)
	damage = damage * (100 + 10 * research.get("damage", 0)) / 100
	cooldown_ticks = maxi(2, cooldown_ticks * 100 / (100 + 8 * research.get("speed", 0)))
	range_units += 300 * research.get("range", 0)


func special_item() -> int:
	return SimRecipes.SPECIAL_OF.get(ammo_item, Item.NONE)


func has_ammo() -> bool:
	return ammo > 0 or special_ammo > 0 or credit >= shot_cost or special_credit >= shot_cost


## Ammo items used per minute when firing non-stop.
func ammo_per_minute() -> float:
	return 60.0 * SimWorld.TICK_RATE / cooldown_ticks * shot_cost / CHARGE


## Pays for one attack: a special item if there is one (returns true), else normal ammo
## through the credit.
func use_ammo() -> bool:
	if special_ammo > 0 or special_credit >= shot_cost:
		while special_credit < shot_cost and special_ammo > 0:
			special_ammo -= 1
			special_credit += CHARGE
		special_credit = maxi(special_credit - shot_cost, 0)
		return true
	while credit < shot_cost and ammo > 0:
		ammo -= 1
		credit += CHARGE
	credit = maxi(credit - shot_cost, 0)
	return false


static func kills_for_level(level: int) -> int:
	return LEVEL_KILLS * level * (level - 1)


## Level 1 when built; rises with kills.
func level() -> int:
	var l := 1
	while kills >= kills_for_level(l + 1):
		l += 1
	return l


## Extra damage per second from levels.
## Damage per hit at the tower's level.
func shot_damage() -> int:
	return damage * (100 + LEVEL_DAMAGE_PCT * (level() - 1)) / 100


## Damage per second when firing non-stop (every boulder of a volley counted).
func dps() -> float:
	return shot_damage() * volley * SimWorld.TICK_RATE / float(cooldown_ticks)


func accept(item: int, _from_cell: Vector2i) -> bool:
	if construction > 0:
		return false  # still being built
	if item == ammo_item and ammo < AMMO_MAX:
		ammo += 1
		return true
	if item != Item.NONE and item == special_item() and special_ammo < AMMO_MAX:
		special_ammo += 1
		return true
	return false


func state() -> Array:
	return [id, cell, type, cooldown, ammo, special_ammo, kills, credit, special_credit]
