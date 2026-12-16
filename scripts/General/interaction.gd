extends Node3D
class_name INTERACTION


@export var tile_cursor_scene: PackedScene
@export var unit_cursor_scene: PackedScene
@export var main_camera: Camera3D
@export var p_finder: PATHFINDER
var selected_tile: Node3D
var selected_unit: Unit
var unit_moves: Array[Node3D]
var attack_tiles: Array[Node3D]
var tile_cursor: Node3D
var unit_cursor: Node3D
var occupied_tile: Tile


var wall = preload("res://Resources/Terrain/wall.tres")


func _ready() -> void:
	GameManager.interaction = self
	if not tile_cursor or tile_cursor == null:
		tile_cursor = tile_cursor_scene.instantiate()
		add_child(tile_cursor)
	if not unit_cursor:
		unit_cursor = unit_cursor_scene.instantiate()
		add_child(unit_cursor)
	deselect()


func _process(float) -> void:
	if Input.is_action_just_pressed("AttackMode"):
		%AttackToggle.button_pressed = !%AttackToggle.button_pressed
	if Input.is_action_just_pressed("AbilityMode"):
		%AbilityToggle.button_pressed = !%AbilityToggle.button_pressed


func turn_start():
	for unit in get_tree().get_nodes_in_group("units"):
		unit.movement_remaining = unit.movement_range
		unit.has_moved = false


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_pos = get_viewport().get_mouse_position()
		var origin = main_camera.project_ray_origin(mouse_pos)
		var dir = main_camera.project_ray_normal(mouse_pos)
		var end = origin + dir * 1000
		var hit_object = raycast_at_mouse(origin, end)
		
		if not hit_object:
			return
		
		if Input.is_action_just_pressed("Click") and event.pressed:
			match GameManager.game_state:
				GameManager.GameState.DEPLOYMENT:
					if HUDstate.selected_unit:
						if hit_object is Tile:
							GameManager.request_deploy_unit(HUDstate.selected_unit, hit_object)
						else:
							print("Tile occupied")
					else:
						print("no unit selected")
				_:
					attempt_select(hit_object)
				
		
		elif Input.is_action_just_pressed("RightClick"):
			match GameManager.game_state:
				GameManager.GameState.ATTACK:
					if hit_object.is_in_group("units"):
						var attack_tiles = p_finder.find_attackable_tiles(
							selected_unit.occupied_tile,
							selected_unit.data.attack_range,
							selected_unit.data.min_attack_range,
							selected_unit.data.FLYING,
							selected_unit.data.MELEE,
							selected_unit.team)
						
						if not attack_tiles.has(hit_object.occupied_tile):
							print("No target found")
							return
						
						GameManager.request_attack(selected_unit, hit_object)
					
				GameManager.GameState.TURN:
					if not p_finder.reachable_distances.has(hit_object):
						print("Not enough movement")
						return
					
					var distance = p_finder.reachable_distances[hit_object]
					print("Distance: ", distance)
					GameManager.request_move_unit(selected_unit, hit_object, distance)
				
				GameManager.GameState.ABILITY:
					selected_unit.data.ability.execute_ability(selected_unit, hit_object)
				_:
					pass


func raycast_at_mouse(origin, end) -> Node3D:
		var query = PhysicsRayQueryParameters3D.create(origin, end)
		var collision = get_world_3d().direct_space_state.intersect_ray(query)
		if collision and collision.has("collider"):
			var hit = collision.collider.get_parent()
			return hit
		else:
			deselect()
			return null


func attempt_select(hit):
	if hit.is_in_group("tiles"):
		highlight_tile(hit)
	elif hit.is_in_group("units"):
		select_unit(hit)
		if GameManager.game_state == GameManager.GameState.TURN:
			movement_mode()
		elif GameManager.game_state == GameManager.GameState.ATTACK:
			attack_mode()


func deselect():
	hide_cursor(tile_cursor)
	hide_cursor(unit_cursor)
	unit_moves.clear()
	selected_unit = null
	p_finder.clear_movement_highlight()
	p_finder.clear_attack_highlight()
	get_tree().current_scene.get_node("CameraParent/CameraPitch/Camera3D/HUD/Inspector").visible = false


func select_unit(unit):
	deselect()
	
	selected_tile = null
	selected_unit = unit
	hide_cursor(tile_cursor)


func movement_mode():
	var unit = selected_unit
	if unit is Unit:
		highlight_unit(unit)
		unit_moves = p_finder.find_reachable_tiles(
			unit.occupied_tile,
			unit.movement_remaining,
			unit.data.FLYING)
		p_finder.highlight_movement_tiles(unit_moves)
		
		get_tree().current_scene.get_node("CameraParent/CameraPitch/Camera3D/HUD").update_inspector(unit)


func attack_mode():
	var unit = selected_unit
	if unit is Unit:
		attack_tiles = p_finder.find_attackable_tiles(
			unit.occupied_tile, 
			unit.data.attack_range,
			unit.data.min_attack_range,
			unit.data.FLYING,
			unit.data.MELEE,
			unit.team)
		p_finder.highlight_attack_tiles(attack_tiles)


func ability_mode():
	if selected_unit ==  null:
		return
	if selected_unit.data.ability == null:
		return
	var valid_tiles = selected_unit.data.ability.get_valid_tiles(selected_unit)
	GameManager.p_finder.highlight_ability_tiles(valid_tiles)


func highlight_tile(tile):
	deselect()
	selected_unit = null
	selected_tile = tile
	hide_cursor(unit_cursor)
	move_cursor(tile_cursor, tile.global_position)
	tile_cursor.visible = true
	animate_cursor(tile_cursor)
	print(tile.biome)


func highlight_unit(unit):
	move_cursor(unit_cursor, unit.position)
	unit_cursor.visible = true


## move cursor with optional height difference
func move_cursor(cursor : Node3D, pos : Vector3, height : float = 0):
	cursor.position = pos
	if height != 0:
		tile_cursor.position.y += height


func animate_cursor(cursor : Node3D):
	var tween = get_tree().create_tween()
	var initial_scale = cursor.scale
	var target_scale = initial_scale * 1.15
	tween.set_trans(Tween.TRANS_SPRING)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(cursor, "scale", target_scale, 0.175)
	tween.tween_property(cursor, "scale", initial_scale, 0.2)


func hide_cursor(cursor : Node3D):
	if cursor:
		move_cursor(cursor, Vector3.ZERO, -10)
		cursor.visible = false
