extends Ability
class_name SummonSpell

@export var summoned_unit: UnitData
@export var summon_range: int


func get_valid_tiles(unit: Unit) -> Array[Tile]:
	var valid_tiles: Array[Tile] = []
	
	var tiles = GameManager.p_finder.find_tiles_in_range(
		unit.occupied_tile,
		summon_range
	)
	
	for tile in tiles:
		if tile.occupier == null:
			if tile.terrain == null or not tile.terrain.blocks_movement:
				valid_tiles.append(tile)
	
	return valid_tiles


func execute_ability(unit: Unit, tile: Tile):
	# unit is the unit casting the ability, not the summoned unit
	var summoned_path = unit.data.ability.summoned_unit.resource_path
	var tile_position = tile.pos_data.grid_position
	var team = unit.team
	
	GameManager.deploy_unit.rpc(summoned_path, tile_position, team, 0.5)
	
