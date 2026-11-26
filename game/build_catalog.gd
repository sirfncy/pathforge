class_name BuildCatalog
extends RefCounted
## Allt spelaren kan bygga, i den ordning det visas i byggmenyn.
## id används för ikoner och val; kind/tower skickas till simuleringen.

const ENTRIES: Array[Dictionary] = [
	{"id": "gun", "name": "Gevärstorn", "kind": SimGrid.Cell.TOWER, "tower": "gun", "key": KEY_1,
		"desc": "Skjuter pilar mot monstret närmast utgången. Tar ammo från band."},
	{"id": "cannon", "name": "Kanontorn", "kind": SimGrid.Cell.TOWER, "tower": "cannon", "key": KEY_2,
		"desc": "Långsamma kanonkulor som skadar alla monster runt träffen. Tar granater."},
	{"id": "fence", "name": "Staket", "kind": SimGrid.Cell.FENCE, "tower": "", "key": KEY_3,
		"desc": "Förlänger monstrens väg. Kan aldrig stänga den helt. Dra för att bygga en rad."},
	{"id": "belt", "name": "Band", "kind": SimGrid.Cell.BELT, "tower": "", "key": KEY_4,
		"desc": "Flyttar råvaror och ammo. Dra för att bygga; riktningen följer musen."},
	{"id": "miner", "name": "Gruva", "kind": SimGrid.Cell.MINER, "tower": "", "key": KEY_5,
		"desc": "Byggs på en nod och bryter mineraler eller metall åt det håll den pekar."},
	{"id": "factory", "name": "Fabrik", "kind": SimGrid.Cell.FACTORY, "tower": "", "key": KEY_6,
		"desc": "Gör om råvaror till ammo. Klicka på fabriken och välj recept i panelen."},
]

const ITEM_NAMES := {
	SimBuilding.Item.MINERAL: "Mineraler", SimBuilding.Item.METAL: "Metall",
	SimBuilding.Item.AMMO: "Ammo", SimBuilding.Item.SHELL: "Granater",
}
## Nyckel för ikonen till ett föremål.
const ITEM_ICON := {
	SimBuilding.Item.MINERAL: "item_mineral", SimBuilding.Item.METAL: "item_metal",
	SimBuilding.Item.AMMO: "item_ammo", SimBuilding.Item.SHELL: "item_shell",
}


static func by_id(id: String) -> Dictionary:
	for e in ENTRIES:
		if e.id == id:
			return e
	return {}


static func by_key(keycode: int) -> Dictionary:
	for e in ENTRIES:
		if e.key == keycode:
			return e
	return {}


## Vilken katalogpost motsvarar en byggnad som står på banan?
static func id_for(world: SimWorld, cell: Vector2i) -> String:
	var b: SimBuilding = world.buildings.get(cell)
	if b is SimTower:
		return b.type
	match world.grid.get_cell(cell):
		SimGrid.Cell.FENCE: return "fence"
		SimGrid.Cell.BELT: return "belt"
		SimGrid.Cell.MINER: return "miner"
		SimGrid.Cell.FACTORY: return "factory"
	return ""
