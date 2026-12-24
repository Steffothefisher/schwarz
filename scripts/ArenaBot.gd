extends CharacterBody3D

var team: int = 0 # 0 = Blue, 1 = Red
var bot_id: int = 0
var hp: float = 100.0
var max_hp: float = 100.0
var dead: bool = false
var fire_cd: float = 0.0
var base_speed: float = 6.2
var damage: float = 14.0
var main_ref: Node = null
var brain: RefCounted = null
var profile: Resource = null
var team_config: Resource = null
var body_mesh: MeshInstance3D = null
var hp_fill: MeshInstance3D = null
var role: String = "rifle"

# Utility AI runtime state
var current_action: String = "STRAFE_ENGAGE"
var decide_timer: float = 0.0
var suppression: float = 0.0
var was_recently_hit: float = 0.0
var flank_sign: float = 1.0
var jump_cd: float = 0.0

func setup(p_team: int, p_id: int, p_main: Node, p_brain: RefCounted, p_profile: Resource = null, p_team_cfg: Resource = null) -> void:
	team = p_team
	bot_id = p_id
	main_ref = p_main
	brain = p_brain
	profile = p_profile
	team_config = p_team_cfg
	flank_sign = -1.0 if (p_id % 2 == 0) else 1.0
	decide_timer = randf_range(0.05, 0.45)
	collision_layer = 4
	collision_mask = 1 | 4
	role = "heavy" if (p_id % 7 == 0) else ("shotgun" if (p_id % 5 == 0) else "rifle")
	max_hp = 420.0 if role == "heavy" else (290.0 if role == "shotgun" else 240.0)
	hp = max_hp
	damage = 12.0 if role == "heavy" else (6.0 if role == "shotgun" else 9.0)
	base_speed = 5.0 if role == "heavy" else (7.0 if role == "shotgun" else 6.2)
	fire_cd = randf_range(0.15, 0.85)

	var col := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	var sc := 1.25 if role == "heavy" else 1.0
	sh.radius = 0.36 * sc
	sh.height = 1.95 * sc
	col.shape = sh
	col.position.y = sh.height * 0.5
	add_child(col)

	var tcol := Color(0.18, 0.62, 1.0) if team == 0 else Color(1.0, 0.24, 0.22)
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = tcol
	bmat.roughness = 0.32
	bmat.metallic = 0.35
	bmat.emission_enabled = true
	bmat.emission = tcol
	bmat.emission_energy_multiplier = 0.65

	body_mesh = MeshInstance3D.new()
	var cm := CapsuleMesh.new()
	cm.radius = 0.36 * sc
	cm.height = 1.95 * sc
	body_mesh.mesh = cm
	body_mesh.material_override = bmat
	body_mesh.position.y = cm.height * 0.5
	add_child(body_mesh)

	var visor := MeshInstance3D.new()
	var vb := BoxMesh.new()
	vb.size = Vector3(0.46 * sc, 0.14 * sc, 0.18 * sc)
	visor.mesh = vb
	var vmat := StandardMaterial3D.new()
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vmat.albedo_color = Color(0.85, 0.96, 1.0) if team == 0 else Color(1.0, 0.88, 0.55)
	visor.material_override = vmat
	visor.position = Vector3(0.0, cm.height * 0.78, -0.32 * sc)
	add_child(visor)

	var bg := MeshInstance3D.new()
	var bgm := BoxMesh.new()
	bgm.size = Vector3(0.95, 0.10, 0.04)
	bg.mesh = bgm
	var bgmat := StandardMaterial3D.new()
	bgmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bgmat.albedo_color = Color(0.06, 0.06, 0.08)
	bg.material_override = bgmat
	bg.position = Vector3(0.0, cm.height + 0.35, 0.0)
	add_child(bg)

	hp_fill = MeshInstance3D.new()
	var fm := BoxMesh.new()
	fm.size = Vector3(0.90, 0.07, 0.06)
	hp_fill.mesh = fm
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = tcol.lightened(0.25)
	hp_fill.material_override = fmat
	hp_fill.position = Vector3(0.0, cm.height + 0.35, 0.0)
	add_child(hp_fill)

func take_damage(amount: float, _hs: bool = false, _pos: Vector3 = Vector3.ZERO, _dir: Vector3 = Vector3.ZERO) -> void:
	if dead:
		return
	hp -= amount
	was_recently_hit = 1.4
	suppression = minf(1.0, suppression + 0.35)
	if hp_fill != null:
		hp_fill.scale.x = maxf(0.001, clampf(hp / max_hp, 0.0, 1.0))
	if hp <= 0.0:
		dead = true
		collision_layer = 0
		collision_mask = 0
		visible = false
		if main_ref != null and main_ref.has_method("on_arena_bot_killed"):
			main_ref.on_arena_bot_killed(team)

