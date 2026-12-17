extends CanvasLayer
class_name HUD

@onready var val = $Inspector/VBoxContainer/HBoxContainer/Values
@onready var army = $DeployPanel/VBoxContainer/ArmyList
@onready var deploy_panel = $DeployPanel
@onready var keywords_grid: GridContainer = $Inspector/VBoxContainer/Keywords
@onready var time_tracker: GridContainer = $TurnOrder/VBoxContainer/TimeTrackerGrid

var stamped_font = preload("res://assets/Fonts/Spaced_out_Stamped.tres")
var stamped_material = preload("res://assets/Shaders/New_Indent.gdshader")
var unit_time_container = preload("res://scenes/time_track_container.tscn")
var tool_tip = preload("res://scenes/Tooltip.tscn")
var round_counter: int = 1

var max_size: int = 10


@export var current_keyword: String

const KEYWORD_COLORS = {
	"FLYING": Color("#4DA6FF"),
	"MELEE": Color("#E74C3C"),
	"INFANTRY": Color("#75C46B"),
	"CONTROL": Color("#B18CFF"),
	"NIMBLE": Color("#F4D35E"),
	"SCOUT": Color("#42D6D6"),
	"IMPACT": Color("#FF9F43"),
	"EVASIVE": Color("#66CDAA"),
	"EVASIVE+": Color("#48A999"),
	"BULKY": Color("#C49A6C"),
	"BULKY+": Color("#96704B"),
	"LIFEBLOOD": Color("e05c5cff")
}


func _ready():
	GameManager.hud = self
	build_army()
	army.item_selected.connect(_on_army_item_selected)
	update_scores(0, 0)


func _process(float) -> void:
	if Input.is_action_just_pressed("AttackMode"):
		%AttackToggle.button_pressed = !%AttackToggle.button_pressed
	if Input.is_action_just_pressed("AbilityMode"):
		%AbilityToggle.button_pressed = !%AbilityToggle.button_pressed


func update_inspector(unit):
	var data : UnitData
	val.get_node("HealthVal").text = str(unit.health_remaining) \
	+ "/" + str(unit.total_health)
	val.get_node("ArmorVal").text = str(unit.data.armor)
	val.get_node("TroopsVal").text = str(unit.troops_remaining) \
	+ "/" + str(unit.data.troops)
	val.get_node("MovementVal").text = str(unit.movement_remaining) \
	+ "/" + str(unit.data.movement_range)
	val.get_node("DamageVal").text = str(unit.data.damage)
	val.get_node("AccuracyVal").text = str(unit.data.accuracy)
	val.get_node("ArmorPenVal").text = str(unit.data.armor_pen)
	val.get_node("RangeVal").text = str(unit.data.attack_range)
	val.get_node("AttacksVal").text = str(unit.data.attacks)
	
	$Inspector.visible = true
	
	update_keyword_display(unit.active_keywords)


func update_keyword_display(active_keywords: Array):
	for child in keywords_grid.get_children():
		keywords_grid.remove_child(child)
		child.queue_free()
		
	for keyword in active_keywords:
		var color: Color = KEYWORD_COLORS.get(keyword, Color.WHITE)
		if active_keywords.size() == 1:
			keywords_grid.columns = 1
		else:
			keywords_grid.columns = 2
		
		var label = Label.new()
		label.text = keyword
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_PASS
		
		var material = ShaderMaterial.new()
		material.shader = stamped_material
		material.set_shader_parameter("face_color", color)
		
		label.material = material
		label.add_theme_font_override("font", stamped_font)
		label.add_theme_font_size_override("font_size", 48)
		label.mouse_entered.connect(_on_keyword_mouse_entered.bind(keyword))
		label.mouse_exited.connect(_on_keyword_mouse_exited)
		
		keywords_grid.add_child(label)


func _on_keyword_mouse_entered(keyword: String):
	var tooltip: String = %Tooltip.KEYWORD_TOOLTIPS.get(keyword, "Missing")
	var color: Color = KEYWORD_COLORS.get(keyword, Color.WHITE)
	
	%Tooltip/Box/Info.text = tooltip
	$Tooltip/Box/Keyword.text = keyword
	%Tooltip/Box/Keyword.add_theme_color_override("default_color", color)
	%Tooltip.visible = true


func _on_keyword_mouse_exited():
	%Tooltip.visible = false


func _on_end_turn_pressed() -> void:
	var current_unit = GameManager.master_unit_list[GameManager.current_unit_index]
	if current_unit.team != GameManager.local_team:
		return
	
	GameManager.end_turn.rpc()


