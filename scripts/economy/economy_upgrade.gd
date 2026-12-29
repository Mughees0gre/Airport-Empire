extends RefCounted
class_name EconomyUpgrade

## One purchasable upgrade and the level the player has reached.
##
## The object is pure data plus the cost/effect maths; it never touches money.
## [EconomyManager] owns the balance and decides whether a purchase is allowed.
##
## [b]Effect units are game-defined.[/b] `effect_per_level` is a plain number the
## future gameplay layer interprets (seconds saved, percent bonus, capacity, ...).
## The economy module only multiplies it by the level.

## Stable identifier used by the manager and by saved games.
var id: StringName = &""
## Player-facing name.
var display_name: String = ""
## Cost of the first level.
var base_cost: int = 0
## Highest reachable level.
var max_level: int = 1
## Effect added by each level. Units are defined by the consuming system.
var effect_per_level: float = 0.0
## Multiplier applied to the cost for every level already bought.
var cost_growth: float = 1.5
## Current level, starting at 0 (not bought yet).
var level: int = 0


func _init(
	p_id: StringName = &"",
	p_display_name: String = "",
	p_base_cost: int = 0,
	p_max_level: int = 1,
	p_effect_per_level: float = 0.0,
	p_cost_growth: float = 1.5
) -> void:
	id = p_id
	display_name = p_display_name
	base_cost = p_base_cost
	max_level = maxi(p_max_level, 1)
	effect_per_level = p_effect_per_level
	cost_growth = p_cost_growth if p_cost_growth > 0.0 else 1.0


## True when no further level can be bought.
func is_maxed() -> bool:
	return level >= max_level


## Cost of the next level, or 0 when the upgrade is maxed.
func next_cost() -> int:
	if is_maxed():
		return 0
	var scaled: float = float(base_cost) * pow(cost_growth, float(level))
	return maxi(int(round(scaled)), 1)


## Total effect at the current level.
func current_effect() -> float:
	return effect_per_level * float(level)


## Plain-data copy, useful for saving and for UI bindings.
func to_dict() -> Dictionary:
	return {
		"id": String(id),
		"name": display_name,
		"level": level,
		"max_level": max_level,
		"next_cost": next_cost(),
		"effect": current_effect(),
	}
