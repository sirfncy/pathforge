class_name SimTowerTypes
extends RefCounted
## Tower types. Base towers are free to build; upgrades cost minerals and keep the base
## tower's ammo. range/splash in units (SimWorld.UNIT per cell), cooldown in ticks.

const ORDER: Array[String] = ["arrow", "splash"]

const TYPES := {
	# Every tower is built as a plain "tower" and then specialised (free) into arrow or splash.
	"arrow": {
		"name": "Arrow Tower", "base": "arrow", "upgrades": ["volley", "ranger"], "tier": 1,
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
		"name": "Sniper Tower", "base": "arrow", "upgrades": ["deadeye", "bombard"], "tier": 3,
		"desc": "Shoots very far: slow, heavy shots. Ammo: arrows, like the Arrow Tower.",
		"cost": {},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 7500, "damage": 150, "cooldown": 75, "projectile_speed": 520, "splash": 0,
		"shot_cost": 12,  # 24 shots a minute from 24 arrows
	},
	# Built directly at tier 2: no damage, its pulse slows every monster around it. Ammo: minerals.
	"slow": {
		"name": "Slow Tower", "base": "slow", "upgrades": ["frost", "tremor"], "tier": 2,
		"desc": "Pulses magic that slows every monster nearby. No damage. Ammo: minerals.",
		"cost": {},
		"ammo_item": SimBuilding.Item.MINERAL,
		"range": 3000, "damage": 0, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 4,  # 3 pulses per mineral
		"pulse": true, "slow_pct": 45, "slow_ticks": 60,
	},
	# Built directly at tier 5: chain lightning. Ammo: aether.
	"storm": {
		"name": "Storm Tower", "base": "storm", "upgrades": ["tempest", "thunder"], "tier": 5,
		"desc": "Chain lightning through five monsters at once. Ammo: aether.",
		"cost": {},
		"ammo_item": SimBuilding.Item.AETHER,
		"range": 5000, "damage": 260, "cooldown": 45, "projectile_speed": 0, "splash": 0,
		"shot_cost": 6, "chain": 5,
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
	# Second upgrades: every tower has two paths.
	"ranger": {
		"name": "Ranger Tower", "base": "arrow", "upgrades": [],
		"desc": "Longbows: heavier arrows that reach much further, at a slower pace.",
		"cost": {SimBuilding.Item.MINERAL: 15},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 5200, "damage": 95, "cooldown": 45, "projectile_speed": 380, "splash": 0,
		"shot_cost": 8,
	},
	"deadeye": {
		"name": "Deadeye", "base": "arrow", "upgrades": [], "tier": 4,
		"desc": "A colossal cannon: one shot across the whole map that fells almost anything.",
		"cost": {SimBuilding.Item.MINERAL: 40},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 10000, "damage": 520, "cooldown": 120, "projectile_speed": 650, "splash": 0,
		"shot_cost": 18,
	},
	"bombard": {
		"name": "Bombard", "base": "arrow", "upgrades": [], "tier": 4,
		"desc": "Fires explosive shells far away that blast everything around the impact.",
		"cost": {SimBuilding.Item.MINERAL: 40},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 6500, "damage": 170, "cooldown": 85, "projectile_speed": 260, "splash": 1700,
		"shot_cost": 14,
	},
	"frost": {
		"name": "Frost Spire", "base": "slow", "upgrades": [], "tier": 3,
		"desc": "A deeper chill over a wider area: monsters crawl at a third of their speed.",
		"cost": {SimBuilding.Item.MINERAL: 25},
		"ammo_item": SimBuilding.Item.MINERAL,
		"range": 3800, "damage": 0, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 4, "pulse": true, "slow_pct": 65, "slow_ticks": 75,
	},
	"tremor": {
		"name": "Tremor Tower", "base": "slow", "upgrades": [], "tier": 3,
		"desc": "Each pulse shakes the ground: it slows a little and hurts every monster nearby.",
		"cost": {SimBuilding.Item.MINERAL: 25},
		"ammo_item": SimBuilding.Item.MINERAL,
		"range": 3000, "damage": 45, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 4, "pulse": true, "slow_pct": 25, "slow_ticks": 45,
	},
	"tempest": {
		"name": "Tempest", "base": "storm", "upgrades": [], "tier": 5,
		"desc": "Lightning that leaps through nine monsters at once.",
		"cost": {SimBuilding.Item.MINERAL: 50},
		"ammo_item": SimBuilding.Item.AETHER,
		"range": 5500, "damage": 230, "cooldown": 45, "projectile_speed": 0, "splash": 0,
		"shot_cost": 6, "chain": 9,
	},
	"thunder": {
		"name": "Thunder Spire", "base": "storm", "upgrades": [], "tier": 5,
		"desc": "Huge bolts through only three monsters, but each one hits like a hammer.",
		"cost": {SimBuilding.Item.MINERAL: 50},
		"ammo_item": SimBuilding.Item.AETHER,
		"range": 6000, "damage": 700, "cooldown": 50, "projectile_speed": 0, "splash": 0,
		"shot_cost": 6, "chain": 3,
	},
}
