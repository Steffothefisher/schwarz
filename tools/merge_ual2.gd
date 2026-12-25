extends Node3D

## World-space rest-pose-preserving retargeter for UAL2_Standard.glb -> merges into schwarz_anim_lib.tres
## Replaces temporary UAL1 aliases & legacy clips with genuine UAL2 animations (with Hips floor grounding!)

const BONE_MAP := {
	"pelvis": "mixamorig_Hips",
	"spine_01": "mixamorig_Spine",
	"spine_02": "mixamorig_Spine1",
	"spine_03": "mixamorig_Spine2",
	"neck_01": "mixamorig_Neck",
	"Head": "mixamorig_Head",
	"clavicle_l": "mixamorig_LeftShoulder",
	"upperarm_l": "mixamorig_LeftArm",
	"lowerarm_l": "mixamorig_LeftForeArm",
	"hand_l": "mixamorig_LeftHand",
	"clavicle_r": "mixamorig_RightShoulder",
	"upperarm_r": "mixamorig_RightArm",
	"lowerarm_r": "mixamorig_RightForeArm",
	"hand_r": "mixamorig_RightHand",
	"thigh_l": "mixamorig_LeftUpLeg",
	"calf_l": "mixamorig_LeftLeg",
	"foot_l": "mixamorig_LeftFoot",
	"ball_l": "mixamorig_LeftToeBase",
	"thigh_r": "mixamorig_RightUpLeg",
	"calf_r": "mixamorig_RightLeg",
	"foot_r": "mixamorig_RightFoot",
	"ball_r": "mixamorig_RightToeBase",
}

const CLIP_MAP := {
	"Slide_Start": "slide_start",
	"Slide_Loop": "slide_loop",
	"Slide_Exit": "slide_exit",
	"NinjaJump_Start": "ninja_start",
	"NinjaJump_Idle_Loop": "ninja_air",
	"NinjaJump_Land": "ninja_land",
	"Hit_Knockback": "hit_knockback",
	"Idle_Shield_Loop": "shield_idle",
	"Idle_Shield_Break": "shield_break",
	"Shield_Dash": "shield_dash",
	"Shield_OneShot": "shield_oneshot",
	"Sword_Block": "sword_parry",
	"Sword_Dash": "sword_dash",
	"Sword_Regular_A": "sword_slash_l",
	"Sword_Regular_B": "sword_slash_r",
	"Sword_Regular_C": "sword_slash_c",
	"Sword_Regular_Combo": "sword_combo",
	"Sword_Heavy_Combo": "sword_heavy_combo",
	"OverhandThrow": "overhand_throw",
	"Consume": "consume",
	"Melee_Hook": "melee_hook",
	"ClimbUp_1m": "climb_up",
	"Zombie_Walk_Fwd_Loop": "zombie_walk",
	"Zombie_Scratch": "zombie_scratch",
}

