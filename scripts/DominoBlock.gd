extends RigidBody3D
class_name DominoBlock

const WIDTH := 2.5
const HEIGHT := 5.0
const THICKNESS := 0.48

var main_ref = null
var sfx_cd: float = 0.0
var hit_enemies: Dictionary = {}
var hp: float = 220.0
var max_hp: float = 220.0
var destroyed: bool = false
var slab_mat: StandardMaterial3D = null

func _ready() -> void:
	mass = 85.0
	can_sleep = true
	gravity_scale = 1.15
	continuous_cd = false
	contact_monitor = true
	max_contacts_reported = 6
	# Collide with world (1), player (2), enemies (4), other dominoes (8)
	# Layer 1 | 8 ensures Player & Enemy CharacterBody3Ds physically collide with dominoes!
	collision_layer = 1 | 8
	collision_mask = 1 | 2 | 4 | 8

	var pm := PhysicsMaterial.new()
	pm.friction = 0.72
	pm.bounce = 0.08
	physics_material_override = pm

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDTH, HEIGHT, THICKNESS)
	col.shape = box
	add_child(col)

	_build_visuals()
	body_entered.connect(_on_body_entered)

func _build_visuals() -> void:
	slab_mat = StandardMaterial3D.new()
	slab_mat.albedo_color = Color(0.05, 0.06, 0.08)
	slab_mat.roughness = 0.24
	slab_mat.metallic = 0.55

	var trim_mat := StandardMaterial3D.new()
	trim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	trim_mat.albedo_color = Color(0.12, 0.90, 1.0)
	trim_mat.emission_enabled = true
	trim_mat.emission = Color(0.12, 0.90, 1.0)
	trim_mat.emission_energy_multiplier = 2.4

	var pip_mat := StandardMaterial3D.new()
	pip_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pip_mat.albedo_color = Color(0.95, 0.98, 1.0)
	pip_mat.emission_enabled = true
	pip_mat.emission = Color(0.88, 0.96, 1.0)
	pip_mat.emission_energy_multiplier = 2.2

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(WIDTH, HEIGHT, THICKNESS)
	body.mesh = bm
	body.material_override = slab_mat
	add_child(body)

	# Glowing center divider bar on both faces
	var bar := MeshInstance3D.new()
	var bar_m := BoxMesh.new()
	bar_m.size = Vector3(WIDTH * 0.84, 0.08, THICKNESS + 0.03)
	bar.mesh = bar_m
	bar.material_override = trim_mat
	add_child(bar)

	# Glowing border edge strips
	for side in [-1.0, 1.0]:
		var edge := MeshInstance3D.new()
		var em := BoxMesh.new()
		em.size = Vector3(0.07, HEIGHT * 0.96, THICKNESS + 0.025)
		edge.mesh = em
		edge.position = Vector3(side * (WIDTH * 0.47), 0.0, 0.0)
		edge.material_override = trim_mat
		add_child(edge)

	# Random glowing domino pips on top & bottom halves
	var pip_geo := CylinderMesh.new()
	pip_geo.top_radius = 0.16
	pip_geo.bottom_radius = 0.16
	pip_geo.height = THICKNESS + 0.04
	var top_count := (randi() % 6) + 1
	var bot_count := (randi() % 6) + 1
	_add_pips(pip_geo, pip_mat, top_count, 1.25)
	_add_pips(pip_geo, pip_mat, bot_count, -1.25)

func _add_pips(geo: Mesh, mat: Material, count: int, cy: float) -> void:
	var patterns := {
		1: [Vector2(0, 0)],
		2: [Vector2(-0.55, 0.55), Vector2(0.55, -0.55)],
		3: [Vector2(-0.55, 0.55), Vector2(0, 0), Vector2(0.55, -0.55)],
		4: [Vector2(-0.55, 0.55), Vector2(0.55, 0.55), Vector2(-0.55, -0.55), Vector2(0.55, -0.55)],
		5: [Vector2(-0.55, 0.55), Vector2(0.55, 0.55), Vector2(0, 0), Vector2(-0.55, -0.55), Vector2(0.55, -0.55)],
		6: [Vector2(-0.55, 0.65), Vector2(0.55, 0.65), Vector2(-0.55, 0), Vector2(0.55, 0), Vector2(-0.55, -0.65), Vector2(0.55, -0.65)],
	}
	var pts: Array = patterns.get(count, patterns[1])
	for pt in pts:
		var p: Vector2 = pt as Vector2
		var m := MeshInstance3D.new()
		m.mesh = geo
		m.material_override = mat
		m.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		m.position = Vector3(p.x, cy + p.y, 0.0)
		add_child(m)

