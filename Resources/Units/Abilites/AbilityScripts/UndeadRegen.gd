extends Ability
class_name UndeadRegen

@export var regen_amount: int


func trigger_passive(unit: Unit):
	unit.health_remaining = min(unit.health_remaining + regen_amount, unit.total_health)
	unit.update_health()
	print("undead healing")
