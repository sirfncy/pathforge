class_name SimTowerTypes
extends RefCounted
## Tower types. Base towers are free to build; upgrades cost minerals and keep the base
## tower's ammo. range/splash in units (SimWorld.UNIT per cell), cooldown in ticks.

const ORDER: Array[String] = ["arrow", "splash"]

const TYPES := {
	# Every tower is built as a plain "tower" and then specialised (free) into arrow or splash.
	"tower": {
		"name": "Tower", "base": "tower", "upgrades": ["arrow", "splash"], "tier": 1,
		"desc": "Choose what it becomes: an Arrow Tower or a Splash Tower.",
		"cost": {},
		"ammo_item": SimBuilding.Item.NONE,
		"range": 3500, "damage": 0, "cooldown": 20, "projectile_speed": 300, "splash": 0,
	},
	"arrow": {
		"name": "Arrow Tower", "base": "arrow", "upgrades": ["volley"], "tier": 1,
		"desc": "Fast arrows at the monster closest to the exit. Ammo: arrows (wood).",
		"cost": {},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 3500, "damage": 37, "cooldown": 30, "projectile_speed": 300, "splash": 0,
		"shot_cost": 6,  # 60 shots a minute from 30 arrows
	},
	"splash": {
		"name": "Splash Tower", "base": "splash", "upgrades": ["trebuchet", "rockfall"], "tier": 1,
		"desc": "Hurls boulders that hit everything around the impact. Ammo: boulders (stone).",
		"cost": {},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 4000, "damage": 120, "cooldown": 150, "projectile_speed": 180, "splash": 1700,
		"shot_cost": 15,  # one big boulder every 5 s: 12 a minute from 15 boulders
	},
	# Upgrades of the arrow tower.
	# Built directly at Town Hall tier 3: arrow ammo, very long range, slow and heavy.
	"sniper": {
		"name": "Sniper Tower", "base": "arrow", "upgrades": [], "tier": 3,
		"desc": "Shoots very far: slow, heavy shots. Ammo: arrows, like the Arrow Tower.",
		"cost": {},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 7500, "damage": 150, "cooldown": 75, "projectile_speed": 520, "splash": 0,
		"shot_cost": 12,  # 24 shots a minute from 24 arrows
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
		"range": 7500, "damage": 120, "cooldown": 110, "projectile_speed": 150, "splash": 2200,
	},
	"rockfall": {
		"name": "Rockfall Tower", "base": "splash", "upgrades": [],
		"desc": "Short range, but each boulder shatters over a wide area.",
		"cost": {SimBuilding.Item.MINERAL: 20},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 3000, "damage": 60, "cooldown": 40, "projectile_speed": 220, "splash": 2800,
	},
}
