class_name SimWaves
extends RefCounted
## Wave data and schedule. Waves arrive on a timer regardless of what the player does:
## wave i starts at (first wave) + i * WAVE_GAP_TICKS, and can therefore overlap
## the previous wave if it has not been cleared.
##
## Each wave: {name, hp, speed (units/tick), count, interval (ticks between monsters)}.
## The look (color/size) is decided in the view based on the wave's index.

const PREP_TICKS := 3 * 60 * 30  ## longest build time before the first wave (3 min at 30 ticks/s)
const COUNTDOWN_TICKS := 5 * 30  ## "5, 4, 3, 2, 1" before the first wave once it is triggered
## The first wave is also triggered early once the player is clearly ready:
const FENCES_TO_START := 10
const BELTS_TO_START := 20
const WAVE_GAP_TICKS := 35 * 30  ## time between wave starts (35 s)


static func default_waves() -> Array[Dictionary]:
	# Sizes vary from 5 to 20 monsters; total HP (hp × count) follows the same curve as
	# before, so small waves are a few tough monsters and big waves many weak ones.
	return [
		{"name": "Crawler",  "hp": 85,   "speed": 50,  "count": 15, "interval": 30},
		{"name": "Runner",   "hp": 100,  "speed": 80,  "count": 20, "interval": 20},
		{"name": "Shell",    "hp": 460,  "speed": 45,  "count": 8,  "interval": 50},
		{"name": "Swarm",    "hp": 120,  "speed": 90,  "count": 20, "interval": 12},
		{"name": "Beast",    "hp": 1860, "speed": 40,  "count": 5,  "interval": 70},
		{"name": "Hunter",   "hp": 405,  "speed": 85,  "count": 20, "interval": 18},
		{"name": "Colossus", "hp": 3100, "speed": 35,  "count": 6,  "interval": 80},
		{"name": "Wraith",   "hp": 750,  "speed": 105, "count": 20, "interval": 15},
		{"name": "Titan",    "hp": 6600, "speed": 40,  "count": 5,  "interval": 80},
		# Boss: one huge monster; letting it through costs 5 lives.
		{"name": "Warlord",  "hp": 40000, "speed": 28, "count": 1,  "interval": 30, "boss": true, "lives": 5},
		{"name": "Ravager",  "hp": 1500, "speed": 65,  "count": 20, "interval": 22},
		{"name": "Behemoth", "hp": 8500, "speed": 35,  "count": 5,  "interval": 90},
		{"name": "Phantom",  "hp": 2200, "speed": 75,  "count": 20, "interval": 20},
		{"name": "Juggernaut", "hp": 7200, "speed": 40, "count": 8, "interval": 70},
		{"name": "Dread",    "hp": 4500, "speed": 55,  "count": 15, "interval": 40},
		{"name": "Ghoul",    "hp": 3800, "speed": 60,  "count": 20, "interval": 18},
		{"name": "Brute",    "hp": 14000, "speed": 35, "count": 6,  "interval": 80},
		{"name": "Shade",    "hp": 3400, "speed": 85,  "count": 20, "interval": 16},
		{"name": "Ravenous", "hp": 6500, "speed": 55,  "count": 15, "interval": 35},
		{"name": "Overlord", "hp": 120000, "speed": 26, "count": 1, "interval": 30, "boss": true, "lives": 10},
	]

