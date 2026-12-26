class_name SimTraits
extends RefCounted
## Monster traits (on a wave: "traits": [...]) and the tower traits that beat them.
## A monster trait has at most one counter; every counter is on a tower that is unlocked well
## before the first wave that needs it (see SimTownHall.TIER_WAVES and SimWaves). Against those that
## split or heal it also counts what a tower aims at, and that it hits many at once.

## Armored: hits lose ARMOR_PCT % of their damage, unless the tower pierces.
const ARMOR_PCT := 50
## Regenerating: heals REGEN_PERMILLE ‰ of its max hit points every REGEN_EVERY ticks (a boss,
## with its huge health, far less), unless a burning tower hit it in the last BURN_TICKS.
const REGEN_PERMILLE := 20
const REGEN_PERMILLE_BOSS := 5
const REGEN_EVERY := 30
const BURN_TICKS := 90
## Splits: where it dies two smaller ones go on, each with SPLIT_HP % of its health and that much faster.
const SPLIT_INTO := 2
const SPLIT_HP := 35
const SPLIT_SPEED := 120
## Healers: some of a wave (SimWaves.is_healer), a little frailer than the rest. Every MEND_EVERY ticks
## one heals those round it by MEND_PCT % of their max hit points: not other healers, and nobody
## twice, however many healers are near.
const HEALER_HP := 80
const MEND_EVERY := 45
const MEND_PCT := 5
const MEND_RANGE := 3200
## Bosses have a trick each, and from the fourth on more than one (SimWaves.endless_wave).
const TRICKS: Array[String] = ["roar", "brood", "ward"]
## Roar: every ROAR_EVERY ticks all towers within ROAR_RANGE fall silent for ROAR_TICKS: no shot, no
## spell, no boost. It draws breath for ROAR_BREATH ticks first. Stunned or washed away it does not roar.
const ROAR_EVERY := 240
const ROAR_BREATH := 36
const ROAR_RANGE := 3500
const ROAR_TICKS := 90
## Brood: each time it has lost another fifth of its health it calls BROOD_SIZE young, each with BROOD_HP %
## of its health. By its wounds and not by the clock: nobody can slow it down to live off its young.
const BROOD_TIMES := 4
const BROOD_SIZE := 6
const BROOD_HP := 3
const BROOD_SPEED := [200, 266]  ## % of its own, the last and the first of them: they string out
## Ward: each time it has lost another quarter a shell closes round it, on which only the number of
## hits counts: WARD_HITS for every wave there has been. Nothing hurts it until that breaks.
const WARD_TIMES := 3
const WARD_HITS := 4

## Monster trait -> name, the tower trait that beats it, and a short line for tips.
const MONSTER := {
	"armored": {"name": "Armored", "counter": "pierce", "desc": "Takes half damage."},
	"stealth": {"name": "Stealth", "counter": "detect", "desc": "Unseen by towers."},
	"regen": {"name": "Regen", "counter": "burn", "desc": "Heals over time."},
	"immune": {"name": "Immune", "counter": "arcane", "desc": "Can't be slowed, stunned or washed back."},
	"split": {"name": "Splits", "counter": "", "desc": "Two smaller ones go on when it dies."},
	"mend": {"name": "Healers", "counter": "burn", "desc": "Some heal those around them."},
	"roar": {"name": "Roar", "counter": "", "desc": "Silences the towers near it."},
	"brood": {"name": "Brood", "counter": "", "desc": "Calls its young when wounded."},
	"ward": {"name": "Ward", "counter": "", "desc": "A shell that only many hits break."},
}
const MONSTER_ORDER: Array[String] = ["armored", "stealth", "regen", "immune", "split", "mend", "roar", "brood", "ward"]

## Tower trait -> name and a short line for tips.
const TOWER := {
	"pierce": {"name": "Pierce", "desc": "Full damage to Armored."},
	"detect": {"name": "Detect", "desc": "Reveals Stealth while loaded."},
	"burn": {"name": "Burn", "desc": "Stops Regen and healing."},
	"arcane": {"name": "Arcane", "desc": "Slows and stuns Immune."},
}


static func tower_traits(type: String) -> Array:
	return SimTowerTypes.TYPES.get(type, {}).get("traits", [])


static func tower_has(type: String, t: String) -> bool:
	return tower_traits(type).has(t)


## The tower trait that beats a monster trait ("" if none does).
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
