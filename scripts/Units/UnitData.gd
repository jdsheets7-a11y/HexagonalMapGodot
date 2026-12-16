extends Resource
class_name UnitData


@export var unit_name : String
@export var health_per_troop: int
@export var troops: int
@export var movement_range: int
@export var speed: int
@export var accuracy: int
@export var damage: int
@export var armor_pen: int
@export var attacks: int
@export var attack_range: int
@export var min_attack_range: int
@export var armor: int
@export var point_cost: int
@export var model: PackedScene
@export var icon: Texture2D
@export var ability: Ability
@export var turn_start_passive: Ability


enum Faction {
	HUMAN,
	ROBOT,
	UNDEAD
}

@export var faction = Faction.HUMAN

#KEYWORDS
@export var INFANTRY: bool
@export var CONTROL: bool
@export var MELEE: bool
@export var NIMBLE: bool
@export var SCOUT: bool
@export var EVASIVE: bool
@export var EVASIVE2: bool
@export var BULKY: bool
@export var BULKY2: bool
@export var IMPACT: bool
@export var FLYING: bool
@export var LIFEBLOOD: bool

var keywords_ordered: Dictionary = {}

func update_keywords_ordered():
	keywords_ordered = {
		"FLYING": FLYING,
		"MELEE": MELEE,
		"INFANTRY": INFANTRY,
		"CONTROL": CONTROL,
		"NIMBLE": NIMBLE,
		"SCOUT": SCOUT,
		"IMPACT": IMPACT,
		"EVASIVE": EVASIVE,
		"EVASIVE+": EVASIVE2,
		"BULKY": BULKY,
		"BULKY+": BULKY2,
		"LIFEBLOOD": LIFEBLOOD
		}