func _physics_process(delta: float) -> void:
	sfx_cd = maxf(0.0, sfx_cd - delta)
	# Crush enemies swept over or pinned under a tipping/falling 5m domino!
	var tipping := absf(global_transform.basis.y.y) < 0.93
	if tipping or linear_velocity.length() > 1.1 or angular_velocity.length() > 0.40:
		if main_ref != null and "enemies" in main_ref:
			var hit_dir := linear_velocity.normalized() if linear_velocity.length() > 0.2 else Vector3.DOWN
			for e in main_ref.enemies:
				if not is_instance_valid(e) or e.dying:
					continue
				var eid: int = e.get_instance_id()
				if hit_enemies.has(eid):
					continue
				var local_p := to_local(e.global_position + Vector3(0.0, 0.9, 0.0))
				if absf(local_p.x) < WIDTH * 0.62 and absf(local_p.y) < HEIGHT * 0.56 and absf(local_p.z) < 1.15:
					hit_enemies[eid] = true
					if e.has_method("take_damage"):
						e.take_damage(320.0, false, e.global_position, hit_dir)
					if main_ref.has_method("play_sfx"):
						main_ref.play_sfx("explosion")

func _on_body_entered(body: Node) -> void:
	if body != null and body.is_in_group("enemies") and body.has_method("take_damage") and not body.dying:
		var spd_e := linear_velocity.length() + angular_velocity.length() * 1.4
		if spd_e > 0.8 or absf(global_transform.basis.y.y) < 0.93:
			var dir := linear_velocity.normalized() if linear_velocity.length() > 0.2 else Vector3.DOWN
			body.take_damage(320.0, false, body.global_position, dir)
	if sfx_cd > 0.0:
		return
	var spd := linear_velocity.length() + angular_velocity.length() * 1.4
	if spd < 1.6:
		return
	sfx_cd = 0.22
	if main_ref != null and main_ref.has_method("play_sfx"):
		main_ref.play_sfx("wall_kick")

func take_damage(amount: float, _is_headshot: bool = false, hit_pos: Vector3 = Vector3.ZERO, hit_dir: Vector3 = Vector3.ZERO) -> void:
	if destroyed:
		return
	hp -= maxf(1.0, amount)
	# Bullet impact physically pushes the domino at the exact hit spot!
	if hit_dir.length_squared() > 0.01:
		sleeping = false
		var off := (hit_pos - global_position) if hit_pos != Vector3.ZERO else Vector3(0.0, 1.5, 0.0)
		apply_impulse(hit_dir.normalized() * clampf(amount * 2.2, 24.0, 180.0), off.limit_length(2.4))
	if main_ref != null and main_ref.has_method("spawn_wall_impact"):
		main_ref.spawn_wall_impact(hit_pos if hit_pos != Vector3.ZERO else global_position, -hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3.UP)
	# Darken/tint slab slightly toward glowing crack orange as damage rises
	if slab_mat != null:
		var dmg_t := clampf(1.0 - (hp / max_hp), 0.0, 1.0)
		slab_mat.albedo_color = Color(0.05 + dmg_t * 0.28, 0.06 + dmg_t * 0.08, 0.08)
		slab_mat.emission_enabled = dmg_t > 0.25
		slab_mat.emission = Color(1.0, 0.35, 0.08)
		slab_mat.emission_energy_multiplier = dmg_t * 1.4
	if hp <= 0.0:
		_shatter(hit_dir)

func _shatter(hit_dir: Vector3) -> void:
	if destroyed:
		return
	destroyed = true
	var root_parent := get_parent()
	if main_ref != null and "active_dominoes" in main_ref:
		main_ref.active_dominoes.erase(self)
	if main_ref != null and main_ref.has_method("play_sfx"):
		main_ref.play_sfx("explosion")
	# Spawn 12 tumbling obsidian/cyan rubble chunks
	if root_parent != null:
		var chunk_mat := StandardMaterial3D.new()
		chunk_mat.albedo_color = Color(0.09, 0.11, 0.14)
		chunk_mat.roughness = 0.45
		chunk_mat.metallic = 0.4
		var cyan_mat := StandardMaterial3D.new()
		cyan_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cyan_mat.albedo_color = Color(0.12, 0.90, 1.0)
		for i in range(12):
			var rb := RigidBody3D.new()
			rb.collision_layer = 0
			rb.collision_mask = 1
			rb.mass = 2.0
			var sx := 0.35 + randf() * 0.55
			var sy := 0.45 + randf() * 0.75
			var sz := 0.22 + randf() * 0.25
			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(sx, sy, sz)
			mi.mesh = bm
			mi.material_override = cyan_mat if (i % 4 == 0) else chunk_mat
			rb.add_child(mi)
			var cs := CollisionShape3D.new()
			var bs := BoxShape3D.new()
			bs.size = Vector3(sx, sy, sz)
			cs.shape = bs
			rb.add_child(cs)
			var spawn_off := Vector3(randf_range(-1.0, 1.0), randf_range(-2.0, 2.0), randf_range(-0.2, 0.2))
			rb.global_position = global_position + global_transform.basis * spawn_off
			root_parent.add_child(rb)
			var burst := Vector3(randf_range(-1.0, 1.0), randf_range(0.4, 1.4), randf_range(-1.0, 1.0)).normalized()
			var push := burst * randf_range(6.0, 14.0) + hit_dir.normalized() * 6.0
			rb.linear_velocity = push
			rb.angular_velocity = Vector3(randf_range(-8, 8), randf_range(-8, 8), randf_range(-8, 8))
			var tw := rb.create_tween()
			tw.tween_interval(4.2)
			tw.tween_callback(rb.queue_free)
	queue_free()
