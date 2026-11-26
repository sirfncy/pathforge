class_name SimWaves
extends RefCounted
## Wave data and schedule. Waves arrive on a timer regardless of what the player does:
## wave i starts at PREP_TICKS + i * WAVE_GAP_TICKS, and can therefore overlap
## the previous wave if it has not been cleared.
##
## Each wave: {name, hp, speed (units/tick), count, interval (ticks between monsters)}.
## The look (color/size) is decided in the view based on the wave's index.

const PREP_TICKS := 30 * 30      ## build time before the first wave (30 s at 30 ticks/s)
const WAVE_GAP_TICKS := 35 * 30  ## time between wave starts (35 s)


static func default_waves() -> Array[Dictionary]:
	return [
		{"name": "Crawler",      "hp": 130,   "speed": 50,  "count": 15, "interval": 30},
		{"name": "Runner",    "hp": 140,   "speed": 80,  "count": 15, "interval": 24},
		{"name": "Shell",      "hp": 340,  "speed": 45,  "count": 15, "interval": 30},
		{"name": "Swarm",     "hp": 200,  "speed": 90,  "count": 15, "interval": 15},
		{"name": "Beast",      "hp": 620,  "speed": 40,  "count": 15, "interval": 36},
		{"name": "Hunter",    "hp": 540,  "speed": 85,  "count": 15, "interval": 24},
		{"name": "Colossus",    "hp": 1250, "speed": 35,  "count": 15, "interval": 40},
		{"name": "Wraith",     "hp": 1000,  "speed": 105, "count": 15, "interval": 20},
		{"name": "Titan",     "hp": 2200, "speed": 40,  "count": 15, "interval": 40},
		{"name": "Overlord", "hp": 2500, "speed": 55,  "count": 15, "interval": 36},
	]

