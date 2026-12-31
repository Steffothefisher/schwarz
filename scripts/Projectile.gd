extends Node3D
class_name Projectile

## Handles Schwarz Bullets (tracer + expanding air-ripple rings), Rockets, and Bouncing Grenades.

var kind: String = "bullet" # bullet, rocket, grenade, knife, boomerang, molotov, nail, saw, sticky, shuriken, flame, arrow, explosive_bolt, fire_bolt
var bounces_left: int = 3
var stuck_target: Node3D = null
var stuck_offset: Vector3 = Vector3.ZERO
var stuck_fuse: float = 0.75 # 40% shorter (1.25 -> 0.75)
var knife_dist_traveled: float = 0.0
var gravity_drop: float = 9.8
var pierce_walls: bool = false
var from_player: bool = true
var velocity: Vector3 = Vector3.ZERO
var damage: float = 32.0
var returning: bool = false
var hit_ids: Dictionary = {}
var passed_rids: Array[RID] = []
var dodge_awarded: bool = false
var life: float = 2.2
var fuse: float = 1.45
var ripple_timer: float = 0.0
var main_ref: Node = null
var visual_mesh: Node3D = null

func setup(p_kind: String, p_origin: Vector3, p_vel: Vector3, p_from_player: bool, p_damage: float, p_main: Node) -> void:
	kind = p_kind
	global_position = p_origin
	velocity = p_vel
	from_player = p_from_player
	damage = p_damage
	main_ref = p_main

	# Attach hybrid Ribbon-Trail + subtle Sonic Shockwave Rings (skip player bullet trails when >= 20 live enemies!)
	var skip_player_trail: bool = (from_player and kind == "bullet" and main_ref != null and main_ref.has_method("is_high_enemy_load") and main_ref.is_high_enemy_load())
	if not skip_player_trail and kind in ["bullet", "rocket", "grenade", "nail", "arrow", "explosive_bolt", "fire_bolt", "molotov", "sticky", "shuriken"]:
		var tr_script: GDScript = load("res://scripts/ProjectileTrail.gd")
		var tr := tr_script.new() as Node3D
		tr.name = "ProjectileTrail"
		if kind == "shuriken":
			tr.set("trail_color", Color(0.75, 0.92, 1.0, 0.55)) # Sleek icy silver-cyan ninja trail!
			tr.set("ring_interval_dist", 6.0)
			tr.set("ring_alpha", 0.14)
		elif kind in ["rocket", "grenade", "molotov", "explosive_bolt", "fire_bolt", "sticky"]:
			tr.set("trail_color", Color(1.0, 0.55, 0.2, 0.70)) # Warm orange for explosives!
			tr.set("ring_interval_dist", 2.5)
			tr.set("ring_alpha", 0.34)
		elif not from_player:
			tr.set("trail_color", Color(1.0, 0.36, 0.32, 0.52)) # Subtle crimson-white for enemy bullets
			tr.set("ring_start_color", Color(1.0, 0.22, 0.18)) # Red -> White-Gray ring fade!
			tr.set("ring_interval_dist", 2.5)
			tr.set("ring_alpha", 0.34)
		else:
			tr.set("trail_color", Color(0.85, 0.92, 1.0, 0.55)) # Crisp white-blue for player bullets
			tr.set("ring_interval_dist", 2.5)
			tr.set("ring_alpha", 0.34)
		add_child(tr)

	if kind == "bullet":
		life = 2.2
		_build_bullet_visual()
	elif kind == "rocket":
		life = 4.0
		_build_rocket_visual()
	elif kind == "grenade":
		fuse = 1.45
		life = 3.0
		_build_grenade_visual()
	elif kind == "knife":
		life = 2.6
		_build_knife_visual()
	elif kind == "boomerang":
		life = 1.96 # -30% flight duration (was 2.8)
		_build_boomerang_visual()
	elif kind == "molotov":
		life = 4.0
		_build_molotov_visual()
	elif kind == "nail":
		life = 2.8
		_build_nail_visual()
	elif kind == "saw":
		life = 3.5
		bounces_left = 3
		_build_saw_visual()
	elif kind == "sticky":
		life = 5.0
		stuck_fuse = 0.75 # 40% shorter (1.25 -> 0.75)
		_build_sticky_visual()
	elif kind == "shuriken":
		life = 2.4
		_build_shuriken_visual()
	elif kind == "flame":
		life = 1.35 # +100% range with realistic gravity arc to floor!
		_build_flame_visual()
	elif kind == "arrow":
		life = 3.2
		_build_arrow_visual()
	elif kind == "explosive_bolt":
		life = 4.0
		stuck_fuse = 0.21 # 40% shorter (0.35 -> 0.21)
		_build_explosive_bolt_visual()
	elif kind == "fire_bolt":
		life = 3.6
		_build_fire_bolt_visual()
	elif kind == "balloon_bolt":
		life = 3.6
		_build_balloon_bolt_visual()

	if velocity.length_squared() > 0.01 and kind != "grenade":
		look_at(global_position + velocity.normalized(), Vector3.UP)

func _build_bullet_visual() -> void:
	# Bullet core scaled to 20% for crisp realistic Schwarz 9mm projectiles
	var core := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.016
	s.height = 0.032
	core.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(1.0, 0.92, 0.35) if from_player else Color(1.0, 0.35, 0.45)
	mat.emission_enabled = true
	mat.emission = mat.albedo_color
	mat.emission_energy_multiplier = 4.0
	core.material_override = mat
	add_child(core)

	# Elongated Schwarz tracer streak behind the bullet (20% scale)
	var streak := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.004
	cyl.bottom_radius = 0.024
	cyl.height = 0.68 if from_player else 0.52
	streak.mesh = cyl
	streak.rotation_degrees = Vector3(90, 0, 0)
	streak.position = Vector3(0, 0, cyl.height * 0.5)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.albedo_color = Color(0.82, 0.98, 0.9, 0.62) if from_player else Color(1.0, 0.42, 0.52, 0.62)
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material_override = smat
	add_child(streak)
	# Old refraction wake cone removed — clean hybrid Ribbon-Trail + Sonic Rings handled by ProjectileTrail.gd!

