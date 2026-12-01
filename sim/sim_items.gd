class_name SimItems
extends RefCounted
## Tower items. They are made in the Item Forger or dropped by monsters, and never travel
## on belts: the player picks one up and puts it on a tower (one per tower) or down on the
## ground. An item changes the tower's stats while it is equipped, and its look.

const WISDOM_LEVELS := 3      ## Stone of Wisdom: extra tower levels
const HASTE_PCT := 75         ## Windrunner Charm: attack speed
const POWER_PCT := 100        ## Titan's Heart: damage
const RANGE_PCT := 90         ## Eagle Eye: range (made with iron bars: extra strong)
const MULTI_TARGETS := 3      ## Hydra Fang: monsters hit by each attack
const CRIT_CHANCE := 30       ## Assassin's Mark: % of shots that crit ...
const CRIT_MULT := 4          ## ... for this many times the damage
const BOUNCES := 5            ## Ricochet Stone (made with steel): hops after the first hit ...
const BOUNCE_PCT := 75        ## ... each with this share of the damage ...
const BOUNCE_RANGE := 3000    ## ... to a monster this close (units)
const STORM_EVERY := 3        ## Storm Shiv: every 3rd attack ...
const STORM_TARGETS := 9      ## ... chain lightning through this many monsters (aether powder)
const CHAIN_RANGE := 2500     ## how far lightning jumps from one monster to the next
const STUN_CHANCE := 10       ## Stun Hammer: % of hits that stun ...
const STUN_TICKS := 30        ## ... for this long (1 s); a stunned monster can't be stunned again

const ITEMS := {
	"wisdom": {"name": "Stone of Wisdom", "effect": "+%d tower levels while equipped" % WISDOM_LEVELS},
	"haste": {"name": "Windrunner Charm", "effect": "+%d %% attack speed" % HASTE_PCT},
	"multishot": {"name": "Hydra Fang", "effect": "Every attack hits %d monsters" % MULTI_TARGETS},
	"power": {"name": "Titan's Heart", "effect": "+%d %% damage" % POWER_PCT},
	"range": {"name": "Eagle Eye", "effect": "+%d %% range" % RANGE_PCT},
	"crit": {"name": "Assassin's Mark", "effect": "%d %% of shots deal %d× damage" % [CRIT_CHANCE, CRIT_MULT]},
	"bounce": {"name": "Ricochet Stone", "effect": "Shots bounce on to %d more monsters" % BOUNCES},
	"storm": {"name": "Storm Shiv", "effect": "Shots crackle; every %drd attack sends lightning through %d monsters" % [STORM_EVERY, STORM_TARGETS]},
	"stun": {"name": "Stun Hammer", "effect": "%d %% of hits stun the monster for 1 s" % STUN_CHANCE},
}
const ORDER: Array[String] = ["wisdom", "haste", "multishot", "power", "range", "crit", "bounce", "storm", "stun"]

## Every DROP_EVERY-th wave, one monster carries an item and drops it when it dies.
const DROP_EVERY := 3


static func item_name(id: String) -> String:
	return ITEMS.get(id, {}).get("name", "")


## The item a wave's carrier drops: a fixed sequence, so every game is the same.
static func drop_for_wave(wave: int) -> String:
	return ORDER[(wave * 5 + 2) % ORDER.size()]


## Whether an item does anything on a kind of tower. Items that change the shots (more
## targets, crits, bounces, crackling shots) need a tower that fires shots – not one that
## pulses, chains lightning, sends a tornado or only boosts others. Damage and levels need
## a tower that deals damage.
static func works_on(item: String, tower_type: String) -> bool:
	var t: Dictionary = SimTowerTypes.TYPES.get(tower_type, {})
	var aura: bool = t.get("base", "") == "aura"
	var shoots: bool = not aura and not t.get("pulse", false) and t.get("chain", 0) == 0
	var hurts: bool = not aura and t.get("damage", 0) > 0
	match item:
		"wisdom", "power": return hurts
		"haste": return not aura
		"range": return true
		"multishot", "crit", "bounce", "storm", "stun": return shoots
	return true
