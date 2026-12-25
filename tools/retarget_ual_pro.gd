extends Node3D

## Proper world-space rest-pose-preserving retargeter:
## UAL1.glb (Quaternius Pro, 120 clips) -> Soldier.glb (mixamorig_ skeleton)
## Preserves ALL bone names (mixamorig_*) so Player.gd, Enemy.gd & RagdollLimbController.gd keep working!
## Preserves Hips vertical motion (POSITION_3D track) with floor grounding.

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

## Map clean UAL1.glb clip names -> schwarz/ library names used by Schwarz
const CLIP_MAP := {
	# Core locomotion (8-way!)
	"Idle_Loop": "idle",
	"Walk_Loop": "walk",
	"Jog_Fwd_Loop": "jog",
	"Jog_Bwd_Loop": "strafe_back",
	"Jog_Left_Loop": "strafe_left",
	"Jog_Right_Loop": "strafe_right",
	"Jog_Fwd_L_Loop": "jog_fwd_l",
	"Jog_Fwd_R_Loop": "jog_fwd_r",
	"Jog_Bwd_L_Loop": "jog_bwd_l",
	"Jog_Bwd_R_Loop": "jog_bwd_r",
	"Sprint_Loop": "sprint",
	# Crouch (8-way!)
	"Crouch_Idle_Loop": "crouch_idle",
	"Crouch_Fwd_Loop": "crouch_walk",
	"Crouch_Bwd_Loop": "crouch_back",
	"Crouch_Left_Loop": "crouch_left",
	"Crouch_Right_Loop": "crouch_right",
	"Crouch_Enter": "crouch_enter",
	"Crouch_Exit": "crouch_exit",
	# Pistol & Aiming
	"Pistol_Idle_Loop": "pistol_idle",
	"Pistol_Shoot": "pistol_shoot",
	"Pistol_Reload": "reload_pistol",
	"Pistol_Aim_Up": "pistol_aim_up",
	"Pistol_Aim_Neutral": "pistol_aim_neutral",
	"Pistol_Aim_Down": "pistol_aim_down",
	# Jump & Acrobatics
	"Jump_Start": "jump_start",
	"Jump_Loop": "jump_air",
	"Jump_Land": "jump_land",
	"Roll": "roll",
	"Dodge_Left": "dodge_left",
	"Dodge_Right": "dodge_right",
	"BackFlip": "backflip",
	# Hit & Death
	"Hit_Head": "hit_head",
	"Hit_Chest": "hit_chest",
	"Hit_Stomach": "hit_stomach",
	"Hit_Shoulder_L": "hit_shoulder_l",
	"Hit_Shoulder_R": "hit_shoulder_r",
	"Death01": "death",
	"Death02": "death_02",
	# Combat / Melee / Misc
	"Sword_Idle": "sword_idle",
	"Sword_Attack": "sword_attack",
	"Sword_Attack_Standing": "sword_slash_r",
	"Sword_Enter": "sword_parry",
	"Spell_Simple_Shoot": "spell_shoot",
	"Drink": "consume",
	"Kick": "gunfu_kick",
	"Punch_Jab": "punch_jab",
	"Punch_Cross": "punch_cross",
	"Push_Loop": "push_loop",
	"Fixing_Kneeling": "fixing_kneeling",
	"Climb_Up_Loop": "climb_up",
}

## Aliases for clips that share a source UAL1 Pro animation under game-specific names
const CLIP_ALIASES := {
	"sword_slash_l": "sword_attack",
	"shield_idle": "sword_idle",
	"shield_dash": "push_loop",
	"shield_break": "hit_chest",
}

