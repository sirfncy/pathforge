class_name SimTraits
extends RefCounted
## Monster traits (on a wave: "traits": [...]) and the tower traits that beat them.
## Each monster trait has one counter; every counter is on a tower that is unlocked well
## before the first wave that needs it (see SimTownHall.TIER_WAVES and SimWaves).

## Armored: hits lose ARMOR_PCT % of their damage, unless the tower pierces.
const ARMOR_PCT := 50
## Regenerating: heals REGEN_PERMILLE ‰ of its max hit points every REGEN_EVERY ticks (a boss,
## with its huge health, far less), unless a burning tower hit it in the last BURN_TICKS.
const REGEN_PERMILLE := 20
const REGEN_PERMILLE_BOSS := 5
const REGEN_EVERY := 30
const BURN_TICKS := 90

## Monster trait -> name, the tower trait that beats it, and a short line for tips.
const MONSTER := {
	"armored": {"name": "Armored", "counter": "pierce", "desc": "Takes half damage."},
	"stealth": {"name": "Stealth", "counter": "detect", "desc": "Unseen by towers."},
	"regen": {"name": "Regen", "counter": "burn", "desc": "Heals over time."},
	"immune": {"name": "Immune", "counter": "arcane", "desc": "Can't be slowed, stunned or washed back."},
}
const MONSTER_ORDER: Array[String] = ["armored", "stealth", "regen", "immune"]

## Tower trait -> name and a short line for tips.
const TOWER := {
	"pierce": {"name": "Pierce", "desc": "Full damage to Armored."},
	"detect": {"name": "Detect", "desc": "Reveals Stealth while loaded."},
	"burn": {"name": "Burn", "desc": "Stops Regen."},
	"arcane": {"name": "Arcane", "desc": "Slows and stuns Immune."},
}


static func tower_traits(type: String) -> Array:
	return SimTowerTypes.TYPES.get(type, {}).get("traits", [])


static func tower_has(type: String, t: String) -> bool:
	return tower_traits(type).has(t)


## The tower trait that beats a monster trait.
static func counter(monster_trait: String) -> String:
	return MONSTER[monster_trait].counter


## The monster trait that a tower trait beats.
static func beaten_by(tower_trait: String) -> String:
	for m in MONSTER_ORDER:
		if MONSTER[m].counter == tower_trait:
			return m
	return ""


## Every tower type with a tower trait, ordered by tier.
static func towers_with(t: String) -> Array[String]:
	var out: Array[String] = []
	for id in SimTowerTypes.TYPES:
		if tower_has(id, t):
			out.append(id)
	out.sort_custom(func(a, b): return SimTowerTypes.TYPES[a].get("tier", 2) < SimTowerTypes.TYPES[b].get("tier", 2))
	return out
