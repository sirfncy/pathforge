class_name SimRecipes
extends RefCounted
## Factory recipes. One recipe per factory; the player switches by clicking the factory.
## inputs: item -> count per production. out/out_count: what comes out.

const ORDER: Array[String] = ["ammo", "shell"]

const RECIPES := {
	"ammo": {
		"name": "Ammo",
		"inputs": {SimBuilding.Item.MINERAL: 1},
		"out": SimBuilding.Item.AMMO, "out_count": 4, "ticks": 20,
	},
	"shell": {
		"name": "Shells",
		"inputs": {SimBuilding.Item.MINERAL: 1, SimBuilding.Item.METAL: 1},
		"out": SimBuilding.Item.SHELL, "out_count": 2, "ticks": 40,
	},
}


static func next_recipe(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]
