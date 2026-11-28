class_name SimRecipes
extends RefCounted
## Factory recipes. One recipe per factory; the player switches by clicking the factory.
## inputs: item -> count per batch. out/out_count: what comes out.

const ORDER: Array[String] = ["arrows", "boulders"]           ## factory
const ARMORY_ORDER: Array[String] = ["fire_arrows", "heavy_boulders"]  ## advanced ammo factory
const WORKSHOP_ORDER: Array[String] = ["timber_frames"]  ## factory

const RECIPES := {
	"arrows": {
		"name": "Arrows",
		"inputs": {SimBuilding.Item.WOOD: 1},
		"out": SimBuilding.Item.ARROW, "out_count": 2, "ticks": 60,  # 30 wood -> 60 arrows a minute
	},
	"boulders": {
		"name": "Boulders",
		"inputs": {SimBuilding.Item.STONE: 2},
		"out": SimBuilding.Item.BOULDER, "out_count": 1, "ticks": 120,  # 30 stone -> 15 boulders a minute
	},
	# Armory: special ammo from minerals.
	"fire_arrows": {
		"name": "Magic Arrows",
		"inputs": {SimBuilding.Item.MINERAL: 1, SimBuilding.Item.WOOD: 1},
		"out": SimBuilding.Item.FIRE_ARROW, "out_count": 2, "ticks": 60,  # like arrows: 30 wood + 30 minerals -> 60 a minute
	},
	"heavy_boulders": {
		"name": "Magic Boulders",
		"inputs": {SimBuilding.Item.MINERAL: 1, SimBuilding.Item.STONE: 2},
		"out": SimBuilding.Item.HEAVY_BOULDER, "out_count": 1, "ticks": 120,  # like boulders: 15 a minute
	},
	# Factory (tier 2): building goods.
	"timber_frames": {
		"name": "Timber Frames",
		"inputs": {SimBuilding.Item.WOOD: 1, SimBuilding.Item.STONE: 1},
		"out": SimBuilding.Item.TIMBER_FRAME, "out_count": 1, "ticks": 60,  # 30 wood + 30 stone -> 30 a minute
	},
}

## Magic ammo (made with minerals) hits much harder than the normal kind.
const SPECIAL_DAMAGE_PCT := 250
const SPECIAL_OF := {SimBuilding.Item.ARROW: SimBuilding.Item.FIRE_ARROW, SimBuilding.Item.BOULDER: SimBuilding.Item.HEAVY_BOULDER}


static func next_recipe(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]
