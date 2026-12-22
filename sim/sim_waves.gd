class_name SimWaves
extends RefCounted
## Wave data and schedule. Waves arrive on a timer regardless of what the player does:
## wave i starts at (first wave) + i * WAVE_GAP_TICKS, and can therefore overlap
## the previous wave if it has not been cleared.
##
## Each wave: {name, hp, speed (units/tick), count, interval (ticks between monsters)},
## optionally "traits" (SimTraits.MONSTER). A trait first shows up only after the tower that
## beats it can be built: Pierce at tier 1, Detect at tier 2 (wave 8), Burn and Arcane at tier 3 (wave 12+).
## The look (color/size) is decided in the view based on the wave's index.

const PREP_TICKS := 5 * 60 * 30  ## longest build time before the first wave (5 min at 30 ticks/s)
const START_COUNTDOWN_TICKS := 60 * 30  ## ... and comes 60 s after that
const COUNTDOWN_TICKS := 5 * 30  ## "5, 4, 3, 2, 1" before the first wave once it is triggered
## The first wave is also triggered early once the player is clearly ready:
const FENCES_TO_START := 10
const BELTS_TO_START := 20
const WAVE_GAP_TICKS := 90 * 30  ## time between wave starts (90 s)


## Endless games: wave i past the written ones repeats the 30-wave cycle, each round of it
## far tougher (×2.5 health) and a little bigger, so the monsters grow until they win.
static func endless_wave(i: int) -> Dictionary:
	var base: Array[Dictionary] = default_waves()
	var w: Dictionary = base[i % base.size()].duplicate()
	var round_n := i / base.size()
	w.hp = int(w.hp * pow(2.5, round_n))
	if not w.get("boss", false):
		w.count = w.count + 2 * round_n
	w.name = "%s %s" % [w.name, ["", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][mini(round_n, 9)]] if round_n > 0 else w.name
	return w


static func default_waves() -> Array[Dictionary]:
	# 30 waves. Every 10th is a boss: one huge monster; letting it through costs 5 lives.
	return [
		{"name": "Crawler", "hp": 160, "speed": 42, "count": 12, "interval": 26},
		{"name": "Runner", "hp": 140, "speed": 68, "count": 14, "interval": 17},
		{"name": "Shell", "hp": 320, "speed": 44, "count": 10, "interval": 50, "traits": ["armored"]},
		{"name": "Swarm", "hp": 165, "speed": 85, "count": 18, "interval": 13},  # a little easier
		{"name": "Beast", "hp": 720, "speed": 40, "count": 7, "interval": 70},  # a little harder
		{"name": "Hunter", "hp": 210, "speed": 85, "count": 22, "interval": 16},
		{"name": "Colossus", "hp": 1100, "speed": 36, "count": 7, "interval": 75, "traits": ["armored"]},
		{"name": "Wraith", "hp": 290, "speed": 105, "count": 8, "interval": 30, "traits": ["stealth"]},  # the first Stealth: fewer than START_LIVES, so missing it is a lesson and not the end
		{"name": "Titan", "hp": 2400, "speed": 40, "count": 6, "interval": 75, "traits": ["armored"]},
		{"name": "Warlord", "hp": 16000, "speed": 28, "count": 1, "interval": 30, "boss": true, "lives": 5, "traits": ["armored"]},
		{"name": "Ravager", "hp": 450, "speed": 65, "count": 22, "interval": 22},
		{"name": "Behemoth", "hp": 2600, "speed": 35, "count": 6, "interval": 90, "traits": ["regen"]},
		{"name": "Phantom", "hp": 650, "speed": 75, "count": 22, "interval": 20, "traits": ["stealth"]},
		{"name": "Juggernaut", "hp": 2200, "speed": 40, "count": 8, "interval": 70, "traits": ["armored", "immune"]},
		{"name": "Dread", "hp": 1400, "speed": 55, "count": 16, "interval": 40, "traits": ["regen"]},
		{"name": "Ghoul", "hp": 1100, "speed": 60, "count": 22, "interval": 18, "traits": ["regen"]},
		{"name": "Brute", "hp": 4200, "speed": 35, "count": 7, "interval": 80, "traits": ["armored"]},
		{"name": "Shade", "hp": 1000, "speed": 85, "count": 22, "interval": 16, "traits": ["stealth"]},
		{"name": "Ravenous", "hp": 1900, "speed": 55, "count": 16, "interval": 35, "traits": ["regen", "immune"]},
		{"name": "Overlord", "hp": 40000, "speed": 26, "count": 1, "interval": 30, "boss": true, "lives": 5, "traits": ["armored", "regen"]},
		{"name": "Marauder", "hp": 1500, "speed": 70, "count": 22, "interval": 20, "traits": ["immune"]},
		{"name": "Gorger", "hp": 5500, "speed": 36, "count": 7, "interval": 80, "traits": ["armored", "regen"]},
		{"name": "Revenant", "hp": 1300, "speed": 85, "count": 24, "interval": 16, "traits": ["stealth", "regen"]},
		{"name": "Ironhide", "hp": 4500, "speed": 42, "count": 10, "interval": 60, "traits": ["armored", "immune"]},
		{"name": "Banshee", "hp": 1600, "speed": 95, "count": 24, "interval": 14, "traits": ["stealth", "immune"]},
		{"name": "Hellhound", "hp": 2200, "speed": 80, "count": 20, "interval": 18, "traits": ["immune", "regen"]},
		{"name": "Abomination", "hp": 8000, "speed": 34, "count": 7, "interval": 85, "traits": ["armored", "regen"]},
		{"name": "Nightstalker", "hp": 2000, "speed": 90, "count": 26, "interval": 15, "traits": ["stealth"]},
		{"name": "Doombringer", "hp": 6000, "speed": 45, "count": 12, "interval": 55, "traits": ["armored", "immune"]},
		{"name": "Archfiend", "hp": 100000, "speed": 24, "count": 1, "interval": 30, "boss": true, "lives": 5, "traits": ["armored", "immune", "regen"]},
	]