func _pick_target(foes: Array, focus_w: float) -> Node3D:
	var best: Node3D = null
	var best_score := 999999.0
	for e in foes:
		if not is_instance_valid(e) or e.get("dead"):
			continue
		var d: float = global_position.distance_to(e.global_position)
		var hp_val: float = float(e.get("hp"))
		var sc: float = d * (1.0 - focus_w * 0.45) + hp_val * (focus_w * 0.55)
		if sc < best_score:
			best_score = sc
			best = e
	return best

func _decide_action(target: Node3D, allies_near: int, foes_near: int) -> String:
	var agg: float = float(profile.get("aggression"))
	var pref_r: float = float(profile.get("preferred_range"))
	var ret_hp: float = float(profile.get("retreat_hp_ratio"))
	var flank_c: float = float(profile.get("flank_chance"))
	var strafe_i: float = float(profile.get("strafe_intensity"))
	var sup_fear: float = float(profile.get("suppression_fear"))

	var hp_ratio := hp / max_hp
	var dist := global_position.distance_to(target.global_position)

	var scores := {
		"PUSH": agg * 55.0 + float(allies_near) * 8.0 - float(foes_near) * 10.0 + (20.0 if dist > pref_r else 0.0),
		"STRAFE_ENGAGE": (1.0 - clampf(absf(dist - pref_r) / 15.0, 0.0, 1.0)) * 60.0 + strafe_i * 20.0,
		"FLANK": flank_c * 50.0 + float(allies_near) * 6.0 + (15.0 if was_recently_hit > 0.0 else 0.0),
		"RETREAT_COVER": (75.0 * (1.0 - agg * 0.5) if hp_ratio <= ret_hp else 0.0) + (30.0 if foes_near > allies_near + 1 else 0.0) + suppression * sup_fear * 45.0,
	}
	var best_act := "STRAFE_ENGAGE"
	var best_sc := -999.0
	for k in scores.keys():
		var fs: float = float(scores[k]) + randf_range(-10.0, 10.0)
		if fs > best_sc:
			best_sc = fs
			best_act = k
	return best_act

