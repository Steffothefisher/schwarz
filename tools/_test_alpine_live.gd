extends SceneTree

var _frames := 0
var _t_start := 0
var _main: Node = null
var _e_start: Array[Vector3] = []

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		_main.call("switch_level", "alpine")
		_main.call("start_game")
	if _frames == 25:
		for e in _main.enemies:
			if is_instance_valid(e):
				_e_start.append(e.global_position)
	if _frames == 45:
		_t_start = Time.get_ticks_usec()
	if _frames == 125:
		var dt := float(Time.get_ticks_usec() - _t_start) / 1000000.0
		var fps := 80.0 / maxf(dt, 0.001)
		var av: Node = _main.level_root.get_node_or_null("AlpineValleyMap")
		var grounded := 0
		var total := 0
		var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
		for i in range(_main.enemies.size()):
			var e: Node3D = _main.enemies[i]
			if not is_instance_valid(e):
				continue
			total += 1
			var q := PhysicsRayQueryParameters3D.create(Vector3(e.global_position.x, 18.0, e.global_position.z), Vector3(e.global_position.x, -12.0, e.global_position.z), 1)
			var hit: Dictionary = space.intersect_ray(q)
			var surf_y := float(hit["position"].y) if hit else (float(av.call("_height_at", e.global_position.x, e.global_position.z)) if av != null else 0.0)
			var dy := e.global_position.y - surf_y
			var moved := (e.global_position - _e_start[i]).length() if i < _e_start.size() else 0.0
			var in_boulder := bool(av.call("is_inside_boulder", e.global_position.x, e.global_position.z, 0.2)) if av != null else false
			var ok := (dy >= -0.25 and dy <= 1.2 and not in_boulder)
			if ok:
				grounded += 1
			print("ENEMY[%d]: pos=(%.2f, %.2f, %.2f) surf_y=%.2f dy=%.2f moved=%.2f in_boulder=%s ok=%s" % [i, e.global_position.x, e.global_position.y, e.global_position.z, surf_y, dy, moved, str(in_boulder), str(ok)])
		print("ALPINE_ENEMY_CHECK: grounded=%d/%d fps=%.1f player_pos=%s" % [grounded, total, fps, str(_main.player.global_position)])
		quit(0)
		return true
	return false
