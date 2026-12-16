extends Node3D
class_name Unit

var data: UnitData

var health_remaining: int
var movement_remaining: int
var attacks_remaining: int
var troops_remaining: int
var total_health: int
var status_effects: Array[StatusEffect] = []

@export var has_moved: bool = false
@export var has_attacked: bool = false
@export var has_used_ability: bool = false
@export var can_use_ability: bool = true
@export var team = TeamStatus.TEAM_1
@export var active_keywords: Array = []

var occupied_tile: Tile
var unit_id: int = -1



enum TeamStatus {TEAM_1, TEAM_2}

func _ready() -> void:
	initialize()
	add_to_group("units")
	
	var mesh = $CSGCylinder3D
	mesh.material = mesh.material.duplicate()
	
	$Healthbar/Sprite3D.texture = $Healthbar/SubViewport.get_texture()
	$Healthbar/NameTag.text = data.unit_name
	update_health()


func initialize():
	total_health = data.troops * data.health_per_troop
	health_remaining = total_health
	attacks_remaining = data.attacks
	movement_remaining = data.movement_range
	troops_remaining = data.troops
	
	data.update_keywords_ordered()
	
	for keyword in data.keywords_ordered:
		if data.keywords_ordered[keyword]:
			active_keywords.append(keyword)
	print(active_keywords)


# Put this unit on a tile at position
func place_unit(new_position : Vector3, tile):
	position = new_position
	leave_tile()
	occupy_tile(tile)


func occupy_tile(tile : Tile):
	occupied_tile = tile
	tile.occupier = self


func leave_tile():
	if occupied_tile:
		occupied_tile.occupier = null


# Changing color depending on team
func update_team_color():
	var mesh = $CSGCylinder3D
	if team == TeamStatus.TEAM_2:
		mesh.material.albedo_color = Color.RED
	elif team == TeamStatus.TEAM_1:
		mesh.material.albedo_color = Color.BLUE


# Update healthbar
func update_health():
	var bar = $Healthbar/SubViewport/Control/ProgressBar
	bar.max_value = total_health
	bar.value = health_remaining
	
	$Healthbar/HealthNumber.text = "%d / %d" % [health_remaining, total_health]
	troops_remaining = ceili(float(health_remaining)/data.health_per_troop)
	
	var index = GameManager.master_unit_list.find(self)
	if health_remaining <= 0:
		if index < GameManager.current_unit_index:
			GameManager.current_unit_index -= 1
		GameManager.master_unit_list.erase(self)
		GameManager.units_by_id.erase(unit_id)
		
		queue_free()


func move_along_path(path: Array[Tile], duration: float):
	if path.is_empty():
		return
	
	var destination = path.back()
	leave_tile()
	occupy_tile(destination)
	
	var tween = create_tween()
	for tile in path:
		tween.tween_property(self, "position", tile.position, duration)
	await tween.finished


func add_status_effect(effect: StatusEffect):
	status_effects.append(effect)
	effect.apply(self)

func remove_status_effect(effect: StatusEffect):
	status_effects.erase(effect)
	effect.remove(self)


func update_status_effects():
	for effect in status_effects.duplicate():
		effect.duration -= 1
		
		if effect.duration <= 0:
			remove_status_effect(effect)
