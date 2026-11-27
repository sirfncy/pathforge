class_name SimWaves
extends RefCounted
## Wave data and schedule. Waves arrive on a timer regardless of what the player does:
## wave i starts at (first wave) + i * WAVE_GAP_TICKS, and can therefore overlap
## the previous wave if it has not been cleared.
##
## Each wave: {name, hp, speed (units/tick), count, interval (ticks between monsters)}.
## The look (color/size) is decided in the view based on the wave's index.

const PREP_TICKS := 5 * 60 * 30  ## longest build time before the first wave (5 min at 30 ticks/s)
const TOWERS_TO_START := 3  ## a real game: the first wave is called once this many towers stand
const START_COUNTDOWN_TICKS := 30 * 30  ## ... and comes 30 s after that
const COUNTDOWN_TICKS := 5 * 30  ## "5, 4, 3, 2, 1" before the first wave once it is triggered
## The first wave is also triggered early once the player is clearly ready:
const FENCES_TO_START := 10
const BELTS_TO_START := 20
const WAVE_GAP_TICKS := 35 * 30  ## time between wave starts (35 s)


static func default_waves() -> Array[Dictionary]:
	# Sizes vary from 5 to 20 monsters; total HP (hp × count) follows the same curve as
	# before, so small waves are a few tough monsters and big waves many weak ones.
	return [
		{"name": "Crawler",  "hp": 45,   "speed": 40,  "count": 9,  "interval": 40},
		{"name": "Runner",   "hp": 60,  "speed": 70,  "count": 16, "interval": 22},
		{"name": "Shell",    "hp": 240,  "speed": 42,  "count": 8,  "interval": 55},
		{"name": "Swarm",    "hp": 80,  "speed": 85,  "count": 18, "interval": 14},
		{"name": "Beast",    "hp": 850,  "speed": 40,  "count": 5,  "interval": 70},
		{"name": "Hunter",   "hp": 345,  "speed": 85,  "count": 20, "interval": 18},
		{"name": "Colossus", "hp": 2635, "speed": 35,  "count": 6,  "interval": 80},
		{"name": "Wraith",   "hp": 640,  "speed": 105, "count": 20, "interval": 15},
		{"name": "Titan",    "hp": 5610, "speed": 40,  "count": 5,  "interval": 80},
		# Boss: one huge monster; letting it through costs 5 lives.
		{"name": "Warlord",  "hp": 34000, "speed": 28, "count": 1,  "interval": 30, "boss": true, "lives": 5},
		{"name": "Ravager",  "hp": 1275, "speed": 65,  "count": 20, "interval": 22},
		{"name": "Behemoth", "hp": 7225, "speed": 35,  "count": 5,  "interval": 90},
		{"name": "Phantom",  "hp": 1870, "speed": 75,  "count": 20, "interval": 20},
		{"name": "Juggernaut", "hp": 6120, "speed": 40, "count": 8, "interval": 70},
		{"name": "Dread",    "hp": 3825, "speed": 55,  "count": 15, "interval": 40},
		{"name": "Ghoul",    "hp": 3230, "speed": 60,  "count": 20, "interval": 18},
		{"name": "Brute",    "hp": 11900, "speed": 35, "count": 6,  "interval": 80},
		{"name": "Shade",    "hp": 2890, "speed": 85,  "count": 20, "interval": 16},
		{"name": "Ravenous", "hp": 5525, "speed": 55,  "count": 15, "interval": 35},
		{"name": "Overlord", "hp": 102000, "speed": 26, "count": 1, "interval": 30, "boss": true, "lives": 10},
	]

