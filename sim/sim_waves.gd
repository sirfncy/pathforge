class_name SimWaves
extends RefCounted
## Wave data and schedule. Waves arrive on a timer regardless of what the player does:
## a wave starts WAVE_GAP_TICKS after the one before it, and can therefore overlap it if that
## has not been cleared; once it has, the next one comes after BREATH_TICKS.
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
const WAVE_GAP_TICKS := 90 * 30  ## time between wave starts (90 s), at the most ...
const BREATH_TICKS := 10 * 30    ## ... for when a wave is beaten the next one comes so soon after


## Calling the next wave early pays. For the first seconds after the last monster has
## fallen it pays the most, then less and less, and in the end nothing: waiting is free, but no more.
const EARLY_FULL_TICKS := 10 * 30
const EARLY_GONE_TICKS := 90 * 30


const _I := SimBuilding.Item
## What calling a wave early brings, from wave 2 on: plain goods at first, then rarer and rarer ones,
## and in the end an item (ITEM) or a life (LIFE). After the last the final five come round again.
const ITEM := -1
const LIFE := -2
const EARLY: Array[Array] = [
	[_I.WOOD, 20], [_I.STONE, 20], [_I.WOOD, 40], [_I.STONE, 40], [_I.MINERAL, 12],  # wave 2–6
	[_I.WOOD, 70], [_I.MINERAL, 20], [_I.STONE, 80], [_I.MINERAL, 30], [_I.IRON, 40],  # –11
	[_I.MINERAL, 40], [_I.IRON, 60], [_I.IRON_BAR, 30], [_I.MINERAL, 70], [_I.IRON_BAR, 45],  # –16
	[_I.STEEL, 30], [_I.MINERAL, 100], [_I.STEEL, 45], [_I.AETHER, 50], [_I.STEEL, 60],  # –21
	[_I.AETHER, 80], [_I.AETHER_GLASS, 50], [ITEM, 1], [_I.AETHER, 120], [_I.STEEL, 100],  # –26
	[ITEM, 1], [_I.AETHER_GLASS, 90], [ITEM, 1], [LIFE, 1],  # –30
	[_I.STEEL, 140], [ITEM, 1], [_I.AETHER_GLASS, 120], [ITEM, 1], [LIFE, 1],
]


## The most that calling wave number n early can bring: [what, how many] (1 = the first wave: nothing).
static func early_prize(n: int) -> Array:
	if n < 2:
		return [SimBuilding.Item.NONE, 0]
	return EARLY[n - 2] if n - 2 < EARLY.size() else EARLY[EARLY.size() - 5 + (n - 2 - EARLY.size()) % 5]


## Endless games: past the written waves the last twenty come round again, but each is as big as
## the one in the same place ten waves earlier, times GROWTH to the tenth. So the monsters keep
## growing at the pace they had, until they win.
const GROWTH := 1.107

## Each step of difficulty gives the monsters so many % more health: an eighth of it in the first
## wave, two in the second, and all of it from the eighth on. A base of a few towers has no way to
## answer all of it at once.
const TOUGHER := 20
const TOUGHER_BY := 8


## The health of a monster in wave i, written hp, on that difficulty.
static func health(hp: int, i: int, difficulty: int) -> int:
	return hp * (100 * TOUGHER_BY + TOUGHER * difficulty * mini(i + 1, TOUGHER_BY)) / (100 * TOUGHER_BY)


## The second gate. It begins to open when the wave before GATE_SEEN is beaten, and from wave
## GATE_OPENS on some of the monsters come out of it.
const GATE_SEEN := 18
const GATE_OPENS := 21


## Which gate a monster comes out of, the n-th (from 0) of wave i (from 0). In the first wave with two
## gates every fifth takes the new one, no more than four: missing them is a lesson and not the end.
## After that every other does. A boss always comes out of the old one.
static func gate_of(i: int, n: int) -> int:
	if i + 1 < GATE_OPENS:
		return 0
	return int(n % 5 == 4) if i + 1 == GATE_OPENS else n % 2


## In a wave with healers every seventh is one, and another in between: in turn among those that
## come out of either gate.
static func is_healer(w: Dictionary, n: int) -> bool:
	return n % 7 in [2, 5] and "mend" in w.get("traits", [])


static func healers(w: Dictionary) -> int:
	var many := 0
	for n in w.count:
		many += int(is_healer(w, n))
	return many


## The traits of one monster of a wave: only the healers heal, the young that came out of one that
## split do not split again, and those that a boss calls have none.
static func traits_of(w: Dictionary, healer: bool, young: bool) -> Array:
	if young and w.get("boss", false):
		return []
	return w.get("traits", []).filter(func(t: String) -> bool: return (t != "mend" or healer) and (t != "split" or not young))


const MEND_WORTH := 1.3  ## what the healers' work adds to a wave (measured with tests/balance.gd)


## What a boss's tricks add to it (measured likewise).
const TRICK_WORTH := {"roar": 1.25, "brood": 1.4, "ward": 1.1}


## All the health there is to beat in a wave, in hit points as written: with what comes out of those
## that split, and what healers and a boss's tricks add.
static func whole(w: Dictionary) -> float:
	var all: float = w.hp * (w.count + healers(w) * (SimTraits.HEALER_HP - 100) / 100.0)
	for trick: String in TRICK_WORTH:
		if trick in w.get("traits", []):
			all *= TRICK_WORTH[trick]
	if "split" in w.get("traits", []):
		all *= 1.0 + SimTraits.SPLIT_INTO * SimTraits.SPLIT_HP / 100.0
	return all * MEND_WORTH if "mend" in w.get("traits", []) else all


