extends Node3D

## Isolated sandbox scene to preview & test ALL 14 new Mixamo models in assets/models/killers/
## side-by-side with Soldier.glb, playing our real 71 schwarz_anim_lib.tres animations
## and testing our 1:1 Jolt ragdoll BEFORE touching the main game!

const RagdollRigScript := preload("res://scripts/SoldierRagdollBuilder.gd")

const MODELS := [
	"res://assets/models/killers/Character_Killer.fbx",
	"res://assets/models/killers/Character_Killer_01.fbx",
	"res://assets/models/killers/Character_Killer_02.fbx",
	"res://assets/models/killers/Character_Killer_03.fbx",
	"res://assets/models/killers/Character_Killer_04.fbx",
	"res://assets/models/killers/Character_Killer_05.fbx",
	"res://assets/models/killers/Character_Killer_06.fbx",
	"res://assets/models/killers/Character_Killer_07.fbx",
	"res://assets/models/killers/Character_Monster.fbx",
	"res://assets/models/killers/Character_Monster_01.fbx",
	"res://assets/models/killers/Character_Monster_02.fbx",
	"res://assets/models/killers/Character_Monster_03.fbx",
	"res://assets/models/killers/Character_Monster_04.fbx",
	"res://assets/models/killers/Character_Monster_05.fbx",
]

const TEST_ANIMS := [
	"schwarz/jog",
	"schwarz/sprint",
	"schwarz/strafe_left",
	"schwarz/strafe_right",
	"schwarz/crouch_idle",
	"schwarz/crouch_walk",
	"schwarz/pistol_idle",
	"schwarz/pistol_shoot",
	"schwarz/reload_pistol",
	"schwarz/punch_jab",
	"schwarz/punch_cross",
	"schwarz/gunfu_kick",
	"schwarz/overhand_throw",
	"schwarz/sword_slash_l",
	"schwarz/shield_idle",
]

var model_idx: int = 0
var anim_idx: int = 0
var test_scale: float = 0.36 # Brings ~5.0m raw FBX height cleanly down to ~1.8m!
var soldier_ref: Node3D = null
var cur_root: Node3D = null
var cur_skel: Skeleton3D = null
var cur_ap: AnimationPlayer = null
var cur_rig: Node3D = null
var anim_lib: AnimationLibrary = null
var ragdoll_active: bool = false

var cam: Camera3D = null
var hud_lbl: Label = null
var cam_angle: float = 0.28
var cam_dist: float = 4.8
var cam_pitch: float = -0.14

func _ready() -> void:
	anim_lib = load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
	_build_env()
	_build_hud()
	_spawn_reference_soldier()
	_spawn_current_model()
	_update_cam()
	_update_hud()

func _build_env() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.10, 0.12)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.80, 0.88)
	env.ambient_light_energy = 0.90
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -30.0, 0.0)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	add_child(sun)

	var floor_sb := StaticBody3D.new()
	floor_sb.collision_layer = 1
	floor_sb.collision_mask = 0
	var fcs := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(30.0, 0.5, 30.0)
	fcs.shape = fbox
	fcs.position = Vector3(0.0, -0.25, 0.0)
	floor_sb.add_child(fcs)
	var fmi := MeshInstance3D.new()
	var fmesh := BoxMesh.new()
	fmesh.size = fbox.size
	fmi.mesh = fmesh
	fmi.position = fcs.position
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.18, 0.20, 0.23)
	fmat.roughness = 0.72
	fmi.material_override = fmat
	floor_sb.add_child(fmi)
	add_child(floor_sb)

	cam = Camera3D.new()
	cam.current = true
	add_child(cam)

func _build_hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud_lbl = Label.new()
	hud_lbl.position = Vector2(20, 18)
	hud_lbl.add_theme_font_size_override("font_size", 15)
	hud_lbl.add_theme_color_override("font_color", Color(0.92, 0.96, 0.95))
	cl.add_child(hud_lbl)

