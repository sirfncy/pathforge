class_name SimRelics
extends RefCounted
## Relics: items monsters sometimes drop. The player picks them up and puts them in a
## tower's inventory, where they boost it. All effects are integer percentages so the
## simulation stays deterministic.

const SLOTS := 2              ## relic slots per tower
const STASH_MAX := 8          ## relics the player can carry
const DROP_CHANCE_PERMILLE := 60   ## 6 % per monster killed
const DROP_LIFETIME_TICKS := 60 * 30  ## a dropped relic vanishes after a minute

const ORDER: Array[String] = ["whetstone", "oiled_gears", "spyglass", "shatter_rune"]

const TYPES := {
	"whetstone": {"name": "Whetstone", "desc": "+35 % damage", "damage_pct": 135},
	"oiled_gears": {"name": "Oiled Gears", "desc": "Fires 30 % faster", "cooldown_pct": 70},
	"spyglass": {"name": "Spyglass", "desc": "+1.5 tiles range", "range_add": 1500},
	"shatter_rune": {"name": "Shatter Rune", "desc": "+60 % splash radius; arrows gain a small splash",
		"splash_pct": 160, "splash_min": 700},
}
