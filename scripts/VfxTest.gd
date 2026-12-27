extends Node3D

## Isolated VFX-TEST Sandbox Scene:
## Side-by-side test of (1) Vefects Free Blood VFX, (2) Vefects Stylized Fire VFX,
## and (3) Godot 3D Decals — completely isolated from Main.tscn.

const BLOOD_LOOP := "res://Vefects/Free Blood VFX/VFX/Particles/VFX_Splat_01_Floor.tscn"
const BLOOD_DIR_ONCE := "res://Vefects/Free Blood VFX/VFX/Particles/Once/VFX_Splat_Directional_01_Floor_Bunch_Once.tscn"
const BLOOD_FLOOR_ONCE := "res://Vefects/Free Blood VFX/VFX/Particles/Once/VFX_Splat_01_Floor_Rot_Once.tscn"

const FIRE_VARIANTS := [
	["FLAMES",   "res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01_Infinite.tscn"],
	["RADIAL",   "res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_Radial_01.tscn"],
	["ELECTRIC", "res://Vefects/Stylized Fire/VFX/Electric/Particles/VFX_Stylized_Fire_01_Electric.tscn"],
	["POISON",   "res://Vefects/Stylized Fire/VFX/Poison/Particles/VFX_Stylized_Fire_01_Poison.tscn"],
	["DARK",     "res://Vefects/Stylized Fire/VFX/Dark/Particles/VFX_Stylized_Fire_01_Dark.tscn"],
	["MYSTIC",   "res://Vefects/Stylized Fire/VFX/Mystic/Particles/VFX_Stylized_Fire_01_Mystic.tscn"],
]

var cam: Camera3D = null
var cam_yaw: float = 0.0
var cam_pitch: float = -0.26
var cam_dist: float = 11.5
var orbit_dragging: bool = false

var blood_anchor: Node3D = null
var fire_anchor: Node3D = null
var decal_anchor: Node3D = null
var fire_idx: int = 0
var active_fire_node: Node = null
var info_lbl: Label = null
var decal_tex: Texture2D = null

func _ready() -> void:
	_setup_env_and_studio()
	_setup_ui()
	_load_decal_texture()
	_spawn_blood_station()
	_spawn_fire_station()
	_spawn_decal_station()
	_update_cam()
	_update_info()

func _setup_env_and_studio() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.035, 0.045)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.28, 0.30, 0.36)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, 28, 0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	add_child(sun)

	cam = Camera3D.new()
	cam.fov = 56.0
	add_child(cam)

	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.11, 0.12, 0.14)
	floor_mat.roughness = 0.45
	floor_mat.metallic = 0.15
	_add_static_box(Vector3(0, -0.25, 0), Vector3(22, 0.5, 14), floor_mat)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = Color(0.16, 0.17, 0.20)
	wall_mat.roughness = 0.78
	_add_static_box(Vector3(0, 2.2, -3.5), Vector3(18, 4.4, 0.4), wall_mat)

	# 3 divider strips + labels
	for item in [
		[-4.5, "1: BLOOD VFX\n(Vefects Free Blood)", Color(0.95, 0.22, 0.22)],
		[ 0.0, "2: FIRE VFX\n(Vefects Stylized Fire)", Color(1.0, 0.58, 0.16)],
		[ 4.5, "3: 3D DECALS\n(Godot Decal Nodes)", Color(0.32, 0.90, 0.78)],
	]:
		var lbl := Label3D.new()
		lbl.text = str(item[1])
		lbl.position = Vector3(float(item[0]), 3.55, -3.2)
		lbl.font_size = 44
		lbl.pixel_size = 0.008
		lbl.modulate = item[2]
		lbl.outline_size = 10
		add_child(lbl)

	blood_anchor = Node3D.new(); blood_anchor.position = Vector3(-4.5, 0.05, 0.0); add_child(blood_anchor)
	fire_anchor  = Node3D.new(); fire_anchor.position  = Vector3( 0.0, 0.05, 0.0); add_child(fire_anchor)
	decal_anchor = Node3D.new(); decal_anchor.position = Vector3( 4.5, 0.05, 0.0); add_child(decal_anchor)

func _add_static_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	sb.collision_layer = 1
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	add_child(sb)

func _setup_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	info_lbl = Label.new()
	info_lbl.position = Vector2(20, 16)
	info_lbl.add_theme_font_size_override("font_size", 18)
	info_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	layer.add_child(info_lbl)

func _update_info() -> void:
	if info_lbl == null:
		return
	info_lbl.text = "VFX-TEST (Isolated)  |  [1] Blood Burst  |  [2] Fire Variant: %s  |  [3] Stamp Decal  |  LMB: Spawn Impact  |  RMB-Drag: Orbit  |  ESC: Quit" % str(FIRE_VARIANTS[fire_idx][0])

