extends Node3D
class_name Projectile

## Handles Schwarz Bullets (tracer + expanding air-ripple rings), Rockets, and Bouncing Grenades.

var kind: String = "bullet" # bullet, rocket, grenade, knife, boomerang, molotov, nail, saw, sticky, shuriken, flame, arrow, explosive_bolt, fire_bolt
var bounces_left: int = 3
var stuck_target: Node3D = null
var stuck_offset: Vector3 = Vector3.ZERO
var stuck_fuse: float = 1.25
var gravity_drop: float = 9.8
var pierce_walls: bool = false
var from_player: bool = true
var velocity: Vector3 = Vector3.ZERO
var damage: float = 32.0
var returning: bool = false
var hit_ids: Dictionary = {}
var dodge_awarded: bool = false
var life: float = 2.2
var fuse: float = 1.45
var ripple_timer: float = 0.0
var main_ref: Node = null
var visual_mesh: MeshInstance3D = null

func setup(p_kind: String, p_origin: Vector3, p_vel: Vector3, p_from_player: bool, p_damage: float, p_main: Node) -> void:
	kind = p_kind
	global_position = p_origin
	velocity = p_vel
	from_player = p_from_player
	damage = p_damage
	main_ref = p_main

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
		life = 2.8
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
		stuck_fuse = 1.25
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
		stuck_fuse = 0.35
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

	# Outer air-distortion wake cone with real Refraction Shader (Phase 3.3!)
	var wake := MeshInstance3D.new()
	var wcyl := CylinderMesh.new()
	wcyl.top_radius = 0.012
	wcyl.bottom_radius = 0.045
	wcyl.height = 0.72 if from_player else 0.58
	wake.mesh = wcyl
	wake.rotation_degrees = Vector3(90, 0, 0)
	wake.position = Vector3(0, 0, wcyl.height * 0.52)
	var wshader := Shader.new()
	wshader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D SCREEN_TEX : hint_screen_texture, filter_linear_mipmap;