func _build_rocket_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var r_scn: PackedScene = load("res://assets/weapons/fc/rocket_round.scn")
	if r_scn != null:
		var inst := r_scn.instantiate()
		inst.scale = Vector3.ONE * 1.45
		inst.rotation_degrees = Vector3(-90.0, 0.0, 0.0) # Rotate +Y warhead tip to point forward (-Z)!
		visual_mesh.add_child(inst)
		add_child(visual_mesh)
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.1
	cyl.bottom_radius = 0.14
	cyl.height = 0.95
	visual_mesh.mesh = cyl
	visual_mesh.rotation_degrees = Vector3(90, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.22, 0.18)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.45, 0.12)
	mat.emission_energy_multiplier = 3.2
	visual_mesh.material_override = mat
	add_child(visual_mesh)

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.55, 0.18)
	light.light_energy = 3.0
	light.omni_range = 8.0
	add_child(light)

func _build_grenade_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var g_scn: PackedScene = load("res://assets/weapons/fc/frag_grenade.scn")
	if g_scn != null:
		var inst := g_scn.instantiate()
		inst.scale = Vector3.ONE * 2.2
		visual_mesh.add_child(inst)
		add_child(visual_mesh)
		return
	var sph := SphereMesh.new()
	sph.radius = 0.11 # 50% grenade size (0.22 -> 0.11)
	sph.height = 0.22
	visual_mesh.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.14, 0.42, 0.22)
	mat.metallic = 0.65
	mat.roughness = 0.32
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.15, 0.12)
	mat.emission_energy_multiplier = 1.6
	visual_mesh.material_override = mat
	add_child(visual_mesh)

static func build_tactical_arrow() -> Node3D:
	# Sleek carbon arrow with sharp steel broadhead (-Z) and bright red/white fletching!
	var root := Node3D.new()
	var shaft_mat := StandardMaterial3D.new()
	shaft_mat.albedo_color = Color(0.16, 0.17, 0.20)
	shaft_mat.metallic = 0.55
	shaft_mat.roughness = 0.42
	var tip_mat := StandardMaterial3D.new()
	tip_mat.albedo_color = Color(0.88, 0.92, 0.96)
	tip_mat.metallic = 0.96
	tip_mat.roughness = 0.14
	var fletch_mat := StandardMaterial3D.new()
	fletch_mat.albedo_color = Color(0.95, 0.22, 0.18)
	fletch_mat.roughness = 0.65

	# Carbon shaft
	var shaft := MeshInstance3D.new()
	var sm := CylinderMesh.new()
	sm.top_radius = 0.008; sm.bottom_radius = 0.008; sm.height = 0.72; sm.radial_segments = 8
	shaft.mesh = sm
	shaft.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	shaft.material_override = shaft_mat
	root.add_child(shaft)

	# Sharp conical steel broadhead pointing forward (-Z)
	var head := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.0; hm.bottom_radius = 0.022; hm.height = 0.11; hm.radial_segments = 4
	head.mesh = hm
	head.position = Vector3(0.0, 0.0, -0.41)
	head.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	head.material_override = tip_mat
	root.add_child(head)

	# 3 fletching vanes at the tail (+Z)
	for fi in range(3):
		var vane := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.004, 0.036, 0.13)
		vane.mesh = vm
		var ang := float(fi) * (TAU / 3.0)
		vane.position = Vector3(sin(ang) * 0.018, cos(ang) * 0.018, 0.29)
		vane.rotation = Vector3(0.0, 0.0, -ang)
		vane.material_override = fletch_mat
		root.add_child(vane)
	return root

static func build_tactical_knife() -> Node3D:
	# Sleek razor-sharp double-edged tactical throwing knife pointing straight forward (-Z)!
	var root := Node3D.new()
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.86, 0.90, 0.95)
	steel_mat.metallic = 0.96
	steel_mat.roughness = 0.16
	var guard_mat := StandardMaterial3D.new()
	guard_mat.albedo_color = Color(0.24, 0.26, 0.30)
	guard_mat.metallic = 0.88
	guard_mat.roughness = 0.30
	var grip_mat := StandardMaterial3D.new()
	grip_mat.albedo_color = Color(0.11, 0.12, 0.14)
	grip_mat.metallic = 0.15
	grip_mat.roughness = 0.78

	# 1. Double-edged diamond dagger blade (ArrayMesh pointing along -Z!)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tip := Vector3(0.0, 0.0, -0.34)
	var b_l := Vector3(-0.028, 0.0, -0.02)
	var b_r := Vector3(0.028, 0.0, -0.02)
	var b_t := Vector3(0.0, 0.008, -0.02)
	var b_b := Vector3(0.0, -0.008, -0.02)
	# 4 tapered bevel faces
	for tri in [[b_l, b_t, tip], [b_t, b_r, tip], [b_r, b_b, tip], [b_b, b_l, tip]]:
		st.add_vertex(tri[0])
		st.add_vertex(tri[1])
		st.add_vertex(tri[2])
	# Flat blade base cap
	st.add_vertex(b_l); st.add_vertex(b_b); st.add_vertex(b_t)
	st.add_vertex(b_t); st.add_vertex(b_b); st.add_vertex(b_r)
	st.generate_normals()
	var blade := MeshInstance3D.new()
	blade.mesh = st.commit()
	blade.material_override = steel_mat
	root.add_child(blade)

	# 2. Steel crossguard
	var guard := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(0.11, 0.018, 0.018)
	guard.mesh = gbm
	guard.position = Vector3(0.0, 0.0, -0.012)
	guard.material_override = guard_mat
	root.add_child(guard)

	# 3. Slim wrapped dark tactical handle
	var grip := MeshInstance3D.new()
	var grbm := BoxMesh.new()
	grbm.size = Vector3(0.032, 0.020, 0.14)
	grip.mesh = grbm
	grip.position = Vector3(0.0, 0.0, 0.068)
	grip.material_override = grip_mat
	root.add_child(grip)

	# 4. Steel pommel cap
	var pom := MeshInstance3D.new()
	var pbm := CylinderMesh.new()
	pbm.top_radius = 0.018
	pbm.bottom_radius = 0.018
	pbm.height = 0.022
	pbm.radial_segments = 10
	pom.mesh = pbm
	pom.position = Vector3(0.0, 0.0, 0.148)
	pom.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	pom.material_override = guard_mat
	root.add_child(pom)

	return root

