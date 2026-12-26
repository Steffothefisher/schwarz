extends Node3D
class_name SoldierRagdollRig

## 1:1 World-Scale Jolt-Native Articulated Ragdoll for Soldier.glb!
## Mixamo Soldier.glb has Character.scale = (0.01, 0.01, 0.01), which causes
## PhysicalBone3D constraints inside Skeleton3D to explode in Jolt Physics.
## This rig spawns 12 unscaled 1:1 meter-scale RigidBody3D capsules connected
## by real ConeTwistJoint3D / HingeJoint3D joints and drives Skeleton3D poses cleanly!

# [bone_name, parent_bone, end_bone, radius_m, mass_kg, joint_type, swing_deg, twist_deg, hinge_low_deg, hinge_high_deg]
const BONE_SPECS := [
	["mixamorig_Hips",          "",                     "mixamorig_Spine",       0.13, 16.0, "none",   0.0,  0.0,   0.0,   0.0],
	["mixamorig_Spine",         "mixamorig_Hips",       "mixamorig_Spine2",      0.12, 12.0, "cone",  22.0, 14.0,   0.0,   0.0],
	["mixamorig_Spine2",        "mixamorig_Spine",      "mixamorig_Neck",        0.13, 14.0, "cone",  22.0, 16.0,   0.0,   0.0],
	["mixamorig_Head",          "mixamorig_Spine2",     "",                      0.10,  5.0, "cone",  28.0, 22.0,   0.0,   0.0],
	["mixamorig_LeftArm",       "mixamorig_Spine2",     "mixamorig_LeftForeArm", 0.06,  3.2, "cone",  68.0, 28.0,   0.0,   0.0],
	["mixamorig_LeftForeArm",   "mixamorig_LeftArm",    "mixamorig_LeftHand",    0.05,  2.2, "hinge",  0.0,  0.0, -15.0, 120.0],
	["mixamorig_RightArm",      "mixamorig_Spine2",     "mixamorig_RightForeArm",0.06,  3.2, "cone",  68.0, 28.0,   0.0,   0.0],
	["mixamorig_RightForeArm",  "mixamorig_RightArm",   "mixamorig_RightHand",   0.05,  2.2, "hinge",  0.0,  0.0, -15.0, 120.0],
	["mixamorig_LeftUpLeg",     "mixamorig_Hips",       "mixamorig_LeftLeg",     0.08,  8.5, "cone",  55.0, 22.0,   0.0,   0.0],
	["mixamorig_LeftLeg",       "mixamorig_LeftUpLeg",  "mixamorig_LeftFoot",    0.06,  5.2, "hinge",  0.0,  0.0, -115.0, 15.0],
	["mixamorig_RightUpLeg",    "mixamorig_Hips",       "mixamorig_RightLeg",    0.08,  8.5, "cone",  55.0, 22.0,   0.0,   0.0],
	["mixamorig_RightLeg",      "mixamorig_RightUpLeg", "mixamorig_RightFoot",   0.06,  5.2, "hinge",  0.0,  0.0, -115.0, 15.0],
]

var skel: Skeleton3D = null
var bodies: Dictionary = {} # bone_name -> RigidBody3D
var joints: Array[Joint3D] = []
var body_data: Array[Dictionary] = []
var simulating: bool = false
var hidden_bones: Dictionary = {} # bidx -> true (keeps severed head/limbs at 0.001 scale during ragdoll!)
var _pmat: PhysicsMaterial = null
var _world_root: Node = null

