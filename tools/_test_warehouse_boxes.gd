extends SceneTree

var _frames := 0
var _main: Node = null

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		_main.call("switch_level", "warehouse")
		_main.call("start_game")
	if _frames == 30:
		var pp := _main.get_node_or_null("PhysicsProps_Active")
		var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
		var blocked := 0
		var tested := 0
		var bodies: Array = []
		if pp != null:
			for c in pp.get_children():
				if c is RigidBody3D:
					bodies.append(c)
		if _main.level_root != null:
			for c in _main.level_root.get_children():
				if c is StaticBody3D and (c as Node3D).global_position.y > 0.2 and (c as Node3D).global_position.y < 3.0:
					bodies.append(c)
		for b in bodies:
			tested += 1
			var target: Vector3 = (b as Node3D).global_position
			var origin := target + Vector3(0.0, 0.0, -4.0)
			var q := PhysicsRayQueryParameters3D.create(origin, target + Vector3(0.0, 0.0, 4.0), 1 | 2)
			var hit: Dictionary = space.intersect_ray(q)
			if not hit.is_empty():
				blocked += 1
		print("WAREHOUSE_PROP_BLOCK_CHECK: blocked=%d/%d (enemy_mask=1|2)" % [blocked, tested])
		quit(0 if (tested > 0 and blocked > 0) else 1)
		return true
	return false