func _build_knife_visual() -> void:
	visual_mesh = build_tactical_knife()
	visual_mesh.scale = Vector3.ONE * 1.35
	visual_mesh.rotation = Vector3(PI, 0.0, PI * 0.5) # Blade backward (PI) + vertical thin-edge slicing (Z = 90 deg)!
	add_child(visual_mesh)

static func build_tactical_shuriken() -> Node3D:
	# Razor-sharp 4-point beveled steel ninja shuriken lying flat on XZ plane!
	var root := Node3D.new()
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.84, 0.89, 0.96)
	steel_mat.metallic = 0.96
	steel_mat.roughness = 0.14
	var hub_mat := StandardMaterial3D.new()
	hub_mat.albedo_color = Color(0.14, 0.16, 0.20)
	hub_mat.metallic = 0.85
	hub_mat.roughness = 0.35

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r_out := 0.22
	var r_in := 0.068
	var h := 0.012
	for i in range(4):
		var a0 := float(i) * PI * 0.5
		var a_l := a0 - PI * 0.25
		var a_r := a0 + PI * 0.25
		var tip := Vector3(cos(a0) * r_out, 0.0, sin(a0) * r_out)
		var l_pt := Vector3(cos(a_l) * r_in, 0.0, sin(a_l) * r_in)
		var r_pt := Vector3(cos(a_r) * r_in, 0.0, sin(a_r) * r_in)
		var top_c := Vector3(cos(a0) * 0.032, h, sin(a0) * 0.032)
		var bot_c := Vector3(cos(a0) * 0.032, -h, sin(a0) * 0.032)
		for tri in [
			[l_pt, top_c, tip], [top_c, r_pt, tip],
			[tip, bot_c, l_pt], [r_pt, bot_c, tip],
		]:
			st.add_vertex(tri[0]); st.add_vertex(tri[1]); st.add_vertex(tri[2])
	st.generate_normals()
	var star := MeshInstance3D.new()
	star.mesh = st.commit()
	star.material_override = steel_mat
	root.add_child(star)

	var hub := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.036; hm.bottom_radius = 0.036; hm.height = 0.028; hm.radial_segments = 12
	hub.mesh = hm
	hub.material_override = hub_mat
	root.add_child(hub)
	return root

static func build_tactical_boomerang() -> Node3D:
	# Sleek curved V-wing carbon/gold tactical boomerang lying flat on XZ plane!
	var root := Node3D.new()
	var wing_mat := StandardMaterial3D.new()
	wing_mat.albedo_color = Color(0.18, 0.20, 0.24)
	wing_mat.metallic = 0.72
	wing_mat.roughness = 0.28
	var edge_mat := StandardMaterial3D.new()
	edge_mat.albedo_color = Color(0.96, 0.74, 0.16)
	edge_mat.metallic = 0.65
	edge_mat.roughness = 0.22
	edge_mat.emission_enabled = true
	edge_mat.emission = Color(0.96, 0.68, 0.12)
	edge_mat.emission_energy_multiplier = 0.65

	# Curved airfoil arms (left & right swept wings)
	for side in [-1.0, 1.0]:
		for seg in range(4):
			var f := float(seg) / 3.0
			var arm := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.16, 0.026 * (1.0 - f * 0.35), 0.105 * (1.0 - f * 0.28))
			arm.mesh = bm
			var s_f: float = float(side)
			var px: float = s_f * (0.07 + f * 0.29)
			var pz: float = -0.05 + f * f * 0.22
			arm.position = Vector3(px, 0.0, pz)
			arm.rotation_degrees = Vector3(0.0, -s_f * (16.0 + f * 24.0), 0.0)
			arm.material_override = edge_mat if seg == 3 else wing_mat
			root.add_child(arm)

	# Central elbow cap with gold stripe
	var cap := MeshInstance3D.new()
	var cm := BoxMesh.new()
	cm.size = Vector3(0.14, 0.032, 0.11)
	cap.mesh = cm
	cap.position = Vector3(0.0, 0.0, -0.075)
	cap.material_override = edge_mat
	root.add_child(cap)
	return root

func _build_boomerang_visual() -> void:
	visual_mesh = build_tactical_boomerang()
	add_child(visual_mesh)

func _build_molotov_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var m_scn: PackedScene = load("res://assets/weapons/fc/incendiary_grenade.scn")
	if m_scn != null:
		var inst := m_scn.instantiate()
		inst.scale = Vector3.ONE * 1.9
		visual_mesh.add_child(inst)
		add_child(visual_mesh)
		return
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.08
	cyl.bottom_radius = 0.13
	cyl.height = 0.48
	visual_mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.92, 0.45, 0.08, 0.9)
	mat.roughness = 0.15
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.06)
	mat.emission_energy_multiplier = 2.2
	visual_mesh.material_override = mat
	add_child(visual_mesh)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.52, 0.12)
	fl.light_energy = 2.8
	fl.omni_range = 6.0
	add_child(fl)