func setup(p_skel: Skeleton3D, world_root: Node, collision_layer: int = 2, collision_mask: int = 1) -> void:
	skel = p_skel
	_world_root = world_root
	if _pmat == null:
		_pmat = PhysicsMaterial.new()
		_pmat.friction = 0.88
		_pmat.bounce = 0.03
	if skel == null:
		return
	for spec in BONE_SPECS:
		var bname: String = spec[0]
		var pname: String = spec[1]
		var end_name: String = spec[2]
		var radius: float = float(spec[3])
		var mass: float = float(spec[4])
		var jtype: String = spec[5]

		var bidx := skel.find_bone(bname)
		if bidx < 0:
			continue
		var bone_w := _bone_world_transform(bidx)
		var start_w := bone_w.origin
		var end_w := start_w + Vector3.UP * 0.18
		if end_name != "":
			var eidx := skel.find_bone(end_name)
			if eidx >= 0:
				end_w = _bone_world_transform(eidx).origin
		else:
			end_w = start_w + Vector3.UP * 0.16

		var seg_vec := end_w - start_w
		var seg_len := maxf(radius * 2.1, seg_vec.length())
		var seg_dir := seg_vec.normalized() if seg_vec.length_squared() > 0.0001 else Vector3.UP
		var mid_w := (start_w + end_w) * 0.5

		var rb := RigidBody3D.new()
		rb.name = "RB_" + bname.replace("mixamorig_", "")
		rb.mass = mass
		rb.physics_material_override = _pmat
		rb.linear_damp = 0.15
		rb.angular_damp = 0.45
		rb.collision_layer = collision_layer
		rb.collision_mask = collision_mask # Collide with floor/walls only (no explosive bone self-collision!)
		rb.freeze = true
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.set_meta("bone_name", bname)
		var cap_basis := _basis_from_y(seg_dir)
		rb.global_transform = Transform3D(cap_basis, mid_w)

		var cs := CollisionShape3D.new()
		var cap := CapsuleShape3D.new()
		cap.radius = radius
		cap.height = seg_len
		cs.shape = cap
		rb.add_child(cs)
		add_child(rb)

		bodies[bname] = rb
		body_data.append({
			"bone_name": bname,
			"parent_name": pname,
			"end_name": end_name,
			"radius": radius,
			"bidx": bidx,
			"rb": rb,
			"jtype": jtype,
			"swing_deg": float(spec[6]),
			"twist_deg": float(spec[7]),
			"hinge_low_deg": float(spec[8]),
			"hinge_high_deg": float(spec[9]),
			"pivot_w": start_w,
			"init_rb_basis": cap_basis,
			"init_bone_basis": bone_w.basis.orthonormalized(),
			"init_rb_pos": mid_w,
			"init_bone_pos": start_w,
		})

func snap_to_live_pose() -> void:
	if skel == null or not is_instance_valid(skel):
		return
	for d in body_data:
		var rb: RigidBody3D = d["rb"]
		if not is_instance_valid(rb):
			continue
		var bidx: int = int(d["bidx"])
		var end_name: String = str(d["end_name"])
		var bone_w := _bone_world_transform(bidx)
		var start_w := bone_w.origin
		var end_w := start_w + bone_w.basis.y.normalized() * 0.18
		if end_name != "":
			var eidx := skel.find_bone(end_name)
			if eidx >= 0:
				end_w = _bone_world_transform(eidx).origin
		else:
			end_w = start_w + Vector3.UP * 0.16
		var seg_vec := end_w - start_w
		var seg_dir := seg_vec.normalized() if seg_vec.length_squared() > 0.0001 else Vector3.UP
		var mid_w := (start_w + end_w) * 0.5
		rb.global_transform = Transform3D(_basis_from_y(seg_dir), mid_w)

func start_simulation() -> void:
	if simulating or skel == null:
		return
	simulating = true
	for j in joints:
		if is_instance_valid(j):
			j.queue_free()
	joints.clear()

	# Re-snap EVERY 1:1 capsule cleanly onto the LIVE animated bone segment (zero T-pose mismatch!)
	for d in body_data:
		var rb: RigidBody3D = d["rb"]
		var bidx: int = int(d["bidx"])
		var end_name: String = str(d["end_name"])
		var bone_w := _bone_world_transform(bidx)
		var start_w := bone_w.origin
		var end_w := start_w + bone_w.basis.y.normalized() * 0.18
		if end_name != "":
			var eidx := skel.find_bone(end_name)
			if eidx >= 0:
				end_w = _bone_world_transform(eidx).origin
		else:
			end_w = start_w + Vector3.UP * 0.16

		var seg_vec := end_w - start_w
		var seg_dir := seg_vec.normalized() if seg_vec.length_squared() > 0.0001 else Vector3.UP
		var mid_w := (start_w + end_w) * 0.5
		var cap_basis := _basis_from_y(seg_dir)
		rb.global_transform = Transform3D(cap_basis, mid_w)

		d["init_bone_basis"] = bone_w.basis.orthonormalized()
		d["init_bone_pos"] = bone_w.origin
		d["pivot_w"] = start_w
		d["init_rb_basis"] = cap_basis
		d["init_rb_pos"] = mid_w
		d["rb_to_bone_basis"] = cap_basis.inverse() * bone_w.basis.orthonormalized()
		d["rb_to_bone_offset"] = cap_basis.inverse() * (start_w - mid_w)
		rb.freeze = false
		rb.sleeping = false

	# Create real 1:1 world-scale Jolt joints at exact bone pivots!
	for d in body_data:
		var jtype: String = str(d["jtype"])
		var pname: String = str(d["parent_name"])
		if jtype == "none" or pname == "" or not bodies.has(pname):
			continue
		var rb_a: RigidBody3D = bodies[pname]
		var rb_b: RigidBody3D = d["rb"]
		var pivot: Vector3 = d["pivot_w"]
		var j: Joint3D = null
		if jtype == "cone":
			var cj := ConeTwistJoint3D.new()
			cj.swing_span = deg_to_rad(float(d["swing_deg"]))
			cj.twist_span = deg_to_rad(float(d["twist_deg"]))
			j = cj
		elif jtype == "hinge":
			var hj := HingeJoint3D.new()
			hj.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
			hj.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(float(d["hinge_low_deg"])))
			hj.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(float(d["hinge_high_deg"])))
			j = hj
		if j != null:
			add_child(j)
			if jtype == "hinge":
				# HingeJoint3D rotates around local +Z -> rotate 90° around Y so pin aligns left-right (character X)!
				j.global_transform = Transform3D(Basis(Vector3.UP, PI * 0.5), pivot)
			else:
				# ConeTwistJoint3D cone/twist axis is local +X -> align local +X along the child bone segment!
				var seg_dir_j: Vector3 = (d["init_rb_pos"] - pivot).normalized()
				if seg_dir_j.length_squared() < 0.001:
					seg_dir_j = Vector3.UP
				j.global_transform = Transform3D(_basis_from_x(seg_dir_j), pivot)
			j.node_a = j.get_path_to(rb_a)
			j.node_b = j.get_path_to(rb_b)
			j.exclude_nodes_from_collision = true
			joints.append(j)

