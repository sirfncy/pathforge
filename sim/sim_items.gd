class_name SimItems
extends RefCounted
## Tower items. They are made in the Item Forger or picked from cards every few waves, and never travel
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
# Spell items: the tower casts a spell of its own every few seconds when a monster is in range,
# on top of its normal attacks. It needs no ammo for it. Damage grows with the tower's hit,
# but never falls below a floor (so a Slow Tower can carry one too).
const FROST_EVERY := 120      ## Frost Wave: every 4 s a wall of frost rolls out towards the target ...
const FROST_LEN := 6500       ## ... this far (units) ...
const FROST_WIDTH := 900      ## ... hitting every monster this close to its line ...
const FROST_SPEED := 160      ## ... moving this many units a tick
const FROST_SLOW_PCT := 50    ## ... slowing them this much ...
const FROST_SLOW_TICKS := 90  ## ... for 3 s
const FROST_DMG_MIN := 150
const METEOR_EVERY := 210     ## Meteor Core: every 7 s a meteor falls where the target is ...
const METEOR_FALL := 24       ## ... landing this many ticks later ...
const METEOR_RADIUS := 2000   ## ... and crushing everything this close
const METEOR_DMG_MIN := 450
const PLAGUE_EVERY := 180     ## Plague Flask: every 6 s a cloud of poison bursts on the target ...
const PLAGUE_TICKS := 120     ## ... and lingers for 4 s ...
const PLAGUE_RADIUS := 1600   ## ... this wide ...
const PLAGUE_PERIOD := 10     ## ... hurting every monster in it 3 times a second
const PLAGUE_DMG_MIN := 20
const SPELLS := {"frostwave": FROST_EVERY, "meteor": METEOR_EVERY, "plague": PLAGUE_EVERY}  ## spell -> ticks between casts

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
	"frostwave": {"name": "Frost Wave", "effect": "Every %d s: a frost wave that hurts and slows" % (FROST_EVERY / 30)},
	"meteor": {"name": "Meteor Core", "effect": "Every %d s: a meteor strike" % (METEOR_EVERY / 30)},
	"plague": {"name": "Plague Flask", "effect": "Every %d s: a poison cloud on the road" % (PLAGUE_EVERY / 30)},
}
const ORDER: Array[String] = ["wisdom", "haste", "multishot", "power", "range", "crit", "bounce", "storm", "stun", "frostwave", "meteor", "plague"]

static func item_name(id: String) -> String:
	return ITEMS.get(id, {}).get("name", "")


## Whether an item does anything on a kind of tower. Items that change the shots (more
## targets, crits, bounces, crackling shots) need a tower that fires shots – not one that
## pulses, chains lightning, sends a tornado or only boosts others. Damage and levels need
## a tower that deals damage.
static func works_on(item: String, tower_type: String) -> bool:
	var t: Dictionary = SimTowerTypes.TYPES.get(tower_type, {})
	var aura: bool = t.get("base", "") == "aura"
	var shoots: bool = not aura and not t.get("pulse", false) and t.get("chain", 0) == 0 and t.get("wash", 0) == 0
	var hurts: bool = not aura and t.get("damage", 0) > 0
	match item:
		"wisdom", "power": return hurts
		"haste": return not aura
		"range": return true
		"multishot", "crit", "bounce", "storm", "stun": return shoots
		"frostwave", "meteor", "plague": return not aura
	return true


static func is_spell(id: String) -> bool:
	return SPELLS.has(id)