func hit_display(hit: bool, wound: bool, crit: bool):
	if hit and wound and crit:
		$HitIndicator.color = Color(0.129, 0.612, 0.102, 1.0)
		$HitIndicator/HitLabel.text = "Crit!"
		$HitIndicator/HitLabel.add_theme_color_override("font_color", Color(1.0, 0.0, 0.0, 1.0))
	elif hit and wound:
		$HitIndicator.color = Color(0.129, 0.612, 0.102, 1.0)
		$HitIndicator/HitLabel.text = "Hit!"
	elif hit and !wound:
		$HitIndicator.color = Color(0.682, 0.569, 0.0, 1.0)
		$HitIndicator/HitLabel.text = "Blocked"
	elif !hit:
		$HitIndicator.color = Color(0.637, 0.118, 0.0, 1.0)
		$HitIndicator/HitLabel.text = "Miss"
	
	$HitIndicator.visible = true
	await get_tree().create_timer(1).timeout
	$HitIndicator.visible = false
	$HitIndicator/HitLabel.add_theme_color_override("font_color", Color(1.0, 1.0, 1.0, 1.0))


func build_army():
	army.clear()
	for unit in GameManager.army_list:
		army.add_item(unit.unit_name)


func _on_army_item_selected(index: int):
	HUDstate.selected_unit = GameManager.army_list[index]
	HUDstate.selected_unit_index = index
	print(HUDstate.selected_unit.unit_name + " selected")


func remove_unit():
	var index = HUDstate.selected_unit_index
	
	army.remove_item(index)
	GameManager.army_list.remove_at(index)
	HUDstate.selected_unit = null
	HUDstate.selected_unit_index = -1


func _on_ready_up_pressed() -> void:
	GameManager.deployment_ready()


func initialize_time_track():
	for child in time_tracker.get_children():
		child.queue_free()
	
	GameManager.turn_order_list.sort_custom(
		func(a: Unit, b: Unit):
			return a.data.speed > b.data.speed
	)
	
	var display_count = min(GameManager.turn_order_list.size(), max_size)
	for i in range(display_count):
		var unit = GameManager.turn_order_list[i]
		var unit_tracker = unit_time_container.instantiate()
		unit_tracker.setup(unit)
		time_tracker.add_child(unit_tracker)
		
		unit_tracker.unit_name.text = unit.data.unit_name


func update_time_track():
	
	var display_count = min(GameManager.turn_order_list.size(), max_size)
	var displayed_units = GameManager.turn_order_list.slice(0, display_count)
	
	# Remove containers not in the first 10
	for child in time_tracker.get_children():
		if not displayed_units.has(child.linked_unit):
			time_tracker.remove_child(child)
			child.queue_free()
		
	# Synchronize the displayed containers
	for i in range(displayed_units.size()):
		var unit = displayed_units[i]
		var unit_tracker = null
		
		# Find existing container
		for child in time_tracker.get_children():
			if child.linked_unit == unit:
				unit_tracker = child
				break
		
		# Create if missing
		if unit != null:
			if unit_tracker == null:
				unit_tracker = unit_time_container.instantiate()
				unit_tracker.setup(unit)
				time_tracker.add_child(unit_tracker)
				unit_tracker.unit_name.text = unit.data.unit_name
		
		# Correct position
		time_tracker.move_child(unit_tracker, i)


@rpc("any_peer", "call_local", "reliable")
func next_round(round):
	$ScorePanel/Box/Round.text = str(round)


@rpc("any_peer", "call_local", "reliable")
func update_scores(team_1: int, team_2: int):
	if GameManager.local_team == Unit.TeamStatus.TEAM_1:
		$ScorePanel/Box/YourScore.text = str(team_1)
		$ScorePanel/Box/EnemyScore.text = str(team_2)
	else:
		$ScorePanel/Box/YourScore.text = str(team_1)
		$ScorePanel/Box/EnemyScore.text = str(team_2)


func show_buttons():
	$Buttons.visible = true


func _on_attack_toggled(toggled_on: bool) -> void:
	if toggled_on:
		GameManager.game_state = GameManager.GameState.ATTACK
		GameManager.p_finder.clear_movement_highlight()
		GameManager.interaction.attack_mode()
	else:
		GameManager.p_finder.clear_attack_highlight()
		if GameManager.game_state == GameManager.GameState.ATTACK:
			GameManager.game_state = GameManager.GameState.TURN
			GameManager.interaction.movement_mode()


func _on_ability_toggled(toggled_on: bool) -> void:
	if toggled_on:
		GameManager.game_state = GameManager.GameState.ABILITY
		GameManager.p_finder.clear_movement_highlight()
		GameManager.interaction.ability_mode()
	else:
		GameManager.p_finder.clear_ability_highlight()
		if GameManager.game_state == GameManager.GameState.ABILITY:
			GameManager.game_state = GameManager.GameState.TURN
			GameManager.interaction.movement_mode()
