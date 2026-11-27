class_name SimTowerTypes
extends RefCounted
## Tower types. Base towers are free to build; upgrades cost minerals and keep the base
## tower's ammo. range/splash in units (SimWorld.UNIT per cell), cooldown in ticks.

const ORDER: Array[String] = ["arrow", "splash"]

const TYPES := {
	"arrow": {
		"name": "Arrow Tower", "base": "arrow", "upgrades": ["sniper", "volley"],
		"cost": {},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 3500, "damage": 25, "cooldown": 20, "projectile_speed": 300, "splash": 0,
	},
	"splash": {
		"name": "Splash Tower", "base": "splash", "upgrades": ["trebuchet", "rockfall"],
		"cost": {},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 4000, "damage": 45, "cooldown": 50, "projectile_speed": 180, "splash": 1300,
	},
	# Upgrades of the arrow tower.
	"sniper": {
		"name": "Sniper Spire", "base": "arrow", "upgrades": [],
		"desc": "Very long range and a heavy bolt that hits hard.",
		"cost": {SimBuilding.Item.MINERAL: 15},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 6500, "damage": 95, "cooldown": 45, "projectile_speed": 520, "splash": 0,
	},
	"volley": {
		"name": "Volley Tower", "base": "arrow", "upgrades": [],
		"desc": "Fires a hail of arrows – very fast, light hits.",
		"cost": {SimBuilding.Item.MINERAL: 15},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 3500, "damage": 18, "cooldown": 7, "projectile_speed": 360, "splash": 0,
	},
	# Upgrades of the splash tower.
	"trebuchet": {
		"name": "Trebuchet", "base": "splash", "upgrades": [],
		"desc": "Hurls huge boulders across the map. Slow, devastating.",
		"cost": {SimBuilding.Item.MINERAL: 20},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 7500, "damage": 120, "cooldown": 110, "projectile_speed": 150, "splash": 1800,
	},
	"rockfall": {
		"name": "Rockfall Tower", "base": "splash", "upgrades": [],
		"desc": "Short range, but each boulder shatters over a wide area.",
		"cost": {SimBuilding.Item.MINERAL: 20},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 3000, "damage": 60, "cooldown": 40, "projectile_speed": 220, "splash": 2300,
	},
}