func _spawn_reference_soldier() -> void:
	var scn: PackedScene = load("res://assets/models/Soldier.glb")
	if scn == null:
		return
	soldier_ref = scn.instantiate()
	soldier_ref.position = Vector3(-1.35, 0.0, 0.0)
	add_child(soldier_ref)
	var ap := _find_ap(soldier_ref)
	if ap != null and ap.has_animation("Idle"):
		ap.play("Idle")

func _spawn_current_model() -> void:
	if cur_rig != null and is_instance_valid(cur_rig):
		cur_rig.queue_free()
		cur_rig = null
	if cur_root != null and is_instance_valid(cur_root):
		cur_root.queue_free()
		cur_root = null
	ragdoll_active = false

	var path: String = MODELS[model_idx]
	if not ResourceLoader.exists(path):
		return
	var scn: PackedScene = load(path)
	if scn == null:
		return
	cur_root = scn.instantiate()
	cur_root.position = Vector3(0.95, 0.0, 0.0)
	cur_root.scale = Vector3.ONE * test_scale
	add_child(cur_root)

	cur_skel = _find_skel(cur_root)
	cur_ap = _find_ap(cur_root)
	if cur_ap != null and anim_lib != null and cur_skel != null:
		var mapped_lib := _remap_anim_lib(anim_lib, cur_root, cur_skel)
		if cur_ap.has_animation_library(&"schwarz"):
			cur_ap.remove_animation_library(&"schwarz")
		cur_ap.add_animation_library(&"schwarz", mapped_lib)
		_play_current_anim()
	_update_hud()

func _remap_anim_lib(src_lib: AnimationLibrary, root_n: Node, skel_n: Skeleton3D) -> AnimationLibrary:
	var skel_path := str(root_n.get_path_to(skel_n))
	var s_hips_q := Quaternion.IDENTITY
	var s_hips_origin := Vector3(0.0, 0.0, 106.0)
	if soldier_ref != null:
		var s_skel := _find_skel(soldier_ref)
		if s_skel != null:
			var shi := s_skel.find_bone("mixamorig_Hips")
			if shi >= 0:
				s_hips_q = s_skel.get_bone_global_rest(shi).basis.get_rotation_quaternion().normalized()
				s_hips_origin = s_skel.get_bone_global_rest(shi).origin
	var t_hips_idx := skel_n.find_bone("mixamorig_Hips")
	var t_hips_q := Quaternion.IDENTITY
	var t_hips_len := 1.0
	if t_hips_idx >= 0:
		var tr := skel_n.get_bone_global_rest(t_hips_idx)
		t_hips_q = tr.basis.get_rotation_quaternion().normalized()
		t_hips_len = tr.origin.length()
	var hips_delta_q := (t_hips_q * s_hips_q.inverse()).normalized()
	var pos_scale := (t_hips_len / maxf(0.001, s_hips_origin.length())) if t_hips_len > 0.05 else 1.0

	var out := AnimationLibrary.new()
	for aname in src_lib.get_animation_list():
		var src_a := src_lib.get_animation(aname)
		if src_a == null:
			continue
		var dup_a := src_a.duplicate(true) as Animation
		for ti in range(dup_a.get_track_count()):
			var tp := str(dup_a.track_get_path(ti))
			var is_hips := tp.ends_with(":mixamorig_Hips")
			if tp.begins_with("Character/Skeleton3D:"):
				dup_a.track_set_path(ti, NodePath(tp.replace("Character/Skeleton3D:", skel_path + ":")))
			if is_hips and dup_a.track_get_type(ti) == Animation.TYPE_ROTATION_3D:
				for ki in range(dup_a.track_get_key_count(ti)):
					var rv: Quaternion = dup_a.track_get_key_value(ti, ki)
					dup_a.track_set_key_value(ti, ki, (hips_delta_q * rv).normalized())
			elif is_hips and dup_a.track_get_type(ti) == Animation.TYPE_POSITION_3D:
				for ki in range(dup_a.track_get_key_count(ti)):
					var pv: Vector3 = dup_a.track_get_key_value(ti, ki)
					dup_a.track_set_key_value(ti, ki, (hips_delta_q * pv) * pos_scale)
		out.add_animation(aname, dup_a)
	return out

