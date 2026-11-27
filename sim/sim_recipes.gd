class_name SimRecipes
extends RefCounted
## Factory recipes. One recipe per factory; the player switches by clicking the factory.
## inputs: item -> count per batch. out/out_count: what comes out.

const ORDER: Array[String] = ["arrows", "boulders"]

const RECIPES := {
	"arrows": {
		"name": "Arrows",
		"inputs": {SimBuilding.Item.WOOD: 1},
		"out": SimBuilding.Item.ARROW, "out_count": 4, "ticks": 20,
	},
	"boulders": {
		"name": "Boulders",
		"inputs": {SimBuilding.Item.STONE: 1},
		"out": SimBuilding.Item.BOULDER, "out_count": 2, "ticks": 30,
	},
}


static func next_recipe(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]
