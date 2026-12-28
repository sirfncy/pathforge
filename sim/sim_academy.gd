class_name SimAcademy
extends SimBuilding
## War Academy: researches what makes every tower better, one thing at a time, in a net of NODES that
## spreads out from its middle. A node can be researched once one beside it is known. It needs no belts:
## its price is taken from what the player has anywhere, and then it takes its time.
##
## Six lines run outward, each paid with one kind of goods to begin with and with more kinds the further
## out it gets; the first step of each is free. A ring ties them together halfway. Beyond two of them it
## goes on for ever (ENDLESS), each level a third dearer than the last.

const _W := SimBuilding.Item.WOOD
const _S := SimBuilding.Item.STONE
const _M := SimBuilding.Item.MINERAL
const _I := SimBuilding.Item.IRON
const _B := SimBuilding.Item.IRON_BAR
const _T := SimBuilding.Item.STEEL
const _A := SimBuilding.Item.AETHER
const _G := SimBuilding.Item.AETHER_GLASS

## id -> name, at (how far out, which way: 0–5 = its line, halves between them), gives {boon: how much},
## cost, seconds, by (the nodes beside it; "" = the middle).
## A boon is a stat for all towers, or with _arrow, _splash, _slow, _storm for one family (SimTower.boon).
const NODES := {
	"bow1": {"name": "Fletching", "at": [1, 0], "gives": {"damage_arrow": 8}, "cost": {}, "seconds": 40, "by": [""]},
	"bow2": {"name": "Quick Hands", "at": [2, 0], "gives": {"speed_arrow": 8}, "cost": {_W: 60}, "seconds": 60, "by": ["bow1"]},
	"bow3": {"name": "Barbed Tips", "at": [3, 0], "gives": {"damage_arrow": 12}, "cost": {_W: 140}, "seconds": 75, "by": ["bow2"]},
	"bow4": {"name": "Yew Bows", "at": [4, 0], "gives": {"range_arrow": 500}, "cost": {_W: 160, _M: 60}, "seconds": 90, "by": ["bow3"]},
	"bow5": {"name": "Twin Strings", "at": [5, 0], "gives": {"hits_arrow": 1}, "cost": {_W: 240, _M: 120, _T: 40}, "seconds": 120, "by": ["bow4"]},
	"smith1": {"name": "Whetstones", "at": [1, 1], "gives": {"damage": 4}, "cost": {}, "seconds": 40, "by": [""]},
	"smith2": {"name": "Oiled Gears", "at": [2, 1], "gives": {"speed": 5}, "cost": {_I: 60}, "seconds": 60, "by": ["smith1"]},
	"smith3": {"name": "Hardened Steel", "at": [3, 1], "gives": {"damage": 8}, "cost": {_I: 140}, "seconds": 75, "by": ["smith2"]},
	"smith4": {"name": "Drilled Crews", "at": [4, 1], "gives": {"speed": 8}, "cost": {_I: 120, _B: 60}, "seconds": 90, "by": ["smith3"]},
	"smith5": {"name": "Master Smiths", "at": [5, 1], "gives": {"damage": 15}, "cost": {_B: 90, _T: 90, _M: 100}, "seconds": 120, "by": ["smith4"]},
	"storm1": {"name": "Copper Rods", "at": [1, 2], "gives": {"damage_storm": 8}, "cost": {}, "seconds": 40, "by": [""]},
	"storm2": {"name": "Conductors", "at": [2, 2], "gives": {"speed_storm": 8}, "cost": {_A: 60}, "seconds": 60, "by": ["storm1"]},
	"storm3": {"name": "Charged Air", "at": [3, 2], "gives": {"damage_storm": 14}, "cost": {_A: 120}, "seconds": 75, "by": ["storm2"]},
	"storm4": {"name": "High Spires", "at": [4, 2], "gives": {"range_storm": 700}, "cost": {_A: 120, _M: 80}, "seconds": 90, "by": ["storm3"]},
	"storm5": {"name": "Thunderhead", "at": [5, 2], "gives": {"chain_storm": 1, "damage_storm": 12}, "cost": {_A: 160, _G: 80, _T: 60}, "seconds": 120, "by": ["storm4"]},
	"frost1": {"name": "Cold Springs", "at": [1, 3], "gives": {"range_slow": 400}, "cost": {}, "seconds": 40, "by": [""]},
	"frost2": {"name": "Runes", "at": [2, 3], "gives": {"magic": 10}, "cost": {_M: 50}, "seconds": 60, "by": ["frost1"]},
	"frost3": {"name": "Deep Chill", "at": [3, 3], "gives": {"slow": 8}, "cost": {_M: 100}, "seconds": 75, "by": ["frost2"]},
	"frost4": {"name": "Spellwrights", "at": [4, 3], "gives": {"magic": 15}, "cost": {_M: 140, _W: 80}, "seconds": 90, "by": ["frost3"]},
	"frost5": {"name": "Archmages", "at": [5, 3], "gives": {"magic": 30}, "cost": {_M: 200, _A: 80, _B: 40}, "seconds": 120, "by": ["frost4"]},
	"stone1": {"name": "Round Shot", "at": [1, 4], "gives": {"damage_splash": 8}, "cost": {}, "seconds": 40, "by": [""]},
	"stone2": {"name": "Winches", "at": [2, 4], "gives": {"speed_splash": 8}, "cost": {_S: 60}, "seconds": 60, "by": ["stone1"]},
	"stone3": {"name": "Heavy Shot", "at": [3, 4], "gives": {"damage_splash": 14}, "cost": {_S: 140}, "seconds": 75, "by": ["stone2"]},
	"stone4": {"name": "Long Arms", "at": [4, 4], "gives": {"range_splash": 500}, "cost": {_S: 160, _M: 60}, "seconds": 90, "by": ["stone3"]},
	"stone5": {"name": "Shrapnel", "at": [5, 4], "gives": {"splash": 25, "damage_splash": 15}, "cost": {_S: 240, _M: 120, _B: 40}, "seconds": 120, "by": ["stone4"]},
	"hearth1": {"name": "Old Hands", "at": [1, 5], "gives": {"level": 2}, "cost": {}, "seconds": 40, "by": [""]},
	"hearth2": {"name": "Watchmen", "at": [2, 5], "gives": {"life": 1}, "cost": {_W: 80}, "seconds": 60, "by": ["hearth1"]},
	"hearth3": {"name": "Veterans", "at": [3, 5], "gives": {"level": 3}, "cost": {_W: 150}, "seconds": 75, "by": ["hearth2"]},
	"hearth4": {"name": "Stone Houses", "at": [4, 5], "gives": {"life": 2}, "cost": {_W: 160, _S: 160}, "seconds": 90, "by": ["hearth3"]},
	"hearth5": {"name": "Legends", "at": [5, 5], "gives": {"level": 6}, "cost": {_W: 200, _S: 200, _M: 120}, "seconds": 120, "by": ["hearth4"]},
	# The ring that ties the lines together.
	"ring0": {"name": "Watchtowers", "at": [3.1, 0.5], "gives": {"range": 300}, "cost": {_W: 80, _I: 40}, "seconds": 75, "by": ["bow3", "smith3"]},
	"ring1": {"name": "Signal Horns", "at": [3.1, 1.5], "gives": {"speed": 5}, "cost": {_I: 80, _A: 40}, "seconds": 75, "by": ["smith3", "storm3"]},
	"ring2": {"name": "Star Charts", "at": [3.1, 2.5], "gives": {"range": 300}, "cost": {_A: 60, _M: 60}, "seconds": 75, "by": ["storm3", "frost3"]},
	"ring3": {"name": "War Paint", "at": [3.1, 3.5], "gives": {"damage": 6}, "cost": {_M: 60, _S: 80}, "seconds": 75, "by": ["frost3", "stone3"]},
	"ring4": {"name": "Beacons", "at": [3.1, 4.5], "gives": {"range": 300}, "cost": {_S: 80, _W: 80}, "seconds": 75, "by": ["stone3", "hearth3"]},
	"ring5": {"name": "Drums", "at": [3.1, 5.5], "gives": {"speed": 5}, "cost": {_W: 140}, "seconds": 75, "by": ["hearth3", "bow3"]},
	# These two never end.
	"edge": {"name": "Sharper Steel", "at": [6, 1], "gives": {"damage": 10}, "cost": {_T: 180, _M: 80}, "seconds": 75, "by": ["smith5"]},
	"pace": {"name": "Faster Hands", "at": [6, 0], "gives": {"speed": 8}, "cost": {_B: 135, _M: 80}, "seconds": 75, "by": ["bow5"]},
}
const ENDLESS: Array[String] = ["edge", "pace"]
const DEARER := [27, 20]  ## each level costs so much more than the last: 27/20 = 1.35 times
## What a boon does, for the player.
const BOONS := {
	"damage": "+%d %% damage", "speed": "%d %% faster", "range": "+%s tiles range", "hits": "+%d target", "chain": "+%d target",
	"splash": "+%d %% blast radius", "slow": "Slows %d %% more", "magic": "+%d %% damage with magic ammo",
	"level": "+%d %% damage per tower level", "life": "+%d life",
}
const FAMILY := {"arrow": "Arrow and Sniper Towers", "splash": "Splash Towers", "slow": "Slow Towers", "storm": "Storm Towers"}