func apply_bone_impulse(bone_name: String, impulse: Vector3, world_offset: Vector3 = Vector3.ZERO) -> void:
	if not bodies.has(bone_name):
		return
	var rb: RigidBody3D = bodies[bone_name]
	rb.sleeping = false
	if world_offset == Vector3.ZERO:
		rb.apply_central_impulse(impulse)
	else:
		rb.apply_impulse(impulse, world_offset)

func _physics_process(_delta: float) -> void:
	if skel == null or not is_instance_valid(skel):
		return
	if not simulating:
		# Keep hit capsules locked onto the live animated arms/legs/torso so raycasts always hit what you click!
		snap_to_live_pose()
		return
	var skel_inv := skel.global_transform.affine_inverse()
	var skel_basis_inv := skel.global_transform.basis.orthonormalized().inverse()
	var hips_idx := -1
	for d in body_data:
		var rb: RigidBody3D = d["rb"]
		if not is_instance_valid(rb):
			continue
		var bidx: int = int(d["bidx"])
		var rb_basis := rb.global_transform.basis.orthonormalized()
		var target_bone_basis: Basis = (rb_basis * (d["rb_to_bone_basis"] as Basis)).orthonormalized()
		var target_bone_pos: Vector3 = rb.global_position + rb_basis * (d["rb_to_bone_offset"] as Vector3)

		var target_local_pos: Vector3 = skel_inv * target_bone_pos
		var target_local_basis: Basis = (skel_basis_inv * target_bone_basis).orthonormalized()

		var p_idx := skel.get_bone_parent(bidx)
		if hidden_bones.has(bidx):
			target_local_basis = target_local_basis.scaled(Vector3.ONE * 0.001)
		if p_idx < 0:
			hips_idx = bidx
			skel.set_bone_pose_position(bidx, target_local_pos)
			skel.set_bone_pose_rotation(bidx, target_local_basis.get_rotation_quaternion())
			if hidden_bones.has(bidx):
				skel.set_bone_pose_scale(bidx, Vector3.ONE * 0.001)
		else:
			skel.set_bone_global_pose(bidx, Transform3D(target_local_basis, target_local_pos))
			if hidden_bones.has(bidx):
				skel.set_bone_pose_scale(bidx, Vector3.ONE * 0.001)

func _bone_world_transform(bidx: int) -> Transform3D:
	return skel.global_transform * skel.get_bone_global_pose(bidx)

static func _basis_from_y(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var ref := Vector3.FORWARD if absf(y.dot(Vector3.FORWARD)) < 0.92 else Vector3.RIGHT
	var x := ref.cross(y).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

static func _basis_from_x(dir: Vector3) -> Basis:
	var x := dir.normalized()
	var ref := Vector3.FORWARD if absf(x.dot(Vector3.FORWARD)) < 0.92 else Vector3.UP
	var y := ref.cross(x).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)
