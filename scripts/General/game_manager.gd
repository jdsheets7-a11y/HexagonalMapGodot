extends Node

enum GameState {
	DEPLOYMENT,
	TURN,
	ATTACK,
	ABILITY
}

var game_state = GameState.TURN
var peer_to_team: Dictionary = {}
var local_team = Unit.TeamStatus
var turn_counter = 1
var can_attack: bool = true
var army_list: Array[UnitData] = []
var master_unit_list: Array[Unit] = []
var turn_order_list: Array[Unit] = []

var current_unit_index: int = 0

var next_unit_id: = 0
var units_by_id = {}
var unit_scene = preload("res://scenes/Units/prototype_unit.tscn")

var deployment_rows: Vector2
const DEPLOYMENT_DEPTH := 10

var deploy_status = {
	Unit.TeamStatus.TEAM_1: false,
	Unit.TeamStatus.TEAM_2: false
}

var current_round: int = 0
var team_1_score: int = 0
var team_2_score: int = 0


@onready var hud: HUD
@onready var interaction: INTERACTION
@onready var p_finder: PATHFINDER
@onready var camera: CAMERA
@onready var world: WORLD


func setup_deployment_zone():
	deployment_rows = get_deployment_rows()


func get_deployment_rows() -> Vector2:
	var min_row = INF
	var max_row = -INF
	
	for tile in WorldMap.map_as_dict.values():
		var row = tile.pos_data.grid_position.y
		min_row = min(min_row, row)
		max_row = max(max_row, row)
	
	return Vector2(min_row, max_row)


func get_deployment_tiles(team: Unit.TeamStatus) -> Array[Tile]:
	var deployment_tiles: Array[Tile] = []
	
	for tile in WorldMap.map_as_dict.values():
		if is_deployment_tile(tile, team):
			deployment_tiles.append(tile)
	
	return deployment_tiles


func is_deployment_tile(tile: Tile, team: Unit.TeamStatus) -> bool:
	var row = tile.pos_data.grid_position.y
	
	if team == Unit.TeamStatus.TEAM_2:
		return row <= deployment_rows.x + DEPLOYMENT_DEPTH - 1
		
	if team == Unit.TeamStatus.TEAM_1:
		return row >= deployment_rows.y - DEPLOYMENT_DEPTH + 1
	
	return false


func deployment_ready():
	set_player_ready.rpc(local_team)


@rpc("authority", "call_remote", "reliable")
func start_authored_world():
	var world_generator = get_tree().current_scene.get_node("Builder/WorldGenerator")
	world_generator.generate_authored_world()
	
	setup_deployment_zone()
	world_generator.show_deployment_zone()


func sort_master_unit_list(picker: int):
	var first_team = Unit.TeamStatus
	if picker == 0:
		first_team = Unit.TeamStatus.TEAM_1
	else:
		first_team = Unit.TeamStatus.TEAM_2
	
	master_unit_list.sort_custom(
		func(a: Unit, b: Unit):
			if a.data.speed == b.data.speed:
				if a.team != b.team:
					return a.team == first_team
			return a.data.speed > b.data.speed
	)


@rpc("any_peer", "call_local", "reliable")
func set_player_ready(team: Unit.TeamStatus):
	deploy_status[team] = true
	
	print(str(team) + " is ready")
	
	if deploy_status[Unit.TeamStatus.TEAM_1] \
	and deploy_status[Unit.TeamStatus.TEAM_2]:
		if multiplayer.is_server():
			var picker = randi_range(0, 1)
			start_game.rpc(picker)
		
		start_game.rpc()


@rpc("call_local", "reliable")
func start_game(picker: int):
	sort_master_unit_list(picker)
	
	current_unit_index = 0
	game_state = GameState.TURN
	hud.deploy_panel.visible = false
	set_current_unit(current_unit_index)
	p_finder.clear_deployment_highlight()
	hud.initialize_time_track()
	hud.show_buttons()
	


func generate_unit_id() -> int:
	var id = next_unit_id
	next_unit_id += 1
	return id


# Synchorinzed world generation via seed
@rpc("authority", "call_remote", "reliable")
@warning_ignore("shadowed_global_identifier")
func send_world_seed(seed: int):
	var world_gen = get_tree().current_scene.get_node(
		"Builder/WorldGenerator"
	)
	
	world_gen.start_generation(seed)


func request_deploy_unit(unit_type: UnitData, tile: Tile):
	if tile == null:
		return
	if game_state != GameState.DEPLOYMENT:
		return
	if tile.occupier != null or tile.terrain != null:
		print("Tile is occupied")
		return
	if not is_deployment_tile(tile, local_team):
		print("Tile is outside deployment zone")
		return
	
	deploy_unit.rpc(
		unit_type.resource_path,
		tile.pos_data.grid_position,
		local_team
	)