func _play_current_anim() -> void:
	if cur_ap == null:
		return
	var aname: String = TEST_ANIMS[anim_idx]
	if cur_ap.has_animation(aname):
		cur_ap.play(aname, 0.12)

func _trigger_ragdoll() -> void:
	if ragdoll_active or cur_root == null or cur_skel == null:
		return
	ragdoll_active = true
	if cur_ap != null:
		cur_ap.stop()
	var saved_xform := cur_root.global_transform
	remove_child(cur_root)
	cur_rig = RagdollRigScript.new()
	add_child(cur_rig)
	cur_rig.add_child(cur_root)
	cur_root.global_transform = saved_xform
	cur_rig.setup(cur_skel, self, 8, 1)
	cur_rig.start_simulation()
	var shot_dir := (Vector3(0.95, 1.4, 0.0) - cam.global_position).normalized()
	cur_rig.apply_bone_impulse("mixamorig_Spine2", shot_dir * 28.0)
	_update_hud()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		cam_angle -= event.relative.x * 0.008
		cam_pitch = clampf(cam_pitch - event.relative.y * 0.006, -0.75, 0.25)
		_update_cam()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_LEFT, KEY_A:
				model_idx = posmod(model_idx - 1, MODELS.size())
				_spawn_current_model()
			KEY_RIGHT, KEY_D:
				model_idx = posmod(model_idx + 1, MODELS.size())
				_spawn_current_model()
			KEY_UP, KEY_W:
				anim_idx = posmod(anim_idx + 1, TEST_ANIMS.size())
				_play_current_anim()
				_update_hud()
			KEY_DOWN, KEY_S:
				anim_idx = posmod(anim_idx - 1, TEST_ANIMS.size())
				_play_current_anim()
				_update_hud()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				test_scale = clampf(test_scale + 0.04, 0.1, 2.0)
				if cur_root != null and not ragdoll_active:
					cur_root.scale = Vector3.ONE * test_scale
				_update_hud()
			KEY_MINUS, KEY_KP_SUBTRACT:
				test_scale = clampf(test_scale - 0.04, 0.1, 2.0)
				if cur_root != null and not ragdoll_active:
					cur_root.scale = Vector3.ONE * test_scale
				_update_hud()
			KEY_SPACE:
				_trigger_ragdoll()
			KEY_R:
				_spawn_current_model()

func _update_cam() -> void:
	if cam == null:
		return
	var target := Vector3(-0.15, 1.05, 0.0)
	var off := Vector3(sin(cam_angle) * cos(cam_pitch), -sin(cam_pitch), cos(cam_angle) * cos(cam_pitch)) * cam_dist
	cam.global_position = target + off
	cam.look_at(target, Vector3.UP)

func _update_hud() -> void:
	if hud_lbl == null:
		return
	var mname: String = MODELS[model_idx].get_file()
	var aname: String = TEST_ANIMS[anim_idx]
	var bone_cnt: int = cur_skel.get_bone_count() if cur_skel != null else 0
	var state := "RAGDOLL" if ragdoll_active else "ANIM"
	hud_lbl.text = "SCHWARZ — Enemy Model Test Map [%s]\nLeft: Soldier.glb (ref)   |   Right [%d/%d]: %s (%d bones, scale=%.2f)\nAnim [%d/%d]: %s\n\n[A/D or ←/→] Switch Model    •    [W/S or ↑/↓] Switch Animation\n[+/-] Scale    •    [SPACE] Test Ragdoll    •    [R] Reset    •    RMB Drag: Orbit" % [
		state, model_idx + 1, MODELS.size(), mname, bone_cnt, test_scale,
		anim_idx + 1, TEST_ANIMS.size(), aname
	]

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null: return r
	return null

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null: return r
	return null
