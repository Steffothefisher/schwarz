extends Node3D

# Clips to bake floor-grounding position tracks for: clip_name -> floor padding (meters)
const GROUND_CLIPS := {
	"death": 0.10,
	"hit_knockback": 0.10,
	"slide_start": 0.06,
	"slide_loop": 0.06,
	"slide_exit": 0.06,
	"roll": 0.05,
	"crouch_idle": 0.02,
	"crouch_walk": 0.02,
	"sprint": 0.02,
	# Remaining 19 grounded clips flagged by anim_qa_fast.gd
	"climb_up": 0.02,
	"fixing_kneeling": 0.02,
	"gunfu_kick": 0.02,
	"heavy_chop": 0.02,
	"jog": 0.02,
	"jump_land": 0.02,
	"ninja_land": 0.02,
	"push_loop": 0.02,
	"shield_dash": 0.02,
	"sword_attack": 0.02,
	"sword_combo": 0.02,
	"sword_dash": 0.02,
	"sword_idle": 0.02,
	"sword_parry": 0.02,
	"sword_slash_c": 0.02,
	"sword_slash_l": 0.02,
	"sword_slash_r": 0.02,
	"zombie_scratch": 0.02,
	"zombie_walk": 0.02,
}

func _ready() -> void:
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

	var hips_idx := skel.find_bone("mixamorig_Hips")
	var rest_pos := skel.get_bone_rest(hips_idx).origin
	var track_path := NodePath("Character/Skeleton3D:mixamorig_Hips")
	# World vertical (0, 1, 0) expressed in skeleton local space (accounts for cm scale + Z-up!)
	var world_to_skel := skel.global_transform.basis.inverse()
	var local_up_per_meter: Vector3 = world_to_skel * Vector3.UP

	ap.add_animation_library(&"schwarz", lib)

	for cname_v in GROUND_CLIPS.keys():
		var cname: String = str(cname_v)
		if not lib.has_animation(cname):
			print("SKIP missing: ", cname)
			continue
		var anim: Animation = lib.get_animation(cname)
		var pad: float = GROUND_CLIPS[cname]

		# Remove any old position track on Hips so we start clean
		for ti in range(anim.get_track_count() - 1, -1, -1):
			if anim.track_get_type(ti) == Animation.TYPE_POSITION_3D and anim.track_get_path(ti) == track_path:
				anim.remove_track(ti)

		var samples := maxi(16, int(ceil(anim.length * 24.0)))
		var full_name: String = "schwarz/" + str(cname)
		ap.play(full_name)
		ap.pause()

		var times: Array[float] = []
		var shifts: Array[float] = []
		for i in range(samples + 1):
			var t: float = anim.length * float(i) / float(samples)
			ap.seek(t, true)
			ap.advance(0.0)
			var min_y := 999.0
			for b in range(skel.get_bone_count()):
				var p := (skel.global_transform * skel.get_bone_global_pose(b)).origin.y
				if p < min_y:
					min_y = p
			times.append(t)
			# Shift down so min_y sits right at `pad` (never push up if already touching/below)
			shifts.append(maxf(0.0, min_y - pad))

		var ti := anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(ti, track_path)
		anim.track_set_interpolation_type(ti, Animation.INTERPOLATION_LINEAR)
		for i in range(times.size()):
			var new_pos: Vector3 = rest_pos - local_up_per_meter * shifts[i]
			anim.position_track_insert_key(ti, times[i], new_pos)

		print("BAKED %s: %d keys, shift range %.2f..%.2f m" % [cname, times.size(), shifts.min(), shifts.max()])

	var err := ResourceSaver.save(lib, "res://assets/animations/schwarz_anim_lib.tres")
	print("SAVE_ERR=%d" % err)

	# Verify post-bake min_y at 8 evenly spaced frames!
	for cname_v in GROUND_CLIPS.keys():
		var cname: String = str(cname_v)
		if not lib.has_animation(cname): continue
		var anim: Animation = lib.get_animation(cname)
		ap.play("schwarz/" + cname)
		ap.pause()
		var vals := PackedStringArray()
		for i in range(8):
			var t := anim.length * float(i) / 7.0
			ap.seek(t, true)
			ap.advance(0.0)
			var min_y := 999.0
			for b in range(skel.get_bone_count()):
				var p := (skel.global_transform * skel.get_bone_global_pose(b)).origin.y
				if p < min_y: min_y = p
			vals.append("F%d:%.2f" % [i, min_y])
		print("VERIFY %s => %s" % [cname, " ".join(vals)])

	get_tree().quit(0)