const AIR_CLIPS := ["ninja_air", "ninja_start"]

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var out_lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres")
	var dst_packed: PackedScene = load("res://assets/models/Soldier.glb")
	if out_lib == null or dst_packed == null:
		printerr("MERGE_UAL2: Failed to load schwarz_anim_lib.tres or Soldier.glb")
		get_tree().quit(1)
		return

	var gltf_doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var gltf_err := gltf_doc.append_from_file(ProjectSettings.globalize_path("res://assets/animations/UAL2_Standard.glb"), gltf_state)
	if gltf_err != OK:
		printerr("MERGE_UAL2: Failed to load UAL2_Standard.glb err=%d" % gltf_err)
		get_tree().quit(1)
		return

	var src_rig := gltf_doc.generate_scene(gltf_state) as Node3D
	var dst_rig := dst_packed.instantiate() as Node3D
	add_child(src_rig)
	add_child(dst_rig)
	await get_tree().process_frame

	var src_ap := _find_ap(src_rig)
	var src_skel := _find_skel(src_rig)
	var dst_skel := _find_skel(dst_rig)
	if src_ap == null or src_skel == null or dst_skel == null:
		printerr("MERGE_UAL2: Missing AnimationPlayer or Skeleton3D")
		get_tree().quit(1)
		return

	var src_root_xform := src_skel.global_transform
	var dst_root_xform := dst_skel.global_transform
	var dst_global_rest_all: Array[Basis] = []
	for bi in range(dst_skel.get_bone_count()):
		dst_global_rest_all.append((dst_root_xform * dst_skel.get_bone_global_rest(bi)).basis.orthonormalized())

	var src_hips_idx := src_skel.find_bone("pelvis")
	var dst_hips_idx := dst_skel.find_bone("mixamorig_Hips")
	var dst_hips_rest_pos: Vector3 = dst_skel.get_bone_rest(dst_hips_idx).origin
	var src_hips_rest_world_y: float = (src_root_xform * src_skel.get_bone_global_rest(src_hips_idx)).origin.y
	var dst_local_up_per_meter: Vector3 = dst_root_xform.basis.inverse() * Vector3.UP

	var src_foot_f := (src_root_xform * src_skel.get_bone_global_rest(src_skel.find_bone("ball_l"))).origin - (src_root_xform * src_skel.get_bone_global_rest(src_skel.find_bone("foot_l"))).origin
	var dst_foot_f := (dst_root_xform * dst_skel.get_bone_global_rest(dst_skel.find_bone("mixamorig_LeftToeBase"))).origin - (dst_root_xform * dst_skel.get_bone_global_rest(dst_skel.find_bone("mixamorig_LeftFoot"))).origin
	src_foot_f.y = 0.0
	dst_foot_f.y = 0.0
	var yaw_fix := Basis.IDENTITY
	if src_foot_f.length() > 0.001 and dst_foot_f.length() > 0.001:
		var ang := src_foot_f.normalized().signed_angle_to(dst_foot_f.normalized(), Vector3.UP)
		var snapped := roundf(ang / (PI * 0.5)) * (PI * 0.5)
		yaw_fix = Basis(Vector3.UP, snapped)
		print("UAL2_YAW_FIX_DEG=%.1f" % rad_to_deg(snapped))

	var pair_src_idx: Array[int] = []
	var pair_dst_idx: Array[int] = []
	var src_rest_global_rot := {}
	var dst_rest_global_rot := {}
	for s_name_v in BONE_MAP.keys():
		var s_name: String = str(s_name_v)
		var d_name: String = BONE_MAP[s_name]
		var si := src_skel.find_bone(s_name)
		var di := dst_skel.find_bone(d_name)
		if si >= 0 and di >= 0:
			pair_src_idx.append(si)
			pair_dst_idx.append(di)
			src_rest_global_rot[si] = yaw_fix * (src_root_xform * src_skel.get_bone_global_rest(si)).basis.orthonormalized()
			dst_rest_global_rot[di] = dst_global_rest_all[di]

	var order: Array[int] = []
	for k in range(pair_dst_idx.size()): order.append(k)
	order.sort_custom(func(a, b): return pair_dst_idx[a] < pair_dst_idx[b])

	var dst_skel_path := "Character/Skeleton3D"
	var merged := 0

	for src_name_v in CLIP_MAP.keys():
		var src_name: String = str(src_name_v)
		var dst_name: String = CLIP_MAP[src_name]
		if not src_ap.has_animation(src_name):
			print("SKIP missing in UAL2: ", src_name)
			continue

		var src_anim: Animation = src_ap.get_animation(src_name)
		var dst_anim := Animation.new()
		dst_anim.length = src_anim.length
		dst_anim.loop_mode = src_anim.loop_mode

		var rot_track := {}
		for k in order:
			var di: int = pair_dst_idx[k]
			var ti := dst_anim.add_track(Animation.TYPE_ROTATION_3D)
			dst_anim.track_set_path(ti, NodePath("%s:%s" % [dst_skel_path, dst_skel.get_bone_name(di)]))
			dst_anim.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
			rot_track[di] = ti

		var pos_ti := dst_anim.add_track(Animation.TYPE_POSITION_3D)
		dst_anim.track_set_path(pos_ti, NodePath("%s:mixamorig_Hips" % dst_skel_path))
		dst_anim.track_set_interpolation_type(pos_ti, Animation.INTERPOLATION_LINEAR)

		var steps := maxi(8, int(ceil(src_anim.length * 30.0)))
		var is_air := dst_name in AIR_CLIPS
		var floor_pad := 0.08 if ("slide" in dst_name or "knockback" in dst_name) else 0.02

		src_ap.play(src_name)
		src_ap.pause()

		for i in range(steps + 1):
			var t: float = src_anim.length * float(i) / float(steps)
			src_ap.seek(t, true)
			src_ap.advance(0.0)

			var dst_cur_global_rot := {}
			for bi in range(dst_skel.get_bone_count()):
				dst_cur_global_rot[bi] = dst_global_rest_all[bi]

			for k in order:
				var si: int = pair_src_idx[k]
				var di: int = pair_dst_idx[k]
				var src_g_pose: Basis = yaw_fix * (src_root_xform * src_skel.get_bone_global_pose(si)).basis.orthonormalized()
				var delta_world: Basis = src_g_pose * (src_rest_global_rot[si] as Basis).inverse()
				var dst_target_g: Basis = (delta_world * (dst_rest_global_rot[di] as Basis)).orthonormalized()
				dst_cur_global_rot[di] = dst_target_g

				var parent_idx := dst_skel.get_bone_parent(di)
				var parent_g: Basis = dst_cur_global_rot[parent_idx] if parent_idx >= 0 else dst_root_xform.basis.orthonormalized()
				var local_rot: Quaternion = (parent_g.inverse() * dst_target_g).get_rotation_quaternion().normalized()
				dst_anim.rotation_track_insert_key(rot_track[di], t, local_rot)
				dst_skel.set_bone_pose_rotation(di, local_rot)

			var src_hips_y: float = (src_root_xform * src_skel.get_bone_global_pose(src_hips_idx)).origin.y
			var dy: float = src_hips_y - src_hips_rest_world_y
			var hips_pos: Vector3 = dst_hips_rest_pos + dst_local_up_per_meter * dy
			dst_skel.set_bone_pose_position(dst_hips_idx, hips_pos)

			if not is_air:
				var min_y := 999.0
				for b in range(dst_skel.get_bone_count()):
					var py := (dst_root_xform * dst_skel.get_bone_global_pose(b)).origin.y
					if py < min_y: min_y = py
				hips_pos -= dst_local_up_per_meter * (min_y - floor_pad)
				dst_skel.set_bone_pose_position(dst_hips_idx, hips_pos)

			dst_anim.position_track_insert_key(pos_ti, t, hips_pos)

		if out_lib.has_animation(dst_name):
			out_lib.remove_animation(dst_name)
		out_lib.add_animation(dst_name, dst_anim)
		merged += 1

	var err := ResourceSaver.save(out_lib, "res://assets/animations/schwarz_anim_lib.tres")
	print("MERGE_UAL2_DONE merged=%d total_clips=%d save_err=%d time_ms=%d" % [merged, out_lib.get_animation_list().size(), err, Time.get_ticks_msec() - t0])
	get_tree().quit(0)

func _find_ap(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n
	for c in n.get_children():
		var r := _find_ap(c)
		if r != null: return r
	return null

func _find_skel(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n
	for c in n.get_children():
		var r := _find_skel(c)
		if r != null: return r
	return null
