extends Resource
class_name StatusEffect


@export var effect_name: String
@export var duration: int = 1 

func apply(unit: Unit):
	pass

func remove(unit: Unit):
	pass

func apply_turn_effect(unit: Unit):
	pass
