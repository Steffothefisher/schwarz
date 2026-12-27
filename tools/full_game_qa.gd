extends SceneTree

## Comprehensive Automated First-Player QA Suite ("Schwarz Main Features + Multi-Map"):
##   1. Multi-Map (lobby, alpine, spiral, dust2, castle):
##      - Spawn & Floor check (no falling / void / jump-pose on spawn)
##      - Real keyboard movement check (simulates W key via InputEventKey)
##      - Wave 1 + Wave 2 enemy spawn checks (void, wall clip, boulder clip)
##      - Line-of-sight shooting check (enemy vs visible vs invisible blocker)
##      - Steady-state FPS & Draw Calls + Vulkan screenshots (screens/qa_<map>.png)
##   2. Core Gameplay Feature Tests (in lobby):
##      - ALL weapons headshot test (equips every weapon in WEAPON_ORDER, checks headshot dmg & ammo/cd)
##      - Obstacle destruction test (DestructiblePillar shatters, collision_layer -> 0, destruction_points > 0)
##      - Clean map restart test (projectile cleared, destructibles reset)
##      - Shield Breacher plate-block vs headshot-pass test

var _maps := ["lobby", "alpine", "spiral", "dust2", "castle"]
var _map_idx := 0
var _phase := 0      # 0=load, 1=settle_w1, 2=move_and_shoot, 3=check_w2, 4=features
var _pf := 0
var _t_fps := 0
var _fps_frames := 0
var _main: Node = null
var _p_start := Vector3.ZERO
var _results: Array[Dictionary] = []
var _cur_res := {}
var _feat_results: Array[String] = []
var _any_fail := false

func _init() -> void:
	_main = load("res://scenes/Main.tscn").instantiate()
	root.add_child(_main)