@rpc("any_peer", "call_local", "reliable")
func deploy_unit(
	unit_path: String,
	grid_position: Vector2,
	team: Unit.TeamStatus,
	health_multiplier: float = 1.0
):
	
	var unit_type: UnitData = load(unit_path)
	var unit: Unit = UnitDatabase.UNIT_SCENE.instantiate()
	unit.data = unit_type
	
	
	unit.unit_id = generate_unit_id()
	get_tree().current_scene.add_child(unit)
	units_by_id[unit.unit_id] = unit
	master_unit_list.append(unit)
	
	if team == local_team:
		turn_order_list.append(unit)
	
	unit.team = team
	unit.update_team_color()
	
	var tile: Tile = WorldMap.map_as_dict[grid_position]
	unit.place_unit(tile.position, tile)
	
	unit.health_remaining = floori(unit.total_health * health_multiplier)
	unit.update_health()
	
	if game_state == GameState.DEPLOYMENT:
		if team == local_team:
			hud.remove_unit()
	p_finder.update_fog()


# Movement logic
func request_move_unit(unit: Unit, tile: Tile, distance: int):
	if unit == null:
		return
	if tile == null:
		return
	if unit.team != local_team:
		print("Cannot move enemy units")
		return
	if unit != master_unit_list[current_unit_index]:
		print("It is not this unit's turn")
		return
	if tile.occupier != null:
		print("Tile occupied")
		return
	if tile.terrain != null and tile.terrain.blocks_movement:
		print("Terrain in the way")
		return
	if distance > unit.movement_remaining:
		print("insufficient movement remaining")
		return
	if unit.has_attacked and unit.has_moved:
		print("Cannot move, unit has already moved before shooting")
		return
	
	var path_tiles = p_finder.get_movement_path(tile)
	var path_coords: Array[Vector2] = []
	
	for path in path_tiles:
		path_coords.append(path.pos_data.grid_position)
	
	move_unit.rpc(
		unit.unit_id,
		tile.pos_data.grid_position,
		distance,
		path_coords
	)


@rpc("any_peer", "call_local", "reliable")
func move_unit(unit_id: int, grid_position: Vector2, distance: int, path_coords: Array[Vector2]):
	var unit = get_unit_by_id(unit_id)
	if unit == null:
		return
	
	var tile: Tile = WorldMap.map_as_dict[grid_position]
	if tile == null:
		return
	
	var path: Array[Tile] = []
	
	for coords in path_coords:
		if not WorldMap.map_as_dict.has(coords):
			return
		path.append(WorldMap.map_as_dict[coords])
	
	await unit.move_along_path(path, 0.3)
	
	unit.movement_remaining -= distance
	unit.has_moved = true
	
	if unit.team == local_team:
		interaction.movement_mode()
	
	p_finder.update_fog.rpc()


# Attacking logic
func request_attack(attacker: Unit, target: Unit):
	if attacker == null or target == null:
		return
	if attacker.team != local_team:
		print("Cannot attack with enemy units")
		return
	if attacker != master_unit_list[current_unit_index]:
		print("It is not this unit's turn")
		return
	if attacker.team == target.team:
		print("Cannot attack friendly units")
		return
	if can_attack == false:
		print("Please wait")
		return
	if attacker.has_attacked:
		print("Unit is out of attacks")
		return
	
	var accuracy = attacker.data.accuracy
	var damage = attacker.data.damage
	var pen = attacker.data.armor_pen
	var armor = target.data.armor
	var attack_results = []
	var evasion: int = 0
	
	# Setup any related Keywords
	if attacker.data.INFANTRY:
		attacker.attacks_remaining = attacker.troops_remaining * attacker.data.attacks
	if attacker.data.CONTROL:
		attacker.attacks_remaining = target.troops_remaining
	if target.data.EVASIVE:
		evasion += 5
	if target.data.EVASIVE2:
		evasion += 10
	if target.data.BULKY:
		evasion -= 5
	if target.data.BULKY2:
		evasion -= 10
	if attacker.data.IMPACT and target.data.armor >= 5:
		damage += damage * 0.5
	
	if attacker.attacks_remaining <= 0:
		print("Unit is out of attacks")
		return
	
	if p_finder.get_line_of_sight(attacker.occupied_tile, target.occupied_tile)\
	 == p_finder.LOSResult.PARTIAL_COVER:
		evasion += 20
	
	for i in range(attacker.attacks_remaining):
		var hit: bool = accuracy - evasion >= randi_range(1, 100)
		var wound = false
		var crit = false
		
		if hit:
			wound = clamp(armor - pen, 0, armor) <= randi_range(1, 10)
			if wound:
				crit = randi_range(1,10) == 10
		
		attack_results.append({
			"hit": hit,
			"wound": wound,
			"damage": damage,
			"crit": crit
		})
	
	attack_unit.rpc(
		attacker.unit_id,
		target.unit_id,
		attack_results
	)
	
	return true


