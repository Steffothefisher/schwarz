extends Node3D

## Unified BEFORE / AFTER Comparison Scene (all 3 plugins at once!):
##   Left half  (x = -3.8): BEFORE (old simple Schwarz blood, flame sphere, flat quad)
##   Right half (x = +3.8): AFTER  (Vefects Blood VFX, Vefects Stylized Fire, Godot 3D Decals)

const BLOOD_LOOP := "res://Vefects/Free Blood VFX/VFX/Particles/VFX_Splat_01_Floor.tscn"
const BLOOD_ONCE := "res://Vefects/Free Blood VFX/VFX/Particles/Once/VFX_Splat_Directional_01_Floor_Bunch_Once.tscn"
const FIRE_LOOP  := "res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01_Infinite.tscn"
const DECAL_TEX  := "res://decals/textures/paint.png"

var cam: Camera3D = null
var after_blood_pos := Vector3(5.2, 0.25, 0.8)
var before_blood_pos := Vector3(-2.4, 0.25, 0.8)

func _ready() -> void:
	_build_studio()
	_build_before_side()
	_build_after_side()

func _build_studio() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.025, 0.03, 0.038)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.24, 0.27, 0.30)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-45, 25, 0)
	sun.light_energy = 1.35
	sun.shadow_enabled = true
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 52.0
	cam.position = Vector3(0.0, 3.6, 9.8)
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.0, -0.5), Vector3.UP)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.11, 0.12, 0.14)
	floor_mat.roughness = 0.42
	floor_mat.metallic = 0.15
	_add_box(Vector3(0, -0.25, 0), Vector3(22, 0.5, 14), floor_mat)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.16, 0.17, 0.20)
	wall_mat.roughness = 0.80
	_add_box(Vector3(0, 2.2, -3.2), Vector3(20, 4.4, 0.4), wall_mat)

	# Center divider line
	var div_mat := StandardMaterial3D.new()
	div_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	div_mat.albedo_color = Color(0.28, 0.94, 0.78)
	_add_box(Vector3(0, 2.2, -2.98), Vector3(0.08, 4.4, 0.05), div_mat)
	_add_box(Vector3(0, 0.02, 0.5), Vector3(0.08, 0.03, 9.0), div_mat)

	# Headers
	_add_label("VORHER (Aktuelles Schwarz)", Vector3(-4.2, 3.65, -2.9), Color(0.95, 0.55, 0.35), 52)
	_add_label("NACHHER (Vefects + 3D Decals)", Vector3(4.2, 3.65, -2.9), Color(0.28, 0.98, 0.76), 52)

	for lbl_spec in [
		[-6.2, "Feuer (alt)", Color(0.95, 0.65, 0.35)],
		[-3.6, "Blut (alt)", Color(0.9, 0.35, 0.35)],
		[-1.5, "Quad (alt)", Color(0.8, 0.45, 0.45)],
		[ 1.7, "Vefects Fire", Color(1.0, 0.62, 0.18)],
		[ 4.2, "Vefects Blood", Color(0.98, 0.22, 0.22)],
		[ 6.6, "3D Decals", Color(0.32, 0.96, 0.80)],
	]:
		_add_label(str(lbl_spec[1]), Vector3(float(lbl_spec[0]), 2.95, -2.9), lbl_spec[2], 32)

func _add_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)

func _add_label(txt: String, pos: Vector3, col: Color, fsize: int) -> void:
	var l := Label3D.new()
	l.text = txt
	l.position = pos
	l.font_size = fsize
	l.pixel_size = 0.0075
	l.modulate = col
	l.outline_size = 10
	add_child(l)

func _build_before_side() -> void:
	# Old flame: simple glowing sphere cluster
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(1.0, 0.45, 0.10, 0.88)
	fmat.emission_enabled = true
	fmat.emission = Color(1.0, 0.35, 0.05)
	fmat.emission_energy_multiplier = 2.0
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(4):
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.45 - float(i) * 0.08
		sm.height = 1.0 - float(i) * 0.14
		s.mesh = sm
		s.position = Vector3(-6.2 + randf_range(-0.2, 0.2), 0.35 + float(i) * 0.32, 0.0)
		s.material_override = fmat
		add_child(s)

	# Old blood: simple dark-red box cubes flying
	var bmat := StandardMaterial3D.new()
	bmat.albedo_color = Color(0.45, 0.03, 0.03)
	bmat.roughness = 0.55
	for i in range(14):
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3.ONE * randf_range(0.06, 0.14)
		b.mesh = bm
		b.position = Vector3(-3.6 + randf_range(-0.6, 0.6), randf_range(0.15, 1.35), randf_range(-0.5, 0.5))
		b.material_override = bmat
		add_child(b)

	# Old floor splatter: flat square quad
	var q := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.4, 1.4)
	q.mesh = pm
	q.position = Vector3(-1.5, 0.02, 0.2)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_color = Color(0.38, 0.02, 0.02, 0.85)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	q.material_override = qmat
	add_child(q)

func _build_after_side() -> void:
	# New Fire: Vefects Stylized Fire Infinite
	if ResourceLoader.exists(FIRE_LOOP):
		var fsc: PackedScene = load(FIRE_LOOP)
		if fsc != null:
			var fi := fsc.instantiate() as Node3D
			fi.position = Vector3(1.7, 0.05, 0.0)
			fi.scale = Vector3.ONE * 1.25
			add_child(fi)

	# New Blood: Vefects Free Blood looping floor splat + directional burst
	if ResourceLoader.exists(BLOOD_LOOP):
		var bsc: PackedScene = load(BLOOD_LOOP)
		if bsc != null:
			var bi := bsc.instantiate() as Node3D
			bi.position = Vector3(4.2, 0.08, 0.2)
			add_child(bi)
	trigger_after_blood()

	# New Decals: real Godot Decal nodes on floor + wall
	var dtex: Texture2D = load(DECAL_TEX) as Texture2D if ResourceLoader.exists(DECAL_TEX) else null
	for spec in [
		[Vector3(6.6, 0.02, 0.4), Vector3(2.2, 1.0, 2.2), Color(0.55, 0.02, 0.02, 0.96), Vector3.ZERO],
		[Vector3(6.6, 1.45, -2.98), Vector3(2.0, 2.0, 0.9), Color(0.62, 0.03, 0.03, 0.96), Vector3(90, 0, 0)],
		[Vector3(5.6, 0.02, -1.2), Vector3(1.4, 0.9, 1.4), Color(0.06, 0.05, 0.04, 0.94), Vector3.ZERO],
	]:
		var d := Decal.new()
		d.position = spec[0]
		d.size = spec[1]
		d.modulate = spec[2]
		d.rotation_degrees = spec[3]
		if dtex != null:
			d.texture_albedo = dtex
		add_child(d)

func trigger_after_blood() -> void:
	if not ResourceLoader.exists(BLOOD_ONCE):
		return
	var bsc: PackedScene = load(BLOOD_ONCE)
	if bsc == null:
		return
	var inst := bsc.instantiate() as Node3D
	inst.position = Vector3(4.2, 0.95, 0.2)
	add_child(inst)
	for c in inst.find_children("*", "GPUParticles3D", true, false):
		(c as GPUParticles3D).emitting = true
