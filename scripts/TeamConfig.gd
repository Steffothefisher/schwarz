extends Resource
class_name TeamConfig

@export var team_name: String = "Team"
@export var profile: Resource = null
@export var pick_target_name: String = "lowest_hp"
@export var movement_name: String = "utility"
@export var special_name: String = "dodge_hop"

var pick_target_fn: Callable = Callable()
var movement_fn: Callable = Callable()
var special_ability_fn: Callable = Callable()

func bind_callables() -> void:
	var t: GDScript = load("res://scripts/Tactics.gd")
	pick_target_fn = t.call("get_target_fn", pick_target_name)
	movement_fn = t.call("get_move_fn", movement_name)
	special_ability_fn = t.call("get_special_fn", special_name)
