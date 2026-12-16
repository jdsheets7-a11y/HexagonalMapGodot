extends StatusEffect
class_name Stunned

func apply(unit: Unit):
	unit.is_stunned = true

func remove(unit: Unit):
	unit.is_stunned = false

func apply_turn_effect(unit: Unit):
	unit.movement_remaining = 0
	unit.attacks_remaining = 0
	unit.can_use_ability = false