func _physics_process(delta: float) -> void:
	if dead or main_ref == null or ("is_paused" in main_ref and main_ref.is_paused) or ("arena_waiting_start" in main_ref and main_ref.arena_waiting_start):
		return
	if fire_cd > 0.0:
		fire_cd -= delta
	if was_recently_hit > 0.0:
		was_recently_hit = maxf(0.0, was_recently_hit - delta)
	if suppression > 0.0:
		suppression = maxf(0.0, suppression - delta * 0.4)
	if jump_cd > 0.0:
		jump_cd = maxf(0.0, jump_cd - delta)

	var allies: Array = main_ref.arena_blue if team == 0 else main_ref.arena_red
	var foes: Array = main_ref.arena_red if team == 0 else main_ref.arena_blue
	var mdir := Vector3.ZERO
	var smult := 1.0
	var shoot_tgt: Node3D = null

	if profile != null:
		if team_config != null and team_config.get("pick_target_fn").is_valid():
			shoot_tgt = team_config.get("pick_target_fn").call(self, foes)
		else:
			shoot_tgt = _pick_target(foes, float(profile.get("focus_fire")))
		if shoot_tgt != null:
			if team_config != null and team_config.get("special_ability_fn").is_valid():
				team_config.get("special_ability_fn").call(self, delta)
			var sep_r := float(profile.get("separation_radius"))
			var use_custom_move: bool = (team_config != null and str(team_config.get("movement_name")) != "utility" and team_config.get("movement_fn").is_valid())
			if use_custom_move:
				mdir = team_config.get("movement_fn").call(self, shoot_tgt, allies, sep_r)
				smult = 1.0 + float(profile.get("aggression")) * 0.25
			else:
				var allies_near := 0
				var foes_near := 0
				var sep := Vector3.ZERO
				for a in allies:
					if a == self or not is_instance_valid(a) or a.get("dead"):
						continue
					var diff: Vector3 = global_position - a.global_position
					diff.y = 0.0
					var ad := diff.length()
					if ad < 9.0:
						allies_near += 1
					if ad > 0.01 and ad < sep_r:
						sep += diff.normalized() * ((sep_r - ad) / sep_r) * 1.4
				for f in foes:
					if not is_instance_valid(f) or f.get("dead"):
						continue
					if global_position.distance_to(f.global_position) < 11.0:
						foes_near += 1

				decide_timer -= delta
				if decide_timer <= 0.0:
					current_action = _decide_action(shoot_tgt, allies_near, foes_near)
					decide_timer = maxf(0.2, float(profile.get("reaction_time")))
					if randf() < 0.35:
						flank_sign *= -1.0

				var to_t := shoot_tgt.global_position - global_position
				to_t.y = 0.0
				var dir := to_t.normalized() if to_t.length() > 0.05 else Vector3.ZERO
				var right := Vector3(-dir.z, 0.0, dir.x)
				var strafe_i: float = float(profile.get("strafe_intensity"))

				match current_action:
					"PUSH":
						mdir = (dir * 0.9 + right * (sin(Time.get_ticks_msec() * 0.003 + bot_id) * 0.25 * strafe_i))
						smult = 1.15
					"STRAFE_ENGAGE":
						mdir = right * (flank_sign * maxf(0.25, strafe_i))
						smult = 0.95
					"FLANK":
						mdir = (dir * 0.45 + right * (0.9 * flank_sign))
						smult = 1.18
					"RETREAT_COVER":
						mdir = (-dir * 0.85 + right * (0.45 * flank_sign))
						smult = 1.10
				mdir = (mdir + sep).normalized() if (mdir + sep).length() > 0.05 else Vector3.ZERO

			if was_recently_hit > 0.0 and is_on_floor() and jump_cd <= 0.0 and randf() < float(profile.get("jump_dodge_chance")) * delta * 3.0:
				velocity.y = 7.8
				jump_cd = 1.6
	elif brain != null and brain.has_method("think"):
		var act: Dictionary = brain.think(self, foes, allies, delta)
		mdir = act.get("move", Vector3.ZERO)
		smult = clampf(float(act.get("speed_mult", 1.0)), 0.0, 1.6)
		shoot_tgt = act.get("shoot", null)

	velocity.x = mdir.x * base_speed * smult
	velocity.z = mdir.z * base_speed * smult
	if not is_on_floor():
		velocity.y -= 28.0 * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0
	move_and_slide()

	var look_pt := Vector3.ZERO
	if shoot_tgt != null and is_instance_valid(shoot_tgt) and not shoot_tgt.get("dead"):
		look_pt = shoot_tgt.global_position
	elif mdir.length_squared() > 0.04:
		look_pt = global_position + mdir * 4.0
	if look_pt != Vector3.ZERO:
		var flat := Vector3(look_pt.x, global_position.y, look_pt.z)
		if flat.distance_squared_to(global_position) > 0.04:
			look_at(flat, Vector3.UP)

	if shoot_tgt != null and is_instance_valid(shoot_tgt) and not shoot_tgt.get("dead") and fire_cd <= 0.0:
		var orig := global_position + Vector3(0.0, 1.35, 0.0)
		var tgt_p: Vector3 = shoot_tgt.global_position + Vector3(0.0, 1.25, 0.0)
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(orig, tgt_p)
		q.collision_mask = 1
		if space.intersect_ray(q).is_empty():
			var d_dir := (tgt_p - orig).normalized()
			if role == "shotgun":
				var sg_dist := orig.distance_to(tgt_p)
				var sg_hits := 0
				for _i in range(3):
					var sd := (d_dir + Vector3(randf_range(-0.08, 0.08), randf_range(-0.04, 0.04), randf_range(-0.08, 0.08))).normalized()
					main_ref.spawn_arena_tracer(orig, orig + sd * 28.0, team)
					if sg_dist < 24.0 and randf() < 0.55:
						sg_hits += 1
				if sg_hits > 0:
					shoot_tgt.take_damage(damage * float(sg_hits))
				fire_cd = randf_range(1.15, 1.45)
			else:
				var hit_chance := 0.44 if role == "heavy" else 0.48
				var end_p := tgt_p if randf() < hit_chance else (tgt_p + Vector3(randf_range(-1.8, 1.8), randf_range(-0.5, 0.7), randf_range(-1.8, 1.8)))
				main_ref.spawn_arena_tracer(orig, end_p, team)
				if end_p.distance_to(tgt_p) < 0.8:
					shoot_tgt.take_damage(damage)
				fire_cd = randf_range(0.62, 0.88) if role == "heavy" else randf_range(0.75, 1.05)
			if main_ref.has_method("play_sfx_at"):
				main_ref.play_sfx_at("rifle" if role == "heavy" else "shoot", orig, -12.0, 52.0)
