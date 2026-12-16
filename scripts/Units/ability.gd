extends Resource
class_name Ability


@export var ability_name: String
@export var description: String


func get_valid_tiles(unit: Unit) -> Array[Tile]:
	return []


func execute_ability(unit: Unit, tile: Tile):
	pass


func trigger_passive(unit: Unit):
	pass
