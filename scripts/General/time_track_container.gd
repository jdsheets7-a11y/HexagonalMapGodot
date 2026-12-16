extends Control


@onready var unit_name = $Panel/VBoxContainer/Name
@onready var icon = $Panel/VBoxContainer/Icon


var linked_unit: Unit


func _on_button_pressed() -> void:
	GameManager.camera.camera_to_unit(linked_unit.occupied_tile.position)


func setup(unit: Unit):
	linked_unit = unit
