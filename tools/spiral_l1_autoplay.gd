extends SceneTree

## Spiral Level 1 Autoplay & Bug-Finder:
##   - Loads Main.tscn on "spiral" (intro rooftop phase / Floor 1)
##   - Walks/strafes, aims directly at nearest visible enemies, fires ~28 shots
##   - Logs EVERY raycast hit (catching invisible colliders stopping shots!)
##   - Checks enemy-to-wall/boundary clipping and shield/head overlap
##   - Saves 3 screenshots for visual verification

var _frames := 0
var _main: Node = null
var _t_start := 0
var _shots_fired := 0
var _shot_hits := {}       # collider_label -> count
var _shot_invisible := 0
var _shot_enemy := 0
var _shot_miss := 0
var _clip_events := []
var _shield_clips := 0
var _shot_samples := []

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _describe_collider(col: Object) -> Dictionary:
	if col == null:
		return {"label": "null", "vis": false, "pos": Vector3.ZERO, "layer": 0}
	var n := col as Node
	var lbl: String = n.name if n != null else str(col)
	var vis := true
	var pos := Vector3.ZERO
	var layer := 0
	if col is CollisionObject3D:
		layer = (col as CollisionObject3D).collision_layer
		pos = (col as CollisionObject3D).global_position
	if n != null and n.get_parent() != null:
		lbl = "%s/%s" % [str(n.get_parent().name), lbl]
	if n is Node3D:
		vis = (n as Node3D).is_visible_in_tree()
		# Check if StaticBody3D has a visible MeshInstance3D sibling/child
		if col is StaticBody3D:
			var has_vis_mesh := false
			for c in (col as Node).get_children():
				if c is MeshInstance3D and (c as MeshInstance3D).is_visible_in_tree():
					has_vis_mesh = true
			if not has_vis_mesh and n.get_parent() != null:
				if n.get_parent() is MeshInstance3D and (n.get_parent() as MeshInstance3D).is_visible_in_tree():
					has_vis_mesh = true
				else:
					for sib in n.get_parent().get_children():
						if sib is MeshInstance3D and (sib as MeshInstance3D).is_visible_in_tree():
							var d := (sib as Node3D).global_position.distance_to(pos)
							if d < 2.0:
								has_vis_mesh = true
								break
			vis = has_vis_mesh
	return {"label": lbl, "vis": vis, "pos": pos, "layer": layer}