func _build_saw_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30 # Exact 0.30 m saw blade radius matching volumetric hitbox
	cyl.bottom_radius = 0.30
	cyl.height = 0.06
	visual_mesh.mesh = cyl
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.86, 0.9, 0.96)
	mat.metallic = 0.95
	mat.roughness = 0.14
	mat.emission_enabled = true
	mat.emission = Color(0.98, 0.32, 0.18)
	mat.emission_energy_multiplier = 1.1
	visual_mesh.material_override = mat
	add_child(visual_mesh)

static func build_sticky_grenade() -> Node3D:
	var root := Node3D.new()
	var g_scn: PackedScene = load("res://assets/weapons/fc/frag_grenade.scn")
	if g_scn != null:
		var inst := g_scn.instantiate() as Node3D
		inst.scale = Vector3.ONE * 2.2
		_apply_green_glow_recursive(inst, 0.30)
		root.add_child(inst)
		return root
	var mi := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.08
	sph.height = 0.16
	mi.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.18, 0.22)
	mat.metallic = 0.8
	mat.emission_enabled = true
	mat.emission = Color(0.18, 1.0, 0.42)
	mat.emission_energy_multiplier = 0.30
	mi.material_override = mat
	root.add_child(mi)
	return root

static func _apply_green_glow_recursive(n: Node, strength: float) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for si in range(mi.mesh.get_surface_count()):
				var base_m := mi.get_active_material(si)
				if base_m is StandardMaterial3D:
					var dup := (base_m as StandardMaterial3D).duplicate() as StandardMaterial3D
					dup.emission_enabled = true
					dup.emission = Color(0.18, 1.0, 0.42)
					dup.emission_energy_multiplier = strength
					mi.set_surface_override_material(si, dup)
	for c in n.get_children():
		_apply_green_glow_recursive(c, strength)

func _build_sticky_visual() -> void:
	visual_mesh = build_sticky_grenade()
	add_child(visual_mesh)

func _build_shuriken_visual() -> void:
	visual_mesh = build_tactical_shuriken()
	add_child(visual_mesh)

func _build_flame_visual() -> void:
	# Volumetric 3D fire puff (NO flat 2D QuadMesh!) + glowing hot core + live billowing trail
	var root := Node3D.new()
	visual_mesh = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.16
	sm.height = 0.32
	sm.radial_segments = 10
	sm.rings = 6
	visual_mesh.mesh = sm
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	cmat.albedo_color = Color(1.0, 0.72, 0.18, 0.62)
	visual_mesh.material_override = cmat
	root.add_child(visual_mesh)

	# Outer soft orange-red volumetric shell
	var outer := MeshInstance3D.new()
	var os := SphereMesh.new()
	os.radius = 0.28
	os.height = 0.56
	os.radial_segments = 10
	os.rings = 6
	outer.mesh = os
	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	omat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	omat.albedo_color = Color(1.0, 0.28, 0.04, 0.30)
	outer.material_override = omat
	root.add_child(outer)

	# Billowing 3D particle trail (white-yellow -> orange -> red -> fade)
	var gp := GPUParticles3D.new()
	gp.amount = 14
	gp.lifetime = 0.28
	gp.local_coords = false
	gp.preprocess = 0.05
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.14
	pm.direction = Vector3(0.0, 1.0, 0.0)
	pm.spread = 45.0
	pm.initial_velocity_min = 0.8
	pm.initial_velocity_max = 2.4
	pm.gravity = Vector3(0.0, 3.2, 0.0)
	pm.scale_min = 0.55
	pm.scale_max = 1.25
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.35, 0.75, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.92, 0.55, 0.85),
		Color(1.0, 0.52, 0.08, 0.72),
		Color(0.85, 0.16, 0.03, 0.38),
		Color(0.18, 0.12, 0.10, 0.0)
	])
	var gtex := GradientTexture1D.new()
	gtex.gradient = grad
	pm.color_ramp = gtex
	gp.process_material = pm

	var p_mesh := SphereMesh.new()
	p_mesh.radius = 0.20
	p_mesh.height = 0.40
	p_mesh.radial_segments = 8
	p_mesh.rings = 4
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pmat.vertex_color_use_as_albedo = true
	p_mesh.material = pmat
	gp.draw_pass_1 = p_mesh
	root.add_child(gp)

	add_child(root)

