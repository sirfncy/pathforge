class_name SimTowerTypes
extends RefCounted
## Tower types. Each type has its own cost, its own stats and requires its own ammo.
## range/splash in units (SimWorld.UNIT per cell), cooldown in ticks.

const ORDER: Array[String] = ["gun", "cannon"]

const TYPES := {
	"gun": {
		"name": "Arrow Tower",
		"cost": {SimBuilding.Item.MINERAL: 10},
		"ammo_item": SimBuilding.Item.AMMO,
		"range": 3500, "damage": 25, "cooldown": 20, "projectile_speed": 300, "splash": 0,
	},
	"cannon": {
		"name": "Cannon Tower",
		"cost": {SimBuilding.Item.MINERAL: 15, SimBuilding.Item.METAL: 10},
		"ammo_item": SimBuilding.Item.SHELL,
		"range": 4000, "damage": 45, "cooldown": 50, "projectile_speed": 180, "splash": 1300,
	},
}
