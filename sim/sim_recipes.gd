class_name SimRecipes
extends RefCounted
## Fabriksrecept. Ett recept per fabrik; spelaren byter genom att klicka på fabriken.
## inputs: föremål -> antal per tillverkning. out/out_count: vad som kommer ut.

const ORDER: Array[String] = ["ammo", "shell"]

const RECIPES := {
	"ammo": {
		"name": "Ammo",
		"inputs": {SimBuilding.Item.MINERAL: 1},
		"out": SimBuilding.Item.AMMO, "out_count": 3, "ticks": 20,
	},
	"shell": {
		"name": "Granater",
		"inputs": {SimBuilding.Item.MINERAL: 1, SimBuilding.Item.METAL: 1},
		"out": SimBuilding.Item.SHELL, "out_count": 2, "ticks": 40,
	},
}


static func next_recipe(current: String) -> String:
	return ORDER[(ORDER.find(current) + 1) % ORDER.size()]
