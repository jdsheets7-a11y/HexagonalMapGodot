extends StatusEffect
class_name Invulnerable

func apply(unit: Unit):
	unit.is_invulnerable = true

func remove(unit: Unit):
	unit.is_invulnerable = false
