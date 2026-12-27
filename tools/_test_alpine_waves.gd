extends SceneTree

var _frames := 0
var _main: Node = null
var _wave_idx := 0
var _waves := [1, 2, 3, 5, 10]

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 10:
		_main.call("switch_level", "alpine")
		_main.call("start_game")
	if _frames >= 25 and (_frames - 25) % 20 == 0 and _wave_idx < _waves.size():
		var w: int = _waves[_wave_idx]
		# Clear existing enemies and spawn next wave
		for e in _main.enemies:
			if is_instance_valid(e):
				e.queue_free()
		_main.enemies.clear()
		_main.set("wave", w)
		_main.call("spawn_wave", w)
		_wave_idx += 1
	elif _frames >= 25 and (_frames - 25) % 20 == 12 and _wave_idx > 0 and _wave_idx <= _waves.size():
		var w: int = _waves[_wave_idx - 1]
		var av: Node = _main.level_root.get_node_or_null("AlpineValleyMap")
		var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
		var ok_c := 0
		var bad_c := 0
		var tot := 0
		for i in range(_main.enemies.size()):
			var e: Node3D = _main.enemies[i]
			if not is_instance_valid(e):
				continue
			tot += 1
			var gh := float(av.call("_height_at", e.global_position.x, e.global_position.z)) if av != null else 0.0
			var q := PhysicsRayQueryParameters3D.create(Vector3(e.global_position.x, 18.0, e.global_position.z), Vector3(e.global_position.x, -12.0, e.global_position.z), 1)
			var hit: Dictionary = space.intersect_ray(q)
			var surf_y := float(hit["position"].y) if hit else gh
			var in_b := bool(av.call("is_inside_boulder", e.global_position.x, e.global_position.z, 0.2)) if av != null else false
			var dy := e.global_position.y - surf_y
			var diff_from_valley := surf_y - gh
			var ok := (dy >= -0.25 and dy <= 1.25 and not in_b and diff_from_valley < 1.2)
			if ok:
				ok_c += 1
			else:
				bad_c += 1
				var col_n := str(hit["collider"].get_parent().name) if (hit and hit.has("collider") and hit["collider"] != null and hit["collider"].get_parent() != null) else "?"
				print("  BAD W%d[%d]: pos=(%.2f, %.2f, %.2f) valley_y=%.2f surf_y=%.2f diff=%.2f col=%s in_b=%s" % [w, i, e.global_position.x, e.global_position.y, e.global_position.z, gh, surf_y, diff_from_valley, col_n, str(in_b)])
		print("WAVE_%d: ok=%d/%d bad=%d" % [w, ok_c, tot, bad_c])
		if _wave_idx >= _waves.size():
			quit(0)
			return true
	return false
