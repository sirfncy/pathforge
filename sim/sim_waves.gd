class_name SimWaves
extends RefCounted
## Vågornas data och tidsschema. Vågorna kommer på tid oavsett vad spelaren gör:
## våg i startar vid PREP_TICKS + i * WAVE_GAP_TICKS, och kan alltså överlappa
## föregående våg om den inte är avklarad.
##
## Varje våg: {name, hp, speed (enheter/tick), count, interval (ticks mellan monster)}.
## Utseendet (färg/storlek) bestäms i visningen utifrån vågens index.

const PREP_TICKS := 30 * 30      ## byggtid före första vågen (30 s vid 30 ticks/s)
const WAVE_GAP_TICKS := 35 * 30  ## tid mellan vågstarter (35 s)


static func default_waves() -> Array[Dictionary]:
	return [
		{"name": "Kryp",      "hp": 130,   "speed": 50,  "count": 15, "interval": 30},
		{"name": "Löpare",    "hp": 140,   "speed": 80,  "count": 15, "interval": 24},
		{"name": "Skal",      "hp": 340,  "speed": 45,  "count": 15, "interval": 30},
		{"name": "Svärm",     "hp": 200,  "speed": 90,  "count": 15, "interval": 15},
		{"name": "Best",      "hp": 620,  "speed": 40,  "count": 15, "interval": 36},
		{"name": "Jägare",    "hp": 540,  "speed": 85,  "count": 15, "interval": 24},
		{"name": "Koloss",    "hp": 1250, "speed": 35,  "count": 15, "interval": 40},
		{"name": "Spöke",     "hp": 1000,  "speed": 105, "count": 15, "interval": 20},
		{"name": "Titan",     "hp": 2200, "speed": 40,  "count": 15, "interval": 40},
		{"name": "Överherre", "hp": 2500, "speed": 55,  "count": 15, "interval": 36},
	]