func _load_decal_texture() -> void:
	var path := "res://decals/textures/paint.png"
	if ResourceLoader.exists(path):
		decal_tex = load(path) as Texture2D

func _spawn_blood_station() -> void:
	if ResourceLoader.exists(BLOOD_LOOP):
		var sc: PackedScene = load(BLOOD_LOOP)
		if sc != null:
			var inst := sc.instantiate() as Node3D
			inst.position = Vector3(0, 0.1, 0)
			blood_anchor.add_child(inst)
	# Also trigger one directional blood burst immediately so previews show rich droplets!
	_trigger_blood_burst(blood_anchor.global_position + Vector3(0, 1.1, 0))

func _trigger_blood_burst(pos: Vector3) -> void:
	var path := BLOOD_DIR_ONCE if ResourceLoader.exists(BLOOD_DIR_ONCE) else BLOOD_FLOOR_ONCE
	if not ResourceLoader.exists(path):
		return
	var sc: PackedScene = load(path)
	if sc == null:
		return
	var inst := sc.instantiate() as Node3D
	inst.position = pos
	add_child(inst)
	for c in inst.find_children("*", "GPUParticles3D", true, false):
		(c as GPUParticles3D).emitting = true

func _spawn_fire_station() -> void:
	if is_instance_valid(active_fire_node):
		active_fire_node.queue_free()
	active_fire_node = null
	var path: String = str(FIRE_VARIANTS[fire_idx][1])
	if ResourceLoader.exists(path):
		var sc: PackedScene = load(path)
		if sc != null:
			var inst := sc.instantiate() as Node3D
			inst.position = Vector3(0, 0.05, 0)
			inst.scale = Vector3.ONE * 1.35
			fire_anchor.add_child(inst)
			active_fire_node = inst
	_update_info()

func _spawn_decal_station() -> void:
	# Floor blood pool decal + wall splatter decal + scorch decal
	_stamp_decal(Vector3(4.5, 0.02, 0.4), Vector3(2.2, 1.2, 2.2), Color(0.55, 0.03, 0.03, 0.95), Vector3.ZERO)
	_stamp_decal(Vector3(4.5, 1.65, -3.28), Vector3(2.0, 2.0, 0.9), Color(0.65, 0.04, 0.04, 0.95), Vector3(90, 0, 0))
	_stamp_decal(Vector3(3.1, 0.02, -1.1), Vector3(1.5, 1.0, 1.5), Color(0.08, 0.07, 0.06, 0.92), Vector3.ZERO)

func _stamp_decal(pos: Vector3, sz: Vector3, tint: Color, rot_deg: Vector3) -> void:
	var d := Decal.new()
	d.position = pos
	d.rotation_degrees = rot_deg
	d.size = sz
	d.modulate = tint
	if decal_tex != null:
		d.texture_albedo = decal_tex
	add_child(d)

func _update_cam() -> void:
	if cam == null:
		return
	var target := Vector3(0.0, 1.25, -0.5)
	var rot := Basis(Vector3.UP, cam_yaw) * Basis(Vector3.RIGHT, cam_pitch)
	cam.global_position = target + rot * Vector3(0, 0, cam_dist)
	cam.look_at(target, Vector3.UP)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			get_tree().quit()
		elif event.keycode == KEY_1:
			_trigger_blood_burst(blood_anchor.global_position + Vector3(0, 1.0, 0))
		elif event.keycode == KEY_2:
			fire_idx = (fire_idx + 1) % FIRE_VARIANTS.size()
			_spawn_fire_station()
		elif event.keycode == KEY_3:
			var rx := randf_range(3.2, 5.8)
			var rz := randf_range(-1.8, 1.8)
			_stamp_decal(Vector3(rx, 0.02, rz), Vector3(1.4, 1.0, 1.4), Color(0.62, 0.03, 0.03, 0.95), Vector3.ZERO)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			orbit_dragging = event.pressed
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			cam_dist = maxf(4.5, cam_dist - 0.8)
			_update_cam()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			cam_dist = minf(22.0, cam_dist + 0.8)
			_update_cam()
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			var from := cam.project_ray_origin(event.position)
			var dir := cam.project_ray_normal(event.position)
			var q := PhysicsRayQueryParameters3D.create(from, from + dir * 60.0, 1)
			var hit := get_world_3d().direct_space_state.intersect_ray(q)
			if not hit.is_empty():
				var hp: Vector3 = hit["position"]
				_trigger_blood_burst(hp + Vector3(0, 0.15, 0))
				_stamp_decal(hp, Vector3(1.1, 1.1, 1.1), Color(0.60, 0.03, 0.03, 0.92), Vector3.ZERO)
	elif event is InputEventMouseMotion and orbit_dragging:
		cam_yaw -= event.relative.x * 0.006
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.005, -1.2, 0.1)
		_update_cam()