uniform float strength = 0.016;
void fragment() {
	float fade = smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.55, 1.0, UV.y));
	float ripple = sin(UV.y * 28.0 - TIME * 18.0) * 0.5 + 0.5;
	vec2 offset = vec2((UV.x - 0.5) * ripple, ripple * 0.35) * strength * fade;
	vec3 refr = texture(SCREEN_TEX, SCREEN_UV + offset).rgb;
	vec3 tint = vec3(0.82, 0.96, 0.92);
	ALBEDO = mix(refr, tint, 0.14 * fade);
	ALPHA = fade * 0.42;
}
"""
	var wmat := ShaderMaterial.new()
	wmat.shader = wshader
	wake.material_override = wmat
	add_child(wake)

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

func _build_knife_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var k_res: Mesh = load("res://assets/weapons/styloo/knife.res")
	if k_res != null:
		visual_mesh.mesh = k_res
		visual_mesh.scale = Vector3.ONE * 44.0 # Normalize 0.01085m FBX -> ~0.48m tactical throwing knife!
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(0.03, 0.045, 0.31)
		visual_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.84, 0.88, 0.94)
	mat.metallic = 0.96
	mat.roughness = 0.16
	visual_mesh.material_override = mat
	add_child(visual_mesh)

func _build_boomerang_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.665, 0.056, 0.154) # -30% boomerang size
	visual_mesh.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.98, 0.78, 0.14)
	mat.metallic = 0.45
	mat.roughness = 0.28
	mat.emission_enabled = true
	mat.emission = Color(0.98, 0.72, 0.1)
	mat.emission_energy_multiplier = 1.4
	visual_mesh.material_override = mat
	add_child(visual_mesh)
	var wing := MeshInstance3D.new()
	var wbm := BoxMesh.new()
	wbm.size = Vector3(0.22, 0.08, 0.65)
	wing.mesh = wbm
	wing.position = Vector3(0.36, 0.0, 0.28)
	wing.material_override = mat
	visual_mesh.add_child(wing)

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

func _build_sticky_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.08 # 50% sticky grenade size (0.16 -> 0.08)
	sph.height = 0.16
	visual_mesh.mesh = sph
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.15, 0.18, 0.22)
	mat.metallic = 0.8
	mat.emission_enabled = true
	mat.emission = Color(0.22, 0.95, 0.45)
	mat.emission_energy_multiplier = 2.6
	visual_mesh.material_override = mat
	add_child(visual_mesh)

func _build_shuriken_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var s_res: Mesh = load("res://assets/weapons/styloo/shuriken.res")
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.9, 0.96)
	mat.metallic = 0.96
	mat.roughness = 0.12
	if s_res != null:
		visual_mesh.mesh = s_res
		visual_mesh.scale = Vector3.ONE * 9.0 # Normalize 0.038m FBX -> ~0.34m 3D ninja star!
		visual_mesh.rotation_degrees = Vector3(90, 0, 0) # Spin flat horizontally!
		visual_mesh.material_override = mat
		add_child(visual_mesh)
		return
	var b1 := BoxMesh.new()
	b1.size = Vector3(0.46, 0.03, 0.1)
	visual_mesh.mesh = b1
	visual_mesh.material_override = mat
	add_child(visual_mesh)
	var cross := MeshInstance3D.new()
	var b2 := BoxMesh.new()
	b2.size = Vector3(0.1, 0.03, 0.46)
	cross.mesh = b2
	cross.material_override = mat
	visual_mesh.add_child(cross)

func _build_flame_visual() -> void:
	visual_mesh = MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.62, 0.82)
	visual_mesh.mesh = quad
	if main_ref != null and "flame_shader_mat" in main_ref and main_ref.flame_shader_mat != null:
		var sm: ShaderMaterial = main_ref.flame_shader_mat.duplicate()
		sm.set_shader_parameter("speed", 2.4)
		sm.set_shader_parameter("intensity", 1.35)
		sm.set_shader_parameter("alpha_mult", 0.85)
		visual_mesh.material_override = sm
	else:
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
		mat.albedo_color = Color(1.0, 0.78, 0.25, 0.90)
		if main_ref != null and "soft_puff_tex" in main_ref and main_ref.soft_puff_tex != null:
			mat.albedo_texture = main_ref.soft_puff_tex
		visual_mesh.material_override = mat
	add_child(visual_mesh)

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
			queue_free()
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
		rotate_x(18.0 * delta)
	elif kind == "boomerang":
		rotate_y(24.0 * delta)
		if not returning and life < 2.15:
			returning = true
			hit_ids.clear()
		if returning and main_ref.player != null:
			var target: Vector3 = main_ref.player.global_position + Vector3(0, 1.35, 0)
			var to_p: Vector3 = target - global_position
			if to_p.length() < 1.6:
				queue_free()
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
			queue_free()
		return

	var next_pos: Vector3 = global_position + velocity * delta

	# Spawn Schwarz air-ripple rings along bullet/rocket trajectory
	if kind == "bullet" or kind == "rocket":
		ripple_timer -= delta
		if ripple_timer <= 0.0:
			ripple_timer = 0.04 if Engine.time_scale < 0.5 else 0.06
			var dir := velocity.normalized()
			var col := Color(0.85, 0.96, 1.0, 0.12) if from_player else Color(1.0, 0.72, 0.76, 0.12)
			if kind == "rocket":
				col = Color(1.0, 0.78, 0.45, 0.45)
			if kind == "rocket":
				main_ref.spawn_ripple(global_position - dir * 0.45, dir, col, 2.4, 0.12, 0.2)
			else:
				main_ref.spawn_ripple(global_position - dir * 0.35, dir, col, 0.22, 0.04, 0.068)

	# Dual Swords Automatic Projectile Deflect & Reflect (Jedi / Ghostrunner style!)
	if kind == "bullet" and not from_player and main_ref.player != null and main_ref.player.weapon == "dualswords":
		var p_center: Vector3 = main_ref.player.global_position + Vector3(0, 1.25, 0)
		if global_position.distance_to(p_center) < 4.2:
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
			main_ref.play_sfx_at("glass_break", hit_pos)
			main_ref.show_banner("MOLOTOV!", Color(1.0, 0.45, 0.1))
			queue_free()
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
					collider.last_hit_kind = "nail" # Clean directional launch & wall-pin like nailgun!
				collider.take_damage(damage * (3.0 if is_hs else 1.0), is_hs, hit_pos, velocity.normalized())
				main_ref.play_sfx_at("knife_hit", hit_pos)
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
				if _try_pierce_wall(hit_pos):
					return
				main_ref.play_sfx_at("knife_impact", hit_pos)
			queue_free()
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
			queue_free()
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
				queue_free()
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
			main_ref.play_sfx("radio")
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
			queue_free()
			return
		elif kind == "flame":
			if collider != null and collider.has_method("take_damage"):
				if "last_hit_kind" in collider:
					collider.last_hit_kind = "fire"
				collider.take_damage(damage, false, hit_pos, velocity.normalized())
			elif randf() < 0.28:
				main_ref.spawn_fire_pool(hit_pos + hit_norm * 0.25)
			queue_free()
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
			queue_free()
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
			queue_free()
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
				main_ref.show_banner("FIRE ARROW!", Color(1.0, 0.56, 0.12))
			else:
				main_ref.spawn_wall_impact(hit_pos, hit_norm)
				main_ref.spawn_fire_pool(hit_pos + hit_norm * 0.25)
			queue_free()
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
			main_ref.play_sfx("radio")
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
				if _try_pierce_wall(hit_pos):
					return
			elif collider is RigidBody3D:
				var rbb := collider as RigidBody3D
				rbb.freeze = false
				rbb.apply_impulse(velocity.normalized() * 8.5, (hit_pos - rbb.global_position).limit_length(1.0))
				main_ref.spawn_blood_spray(hit_pos, false, velocity.normalized())
				if rbb.has_meta("dismember_owner"):
					var downer = rbb.get_meta("dismember_owner")
					if is_instance_valid(downer) and downer.has_method("sever_post_mortem"):
						downer.sever_post_mortem(hit_pos, velocity.normalized(), damage)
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
			queue_free()
			return

	global_position = next_pos

func _try_pierce_wall(hit_pos: Vector3) -> bool:
	if not pierce_walls:
		return false
	global_position = hit_pos + velocity.normalized() * 0.45
	return true

func _explode(radius: float, max_dmg: float, label: String) -> void:
	if main_ref != null:
		main_ref.trigger_explosion(global_position, radius, max_dmg, label)
	queue_free()
