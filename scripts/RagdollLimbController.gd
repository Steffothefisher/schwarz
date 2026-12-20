extends Node
class_name RagdollLimbController

## Articulated per-limb physics driver for Soldier.glb ragdolls.
## Gives every arm, forearm, leg, shin, spine & head independent damped rotational
## inertia reacting to bullet direction, impact height, body whip & floor landing!

var rb: RigidBody3D = null
var skel: Skeleton3D = null
var prev_vel: Vector3 = Vector3.ZERO
var limb_states: Array[Dictionary] = []
var settled_time: float = 0.0

func setup(p_rb: RigidBody3D, p_skel: Skeleton3D, hit_dir: Vector3, local_hit: Vector3, is_headshot: bool) -> void:
	rb = p_rb
	skel = p_skel
	if rb != null:
		prev_vel = rb.linear_velocity

	var tracked := [
		["mixamorig_Spine", 0.55, 4.0],
		["mixamorig_Spine2", 0.6, 4.5],
		["mixamorig_Neck", 0.85, 5.0],
		["mixamorig_Head", 1.3 if is_headshot else 0.75, 4.2],
		["mixamorig_LeftArm", 1.4, 3.0],
		["mixamorig_LeftForeArm", 1.55, 2.8],
		["mixamorig_RightArm", 1.4, 3.0],
		["mixamorig_RightForeArm", 1.55, 2.8],
		["mixamorig_LeftUpLeg", 1.15, 3.4],
		["mixamorig_LeftLeg", 1.35, 3.0],
		["mixamorig_RightUpLeg", 1.15, 3.4],
		["mixamorig_RightLeg", 1.35, 3.0],
	]

	var dir_n := hit_dir.normalized() if hit_dir.length_squared() > 0.01 else Vector3(0, 0, -1)
	for entry in tracked:
		var bname: String = entry[0]
		var idx := skel.find_bone(bname)
		if idx < 0:
			continue
		var gain: float = entry[1]
		var damp: float = entry[2]

		# Side-bias so a hit on the left arm whips the left arm harder, headshots snap head/neck back!
		var side_bias := 1.0
		if bname.find("Left") >= 0 and local_hit.x < 0.0:
			side_bias = 1.65
		elif bname.find("Right") >= 0 and local_hit.x > 0.0:
			side_bias = 1.65
		elif (bname.find("Head") >= 0 or bname.find("Neck") >= 0) and is_headshot:
			side_bias = 2.0

		var init_ang := Vector3(
			(dir_n.z * 5.2 + randf_range(-4.5, 4.5)) * gain * side_bias,
			randf_range(-4.2, 4.2) * gain * side_bias,
			(-dir_n.x * 5.2 + randf_range(-5.5, 5.5)) * gain * side_bias
		)

		limb_states.append({
			"idx": idx,
			"base_rot": skel.get_bone_pose_rotation(idx),
			"offset_euler": Vector3.ZERO,
			"ang_vel": init_ang,
			"gain": gain,
			"damp": damp,
			"limit": 1.35 if bname.find("Arm") >= 0 or bname.find("Leg") >= 0 else 0.72
		})

func _physics_process(delta: float) -> void:
	if rb == null or not is_instance_valid(rb) or skel == null or not is_instance_valid(skel):
		return

	# Inertia whip when ragdoll accelerates/bounces off marble floor or pillars!
	var cur_vel := rb.linear_velocity
	var accel := (cur_vel - prev_vel) / maxf(0.004, delta)
	prev_vel = cur_vel
	var whip := Vector3(clampf(accel.z * 0.04, -14.0, 14.0), clampf(accel.y * 0.03, -10.0, 10.0), clampf(-accel.x * 0.04, -14.0, 14.0))

	if cur_vel.length() < 0.25 and rb.angular_velocity.length() < 0.25:
		settled_time += delta
	else:
		settled_time = 0.0

	for st in limb_states:
		var ang_vel: Vector3 = st["ang_vel"]
		var offset: Vector3 = st["offset_euler"]
		var gain: float = st["gain"]
		var damp: float = st["damp"]
		var lim: float = st["limit"]

		# Subtle gravity droop + body whip while airborne/bouncing, then limp settle
		if settled_time < 0.8:
			ang_vel += whip * gain * delta
		ang_vel *= exp(-damp * delta)
		offset += ang_vel * delta

		# Soft joint angle limits so arms/legs bend naturally without twisting inside-out
		offset.x = clampf(offset.x, -lim, lim)
		offset.y = clampf(offset.y, -lim * 0.65, lim * 0.65)
		offset.z = clampf(offset.z, -lim, lim)

		st["ang_vel"] = ang_vel
		st["offset_euler"] = offset

		var delta_q := Quaternion.from_euler(offset)
		var base_q: Quaternion = st["base_rot"]
		skel.set_bone_pose_rotation(int(st["idx"]), base_q * delta_q)
