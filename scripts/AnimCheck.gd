extends Node3D

## Automated Animation QA renderer: captures 8 frames (F0..F7) per key clip over a grid floor.
## Run: Godot_v4.8-stable_win64.exe --path E:\spiele\BlacklightNoir res://scenes/AnimCheck.tscn --fixed-fps 30

const OUT_DIR := "res://anim_qa/"
const SAMPLES := 8
const CLIPS := [
	"schwarz/dodge_left", "schwarz/dodge_right",
]

var _ap: AnimationPlayer = null
var _rig: Node3D = null

func _ready() -> void:
	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)
	_build_stage()
	_load_rig()
	if _ap == null:
		printerr("AnimCheck: AnimationPlayer not found!")
		get_tree().quit(1)
		return
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	for cname in CLIPS:
		if not _ap.has_animation(cname):
			print("SKIP missing: " + cname)
			continue
		await _capture_clip(cname, abs_out)
	print("ANIM_CHECK_CAPTURE_DONE out=%s" % abs_out)
	get_tree().quit(0)

func _build_stage() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(0.16, 0.18, 0.22)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color(0.85, 0.90, 0.98)
	e.ambient_light_energy = 0.75
	env.environment = e
	add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	sun.light_energy = 1.4
	add_child(sun)

	# Neutral floor plane with procedural grid texture so foot grounding is obvious
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(10.0, 10.0)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	var grid_img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for py in range(64):
		for px in range(64):
			var border := px < 2 or py < 2
			var checker := ((px / 32) + (py / 32)) % 2 == 0
			var c := Color(0.75, 0.78, 0.85) if border else (Color(0.38, 0.40, 0.44) if checker else Color(0.28, 0.30, 0.34))
			grid_img.set_pixel(px, py, c)
	var grid_tex := ImageTexture.create_from_image(grid_img)
	fmat.albedo_texture = grid_tex
	fmat.uv1_scale = Vector3(10.0, 10.0, 1.0)
	fmat.roughness = 0.88
	floor_mi.material_override = fmat
	add_child(floor_mi)

	# Rim / fill light so dark armor reads clearly
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-25.0, -140.0, 0.0)
	fill.light_energy = 0.85
	fill.light_color = Color(0.85, 0.92, 1.0)
	add_child(fill)

	# 45° Front-Side QA Camera showing feet, knees, torso & arms clearly
	var cam := Camera3D.new()
	cam.position = Vector3(2.4, 1.35, -3.2)
	add_child(cam)
	cam.look_at(Vector3(0.0, 0.90, 0.0), Vector3.UP)
	cam.current = true

func _load_rig() -> void:
	var packed: PackedScene = load("res://assets/models/Soldier.glb")
	var lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres")
	if packed == null:
		return
	_rig = packed.instantiate() as Node3D
	add_child(_rig)
	_ap = _find_ap(_rig)
	if _ap != null and lib != null and not _ap.has_animation_library(&"schwarz"):
		_ap.add_animation_library(&"schwarz", lib)

func _capture_clip(cname: String, abs_out: String) -> void:
	var anim: Animation = _ap.get_animation(cname)
	if anim == null or anim.length <= 0.01:
		return
	var safe := cname.replace("/", "_")
	# Grounding is now baked directly into schwarz_anim_lib.tres Hips POSITION_3D tracks!
	if _rig != null:
		_rig.position.y = 0.0

	_ap.play(cname)
	_ap.pause()
	for i in range(SAMPLES):
		var t: float = (anim.length * float(i)) / float(maxi(SAMPLES - 1, 1))
		_ap.seek(t, true)
		_ap.advance(0.0)
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		if img != null:
			img.resize(480, 270, Image.INTERPOLATE_BILINEAR)
			img.save_png(abs_out.path_join("%s_%02d.png" % [safe, i]))
	print("CAPTURED: %s (%d frames)" % [cname, SAMPLES])

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null:
			return r
	return null