@rpc("any_peer", "call_local", "reliable")
func attack_unit(
	attacker_id: int,
	target_id: int,
	attack_results
):
	var attacker = get_unit_by_id(attacker_id)
	var target = get_unit_by_id(target_id)
	
	if attacker == null or target == null:
		return
		
		print(attacker.data.unit_name, " attacks ", target.data.unit_name)
	
	for result in attack_results:
		if target == null:
			return
		
		hud.hit_display(
			result.hit,
			result.wound,
			result.crit
		)
		var damage = result.damage
		
		if result.hit:
			if result.wound:
				print("Attack hit!")
				if result.crit:
					damage = floori(result.damage * 1.5)
				target.health_remaining -= damage
				target.update_health()
				if attacker.data.LIFEBLOOD:
					var health_gained = floori(damage * 0.5)
					attacker.health_remaining = min((attacker.health_remaining + health_gained), attacker.total_health)
					attacker.update_health()
			
			else:
				damage = floori(result.damage * 0.5)
				target.health_remaining -= damage
				target.update_health()
				print("Attack blocked")
				if attacker.data.LIFEBLOOD:
					var health_gained = floori(damage * 0.5)
					attacker.health_remaining = min((attacker.health_remaining + health_gained), attacker.total_health)
					attacker.update_health()
		else:
			print("Attack missed")
		
		await get_tree().create_timer(1.1).timeout
	
	attacker.attacks_remaining -= attacker.data.attacks
	attacker.has_attacked = true
	
	await get_tree().create_timer(1.5).timeout
	can_attack = true


func get_unit_by_id(unit_id: int) -> Unit:
	if units_by_id.has(unit_id):
		return units_by_id[unit_id]
	
	print("Unit ID not found:", unit_id)
	return null


@rpc("any_peer", "call_local", "reliable")
func end_turn():
	var current_unit = master_unit_list[current_unit_index]
	
	if turn_order_list.has(current_unit):
		turn_order_list.push_back(turn_order_list.pop_front())
		hud.update_time_track()
	
	hud.get_node("Buttons/VBox/AttackToggle").button_pressed = false
	hud.get_node("Buttons/VBox/AbilityToggle").button_pressed = false
	game_state = GameState.TURN
	interaction.deselect()
	
	if not multiplayer.is_server():
		return
	
	var next_index = current_unit_index + 1
	
	# End of round functions
	if next_index >= master_unit_list.size():
		next_index = 0
		score_objectives(world.master_objectve_list)
		current_round += 1
		hud.next_round.rpc(current_round)
		hud.update_scores.rpc(team_1_score, team_2_score)
	
	set_current_unit.rpc(next_index)


func score_objectives(objectives: Array):
	for objective in objectives:
		var team_1_scorers = []
		var team_2_scorers = []
		
		for tile in objective:
			if tile.occupier:
				var unit = tile.occupier
				if unit.team == Unit.TeamStatus.TEAM_1:
					team_1_scorers.append(unit)
				else:
					team_2_scorers.append(unit)
		
		if team_1_scorers.size() > team_2_scorers.size():
			team_1_score += 5
		elif team_2_scorers.size() > team_1_scorers.size():
			team_2_score += 5
		else:
			continue


@rpc("any_peer", "call_local", "reliable")
func set_current_unit(index: int):
	current_unit_index = index
	
	var unit = master_unit_list[current_unit_index]
	
	unit.movement_remaining = unit.data.movement_range
	unit.has_moved = false
	unit.has_attacked = false
	unit.attacks_remaining = unit.data.attacks
	can_attack = true
	
	# Start of turn effects
	if unit.data.turn_start_passive != null:
		unit.data.turn_start_passive.trigger_passive(unit)
	
	unit.update_status_effects()
	
	if unit.team == local_team:
		var tile_spot = unit.occupied_tile.position
		game_state = GameState.TURN
		interaction.select_unit(unit)
		interaction.movement_mode()
		camera.camera_to_unit(tile_spot)


@rpc("call_local", "reliable")
func start_deployment():
	if multiplayer.is_server():
		local_team = Unit.TeamStatus.TEAM_1
		print("Assigned Team 1, local_team = ", local_team)
	else:
		local_team = Unit.TeamStatus.TEAM_2
		print("Assigned Team 2, local_team = ", local_team)
	
	print("START GAME local_team: ", local_team)
	
	game_state = GameState.DEPLOYMENT
	get_tree().change_scene_to_file("res://scenes/GameScene.tscn")


func add_unit_to_turn_order(new_unit: Unit):
	if turn_order_list.has(new_unit):
		return
	
	turn_order_list.append(new_unit)
	
	var ordered_list: Array[Unit] = []
	var count = master_unit_list.size()
	
	if count == 0:
		return
	
	for i in range(count):
		var index = (current_unit_index + i) % count
		var unit = master_unit_list[index]
		
		if turn_order_list.has(unit):
			ordered_list.append(unit)
	
	turn_order_list = ordered_list
