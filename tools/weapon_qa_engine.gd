extends SceneTree

## Compact, token-efficient Weapon & Limb QA Engine for Schwarz (Godot 4.8).
## Usage:
##   godot --headless --path . -s res://tools/weapon_qa_engine.gd
## Separate setups:
##   - MELEE (1.8 m close range): dualswords, melee_fists, riot_shield, force_push
##   - RANGED (7.0 m target range): all ranged/thrown/explosive weapons
## Tests ALL limbs: head, chest, left_arm, right_arm, left_leg, foot.

const MELEE_WEAPONS := ["dualswords", "melee_fists", "riot_shield", "force_push"]
const LIMB_TARGETS := {
	"head": Vector3(0.0, 1.72, 0.0),
	"chest": Vector3(0.0, 1.28, 0.0),
	"left_arm": Vector3(-0.34, 1.32, 0.0),
	"right_arm": Vector3(0.34, 1.32, 0.0),
	"left_leg": Vector3(-0.14, 0.65, 0.0),
	"foot": Vector3(-0.14, 0.18, 0.0),
}

const WEAPON_SPECS := {
	"pistols": [22.0, "bullet"],
	"mg": [20.0, "bullet"],
	"heavy_mg": [38.0, "bullet"],
	"shotgun": [144.0, "bullet"],
	"sniper": [79.0, "bullet"],
	"revolver": [64.0, "bullet"],
	"silenced_pistol": [34.0, "bullet"],
	"dual_uzi": [18.0, "bullet"],
	"nailgun": [55.0, "nail"],
	"railgun": [160.0, "bullet"],
	"saw": [76.0, "bullet"],
	"emp": [45.0, "bullet"],
	"rocket": [180.0, "explosion"],
	"sticky": [210.0, "explosion"],
	"landshark": [160.0, "explosion"],
	"landshark_sticky": [210.0, "explosion"],
	"bow": [74.0, "arrow"],
	"explosive_crossbow": [230.0, "explosion"],
	"firecrossbow": [95.0, "fire"],
	"balloon_crossbow": [12.0, "bullet"],
	"flamethrower": [24.0, "fire"],
	"knife": [65.0, "knife"],
	"boomerang": [55.0, "bullet"],
	"shuriken": [48.0, "nail"],
	"molotov": [40.0, "fire"],
	"dualswords": [68.0, "bullet"],
	"melee_fists": [42.0, "bullet"],
	"riot_shield": [52.0, "bullet"],
	"force_push": [35.0, "bullet"],
	"gravity": [45.0, "bullet"],
	"harpoon": [58.0, "bullet"],
	"dog": [90.0, "bullet"],
}

func _cleanup(m: Node) -> void:
	for e in m.enemies:
		if is_instance_valid(e):
			e.queue_free()
	m.enemies.clear()
	for rg in m.ragdolls:
		if is_instance_valid(rg):
			rg.queue_free()
	m.ragdolls.clear()

func _spawn_dummy(m: Node, EnemyScript: GDScript, pos: Vector3, skin_path: String) -> Node3D:
	var d: Node3D = EnemyScript.new()
	d.custom_model_path = skin_path
	m.add_child(d)
	d.setup("trooper", 1, m, m.player)
	d.set_physics_process(false)
	d.global_position = pos
	d.rotation.y = PI * 0.5
	m.enemies.append(d)
	return d