func _build_arrow_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.012
	cyl.bottom_radius = 0.012
	cyl.height = 1.05
	visual_mesh.mesh = cyl
	visual_mesh.rotation_degrees = Vector3(90, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.36, 0.18)
	mat.roughness = 0.65
	visual_mesh.material_override = mat
	add_child(visual_mesh)
	var tip := MeshInstance3D.new()
	var tcyl := CylinderMesh.new()
	tcyl.top_radius = 0.0
	tcyl.bottom_radius = 0.032
	tcyl.height = 0.16
	tip.mesh = tcyl
	tip.position = Vector3(0, 0.56, 0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(0.85, 0.9, 0.96)
	tmat.metallic = 0.95
	tip.material_override = tmat
	visual_mesh.add_child(tip)

func _build_explosive_bolt_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.016
	cyl.bottom_radius = 0.016
	cyl.height = 0.85
	visual_mesh.mesh = cyl
	visual_mesh.rotation_degrees = Vector3(90, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.22, 0.24, 0.28)
	mat.metallic = 0.88
	visual_mesh.material_override = mat
	add_child(visual_mesh)
	var warhead := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.065
	sph.height = 0.13
	warhead.mesh = sph
	warhead.position = Vector3(0, 0.44, 0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = Color(1.0, 0.18, 0.12)
	wmat.emission_enabled = true
	wmat.emission = Color(1.0, 0.28, 0.08)
	wmat.emission_energy_multiplier = 3.2
	warhead.material_override = wmat
	visual_mesh.add_child(warhead)

func _build_balloon_bolt_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var shaft := CylinderMesh.new()
	shaft.top_radius = 0.018
	shaft.bottom_radius = 0.018
	shaft.height = 0.92
	visual_mesh.mesh = shaft
	visual_mesh.rotation_degrees = Vector3(90, 0, 0)
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.92, 0.96)
	visual_mesh.material_override = smat
	var tip := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.11
	sph.height = 0.24
	tip.mesh = sph
	tip.position = Vector3(0, -0.46, 0)
	var tmat := StandardMaterial3D.new()
	tmat.albedo_color = Color(1.0, 0.25, 0.72)
	tmat.emission_enabled = true
	tmat.emission = Color(1.0, 0.25, 0.72)
	tmat.emission_energy_multiplier = 1.8
	tip.material_override = tmat
	visual_mesh.add_child(tip)
	add_child(visual_mesh)

func _build_fire_bolt_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.016
	cyl.bottom_radius = 0.016
	cyl.height = 0.85
	visual_mesh.mesh = cyl
	visual_mesh.rotation_degrees = Vector3(90, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.24, 0.14, 0.08)
	mat.metallic = 0.4
	visual_mesh.material_override = mat
	add_child(visual_mesh)
	var tip := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.085
	sph.height = 0.17
	tip.mesh = sph
	tip.position = Vector3(0, 0.44, 0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.62, 0.12)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.45, 0.08)
	fmat.emission_energy_multiplier = 4.2
	tip.material_override = fmat
	visual_mesh.add_child(tip)
	var fl := OmniLight3D.new()
	fl.light_color = Color(1.0, 0.52, 0.12)
	fl.light_energy = 2.4
	fl.omni_range = 4.5
	add_child(fl)

func _build_nail_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.014
	cyl.bottom_radius = 0.022
	cyl.height = 0.72
	visual_mesh.mesh = cyl
	visual_mesh.rotation_degrees = Vector3(90, 0, 0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.82, 0.88, 0.94)
	mat.metallic = 0.96
	mat.roughness = 0.16
	mat.emission_enabled = true
	mat.emission = Color(0.45, 0.9, 1.0)
	mat.emission_energy_multiplier = 0.85
	visual_mesh.material_override = mat
	add_child(visual_mesh)