static func endless_wave(i: int) -> Dictionary:
	var base: Array[Dictionary] = default_waves()
	if i < base.size():
		return base[i]
	var w: Dictionary = base[10 + (i - 30) % 20].duplicate()
	var like: Dictionary = base[20 + i % 10]
	var lap := (i - 30) / 20 + 1
	if w.get("boss", false):  # it has learnt the trick of the one before it too, and in the end all three
		var own: int = SimTraits.TRICKS.find(w.traits[-1])
		w.traits = w.traits.slice(0, -1) + SimTraits.TRICKS.slice(0 if lap > 1 else own - 1, 3 if lap > 1 else own + 1)
	w.hp = int(whole(like) * w.hp / whole(w) * pow(GROWTH, i / 10 * 10 - 20))
	if not w.get("boss", false):
		w.count += 2 * lap
	w.name = "%s %s" % [w.name, ["", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"][mini(lap, 9)]]
	return w


static func default_waves() -> Array[Dictionary]:
	# 30 waves. Every 10th is a boss: one huge monster with a trick of its own; letting it through costs 5 lives.
	return [
		{"name": "Crawler", "hp": 160, "speed": 42, "count": 12, "interval": 26},
		{"name": "Runner", "hp": 140, "speed": 68, "count": 14, "interval": 17},
		{"name": "Shell", "hp": 285, "speed": 44, "count": 10, "interval": 50, "traits": ["armored"]},
		{"name": "Swarm", "hp": 145, "speed": 85, "count": 18, "interval": 13},  # met without tier 2
		{"name": "Beast", "hp": 850, "speed": 40, "count": 7, "interval": 70},
		{"name": "Hunter", "hp": 235, "speed": 85, "count": 22, "interval": 16},
		{"name": "Colossus", "hp": 1400, "speed": 36, "count": 7, "interval": 75, "traits": ["armored"]},
		{"name": "Wraith", "hp": 290, "speed": 105, "count": 8, "interval": 30, "traits": ["stealth"]},  # the first Stealth: fewer than START_LIVES, so missing it is a lesson and not the end
		{"name": "Titan", "hp": 3500, "speed": 40, "count": 6, "interval": 75, "traits": ["armored"]},
		{"name": "Warlord", "hp": 12500, "speed": 28, "count": 1, "interval": 30, "boss": true, "lives": 5, "traits": ["armored", "roar"]},
		{"name": "Ravager", "hp": 720, "speed": 65, "count": 22, "interval": 22, "traits": ["split"]},
		{"name": "Behemoth", "hp": 10000, "speed": 35, "count": 6, "interval": 90, "traits": ["regen"]},
		{"name": "Phantom", "hp": 2800, "speed": 75, "count": 22, "interval": 20, "traits": ["stealth"]},
		{"name": "Juggernaut", "hp": 13000, "speed": 40, "count": 8, "interval": 70, "traits": ["armored", "immune"]},
		{"name": "Dread", "hp": 7500, "speed": 55, "count": 16, "interval": 40, "traits": ["regen"]},
		{"name": "Zombie", "hp": 4600, "speed": 45, "count": 34, "interval": 15, "traits": ["regen"]},
		{"name": "Brute", "hp": 19000, "speed": 35, "count": 7, "interval": 80, "traits": ["armored", "mend"]},
		{"name": "Shade", "hp": 11000, "speed": 85, "count": 22, "interval": 16, "traits": ["stealth"]},
		{"name": "Ravenous", "hp": 20000, "speed": 55, "count": 16, "interval": 35, "traits": ["regen", "immune"]},
		{"name": "Overlord", "hp": 220000, "speed": 26, "count": 1, "interval": 30, "boss": true, "lives": 5, "traits": ["armored", "regen", "brood"]},
		{"name": "Marauder", "hp": 30000, "speed": 70, "count": 22, "interval": 20, "traits": ["immune"]},
		{"name": "Gorger", "hp": 135000, "speed": 36, "count": 7, "interval": 80, "traits": ["armored", "regen"]},
		{"name": "Revenant", "hp": 31000, "speed": 85, "count": 24, "interval": 16, "traits": ["stealth", "regen"]},
		{"name": "Ironhide", "hp": 98000, "speed": 42, "count": 10, "interval": 60, "traits": ["armored", "immune", "mend"]},
		{"name": "Banshee", "hp": 53000, "speed": 95, "count": 24, "interval": 14, "traits": ["stealth", "immune"]},
		{"name": "Hellhound", "hp": 70000, "speed": 80, "count": 20, "interval": 18, "traits": ["immune", "regen"]},
		{"name": "Abomination", "hp": 150000, "speed": 34, "count": 7, "interval": 85, "traits": ["armored", "regen", "split"]},
		{"name": "Nightstalker", "hp": 67000, "speed": 90, "count": 26, "interval": 15, "traits": ["stealth"]},
		{"name": "Doombringer", "hp": 138000, "speed": 45, "count": 12, "interval": 55, "traits": ["armored", "immune", "mend"]},
		{"name": "Archfiend", "hp": 2150000, "speed": 24, "count": 1, "interval": 30, "boss": true, "lives": 5, "traits": ["armored", "immune", "regen", "ward"]},  # a boss's trick comes last
	]