func _init() -> void:
	var main_scn: PackedScene = load("res://scenes/Main.tscn")
	var m := main_scn.instantiate()
	root.add_child(m)
	await process_frame
	await process_frame
	m.current_level = "monster_test"
	m.start_game()
	m._load_level_geometry("monster_test")
	_cleanup(m)

	var EnemyScript: GDScript = load("res://scripts/Enemy.gd")
	var pass_count := 0
	var fail_count := 0
	var fails: Array[String] = []
	var summary := {"weapons": {}, "limbs": {}}

	# 1. FULL MATRIX: 32 Weapons x 6 Limbs x 2 Skins (Killer + Monster) = 384 checks!
	# Uses MELEE (1.8 m) setup for melee weapons and RANGED (7.0 m) for everything else.
	var skins := [
		["killer", "res://assets/models/killers/Character_Killer.fbx"],
		["monster", "res://assets/models/killers/Character_Monster.fbx"],
	]
	for skin_info in skins:
		var skey: String = skin_info[0]
		var spath: String = skin_info[1]
		for wname in WEAPON_SPECS.keys():
			var is_melee: bool = (wname in MELEE_WEAPONS)
			var dist_m: float = 1.8 if is_melee else 7.0
			var spec: Array = WEAPON_SPECS[wname]
			var dmg: float = float(spec[0])
			var kind: String = str(spec[1])
			for lname in LIMB_TARGETS.keys():
				var d := _spawn_dummy(m, EnemyScript, Vector3(dist_m, 0.0, 0.0), spath)
				var is_hs: bool = (lname == "head")
				var hit_p: Vector3 = d.global_position + (LIMB_TARGETS[lname] as Vector3)
				var hp0: float = d.hp
				var rag0: int = m.ragdolls.size()
				d.last_hit_kind = kind
				d.take_damage(dmg * (2.5 if is_hs else 1.0), is_hs, hit_p, Vector3.RIGHT)
				var hit_ok: bool = (d.hp < hp0) or d.dying
				var rag_ok: bool = (not d.dying) or (m.ragdolls.size() > rag0) or (d.ragdoll_rb != null)
				var head_ok: bool = (not (is_hs and d.dying)) or d.severed_limbs.has("head") or kind == "fire"
				var ok: bool = hit_ok and rag_ok and head_ok
				if ok:
					pass_count += 1
				else:
					fail_count += 1
					fails.append("%s/%s/%s (%s %.1fm): hit=%s rag=%s head=%s hp=%.1f->%.1f" % [skey, wname, lname, "MELEE" if is_melee else "RANGED", dist_m, hit_ok, rag_ok, head_ok, hp0, d.hp])
				var key := "%s_%s_%s" % [skey, wname, lname]
				summary["weapons"][key] = {"ok": ok, "dead": d.dying, "sev": d.severed_limbs.keys()}
				_cleanup(m)

	# 3. GRAVITY GUN PHYSICS CHECK (prop launch + articulated SoldierRagdollRig push!)
	var prop := RigidBody3D.new()
	prop.mass = 2.0
	m.add_child(prop)
	prop.global_position = Vector3(4.0, 1.0, 0.0)
	m.rigid_debris.append(prop)
	var gd_dummy := _spawn_dummy(m, EnemyScript, Vector3(4.5, 0.0, 1.5), "res://assets/models/killers/Character_Killer.fbx")
	gd_dummy.take_damage(999.0, false, gd_dummy.global_position + Vector3(0.0, 1.28, 0.0), Vector3.RIGHT)
	m.fire_gravity_gun(Vector3(0.0, 1.2, 0.0), Vector3.RIGHT)
	await physics_frame
	await physics_frame
	var prop_spd: float = prop.linear_velocity.length() if is_instance_valid(prop) else 0.0
	var rag_spd: float = gd_dummy.ragdoll_rb.linear_velocity.length() if (is_instance_valid(gd_dummy) and gd_dummy.ragdoll_rb != null and is_instance_valid(gd_dummy.ragdoll_rb)) else 0.0
	var grav_ok: bool = (prop_spd > 10.0 and rag_spd > 1.5)
	if grav_ok:
		pass_count += 1
	else:
		fail_count += 1
		fails.append("GRAVITY_GUN: prop_spd=%.1f rag_spd=%.1f" % [prop_spd, rag_spd])
	summary["gravity_gun"] = {"ok": grav_ok, "prop_spd": round(prop_spd * 10.0) / 10.0, "rag_spd": round(rag_spd * 10.0) / 10.0}
	m.rigid_debris.erase(prop)
	if is_instance_valid(prop):
		prop.queue_free()
	_cleanup(m)

	# Save compact JSON report & print ONLY totals + failures!
	DirAccess.make_dir_recursive_absolute("E:/spiele/BlacklightNoir/screens")
	var jf := FileAccess.open("res://screens/weapon_qa_report.json", FileAccess.WRITE)
	if jf != null:
		jf.store_string(JSON.stringify(summary))
		jf.close()
	print("QA_ENGINE: %d/%d PASS | %d FAIL | report=screens/weapon_qa_report.json" % [pass_count, pass_count + fail_count, fail_count])
	for f in fails:
		print("  FAIL: ", f)
	quit(0 if fail_count == 0 else 1)
