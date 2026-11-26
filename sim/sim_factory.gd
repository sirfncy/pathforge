class_name SimFactory
extends SimBuilding
## Fabrik med ett recept. Tar emot mineraler från alla sidor, lagrar dem,
## gör om dem till ammo och lämnar ammo till rutan framför sig.
## Recept just nu: 1 mineral -> 3 ammo på 20 ticks.
## Mineralerna i fabrikernas lager är också spelarens kassa: torn betalas därifrån.

const INPUT_MAX := 100
const OUTPUT_MAX := 30
const CRAFT_TICKS := 20
const AMMO_PER_MINERAL := 3

var input: int = 0     ## lagrade mineraler
var output: int = 0    ## färdig ammo som väntar på att lämnas ut
var progress: int = 0


func accept(item: int, from_cell: Vector2i) -> bool:
	if item != Item.MINERAL or input >= INPUT_MAX or from_cell == front():
		return false
	input += 1
	return true


func tick(world: SimWorld) -> void:
	if input > 0 and output + AMMO_PER_MINERAL <= OUTPUT_MAX:
		progress += 1
		if progress >= CRAFT_TICKS:
			progress = 0
			input -= 1
			output += AMMO_PER_MINERAL
	if output > 0 and push_front(world, Item.AMMO):
		output -= 1


func state() -> Array:
	return [id, cell, dir, input, output, progress]