func _physics_process(delta: float) -> void:
	if main_ref == null or main_ref.is_paused or main_ref.is_game_over:
		return

	life -= delta
	var gscale: float = main_ref.gravity_scale if (main_ref != null and "gravity_scale" in main_ref) else 1.0
	if kind == "bullet":
		velocity.y -= gravity_drop * gscale * delta # Per-weapon ballistic bullet drop!
	elif kind == "nail":
		velocity.y -= 0.275 * gscale * delta # +50% precision laser steel nail!
	elif kind == "saw":
		rotate_y(32.0 * delta)
	elif kind == "shuriken":
		velocity.y -= 2.2 * gscale * delta
		rotate_y(28.0 * delta)
	elif kind == "flame":
		# Realistic gravity-driven burning fuel arc (falls to the floor instead of floating!)
		velocity.y -= 18.0 * gscale * delta
		velocity.x *= maxf(0.0, 1.0 - 0.85 * delta)
		velocity.z *= maxf(0.0, 1.0 - 0.85 * delta)
		scale += Vector3.ONE * (delta * 0.95)
		if global_position.y <= 0.14:
			if main_ref != null and randf() < 0.35:
				main_ref.spawn_fire_pool(Vector3(global_position.x, 0.05, global_position.z))
			_finish()
			return
		if visual_mesh != null:
			var t: float = clampf(1.0 - (life / 1.35), 0.0, 1.0)
			if visual_mesh.material_override is ShaderMaterial:
				var sm: ShaderMaterial = visual_mesh.material_override
				sm.set_shader_parameter("alpha_mult", 1.0 - t * 0.85)
			elif visual_mesh.material_override is StandardMaterial3D:
				var fmat: StandardMaterial3D = visual_mesh.material_override
				fmat.albedo_color = Color(1.0, 0.88, 0.36, 0.92).lerp(Color(0.55, 0.08, 0.01, 0.0), t)
	elif kind == "arrow":
		velocity.y -= 3.84 * gscale * delta # +20% arrow bullet drop (3.2 -> 3.84)
	elif kind == "fire_bolt":
		velocity.y -= 2.4 * gscale * delta
		if main_ref != null and randf() < 0.25:
			main_ref.spawn_smoke_puff(global_position, 0.16, Color(0.18, 0.16, 0.15, 0.28))
	elif kind == "balloon_bolt":
		velocity.y -= 2.2 * gscale * delta
	elif kind == "explosive_bolt":
		if main_ref != null and main_ref.squad != null:
			main_ref.squad.report_danger(global_position)
		if stuck_target != null:
			stuck_fuse -= delta
			if is_instance_valid(stuck_target):
				global_position = stuck_target.global_position + stuck_offset
			if stuck_fuse <= 0.0:
				if is_instance_valid(stuck_target) and stuck_target.has_method("gib_into_pieces"):
					stuck_target.gib_into_pieces(global_position)
				_explode(7.6, 230.0, "EXPLOSIONSPFEIL!") # -20% crossbow explosion radius (9.5 -> 7.6)
			return
		velocity.y -= 1.6 * gscale * delta
	elif kind == "sticky":
		if main_ref != null and main_ref.squad != null:
			main_ref.squad.report_danger(global_position)
		if stuck_target != null:
			stuck_fuse -= delta
			if is_instance_valid(stuck_target):
				global_position = stuck_target.global_position + stuck_offset
			if stuck_fuse <= 0.0:
				_explode(7.04, 210.0, "STICKY BOOM!") # -20% sticky grenade radius (8.8 -> 7.04)
			return
		velocity.y -= 16.0 * gscale * delta
		rotate_x(10.0 * delta)
	elif kind == "rocket":
		velocity.y -= 0.7 * gscale * delta # +50% precision rocket arc
	elif kind == "knife":
		velocity.y -= 6.75 * gscale * delta # +50% precision knife arc
		knife_dist_traveled += velocity.length() * delta
		if velocity.length_squared() > 0.01:
			var k_fwd := velocity.normalized()
			if absf(k_fwd.dot(Vector3.UP)) < 0.98:
				look_at(global_position + k_fwd, Vector3.UP)
		if visual_mesh != null:
			# Starts blade-backward (PI), thin-edge vertical (Z = 90 deg); half spin: 1 full 360° flip every 10.0 m!
			visual_mesh.rotation = Vector3(-(PI + (knife_dist_traveled / 10.0) * TAU), 0.0, PI * 0.5)
	elif kind == "boomerang":
		rotate_y(24.0 * delta)
		if not returning and life < 1.505: # -30% outbound time: 0.455s (was 0.65s)
			returning = true
			hit_ids.clear()
		if returning and main_ref.player != null:
			var target: Vector3 = main_ref.player.global_position + Vector3(0, 1.35, 0)
			var to_p: Vector3 = target - global_position
			if to_p.length() < 1.6:
				_finish()
				return
			velocity = velocity.lerp(to_p.normalized() * 51.0, minf(1.0, delta * 7.5))
	elif kind == "molotov":
		if main_ref != null and main_ref.squad != null:
			main_ref.squad.report_danger(global_position)
		velocity.y -= 11.0 * gscale * delta # +50% precision molotov arc
		rotate_x(9.0 * delta)
		rotate_z(5.5 * delta)
	elif kind == "grenade":
		fuse -= delta
		velocity.y -= 24.0 * gscale * delta
		rotate_x(7.5 * delta)
		rotate_z(5.0 * delta)
		if main_ref.squad != null:
			main_ref.squad.report_danger(global_position)
		if fuse <= 0.0:
			_explode(9.5, 195.0, "GRENADE BOOM!")
			return
	elif life <= 0.0:
		if kind == "rocket":
			_explode(5.0, 220.0, "ROCKET BOOM!")
		else:
			_finish()
		return

	var next_pos: Vector3 = global_position + velocity * delta
	# Old time-based spawn_ripple() removed — clean distance-based sonic rings run in ProjectileTrail.gd!

	# Dual Swords Automatic Projectile Deflect & Reflect (front-only cone — side/rear hits connect!)
	if kind == "bullet" and not from_player and main_ref.player != null and main_ref.player.weapon == "dualswords":
		var p_center: Vector3 = main_ref.player.global_position + Vector3(0, 1.25, 0)
		var to_b: Vector3 = global_position - p_center
		var to_b_flat := Vector3(to_b.x, 0.0, to_b.z)
		var p_fwd: Vector3 = -main_ref.player.global_transform.basis.z
		p_fwd.y = 0.0
		var in_front: bool = (to_b_flat.length_squared() > 0.001 and p_fwd.length_squared() > 0.001 and to_b_flat.normalized().dot(p_fwd.normalized()) > 0.45)
		if to_b.length() < 2.4 and in_front:
			from_player = true
			damage = 62.0
			# Deflect straight toward the player's crosshair aim point!
			var reflect_dir := -velocity.normalized()
			if main_ref.player.has_method("_get_aim_point"):
				var aim_pt: Vector3 = main_ref.player._get_aim_point()
				var to_aim: Vector3 = aim_pt - global_position
				if to_aim.length_squared() > 0.01:
					reflect_dir = to_aim.normalized()
			velocity = reflect_dir * 78.0
			life = 2.4
			dodge_awarded = true
			if main_ref.player.has_method("trigger_sword_deflect"):
				main_ref.player.trigger_sword_deflect()
			main_ref.play_sfx("ricochet")
			main_ref.show_banner("DEFLECTED!", Color(0.28, 1.0, 0.78))
			global_position = global_position + reflect_dir * 0.5
			return

	# Dodge-Time (Feature #4): Reward near-misses from enemy bullets with Focus/Bullet-Time!
	if kind == "bullet" and not from_player and not dodge_awarded and main_ref.player != null:
		var pd := global_position.distance_to(main_ref.player.global_position + Vector3(0, 1.2, 0))
		if pd < 2.2:
			dodge_awarded = true
			main_ref.on_bullet_dodged(global_position)

	# Half-Life: Alyx Suppression — only after bullet has passed close by (never warns enemy to dodge incoming shot in slow-mo!)
	if kind == "bullet" and from_player and not dodge_awarded and main_ref != null:
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying and e.global_position.distance_to(global_position) < 2.9:
				if (global_position - e.global_position).dot(velocity) > 0.0:
					dodge_awarded = true
					e.apply_suppression(global_position)
					break

	# Volumetric rotating-disc hit check matching visual radius (saw: 0.30 m, boomerang: 0.33 m)!
	if (kind == "saw" or kind == "boomerang") and from_player and main_ref != null:
		var disc_r := 0.30 if kind == "saw" else 0.33
		for e in main_ref.enemies:
			if is_instance_valid(e) and not e.dying:
				var eid: int = e.get_instance_id()
				if hit_ids.has(eid):
					continue
				var ec: Vector3 = e.global_position + Vector3(0.0, 1.05, 0.0)
				var h_dist := Vector2(global_position.x - ec.x, global_position.z - ec.z).length()
				var v_dist := absf(global_position.y - ec.y)
				if h_dist <= disc_r + 0.38 and v_dist <= 1.05:
					hit_ids[eid] = true
					var is_hs := false
					if kind == "boomerang" and e.has_method("is_headshot_pos"):
						is_hs = e.is_headshot_pos(global_position)
					e.take_damage(damage * (2.5 if is_hs else 1.0), is_hs, global_position, velocity.normalized())

	# Raycast segment check to prevent tunneling at high speed
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position, next_pos)
	q.collision_mask = 1 | 2 | 4 | 8 # World (1) | Player (2) | Enemy (4) | Ragdolls (8)
	if from_player:
		q.collision_mask = 1 | 4 | 8
	else:
		q.collision_mask = 1 | 2
		if not passed_rids.is_empty():
			q.exclude = passed_rids

	var hit := space.intersect_ray(q)
	if not hit.is_empty():
		var hit_pos: Vector3 = hit["position"]
		var hit_norm: Vector3 = hit["normal"]
		var collider: Object = hit["collider"]

		if kind == "grenade":
			if collider != null and collider.has_method("take_damage"):
				_explode(9.5, 195.0, "GRENADE BOOM!")
				return
			# Bounce off walls/floor!
			velocity = velocity.bounce(hit_norm) * 0.55
			global_position = hit_pos + hit_norm * 0.24
			return
		elif kind == "molotov":
			main_ref.spawn_fire_pool(Vector3(hit_pos.x, maxf(0.05, hit_pos.y), hit_pos.z))
			main_ref.play_sfx_at("molotov_hit", hit_pos, 2.0, 48.0)
			main_ref.show_banner("MOLOTOV!", Color(1.0, 0.45, 0.1))
			_finish()
			return
		elif kind == "boomerang":
			if collider != null and collider.has_method("take_damage"):
				var cid := collider.get_instance_id()
				if not hit_ids.has(cid):
					hit_ids[cid] = true
					var is_hs := false
					if collider.has_method("is_headshot_pos"):
						is_hs = collider.is_headshot_pos(hit_pos)
					collider.take_damage(damage * (2.0 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
				global_position = next_pos
				return
			else:
				returning = true
				hit_ids.clear()
				velocity = velocity.bounce(hit_norm) * 0.85
				global_position = hit_pos + hit_norm * 0.28
				main_ref.play_sfx_at("ricochet", hit_pos)
				return
		elif kind == "knife":
			if collider != null and collider.has_method("take_damage"):
				var is_hs := false
				if collider.has_method("is_headshot_pos"):
					is_hs = collider.is_headshot_pos(hit_pos)
				if "last_hit_kind" in collider:
					collider.last_hit_kind = "knife" # Sticks knife into severed head/limb, uses 1:1 Jolt ragdoll (no wall-pin!)
				collider.take_damage(damage * (3.0 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
				main_ref.play_sfx_at("knife_hit", hit_pos)
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
				if _try_pierce_wall(hit_pos):
					return
				main_ref.play_sfx_at("knife_impact", hit_pos)
			_finish()
			return
		elif kind == "nail":
			if collider != null and collider.has_method("take_damage"):
				var nid: int = collider.get_instance_id()
				if not hit_ids.has(nid):
					hit_ids[nid] = true
					var is_hs := false
					if collider.has_method("is_headshot_pos"):
						is_hs = collider.is_headshot_pos(hit_pos)
					if "last_hit_kind" in collider:
						collider.last_hit_kind = "nail"
					collider.take_damage(damage * (2.5 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
				if _try_pierce_wall(hit_pos):
					return
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
				if _try_pierce_wall(hit_pos):
					return
				main_ref.play_sfx_at("ricochet", hit_pos)
			_finish()
			return
		elif kind == "saw":
			if collider != null and collider.has_method("take_damage"):
				var sid: int = collider.get_instance_id()
				if not hit_ids.has(sid):
					hit_ids[sid] = true
					collider.take_damage(damage, false, hit_pos, velocity.normalized())
				global_position = hit_pos + velocity.normalized() * 0.35
				return
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
				main_ref.play_sfx_at("ricochet", hit_pos)
				if bounces_left > 0:
					bounces_left -= 1
					hit_ids.clear() # Allow rebounding saw blade to hit enemies again!
					velocity = velocity.bounce(hit_norm)
					global_position = hit_pos + hit_norm * 0.35
					return
				_finish()
				return
		elif kind == "sticky":
			if collider is Node3D:
				stuck_target = collider as Node3D
				stuck_offset = hit_pos - stuck_target.global_position
			else:
				stuck_target = self
				stuck_offset = Vector3.ZERO
			global_position = hit_pos
			velocity = Vector3.ZERO
			main_ref.play_sfx("sticky_attach", -24.0) # Deep muffled sticky thud at 10% volume!
			return
		elif kind == "shuriken":
			if collider != null and collider.has_method("take_damage"):
				var is_hs := false
				if collider.has_method("is_headshot_pos"):
					is_hs = collider.is_headshot_pos(hit_pos)
				if "last_hit_kind" in collider:
					collider.last_hit_kind = "nail" # Clean directional launch & wall-pin like nailgun!
				collider.take_damage(damage * (2.5 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
			_finish()
			return
		elif kind == "flame":
			if collider != null and collider.has_method("take_damage"):
				if "last_hit_kind" in collider:
					collider.last_hit_kind = "fire"
				collider.take_damage(damage, false, hit_pos, velocity.normalized())
				if randf() < 0.35:
					main_ref.play_sfx_at("fire_sizzle", hit_pos, -4.0, 28.0)
			elif randf() < 0.28:
				main_ref.spawn_fire_pool(hit_pos + hit_norm * 0.25)
			_finish()
			return
		elif kind == "arrow":
			if collider != null and collider.has_method("take_damage"):
				var is_hs := false
				if collider.has_method("is_headshot_pos"):
					is_hs = collider.is_headshot_pos(hit_pos)
				if "last_hit_kind" in collider:
					collider.last_hit_kind = "nail" # Pins enemies cleanly to walls too!
				collider.take_damage(damage * (2.8 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
			_finish()
			return
		elif kind == "balloon_bolt":
			if collider != null and collider.has_method("attach_balloon"):
				collider.take_damage(damage, false, hit_pos, velocity.normalized())
				if not collider.dying:
					collider.attach_balloon(3.0, 1.5)
				if main_ref != null:
					main_ref.show_banner("BALLOON HIT!", Color(1.0, 0.28, 0.72))
			elif collider != null and collider.has_method("take_damage"):
				collider.take_damage(damage, false, hit_pos, velocity.normalized())
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
			_finish()
			return
		elif kind == "fire_bolt":
			if collider != null and collider.has_method("take_damage"):
				var is_hs := false
				if collider.has_method("is_headshot_pos"):
					is_hs = collider.is_headshot_pos(hit_pos)
				if "last_hit_kind" in collider:
					collider.last_hit_kind = "fire"
				collider.take_damage(damage * (2.5 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
				main_ref.spawn_fire_pool(hit_pos)
				main_ref.play_sfx_at("fire_crossbow_hit", hit_pos, -1.0, 36.0)
				main_ref.show_banner("FIRE ARROW!", Color(1.0, 0.56, 0.12))
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
				main_ref.spawn_fire_pool(hit_pos + hit_norm * 0.25)
			_finish()
			return
		elif kind == "explosive_bolt":
			if collider is Node3D:
				stuck_target = collider as Node3D
				stuck_offset = hit_pos - stuck_target.global_position
			else:
				stuck_target = self
				stuck_offset = Vector3.ZERO
			global_position = hit_pos
			velocity = Vector3.ZERO
			return
		elif kind == "rocket":
			global_position = hit_pos + hit_norm * 0.2
			_explode(5.0, 220.0, "ROCKET BOOM!")
			return
		else:
			# Bullet hit (also kicks dead ragdolls & severed limbs on layer 8!)
			if collider != null and collider.has_method("take_damage"):
				var bid: int = collider.get_instance_id()
				if not hit_ids.has(bid):
					hit_ids[bid] = true
					var is_headshot := false
					if collider.has_method("is_headshot_pos"):
						is_headshot = collider.is_headshot_pos(hit_pos)
					var final_dmg := damage * (2.5 if is_headshot else 1.0)
					collider.take_damage(final_dmg, is_headshot, hit_pos, velocity.normalized())
				# Always stop bullets (player & enemy!) on giant domino shields!
				if collider.is_class("RigidBody3D") and collider.get_script() != null and str(collider.get_script().resource_path).ends_with("DominoBlock.gd"):
					queue_free()
					return
				if _try_pierce_wall(hit_pos):
					return
			elif collider is RigidBody3D:
				var rbb := collider as RigidBody3D
				var bdir := velocity.normalized()
				if rbb.has_meta("is_prop"):
					# Wooden crate / metal barrel: physics kick + sparks/dust (NO blood!) and STOP the bullet!
					rbb.freeze = false
					rbb.sleeping = false
					var prop_imp := (bdir + Vector3(0.0, 0.12, 0.0)).normalized() * clampf(damage * 0.65, 8.0, 32.0)
					rbb.apply_impulse(prop_imp, (hit_pos - rbb.global_position).limit_length(0.45))
					main_ref.spawn_wall_impact(hit_pos, hit_norm)
					queue_free()
					return
				var r_rid: RID = rbb.get_rid()
				if not passed_rids.has(r_rid):
					passed_rids.append(r_rid)
					rbb.freeze = false
					rbb.sleeping = false
					var rag_imp_mag := clampf(damage * 0.95, 16.0, 58.0) # Crisp weapon-scaled kick on heavy 5-18kg Jolt ragdoll bones!
					var rag_imp := (bdir + Vector3(0.0, 0.16, 0.0)).normalized() * rag_imp_mag
					var hit_off := (hit_pos - rbb.global_position).limit_length(0.45)
					rbb.apply_impulse(rag_imp, hit_off)
					main_ref.spawn_blood_spray(hit_pos, false, bdir)
					main_ref.play_sfx_at("hit", hit_pos, -5.0, 22.0)
					if rbb.has_meta("dismember_owner"):
						var downer = rbb.get_meta("dismember_owner")
						if is_instance_valid(downer) and downer.has_method("sever_post_mortem"):
							downer.sever_post_mortem(hit_pos, bdir, damage)
					else:
						rbb.gravity_scale = maxf(rbb.gravity_scale, 2.0)
				# 100% bullet pass-through: continue past dead body parts to hit live enemies behind!
				global_position = hit_pos + velocity.normalized() * 0.14
				return
			else:
				# Hit Schwarz lobby marble column, light tube, or wall!
				if collider != null and collider.has_method("take_wall_damage"):
					collider.take_wall_damage(damage, hit_pos, hit_norm)
				main_ref.spawn_wall_impact(hit_pos, hit_norm)

				if _try_pierce_wall(hit_pos):
					return

				# Glancing bullet ricochet off marble/walls (< ~21 deg angle)!
				var dir_n := velocity.normalized()
				var incidence := absf(dir_n.dot(hit_norm))
				if incidence < 0.36 and velocity.length() > 28.0:
					velocity = dir_n.bounce(hit_norm) * (velocity.length() * 0.72)
					global_position = hit_pos + hit_norm * 0.14
					look_at(global_position + velocity.normalized(), Vector3.UP)
					life = minf(life, 0.75)
					main_ref.play_sfx_at("ricochet", hit_pos)
					return
				main_ref.play_sfx_at("bullet_impact", hit_pos)
			_finish()
			return

	global_position = next_pos

func _try_pierce_wall(hit_pos: Vector3) -> bool:
	if not pierce_walls:
		return false
	global_position = hit_pos + velocity.normalized() * 0.45
	return true

func _finish() -> void:
	if has_node("ProjectileTrail"):
		get_node("ProjectileTrail").call("detach_and_fade")
	queue_free()

func _explode(radius: float, max_dmg: float, label: String) -> void:
	if main_ref != null:
		main_ref.trigger_explosion(global_position, radius, max_dmg, label)
	_finish()