func _process(delta: float) -> bool:
	_frames += 1
	if _frames == 8:
		_main.call("switch_level", "spiral")
		_main.call("start_game")
	if _frames == 30:
		_t_start = Time.get_ticks_usec()
		# List all StaticBody3D colliders near player height (y in 0..8 or 30..36) without visible mesh
		var p_pos: Vector3 = _main.player.global_position
		var inv_count := 0
		print("SPIRAL_START: player=%s enemies=%d phase=%s" % [str(p_pos), _main.enemies.size(), str(_main.get("spiral_phase"))])
		var bodies := _collect_static_bodies(_main.level_root)
		print("SPIRAL_STATIC_BODIES_TOTAL=%d" % bodies.size())
		for sb in bodies:
			var d_flat := Vector2(sb.global_position.x - p_pos.x, sb.global_position.z - p_pos.z).length()
			var dy := absf(sb.global_position.y - p_pos.y)
			if d_flat < 30.0 and dy < 6.0:
				var info := _describe_collider(sb)
				if not info["vis"]:
					inv_count += 1
					if inv_count <= 12:
						print("  INVISIBLE_BODY: %s pos=%s layer=%d" % [info["label"], str(info["pos"]), info["layer"]])
		print("SPIRAL_INVISIBLE_NEAR_PLAYER=%d" % inv_count)

	if _frames >= 35 and _frames <= 290:
		var p: Node3D = _main.player
		if p != null and is_instance_valid(p):
			# Equip rifle / fire shots toward nearest enemies every 8 frames
			if _frames % 8 == 0:
				var target_e: Node3D = null
				var best_d := 9999.0
				for e in _main.enemies:
					if not is_instance_valid(e):
						continue
					var d: float = (e as Node3D).global_position.distance_to(p.global_position)
					if d < best_d:
						best_d = d
						target_e = e
				if target_e != null:
					var origin := p.global_position + Vector3(0.0, 1.45, 0.0)
					var aim := target_e.global_position + Vector3(0.0, 1.35, 0.0)
					var dir := (aim - origin).normalized()
					var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
					var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 45.0)
					q.exclude = [p.get_rid()]
					var hit: Dictionary = space.intersect_ray(q)
					_shots_fired += 1
					if hit.is_empty():
						_shot_miss += 1
					else:
						var col: Object = hit["collider"]
						var hpos: Vector3 = hit["position"]
						if col == target_e or (col is Node and str((col as Node).name).begins_with("Enemy")) or col.get_script() == load("res://scripts/Enemy.gd"):
							_shot_enemy += 1
						else:
							var info := _describe_collider(col)
							var k: String = info["label"]
							_shot_hits[k] = int(_shot_hits.get(k, 0)) + 1
							if not info["vis"]:
								_shot_invisible += 1
							if _shot_samples.size() < 16:
								_shot_samples.append("SHOT#%d -> %s vis=%s dist=%.2f hit_pos=%s enemy_dist=%.2f" % [_shots_fired, k, str(info["vis"]), origin.distance_to(hpos), str(hpos), best_d])
					# Also trigger real gameplay bullet spawn
					if _main.has_method("spawn_bullet"):
						_main.call("spawn_bullet", origin, dir, true, 18.0, 95.0, 0.0)

			# Check enemy-to-wall & shield-to-head clipping every 25 frames
			if _frames % 25 == 0:
				var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
				for ei in range(_main.enemies.size()):
					var e: Node3D = _main.enemies[ei]
					if not is_instance_valid(e):
						continue
					var er := Vector2(e.global_position.x, e.global_position.z).length()
					if er > 25.0 or (er > 11.2 and er < 12.2):
						if _clip_events.size() < 12:
							_clip_events.append("ENEMY[%d] f=%d pos=(%.2f,%.2f,%.2f) r=%.2f" % [ei, _frames, e.global_position.x, e.global_position.y, e.global_position.z, er])
					# Head vs Player shield proximity
					if e.global_position.distance_to(p.global_position) < 2.2:
						_shield_clips += 1

	if _frames == 50:
		_save_shot("res://screens/spiral_l1_autoplay_1.png")
	if _frames == 160:
		_save_shot("res://screens/spiral_l1_autoplay_2.png")
	if _frames == 280:
		_save_shot("res://screens/spiral_l1_autoplay_3.png")
	if _frames == 295:
		var dt := float(Time.get_ticks_usec() - _t_start) / 1000000.0
		var fps := 265.0 / maxf(dt, 0.001)
		print("=== SPIRAL LEVEL 1 AUTOPLAY ANALYSIS ===")
		print("AVG_FPS=%.1f SHOTS=%d ENEMY_HITS=%d INVISIBLE_BLOCKED=%d MISSES=%d SHIELD_CLOSE_EVENTS=%d" % [fps, _shots_fired, _shot_enemy, _shot_invisible, _shot_miss, _shield_clips])
		print("--- SHOT BLOCKER BREAKDOWN ---")
		for k in _shot_hits.keys():
			print("  %s : %d" % [k, _shot_hits[k]])
		print("--- SAMPLE BLOCKED SHOTS ---")
		for s in _shot_samples:
			print("  " + s)
		print("--- ENEMY WALL/BOUNDARY EVENTS ---")
		for c in _clip_events:
			print("  " + c)
		print("END_PLAYER_POS=%s" % str(_main.player.global_position))
		quit(0)
		return true
	return false

func _collect_static_bodies(n: Node) -> Array[StaticBody3D]:
	var out: Array[StaticBody3D] = []
	if n == null:
		return out
	if n is StaticBody3D:
		out.append(n as StaticBody3D)
	for c in n.get_children():
		out.append_array(_collect_static_bodies(c))
	return out

func _save_shot(res_path: String) -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screens"))
	var img := root.get_texture().get_image()
	if img:
		img.save_png(ProjectSettings.globalize_path(res_path))
		print("SAVED: %s" % res_path)