const AIR_CLIPS := ["jump_air", "jump_start", "backflip"]

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var dst_packed: PackedScene = load("res://assets/models/Soldier.glb")
	if dst_packed == null:
		printerr("RETARGET: Failed to load Soldier.glb")
		get_tree().quit(1)
		return

	var gltf_doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var gltf_err := gltf_doc.append_from_file(ProjectSettings.globalize_path("res://assets/animations/ual_pro/UAL1.glb"), gltf_state)
	if gltf_err != OK:
		printerr("RETARGET: Failed to load UAL1.glb err=%d" % gltf_err)
		get_tree().quit(1)
		return
	var src_rig := gltf_doc.generate_scene(gltf_state) as Node3D
	var dst_rig := dst_packed.instantiate() as Node3D
	add_child(src_rig)
	add_child(dst_rig)
	await get_tree().process_frame

	var src_ap := _find_ap(src_rig)
	var dst_ap := _find_ap(dst_rig)
	var src_skel := _find_skel(src_rig)
	var dst_skel := _find_skel(dst_rig)
	if src_ap == null or src_skel == null or dst_skel == null:
		printerr("RETARGET: Missing AnimationPlayer or Skeleton3D")
		get_tree().quit(1)
		return

	# Ensure both face the same world forward direction (-Z or +Z check)
	var src_rest_world: Array[Transform3D] = []
	var dst_rest_world: Array[Transform3D] = []
	var src_root_xform := src_skel.global_transform
	var dst_root_xform := dst_skel.global_transform

	# Precompute global rest rotations in pure world space (normalized bases!)
	var src_rest_global_rot := {}
	var dst_rest_global_rot := {}
	var dst_global_rest_all: Array[Basis] = []
	for bi in range(dst_skel.get_bone_count()):
		var g: Transform3D = dst_root_xform * dst_skel.get_bone_global_rest(bi)
		dst_global_rest_all.append(g.basis.orthonormalized())
	var src_hips_idx := src_skel.find_bone("pelvis")
	var dst_hips_idx := dst_skel.find_bone("mixamorig_Hips")
	var dst_hips_rest_pos: Vector3 = dst_skel.get_bone_rest(dst_hips_idx).origin
	var src_hips_rest_world_y: float = (src_root_xform * src_skel.get_bone_global_rest(src_hips_idx)).origin.y
	var world_to_dst_skel: Basis = dst_root_xform.basis.inverse()
	var dst_local_up_per_meter: Vector3 = world_to_dst_skel * Vector3.UP

	# Detect if source and destination face opposite Z (check nose/foot direction)
	var src_foot_f := (src_root_xform * src_skel.get_bone_global_rest(src_skel.find_bone("ball_l"))).origin - (src_root_xform * src_skel.get_bone_global_rest(src_skel.find_bone("foot_l"))).origin
	var dst_foot_f := (dst_root_xform * dst_skel.get_bone_global_rest(dst_skel.find_bone("mixamorig_LeftToeBase"))).origin - (dst_root_xform * dst_skel.get_bone_global_rest(dst_skel.find_bone("mixamorig_LeftFoot"))).origin
	src_foot_f.y = 0.0
	dst_foot_f.y = 0.0
	var yaw_fix := Basis.IDENTITY
	if src_foot_f.length() > 0.001 and dst_foot_f.length() > 0.001:
		var ang := src_foot_f.normalized().signed_angle_to(dst_foot_f.normalized(), Vector3.UP)
		# Snap to nearest 90° increment (clean 0° or 180° alignment)
		var snapped := roundf(ang / (PI * 0.5)) * (PI * 0.5)
		yaw_fix = Basis(Vector3.UP, snapped)
		print("YAW_FIX_DEG=%.1f (raw=%.1f)" % [rad_to_deg(snapped), rad_to_deg(ang)])

	# Build ordered list of mapped bone pairs (parent-before-child guaranteed by index order!)
	var pair_src_idx: Array[int] = []
	var pair_dst_idx: Array[int] = []
	for s_name_v in BONE_MAP.keys():
		var s_name: String = str(s_name_v)
		var d_name: String = BONE_MAP[s_name]
		var si := src_skel.find_bone(s_name)
		var di := dst_skel.find_bone(d_name)
		if si >= 0 and di >= 0:
			pair_src_idx.append(si)
			pair_dst_idx.append(di)
			var sr: Basis = (src_root_xform * src_skel.get_bone_global_rest(si)).basis.orthonormalized()
			src_rest_global_rot[si] = yaw_fix * sr
			dst_rest_global_rot[di] = dst_global_rest_all[di]

	# Sort by dst bone index so parents are always computed before children
	var order: Array[int] = []
	for k in range(pair_dst_idx.size()): order.append(k)
	order.sort_custom(func(a, b): return pair_dst_idx[a] < pair_dst_idx[b])

	var out_lib := AnimationLibrary.new()
	var old_lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres")
	# Keep any custom slide_* / hit_knockback / ninja_air / wall_* clips we don't overwrite
	if old_lib != null:
		for keep in ["slide_start", "slide_loop", "slide_exit", "hit_knockback", "ninja_air", "ninja_land", "wall_kick_flip"]:
			if old_lib.has_animation(keep):
				out_lib.add_animation(keep, old_lib.get_animation(keep).duplicate())

	var baked_count := 0
	var dst_skel_path := "Character/Skeleton3D"

	for src_name_v in CLIP_MAP.keys():
		var src_name: String = str(src_name_v)
		var dst_name: String = CLIP_MAP[src_name]
		if not src_ap.has_animation(src_name):
			print("SKIP missing in UAL1: ", src_name)
			continue

		var src_anim: Animation = src_ap.get_animation(src_name)
		var dst_anim := Animation.new()
		dst_anim.length = src_anim.length
		dst_anim.loop_mode = src_anim.loop_mode

		# Create rotation tracks for all mapped bones + Hips position track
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
		var floor_pad := 0.10 if ("death" in dst_name) else 0.02

		src_ap.play(src_name)
		src_ap.pause()

		for i in range(steps + 1):
			var t: float = src_anim.length * float(i) / float(steps)
			src_ap.seek(t, true)
			src_ap.advance(0.0)

			# Compute target global rotation for every mapped dst bone
			var dst_cur_global_rot := {}
			for bi in range(dst_skel.get_bone_count()):
				dst_cur_global_rot[bi] = dst_global_rest_all[bi]

			for k in order:
				var si: int = pair_src_idx[k]
				var di: int = pair_dst_idx[k]
				var src_g_pose: Basis = yaw_fix * (src_root_xform * src_skel.get_bone_global_pose(si)).basis.orthonormalized()
				var src_g_rest: Basis = src_rest_global_rot[si]
				var delta_world: Basis = src_g_pose * src_g_rest.inverse()
				var dst_target_g: Basis = (delta_world * dst_rest_global_rot[di]).orthonormalized()
				dst_cur_global_rot[di] = dst_target_g

				var parent_idx := dst_skel.get_bone_parent(di)
				var parent_g: Basis = dst_cur_global_rot[parent_idx] if parent_idx >= 0 else dst_root_xform.basis.orthonormalized()
				var local_rot: Quaternion = (parent_g.inverse() * dst_target_g).get_rotation_quaternion().normalized()
				dst_anim.rotation_track_insert_key(rot_track[di], t, local_rot)
				dst_skel.set_bone_pose_rotation(di, local_rot)

			# Hips vertical delta from UAL1.glb (meters)
			var src_hips_y: float = (src_root_xform * src_skel.get_bone_global_pose(src_hips_idx)).origin.y
			var dy: float = src_hips_y - src_hips_rest_world_y
			var hips_pos: Vector3 = dst_hips_rest_pos + dst_local_up_per_meter * dy
			dst_skel.set_bone_pose_position(dst_hips_idx, hips_pos)

			# Auto-ground non-air clips so nothing ever floats or sinks
			if not is_air:
				var min_y := 999.0
				for b in range(dst_skel.get_bone_count()):
					var py := (dst_root_xform * dst_skel.get_bone_global_pose(b)).origin.y
					if py < min_y:
						min_y = py
				var shift: float = min_y - floor_pad
				hips_pos -= dst_local_up_per_meter * shift
				dst_skel.set_bone_pose_position(dst_hips_idx, hips_pos)

			dst_anim.position_track_insert_key(pos_ti, t, hips_pos)

		out_lib.add_animation(dst_name, dst_anim)
		baked_count += 1

	for alias_name_v in CLIP_ALIASES.keys():
		var alias_name: String = str(alias_name_v)
		var target_name: String = CLIP_ALIASES[alias_name]
		if out_lib.has_animation(target_name):
			out_lib.add_animation(alias_name, out_lib.get_animation(target_name).duplicate())
			baked_count += 1

	var err := ResourceSaver.save(out_lib, "res://assets/animations/schwarz_anim_lib.tres")
	print("RETARGET_UAL_PRO_DONE clips=%d save_err=%d time_ms=%d" % [baked_count, err, Time.get_ticks_msec() - t0])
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