var target := ""    ## what is being researched, "" = nothing
var left: int = 0   ## ticks before it is known ...
var whole: int = 0  ## ... of so many


## 2×2 tiles, like the factories.
func footprint() -> Array[Vector2i]:
	return SimArmory.footprint_at(cell, dir)


## Can it be researched, as far as the net goes?
static func is_open(node: String, known: Dictionary) -> bool:
	if not NODES.has(node) or (known.get(node, 0) > 0 and not node in ENDLESS):
		return false
	return NODES[node].by.any(func(n: String) -> bool: return n == "" or known.get(n, 0) > 0)


## What a node costs when so many levels of it are known.
static func cost(node: String, known := 0) -> Dictionary:
	var out: Dictionary = NODES[node].cost.duplicate()
	if known > 0:
		for item: int in out:
			var much: int = out[item] * 100
			for i in known:
				much = much * DEARER[0] / DEARER[1]
			out[item] = (much + 500) / 1000 * 10  # in tens
	return out


## All that the known nodes give together.
static func boons(known: Dictionary) -> Dictionary:
	var out := {}
	for node: String in known:
		if NODES.has(node):
			for boon: String in NODES[node].gives:
				out[boon] = out.get(boon, 0) + NODES[node].gives[boon] * known[node]
	return out


## What a node does, a line for each thing.
static func says(node: String) -> Array[String]:
	var out: Array[String] = []
	for boon: String in NODES[node].gives:
		var stat := boon.get_slice("_", 0)
		var much: int = NODES[node].gives[boon]
		var line: String = BOONS[stat] % ("%.1f" % (much / 1000.0) if stat == "range" else much)
		if stat == "life" and much > 1:
			line = "+%d lives" % much
		out.append(line + (": " + FAMILY[boon.get_slice("_", 1)] if boon.contains("_") else ""))
	return out


func state() -> Array:
	return [id, cell, dir, target, left]
