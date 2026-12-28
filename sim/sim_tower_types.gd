class_name SimTowerTypes
extends RefCounted
## Tower types. Base towers are free to build; upgrades cost minerals and keep the base
## tower's ammo, and never need more of it than that does. range/splash in units (SimWorld.UNIT per cell), cooldown in ticks.

const ORDER: Array[String] = ["arrow", "splash"]

const TYPES := {
	# Optional fields: "traits" (SimTraits.TOWER), "hits" (monsters per attack), "aim" ("first" = closest to the exit,
	# "strongest" = most hit points), "min_range" (dead zone in units), "chain", "pulse", "wash".
	"arrow": {
		"name": "Arrow Tower", "base": "arrow", "upgrades": ["volley", "ranger"], "tier": 1,
		"desc": "Fast arrows at the monster closest to the exit.",
		"cost": {},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 3500, "damage": 37, "cooldown": 30, "projectile_speed": 300, "splash": 0,
		"shot_cost": 3,  # 60 shots a minute from 15 arrows
	},
	"splash": {
		"traits": ["pierce"],
		"name": "Splash Tower", "base": "splash", "upgrades": ["trebuchet", "rockfall"], "tier": 1,
		"desc": "Hurls boulders that hit everything around the impact.",
		"cost": {},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 4000, "damage": 120, "cooldown": 150, "projectile_speed": 180, "splash": 1700,
		"shot_cost": 15,  # one big boulder every 5 s: 12 a minute from 15 boulders
	},
	# Upgrades of the arrow tower.
	# Built directly at Town Hall tier 3: arrow ammo, very long range, slow and heavy.
	"sniper": {
		"traits": ["pierce", "detect", "burn"],
		"name": "Sniper Tower", "base": "arrow", "upgrades": ["deadeye", "bombard"], "tier": 3,
		"desc": "Shoots very far at the toughest monster in range.",
		"cost": {},
		"ammo_item": SimBuilding.Item.FIRE_ARROW,
		"range": 7500, "damage": 760, "cooldown": 80, "projectile_speed": 520, "splash": 0,
		"shot_cost": 16,  # 30 ammo a minute
		"aim": "strongest",
	},
	# Built directly at tier 2: no damage, its pulse slows every monster around it. Ammo: minerals.
	"slow": {
		"traits": ["detect"],
		"name": "Slow Tower", "base": "slow", "upgrades": ["frost", "tremor"], "tier": 2,
		"desc": "Pulses magic that slows every monster nearby. No damage.",
		"cost": {},
		"ammo_item": SimBuilding.Item.MINERAL,
		"range": 3000, "damage": 0, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 4,  # 3 pulses per mineral
		"pulse": true, "slow_pct": 30, "slow_ticks": 60,
	},
	# Built directly at tier 4: no damage and no ammo, but a filled water pipe beside it. Its jet
	# washes monsters back along the road.
	"water": {
		"name": "Water Cannon", "base": "water", "upgrades": ["steam", "tide"], "tier": 4,
		"desc": "Washes monsters back along the road. Needs a water pipe.",
		"cost": {},
		"ammo_item": SimBuilding.Item.NONE,
		"range": 4500, "damage": 0, "cooldown": 90, "projectile_speed": 0, "splash": 2000,
		"wash": 2500,  # units back along the road; Armored ones and bosses half as far
	},
	# Its two upgrades strike anything, whether it can be washed back or not.
	"steam": {
		"traits": ["pierce"],
		"name": "Steam Cannon", "base": "water", "upgrades": [], "tier": 5,
		"desc": "A scalding jet that burns all it hits. Needs a water pipe.",
		"cost": {SimBuilding.Item.MINERAL: 60, SimBuilding.Item.STEEL: 20},
		"ammo_item": SimBuilding.Item.NONE,
		"range": 4500, "damage": 850, "cooldown": 45, "projectile_speed": 0, "splash": 1500,
		"wash": 500,
	},
	"tide": {
		"traits": ["detect"],
		"name": "Tide Cannon", "base": "water", "upgrades": [], "tier": 5,
		"desc": "Drenches monsters: every tower hurts them more. Needs a water pipe.",
		"cost": {SimBuilding.Item.MINERAL: 60, SimBuilding.Item.AETHER: 20},
		"ammo_item": SimBuilding.Item.NONE,
		"range": 5000, "damage": 0, "cooldown": 60, "projectile_speed": 0, "splash": 2400,
		"wash": 2500, "soak_pct": 30, "soak_ticks": 150,
	},
	# Built directly at tier 5: chain lightning. Ammo: aether.
	"storm": {
		"traits": ["burn", "arcane"],
		"name": "Storm Tower", "base": "storm", "upgrades": ["tempest", "thunder"], "tier": 5,
		"desc": "A tornado that tears through every monster on its way.",
		"cost": {},
		"ammo_item": SimBuilding.Item.AETHER_ENERGY,  # from aether powder in the Arcane Ammo Factory
		"range": 5500, "damage": 800, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 8, "chain": 5,  # 30 ammo a minute: whole numbers that divide a mine's 120
	},
	# Built directly at tier 5: no attack. Boosts every tower in its range in one stat the
	# player picks (aura_focus): damage, attack speed or range. Needs no ammo.
	"aura": {
		"traits": ["detect"],
		"name": "Aura Tower", "base": "aura", "upgrades": [], "tier": 5,
		"desc": "Boosts nearby towers: damage, attack speed or range.",
		"cost": {},
		"ammo_item": SimBuilding.Item.NONE,
		"range": 4500, "damage": 0, "cooldown": 30, "projectile_speed": 0, "splash": 0,
		"aura": true,
	},
	"volley": {
		"name": "Volley Tower", "base": "arrow", "upgrades": [],
		"desc": "Quick bursts of two arrows, each hitting two monsters. Short range.",
		"cost": {SimBuilding.Item.MINERAL: 15},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 3200, "damage": 30, "cooldown": 25, "projectile_speed": 360, "splash": 0,
		"shot_cost": 1.5, "hits": 2, "burst": 2, "burst_gap": 5,  # 15 ammo a minute: whole numbers that divide a mine's 120
	},
	# Upgrades of the splash tower.
	"trebuchet": {
		"traits": ["pierce"],
		"name": "Trebuchet", "base": "splash", "upgrades": [],
		"desc": "Hurls huge boulders across the whole map, but cannot hit monsters close to it.",
		"cost": {SimBuilding.Item.MINERAL: 20},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 8000, "damage": 260, "cooldown": 150, "projectile_speed": 150, "splash": 2300,
		"min_range": 2500,
		"shot_cost": 15,
	},
	"rockfall": {
		"traits": ["pierce"],
		"name": "Cannon Tower", "base": "splash", "upgrades": [],
		"desc": "A squat cannon: short range, but rapid cannonballs that burst over a wide area.",
		"cost": {SimBuilding.Item.MINERAL: 20},
		"ammo_item": SimBuilding.Item.BOULDER,
		"range": 3000, "damage": 61, "cooldown": 40, "projectile_speed": 220, "splash": 2600,
		"shot_cost": 4,  # 15 ammo a minute: whole numbers that divide a mine's 120
	},
	# Second upgrades: every tower has two paths.
	"ranger": {
		"traits": ["pierce"],
		"name": "Ranger Tower", "base": "arrow", "upgrades": [],
		"desc": "Longbows: heavy arrows that reach much further, at a steady pace.",
		"cost": {SimBuilding.Item.MINERAL: 15},
		"ammo_item": SimBuilding.Item.ARROW,
		"range": 5800, "damage": 167, "cooldown": 60, "projectile_speed": 380, "splash": 0,
		"shot_cost": 6,  # 15 ammo a minute: whole numbers that divide a mine's 120
	},
	"deadeye": {
		"traits": ["pierce", "detect", "burn"],
		"name": "Deadeye", "base": "arrow", "upgrades": [], "tier": 4,
		"desc": "A marksman with a colossal rifle: one shot across the whole map at the toughest monster.",
		"cost": {SimBuilding.Item.MINERAL: 40},
		"ammo_item": SimBuilding.Item.FIRE_ARROW,
		"range": 11000, "damage": 2800, "cooldown": 135, "projectile_speed": 650, "splash": 0,
		"shot_cost": 27,
		"aim": "strongest",
	},
	"bombard": {
		"traits": ["burn"],
		"name": "Splitshot", "base": "arrow", "upgrades": [], "tier": 4,
		"desc": "Fires three arrows at once, each at its own monster.",
		"cost": {SimBuilding.Item.MINERAL: 40},
		"ammo_item": SimBuilding.Item.FIRE_ARROW,
		"range": 6000, "damage": 290, "cooldown": 45, "projectile_speed": 420, "splash": 0,
		"shot_cost": 9,
		"min_range": 0,
		"hits": 3,
	},
	"frost": {
		"traits": ["detect", "arcane"],
		"name": "Frost Spire", "base": "slow", "upgrades": [], "tier": 3,
		"desc": "A deeper chill over a wider area: monsters crawl at a third of their speed.",
		"cost": {SimBuilding.Item.MINERAL: 25},
		"ammo_item": SimBuilding.Item.MINERAL,
		"range": 4000, "damage": 0, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 4, "pulse": true, "slow_pct": 65, "slow_ticks": 75,
	},
	"tremor": {
		"traits": ["detect", "burn"],
		"name": "Tremor Tower", "base": "slow", "upgrades": [], "tier": 3,
		"desc": "Sends out a shock wave: slows a little and hurts every monster nearby.",
		"cost": {SimBuilding.Item.MINERAL: 25},
		"ammo_item": SimBuilding.Item.MINERAL,
		"range": 3200, "damage": 80, "cooldown": 45, "projectile_speed": 0, "splash": 0,
		"shot_cost": 4.5, "pulse": true, "slow_pct": 25, "slow_ticks": 45,
	},
	"tempest": {
		"traits": ["pierce", "burn", "arcane"],
		"name": "Laser", "base": "storm", "upgrades": [], "tier": 5,
		"desc": "A pink beam that burns one monster at a time.",
		"cost": {SimBuilding.Item.AETHER_GLASS: 40},  # aether powder
		"ammo_item": SimBuilding.Item.AETHER_ENERGY,  # from aether powder in the Arcane Ammo Factory
		# One monster at a time, for the toughest: almost twice what each of the Thunder Spire's three gets.
		"range": 5500, "damage": 1800, "cooldown": 40, "projectile_speed": 0, "splash": 0,
		"shot_cost": 8, "chain": 1,  # 30 ammo a minute: whole numbers that divide a mine's 120
	},
	"thunder": {
		"traits": ["pierce", "arcane"],
		"name": "Thunder Spire", "base": "storm", "upgrades": [], "tier": 5,
		"desc": "Huge bolts that strike the toughest monster first and jump to only two more, but each one hits like a hammer.",
		"cost": {SimBuilding.Item.AETHER: 50},
		"ammo_item": SimBuilding.Item.AETHER_ENERGY,  # from aether powder in the Arcane Ammo Factory
		"range": 6500, "damage": 1500, "cooldown": 60, "projectile_speed": 0, "splash": 0,
		"shot_cost": 12, "chain": 3,
		"aim": "strongest",
	},
}


## Is it something that another tower is upgraded to?
static func is_upgrade(type: String) -> bool:
	for from: Dictionary in TYPES.values():
		if type in from.get("upgrades", []):
			return true
	return false