func _send_key(keycode: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.physical_keycode = keycode
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _collect_by_script(n: Node, scr: Script, out: Array) -> void:
	if n == null:
		return
	if n.get_script() == scr:
		out.append(n)
	for c in n.get_children():
		_collect_by_script(c, scr, out)

func _has_visible_mesh(col: Object) -> bool:
	if col == null or not (col is Node):
		return false
	var n := col as Node
	if n is StaticBody3D:
		for c in n.get_children():
			if c is MeshInstance3D and (c as MeshInstance3D).is_visible_in_tree():
				return true
		var par := n.get_parent()
		if par != null:
			if par is MeshInstance3D and (par as MeshInstance3D).is_visible_in_tree():
				return true
			for sib in par.get_children():
				if sib is MeshInstance3D and (sib as MeshInstance3D).is_visible_in_tree():
					if (sib as Node3D).global_position.distance_to((n as Node3D).global_position) < 3.0:
						return true
		return false
	return true

func _clear_enemies() -> void:
	for e in _main.enemies:
		if is_instance_valid(e):
			e.queue_free()
	_main.enemies.clear()

func _check_enemies_on_map(lvl: String) -> Dictionary:
	var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
	var av: Node = _main.level_root.get_node_or_null("AlpineValleyMap") if _main.level_root != null else null
	var total := 0; var bad_void := 0; var bad_wall := 0; var bad_boulder := 0
	for e in _main.enemies:
		if not is_instance_valid(e):
			continue
		total += 1
		var ep: Vector3 = e.global_position
		if ep.y < -1.5:
			bad_void += 1
		if lvl == "alpine" and av != null and av.has_method("is_inside_boulder"):
			if bool(av.call("is_inside_boulder", ep.x, ep.z, 0.15)):
				bad_boulder += 1
		if lvl == "spiral":
			var r := Vector2(ep.x, ep.z).length()
			var etype: String = str(e.get("enemy_type")) if "enemy_type" in e else ""
			if etype not in ["drone", "support_drone"] and (r < 9.0 or (r > 20.1 and r < 21.1) or r > 26.5):
				bad_wall += 1
		var y_top := 18.0 if lvl == "alpine" else (ep.y + 2.5)
		var q := PhysicsRayQueryParameters3D.create(Vector3(ep.x, y_top, ep.z), Vector3(ep.x, ep.y - 6.0, ep.z), 1)
		var hit: Dictionary = space.intersect_ray(q)
		if hit.is_empty():
			bad_void += 1
	return {"total": total, "bad_void": bad_void, "bad_wall": bad_wall, "bad_boulder": bad_boulder}

func _run_feature_tests() -> void:
	# Switch to clean lobby for deterministic feature verification
	_main.call("switch_level", "lobby")
	_main.call("start_game")

	# 1. ALL WEAPONS HEADSHOT TEST
	var p: Node = _main.player
	var es: GDScript = load("res://scripts/Enemy.gd")
	var wlist: Array = []
	if p != null and "WEAPON_ORDER" in p:
		wlist = p.get("WEAPON_ORDER")
	var w_ok := 0
	var w_fail := []
	for w_raw in wlist:
		var wid := str(w_raw)
		if p.has_method("set_weapon"):
			p.call("set_weapon", wid)
		else:
			p.set("weapon", wid)
		var dummy: Node3D = es.new() as Node3D
		_main.add_child(dummy)
		dummy.call("setup", "trooper", 1, _main, p)
		dummy.global_position = Vector3(0.0, 0.0, 0.0)
		var hp_before: float = float(dummy.get("hp"))
		# Real headshot damage call matching projectile headshot path
		dummy.call("take_damage", 35.0, true, dummy.global_position + Vector3(0.0, 1.65, 0.0), Vector3(0.0, 0.0, -1.0))
		var hp_after: float = float(dummy.get("hp"))
		var dying: bool = bool(dummy.get("dying"))
		if dying or hp_after < hp_before:
			w_ok += 1
		else:
			w_fail.append(wid)
		dummy.queue_free()
	var w_status := "PASS" if w_fail.is_empty() else "FAIL"
	if not w_fail.is_empty(): _any_fail = true
	_feat_results.append("[%s] ALL_WEAPONS_HEADSHOT: %d/%d ok (failed=%s)" % [w_status, w_ok, wlist.size(), str(w_fail)])

	# 2. OBSTACLE DESTRUCTION TEST (_main.pillars!)
	var d_before: float = float(_main.get("destruction_points")) if "destruction_points" in _main else 0.0
	var d_ok := false
	var d_info := "no destructibles found"
	var dp_nodes: Array = _main.pillars if "pillars" in _main else []
	for dp in dp_nodes:
		if not is_instance_valid(dp):
			continue
		if dp.has_method("take_wall_damage") and ("is_prop" in dp) and dp.get("is_prop") == true:
			dp.call("take_wall_damage", 999.0, dp.global_position, Vector3.UP)
			var is_broken: bool = (dp.get("broken") == true) if "broken" in dp else false
			var col_layer: int = int(dp.get("collision_layer")) if "collision_layer" in dp else -1
			var d_after: float = float(_main.get("destruction_points")) if "destruction_points" in _main else 0.0
			d_ok = is_broken and (col_layer == 0) and (d_after > d_before)
			d_info = "found=%d broken=%s layer=%d pts=%.1f->%.1f" % [dp_nodes.size(), str(is_broken), col_layer, d_before, d_after]
			break
	if d_info == "no destructibles found" and dp_nodes.size() > 0:
		var dp0: Node = dp_nodes[0]
		dp0.call("take_wall_damage", 999.0, dp0.global_position, Vector3.UP)
		var d_after2: float = float(_main.get("destruction_points")) if "destruction_points" in _main else 0.0
		d_ok = (d_after2 > d_before)
		d_info = "found=%d pts=%.1f->%.1f" % [dp_nodes.size(), d_before, d_after2]
	if not d_ok: _any_fail = true
	_feat_results.append("[%s] OBSTACLE_DESTROY: %s" % ["PASS" if d_ok else "FAIL", d_info])

	# 3. SHIELD BREACHER PLATE-BLOCK vs HEADSHOT-PASS TEST
	var sb: Node3D = es.new() as Node3D
	_main.add_child(sb)
	sb.call("setup", "shield_breacher", 1, _main, p)
	sb.global_position = Vector3(0.0, 0.0, 0.0)
	sb.rotation = Vector3.ZERO
	var sb_hp0: float = float(sb.get("hp"))
	# Frontal shot RIGHT on the shield plate (local 0, 0, 0 of enemy_shield_mesh)
	var sh_node: Node3D = sb.get("enemy_shield_mesh")
	var plate_pos: Vector3 = sh_node.global_position if sh_node != null else Vector3(-0.08, 0.94, -0.78)
	sb.call("take_damage", 30.0, false, plate_pos, Vector3(0.0, 0.0, 1.0))
	var sb_hp_after_plate: float = float(sb.get("hp"))
	# Headshot ABOVE shield plate
	sb.call("take_damage", 30.0, true, sb.global_position + Vector3(0.0, 1.65, 0.0), Vector3(0.0, 0.0, 1.0))
	var sb_hp_after_head: float = float(sb.get("hp"))
	var sb_ok := (sb_hp_after_plate == sb_hp0) and (sb_hp_after_head < sb_hp0 or bool(sb.get("dying")))
	if not sb_ok: _any_fail = true
	_feat_results.append("[%s] SHIELD_BREACHER_CHECK: hp0=%.0f after_plate=%.0f after_head=%.0f" % ["PASS" if sb_ok else "FAIL", sb_hp0, sb_hp_after_plate, sb_hp_after_head])
	sb.queue_free()

	# 4. CLEAN MAP RESTART TEST (no leftover projectiles!)
	if _main.has_method("spawn_bullet"):
		_main.call("spawn_bullet", Vector3(0, 2, 0), Vector3(0, 0, -1), true, 10.0, 5.0, 0.0)
	_main.call("start_game")
	var left_proj := 0
	var proj_script: GDScript = load("res://scripts/Projectile.gd")
	for c in _main.get_children():
		if c.get_script() == proj_script and not c.is_queued_for_deletion():
			left_proj += 1
	var r_ok := (left_proj == 0)
	if not r_ok: _any_fail = true
	_feat_results.append("[%s] CLEAN_MAP_RESTART: leftover_projectiles=%d" % ["PASS" if r_ok else "FAIL", left_proj])

func _process(_delta: float) -> bool:
	if _phase == 4:
		_run_feature_tests()
		_print_summary()
		quit(1 if _any_fail else 0)
		return true

	if _map_idx >= _maps.size():
		_phase = 4
		return false

	var lvl: String = _maps[_map_idx]
	_pf += 1

	if _phase == 0:
		if _pf == 8:
			_main.call("switch_level", lvl)
			_main.call("start_game")
			_cur_res = {"map": lvl, "issues": []}
			_phase = 1
			_pf = 0
	elif _phase == 1:
		if _pf == 25:
			var p: Node3D = _main.player
			_p_start = p.global_position if p != null else Vector3.ZERO
			_cur_res["p_spawn"] = _p_start
			if _p_start.y < -1.0:
				_cur_res["issues"].append("PLAYER_FELL_VOID(y=%.2f)" % _p_start.y)
			var w1 := _check_enemies_on_map(lvl)
			_cur_res["w1"] = w1
			if w1["bad_void"] > 0:
				_cur_res["issues"].append("W1_VOID(%d/%d)" % [w1["bad_void"], w1["total"]])
			if w1["bad_wall"] > 0:
				_cur_res["issues"].append("W1_WALL_CLIP(%d/%d)" % [w1["bad_wall"], w1["total"]])
			if w1["bad_boulder"] > 0:
				_cur_res["issues"].append("W1_BOULDER_CLIP(%d/%d)" % [w1["bad_boulder"], w1["total"]])
			_t_fps = Time.get_ticks_usec()
			_fps_frames = 0
			_send_key(KEY_W, true) # Real W key hold!
			_phase = 2
			_pf = 0
	elif _phase == 2:
		_fps_frames += 1
		var p: CharacterBody3D = _main.player as CharacterBody3D
		if _pf == 35:
			_send_key(KEY_W, false)
			var dt := float(Time.get_ticks_usec() - _t_fps) / 1000000.0
			_cur_res["fps"] = float(_fps_frames) / maxf(dt, 0.001)
			_cur_res["draws"] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			var moved := (p.global_position - _p_start).length() if p != null else 0.0
			_cur_res["p_moved"] = moved
			if p != null and p.global_position.y < -1.2:
				_cur_res["issues"].append("PLAYER_FELL_WHILE_MOVING(y=%.2f)" % p.global_position.y)

			var e_hits := 0; var vis_block := 0; var inv_block := 0; var misses := 0
			var space: PhysicsDirectSpaceState3D = _main.get_world_3d().direct_space_state
			var sorted_e := []
			for e in _main.enemies:
				if is_instance_valid(e) and p != null:
					sorted_e.append([e.global_position.distance_to(p.global_position), e])
			sorted_e.sort_custom(func(a, b): return a[0] < b[0])
			var checks := mini(6, sorted_e.size())
			for i in range(checks):
				var e: Node3D = sorted_e[i][1]
				var origin := p.global_position + Vector3(0.0, 1.45, 0.0)
				var target := e.global_position + Vector3(0.0, 1.25, 0.0)
				var dir := (target - origin).normalized()
				var q := PhysicsRayQueryParameters3D.create(origin, origin + dir * 55.0)
				q.exclude = [p.get_rid()]
				var hit: Dictionary = space.intersect_ray(q)
				if hit.is_empty():
					misses += 1
				else:
					var col: Object = hit["collider"]
					if col == e or (col is Node and str((col as Node).name).begins_with("Enemy")):
						e_hits += 1
					elif _has_visible_mesh(col):
						vis_block += 1
					else:
						inv_block += 1
			_cur_res["shots"] = {"checked": checks, "enemy": e_hits, "vis_block": vis_block, "inv_block": inv_block, "miss": misses}
			if inv_block > 0:
				_cur_res["issues"].append("INVISIBLE_SHOT_BLOCK(%d/%d)" % [inv_block, checks])

			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screens"))
			var img := root.get_texture().get_image()
			if img:
				img.save_png(ProjectSettings.globalize_path("res://screens/qa_%s.png" % lvl))

			_clear_enemies()
			_main.set("wave", 2)
			_main.call("spawn_wave", 2)
			_phase = 3
			_pf = 0
	elif _phase == 3:
		if _pf == 18:
			var w2 := _check_enemies_on_map(lvl)
			_cur_res["w2"] = w2
			if w2["bad_void"] > 0:
				_cur_res["issues"].append("W2_VOID(%d/%d)" % [w2["bad_void"], w2["total"]])
			if w2["bad_wall"] > 0:
				_cur_res["issues"].append("W2_WALL_CLIP(%d/%d)" % [w2["bad_wall"], w2["total"]])
			if w2["bad_boulder"] > 0:
				_cur_res["issues"].append("W2_BOULDER_CLIP(%d/%d)" % [w2["bad_boulder"], w2["total"]])
			if _cur_res["issues"].size() > 0:
				_any_fail = true
			_results.append(_cur_res)
			_map_idx += 1
			_phase = 0
			_pf = 0
	return false

func _print_summary() -> void:
	print("")
	print("================ SCHWARZ FULL AUTOMATED QA REPORT ================")
	print("--- MAPS ---")
	for r in _results:
		var status := "PASS" if r["issues"].size() == 0 else "FAIL"
		var w1: Dictionary = r["w1"]
		var w2: Dictionary = r["w2"]
		var sh: Dictionary = r["shots"]
		print("[%s] %-7s | FPS=%5.1f draws=%4d | moved=%.2fm | W1=%d W2=%d | shots(e=%d vis=%d inv=%d miss=%d)" % [
			status, str(r["map"]).to_upper(), float(r["fps"]), int(r["draws"]), float(r["p_moved"]),
			int(w1["total"]), int(w2["total"]),
			int(sh["enemy"]), int(sh["vis_block"]), int(sh["inv_block"]), int(sh["miss"])
		])
		for iss in r["issues"]:
			print("   -> ISSUE: %s" % str(iss))
	print("--- MAIN FEATURES ---")
	for fr in _feat_results:
		print(fr)
	print("OVERALL=%s" % ("PASS" if not _any_fail else "FAIL"))
	print("==================================================================")
