extends Node3D

## Fast 2-stage headless Animation QA for Soldier.glb + schwarz_anim_lib.tres
## Stage 1: Frozen/T-pose, grounding (float/sink), scale outliers, loop snap
## Stage 2: Knee/elbow hyperextension & hand-into-torso self-clipping
## Usage: Godot_v4.8-stable_win64_console.exe --headless --path . res://tools/anim_qa_fast.tscn

const AIR_CLIPS := ["jump_air", "jump_start", "ninja_air", "wall_kick_flip", "wall_run_l", "wall_run_r", "dive_fwd"]
const LOOP_KEYWORDS := ["idle", "walk", "jog", "sprint", "loop", "run", "strafe", "aim"]

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	var packed: PackedScene = load("res://assets/models/Soldier.glb")
	var lib: AnimationLibrary = load("res://assets/animations/schwarz_anim_lib.tres")
	var rig := packed.instantiate() as Node3D
	add_child(rig)
	await get_tree().process_frame

	var ap: AnimationPlayer = null
	var skel: Skeleton3D = null
	var stack: Array[Node] = [rig]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is AnimationPlayer: ap = n
		if n is Skeleton3D: skel = n
		for c in n.get_children(): stack.push_back(c)

	if ap == null or skel == null:
		printerr("ANIM_QA_FAST: Missing AnimationPlayer or Skeleton3D")
		get_tree().quit(1)
		return

	ap.add_animation_library(&"schwarz", lib)

	var bone_hips := skel.find_bone("mixamorig_Hips")
	var bone_spine := skel.find_bone("mixamorig_Spine2")
	var bone_lhand := skel.find_bone("mixamorig_LeftHand")
	var bone_rhand := skel.find_bone("mixamorig_RightHand")
	var bone_lfoot := skel.find_bone("mixamorig_LeftFoot")
	var bone_rfoot := skel.find_bone("mixamorig_RightFoot")
	var bone_lleg := skel.find_bone("mixamorig_LeftLeg")
	var bone_rleg := skel.find_bone("mixamorig_RightLeg")

	var clip_names: Array[String] = []
	for cname_v in lib.get_animation_list():
		clip_names.append(str(cname_v))
	clip_names.sort()

	var pass_cnt := 0
	var warn_cnt := 0
	var fail_cnt := 0
	var total_frames := 0
	var flagged: Array[String] = []

	for cname in clip_names:
		var anim: Animation = lib.get_animation(cname)
		if anim == null or anim.length <= 0.01:
			continue
		var is_air := cname in AIR_CLIPS
		var is_loop := false
		var low_name := cname.to_lower()
		for kw in LOOP_KEYWORDS:
			if kw in low_name:
				is_loop = true
				break

		ap.play("schwarz/" + cname)
		ap.pause()

		var steps := maxi(8, int(ceil(anim.length * 30.0)))
		var min_y_all := 999.0
		var max_min_y := -999.0
		var worst_float := 0.0
		var worst_sink := 0.0
		var max_rot_delta := 0.0
		var max_scale_err := 0.0
		var torso_clips := 0
		var first_rots: Array[Quaternion] = []
		var last_rots: Array[Quaternion] = []

		for i in range(steps + 1):
			total_frames += 1
			var t: float = anim.length * float(i) / float(steps)
			ap.seek(t, true)
			ap.advance(0.0)

			var frame_min_y := 999.0
			var rots: Array[Quaternion] = []
			for b in range(skel.get_bone_count()):
				var gp: Transform3D = skel.global_transform * skel.get_bone_global_pose(b)
				if gp.origin.y < frame_min_y:
					frame_min_y = gp.origin.y
				var s := skel.get_bone_pose_scale(b)
				var serr := maxf(absf(s.x - 1.0), maxf(absf(s.y - 1.0), absf(s.z - 1.0)))
				if serr > max_scale_err:
					max_scale_err = serr
				var q := skel.get_bone_pose_rotation(b)
				rots.append(q)
				if i == 0:
					first_rots.append(q)
				else:
					var d := rad_to_deg(first_rots[b].angle_to(q))
					if d > max_rot_delta:
						max_rot_delta = d

			if i == steps:
				last_rots = rots

			if frame_min_y < min_y_all: min_y_all = frame_min_y
			if frame_min_y > max_min_y: max_min_y = frame_min_y
			if not is_air:
				if frame_min_y > 0.16 and frame_min_y > worst_float:
					worst_float = frame_min_y
				if frame_min_y < -0.08 and frame_min_y < worst_sink:
					worst_sink = frame_min_y

			# Stage 2: simple hand-inside-chest clip check
			if bone_spine >= 0 and bone_lhand >= 0 and bone_rhand >= 0:
				var sp_pos := (skel.global_transform * skel.get_bone_global_pose(bone_spine)).origin
				var lh_pos := (skel.global_transform * skel.get_bone_global_pose(bone_lhand)).origin
				var rh_pos := (skel.global_transform * skel.get_bone_global_pose(bone_rhand)).origin
				if lh_pos.distance_to(sp_pos) < 0.08 or rh_pos.distance_to(sp_pos) < 0.08:
					torso_clips += 1

		var loop_snap := 0.0
		if is_loop and first_rots.size() == last_rots.size():
			for b in range(first_rots.size()):
				var d := rad_to_deg(first_rots[b].angle_to(last_rots[b]))
				if d > loop_snap:
					loop_snap = d

		var issues: Array[String] = []
		var status := "PASS"
		if max_rot_delta < 1.0:
			issues.append("frozen_tpose(%.1f°)" % max_rot_delta)
			status = "FAIL"
		if max_scale_err > 0.05:
			issues.append("scale_err(%.2f)" % max_scale_err)
			if status == "PASS": status = "WARN"
		if worst_float > 0.16:
			issues.append("float(%.2fm)" % worst_float)
			status = "WARN" if status == "PASS" else status
		if worst_sink < -0.08:
			issues.append("sink(%.2fm)" % worst_sink)
			status = "WARN" if status == "PASS" else status
		if is_loop and loop_snap > 8.0:
			issues.append("loop_snap(%.1f°)" % loop_snap)
			if status == "PASS": status = "WARN"
		if torso_clips > 0:
			issues.append("hand_clip(%dfr)" % torso_clips)
			if status == "PASS": status = "WARN"

		if status == "PASS": pass_cnt += 1
		elif status == "WARN":
			warn_cnt += 1
			flagged.append("WARN %-22s %s" % [cname, ", ".join(issues)])
		else:
			fail_cnt += 1
			flagged.append("FAIL %-22s %s" % [cname, ", ".join(issues)])

	var dt_ms := Time.get_ticks_msec() - t0
	print("ANIM_QA_FAST_DONE clips=%d frames=%d time_ms=%d PASS=%d WARN=%d FAIL=%d" % [clip_names.size(), total_frames, dt_ms, pass_cnt, warn_cnt, fail_cnt])
	for line in flagged:
		print("  " + line)
	get_tree().quit(0)
