extends PanelContainer


const KEYWORD_TOOLTIPS: Dictionary = {
	"FLYING": "This Unit can see and be seen over terrain, and can move over terrain and other units. It cannot be attacked by MELEE units or hold objectives.",
	"MELEE": "Units moving while adjacent to a MELEE unit require 1 extra movement per hex. MELEE units cannot attack FLYING units.",
	"INFANTRY": "This unit has multiple troops. Its health and attacks are combined from its troops",
	"CONTROL": "This unit has a number of attacks equal to the number of TROOPS in the target unit.",
	"NIMBLE": "This unit can move through other units.",
	"SCOUT": "This unit has +1 vision range",
	"IMPACT": "This unit deals 50% bonus damage to units with at least 5 ARMOR.",
	"EVASIVE": "Enemies that target this unit have -5 ACCURACY on their attacks.",
	"EVASIVE+": "Enemies that target this unit have -10 ACCURACY on their attacks.",
	"BULKY": "Enemies that target this unit have +5 ACCURACY on their attacks.",
	"BULKY+": "Enemies that target this unit have +10 ACCURACY on their attacks.",
	"LIFEBLOOD": "Heal for half of damage dealt"
}
