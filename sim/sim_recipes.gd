class_name SimRecipes
extends RefCounted
## Factory recipes. One recipe per factory; the player switches by clicking the factory.
## inputs: item -> count per batch. out/out_count: what comes out. tier: Town Hall tier it
## needs (default 1). Item Forger recipes make a tower item (item) instead of out.

const ORDER: Array[String] = ["arrows", "boulders"]           ## ammo factory
const ARMORY_ORDER: Array[String] = ["fire_arrows", "heavy_boulders", "aether_energy"]  ## advanced ammo factory
const SMELTER_ORDER: Array[String] = ["iron_bars", "steel", "aether_glass"]  ## smelter
const WORKSHOP_ORDER: Array[String] = ["wisdom", "haste", "power", "range", "multishot", "bounce", "crit", "storm", "stun", "frostwave", "meteor", "plague"]  ## item factory

const _W := SimBuilding.Item.WOOD
const _S := SimBuilding.Item.STONE
const _M := SimBuilding.Item.MINERAL
const _A := SimBuilding.Item.AETHER
const _I := SimBuilding.Item.IRON
const _B := SimBuilding.Item.IRON_BAR
const _ST := SimBuilding.Item.STEEL
const _G := SimBuilding.Item.AETHER_GLASS

const RECIPES := {
	"arrows": {
		"name": "Arrows",
		"inputs": {_W: 1},
		"out": SimBuilding.Item.ARROW, "out_count": 2, "ticks": 60,  # 30 wood -> 60 arrows a minute
	},
	"boulders": {
		"name": "Boulders",
		"inputs": {_S: 1},
		"out": SimBuilding.Item.BOULDER, "out_count": 1, "ticks": 60,  # 30 stone -> 30 boulders a minute
	},
	# Arcane Ammo Factory: magic ammo from minerals, aether ammo from aether (tier 4).
	"fire_arrows": {
		"name": "Magic Arrows",
		"inputs": {_M: 1, _W: 1},
		"out": SimBuilding.Item.FIRE_ARROW, "out_count": 2, "ticks": 60,
	},
	"heavy_boulders": {
		"name": "Magic Boulders",
		"inputs": {_M: 1, _S: 2},
		"out": SimBuilding.Item.HEAVY_BOULDER, "out_count": 2, "ticks": 120,
	},
	# Aether energy: the Storm Towers' ammo, charged from the Smelter's aether powder.
	"aether_energy": {
		"name": "Aether Energy", "tier": 4,
		"inputs": {_G: 1},
		"out": SimBuilding.Item.AETHER_ENERGY, "out_count": 1, "ticks": 30,  # 60 a minute
	},
	"aether_arrows": {
		"name": "Aether Arrows", "tier": 4,
		"inputs": {_A: 1, _W: 1},
		"out": SimBuilding.Item.AETHER_ARROW, "out_count": 2, "ticks": 60,
	},
	"aether_boulders": {
		"name": "Aether Boulders", "tier": 4,
		"inputs": {_A: 1, _S: 2},
		"out": SimBuilding.Item.AETHER_BOULDER, "out_count": 1, "ticks": 120,
	},
	# Smelter (tier 3): big batches, one a minute: rates that splitters can make of a mine's 120. 90 iron -> 45 bars; 40 iron + 40 stone -> 60 steel;
	# 40 aether -> 60 aether powder (the id stays "aether_glass" so old saves load).
	"iron_bars": {
		"name": "Iron Bars",
		"inputs": {_I: 90},
		"out": SimBuilding.Item.IRON_BAR, "out_count": 45, "ticks": 60 * 30,
	},
	"steel": {
		"name": "Steel",
		"inputs": {_I: 40, _S: 40},
		"out": SimBuilding.Item.STEEL, "out_count": 60, "ticks": 60 * 30,
	},
	"aether_glass": {
		"name": "Aether Powder", "tier": 4,
		"inputs": {_A: 40},
		"out": SimBuilding.Item.AETHER_GLASS, "out_count": 60, "ticks": 60 * 30,
	},
	# Old aether bolts: no longer made (kept so old saves load); the Storm Towers use aether energy.
	"aether_bolts": {
		"name": "Aether Bolts", "tier": 4,
		"inputs": {_A: 1},
		"out": SimBuilding.Item.AETHER_BOLT, "out_count": 2, "ticks": 60,
	},
	# Item Forger (tier 2): tower items. Slow and costly – a strong item is a big project.
	"wisdom": {"name": "Stone of Wisdom", "item": "wisdom", "inputs": {_M: 80, _W: 80}, "ticks": 120 * 30},
	"haste": {"name": "Windrunner Charm", "item": "haste", "inputs": {_W: 120, _M: 50}, "ticks": 120 * 30},
	"power": {"name": "Titan's Heart", "item": "power", "inputs": {_S: 120, _M: 60}, "ticks": 120 * 30},
	"range": {"name": "Eagle Eye", "item": "range", "tier": 3, "inputs": {_B: 4, _M: 50}, "ticks": 120 * 30},
	"multishot": {"name": "Hydra Fang", "item": "multishot", "tier": 3, "inputs": {_M: 120, _W: 80}, "ticks": 150 * 30},
	"bounce": {"name": "Ricochet Stone", "item": "bounce", "tier": 4, "inputs": {_ST: 4, _M: 100}, "ticks": 150 * 30},
	"crit": {"name": "Assassin's Mark", "item": "crit", "tier": 4, "water": true, "inputs": {_A: 40, _M: 80}, "ticks": 150 * 30},
	"storm": {"name": "Storm Shiv", "item": "storm", "tier": 5, "water": true, "inputs": {_G: 4, _M: 100}, "ticks": 180 * 30},
	# One of the best items in the game, and priced like it: steel, aether powder and water.
	"stun": {"name": "Stun Hammer", "item": "stun", "tier": 5, "water": true, "inputs": {_ST: 8, _G: 8, _M: 150}, "ticks": 240 * 30},
	# Spell items: a spell of the tower's own on top of its shots.
	"frostwave": {"name": "Frost Wave", "item": "frostwave", "tier": 3, "water": true, "inputs": {_M: 100, _S: 80}, "ticks": 150 * 30},
	"plague": {"name": "Plague Flask", "item": "plague", "tier": 4, "inputs": {_A: 30, _W: 100, _M: 60}, "ticks": 150 * 30},
	"meteor": {"name": "Meteor Core", "item": "meteor", "tier": 5, "inputs": {_ST: 6, _B: 6, _M: 120}, "ticks": 200 * 30},
}

## Magic ammo (made with minerals) hits much harder than the normal kind; aether ammo even more.
const SPECIAL_DAMAGE_PCT := 200
const AETHER_DAMAGE_PCT := 450
const SPECIAL_OF := {SimBuilding.Item.ARROW: SimBuilding.Item.FIRE_ARROW, SimBuilding.Item.BOULDER: SimBuilding.Item.HEAVY_BOULDER}
const AETHER_OF := {SimBuilding.Item.ARROW: SimBuilding.Item.AETHER_ARROW, SimBuilding.Item.BOULDER: SimBuilding.Item.AETHER_BOULDER}


static func next_recipe(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]


## Damage multiplier (%) for an attack paid with ammo kind 0 (normal), 1 (magic) or 2 (aether).
static func ammo_damage_pct(kind: int) -> int:
	return [100, SPECIAL_DAMAGE_PCT, AETHER_DAMAGE_PCT][kind]
