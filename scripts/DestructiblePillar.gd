extends StaticBody3D
class_name DestructiblePillar

## Schwarz Lobby destructible marble column built from 20 individual 5% marble chunks
## (5 height tiers x 4 quadrants = 20 chunks) wrapped around a dark concrete & steel rebar core.
## Shooting or blasting breaks ONLY the specific 5% chunk(s) at the impact point!

var max_hp: float = 280.0
var hp: float = 280.0
var stage: int = 0 # 0 = intact, 1 = chipped, 2 = heavily damaged, 3 = all 20 chunks gone
var main_ref: Node = null

var chunks: Array[Dictionary] = [] # {"mesh": MeshInstance3D, "hp": float, "max_hp": float, "broken": bool, "local_pos": Vector3, "mat": StandardMaterial3D}
var chunks_broken: int = 0
var core_mesh: MeshInstance3D = null
var intact_mesh: MeshInstance3D = null
var intact_active: bool = true
var rebar_group: Node3D = null
var stump_mesh: MeshInstance3D = null
var col_mat: StandardMaterial3D = null
var core_mat: StandardMaterial3D = null
var orig_color: Color = Color.WHITE
var orig_roughness: float = 0.38

var is_prop_mode: bool = false
var prop_broken: bool = false
var col_shape: CollisionShape3D = null

func setup_prop(pos: Vector3, sz: Vector3, p_mat: Material, p_main: Node, p_hp: float = 95.0) -> void:
	position = pos
	main_ref = p_main
	is_prop_mode = true
	prop_broken = false
	max_hp = p_hp
	hp = p_hp
	collision_layer = 1 # World
	collision_mask = 0

	col_shape = CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	col_shape.shape = bs
	add_child(col_shape)

	if p_mat is StandardMaterial3D:
		col_mat = (p_mat as StandardMaterial3D).duplicate()
		orig_color = col_mat.albedo_color
		orig_roughness = col_mat.roughness
	else:
		col_mat = StandardMaterial3D.new()
		orig_color = Color(0.35, 0.35, 0.35)
		orig_roughness = 0.7

	intact_mesh = MeshInstance3D.new()
	var ibm := BoxMesh.new()
	ibm.size = sz
	intact_mesh.mesh = ibm
	intact_mesh.material_override = col_mat
	intact_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(intact_mesh)

func setup(pos: Vector3, sz: Vector3, p_col_mat: StandardMaterial3D, p_main: Node) -> void:
	position = pos
	main_ref = p_main
	collision_layer = 1 # World
	collision_mask = 0

	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	add_child(cs)

	col_mat = p_col_mat.duplicate()
	orig_color = col_mat.albedo_color
	orig_roughness = col_mat.roughness

	# Inner dark concrete core revealed behind each broken 5% marble chunk!
	core_mesh = MeshInstance3D.new()
	var cbm := BoxMesh.new()
	cbm.size = Vector3(sz.x * 0.62, sz.y * 0.98, sz.z * 0.62)
	core_mesh.mesh = cbm
	core_mat = StandardMaterial3D.new()
	core_mat.albedo_texture = load("res://assets/textures/Concrete034/Concrete034_2K-JPG_Color.jpg")
	core_mat.albedo_color = Color(0.28, 0.29, 0.3)
	core_mat.normal_enabled = true
	core_mat.normal_texture = load("res://assets/textures/Concrete034/Concrete034_2K-JPG_NormalGL.jpg")
	core_mat.normal_scale = 0.95
	core_mat.roughness_texture = load("res://assets/textures/Concrete034/Concrete034_2K-JPG_Roughness.jpg")
	core_mat.roughness = 0.88
	core_mesh.material_override = core_mat
	core_mesh.visible = false
	add_child(core_mesh)

	# 4 bent steel rebar rods revealed inside the core
	rebar_group = Node3D.new()
	rebar_group.visible = false
	var rebar_mat := StandardMaterial3D.new()
	rebar_mat.albedo_color = Color(0.28, 0.24, 0.22)
	rebar_mat.metallic = 0.85
	rebar_mat.roughness = 0.45
	for rx in [-0.62, 0.62]:
		for rz in [-0.62, 0.62]:
			var rod := MeshInstance3D.new()
			var rcyl := CylinderMesh.new()
			rcyl.top_radius = 0.055
			rcyl.bottom_radius = 0.055
			rcyl.height = sz.y * 0.96
			rod.mesh = rcyl
			rod.position = Vector3(rx, 0, rz)
			rod.material_override = rebar_mat
			rebar_group.add_child(rod)
	add_child(rebar_group)

	# Jagged low broken stump left behind when all 20 chunks are gone (5-sided irregular cylinder, no box!)
	stump_mesh = MeshInstance3D.new()
	var sbm := CylinderMesh.new()
	sbm.radial_segments = 5
	sbm.top_radius = sz.x * 0.34
	sbm.bottom_radius = sz.x * 0.50
	sbm.height = 1.65
	stump_mesh.mesh = sbm
	stump_mesh.position = Vector3(0, -sz.y * 0.5 + 0.82, 0)
	stump_mesh.material_override = core_mat
	stump_mesh.visible = false
	add_child(stump_mesh)

	# Single intact fast-path mesh (1 draw call instead of 20 until first hit!)
	intact_mesh = MeshInstance3D.new()
	var ibm := BoxMesh.new()
	ibm.size = sz
	intact_mesh.mesh = ibm
	intact_mesh.material_override = col_mat
	intact_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	intact_mesh.visible = true
	intact_active = true
	add_child(intact_mesh)

	# Build 20 distinct marble chunks (5 height tiers x 4 quadrants = 5% each!)
	chunks.clear()
	var tiers := 5
	var ch_w := sz.x * 0.5
	var ch_d := sz.z * 0.5
	var ch_h := sz.y / float(tiers)
	var chunk_box := BoxMesh.new()
	chunk_box.size = Vector3(ch_w - 0.02, ch_h - 0.02, ch_d - 0.02)

	for ty in range(tiers):
		var ly := -sz.y * 0.5 + ch_h * (float(ty) + 0.5)
		for qx in [-0.25, 0.25]:
			for qz in [-0.25, 0.25]:
				var lpos := Vector3(qx * sz.x, ly, qz * sz.z)
				var cmi := MeshInstance3D.new()
				cmi.mesh = chunk_box
				cmi.position = lpos
				var cmat := p_col_mat.duplicate()
				cmi.material_override = cmat
				cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				cmi.visible = false # Revealed seamlessly on first hit!
				add_child(cmi)
				chunks.append({
					"mesh": cmi,
					"mat": cmat,
					"hp": 45.0,
					"max_hp": 45.0,
					"broken": false,
					"local_pos": lpos
				})

func take_wall_damage(amount: float, hit_pos: Vector3, hit_norm: Vector3) -> void:
	if is_prop_mode:
		if prop_broken:
			return
		var p_mult: float = main_ref.destruction_mult if main_ref != null else 1.0
		hp = maxf(0.0, hp - amount * p_mult)
		if main_ref != null:
			main_ref.register_destruction(1.2)
		if hp > 0.0:
			var frac := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
			if col_mat != null:
				col_mat.albedo_color = orig_color.darkened((1.0 - frac) * 0.38)
				col_mat.roughness = lerpf(orig_roughness, 0.92, 1.0 - frac)
			if intact_mesh != null:
				intact_mesh.scale = Vector3(1.0, lerpf(0.86, 1.0, frac), 1.0)
			if main_ref != null:
				main_ref.spawn_physics_debris(hit_pos, hit_norm, 4, true)
		else:
			prop_broken = true
			if intact_mesh != null:
				intact_mesh.visible = false
			if col_shape != null:
				col_shape.set_deferred("disabled", true)
			collision_layer = 0
			if main_ref != null:
				main_ref.spawn_physics_debris(global_position, Vector3.UP, 10, true)
				main_ref.spawn_smoke_puff(global_position, 1.35, Color(0.58, 0.60, 0.58, 0.42))
				main_ref.play_sfx_at("slam", global_position, -4.0, 26.0)
				main_ref.register_destruction(3.5)
		return
	if stage >= 3:
		return
	if intact_active:
		intact_active = false
		if intact_mesh != null:
			intact_mesh.visible = false
		for ch_d in chunks:
			var ch_m: MeshInstance3D = ch_d["mesh"]
			if ch_m != null and not bool(ch_d["broken"]):
				ch_m.visible = true
	var dmg_mult: float = main_ref.destruction_mult if main_ref != null else 1.0
	var eff_amt := amount * dmg_mult
	var local_hit := to_local(hit_pos)

	# Find the closest intact 5% chunk(s) to the exact impact point
	var target_idx := -1
	var best_d := 1e9
	for i in range(chunks.size()):
		var ch: Dictionary = chunks[i]
		if bool(ch["broken"]):
			continue
		var d: float = (ch["local_pos"] as Vector3).distance_to(local_hit)
		if d < best_d:
			best_d = d
			target_idx = i

	if target_idx == -1:
		return

	var target: Dictionary = chunks[target_idx]
	target["hp"] = maxf(0.0, float(target["hp"]) - eff_amt)
	var tmat: StandardMaterial3D = target["mat"]
	var tmesh: MeshInstance3D = target["mesh"]

	# Chipped look before breaking off
	if float(target["hp"]) > 0.0:
		tmat.albedo_color = orig_color.darkened(0.18)
		tmat.roughness = 0.72
		tmesh.scale = Vector3(0.95, 0.96, 0.95)
		if main_ref != null:
			main_ref.spawn_physics_debris(hit_pos, hit_norm, 4, true)
	else:
		# Break off ONLY this 5% chunk!
		target["broken"] = true
		tmesh.visible = false
		chunks_broken += 1
		hp = maxf(0.0, max_hp * (1.0 - float(chunks_broken) / float(chunks.size())))
		core_mesh.visible = true
		if rebar_group != null:
			rebar_group.visible = true
			# Bend exposed steel rebar rods slightly away from the bullet/explosion impact!
			rebar_group.rotation.x = clampf(rebar_group.rotation.x + hit_norm.z * 0.08, -0.28, 0.28)
			rebar_group.rotation.z = clampf(rebar_group.rotation.z - hit_norm.x * 0.08, -0.28, 0.28)
		if main_ref != null:
			main_ref.register_destruction(0.6)
			main_ref.spawn_physics_debris(to_global(target["local_pos"]), hit_norm, 9, true)
			main_ref.spawn_smoke_puff(to_global(target["local_pos"]), 1.25, Color(0.84, 0.82, 0.78, 0.45))

		# Update high-level stage based on percentage of chunks destroyed
		if chunks_broken >= chunks.size():
			stage = 3
			collision_layer = 0
			core_mesh.visible = false
			if rebar_group != null:
				rebar_group.visible = false
			if stump_mesh != null:
				stump_mesh.visible = true
			if main_ref != null:
				main_ref.register_destruction(2.5)
				main_ref.play_sfx("explosion")
				main_ref.show_banner("PILLAR COMPLETELY DESTROYED!", Color(0.98, 0.45, 0.16))
		elif chunks_broken >= 10:
			stage = 2
		elif chunks_broken >= 1:
			stage = 1

func shatter_complete(hit_pos: Vector3, hit_norm: Vector3) -> void:
	## Instantly shatters a destructible prop or marble pillar so Mjölnir can fly straight through it.
	if is_prop_mode:
		if not prop_broken:
			take_wall_damage(maxf(max_hp, 9999.0), hit_pos, hit_norm)
		return
	if stage >= 3:
		return
	if intact_active:
		intact_active = false
		if intact_mesh != null:
			intact_mesh.visible = false
	for ch in chunks:
		if not bool(ch["broken"]):
			ch["broken"] = true
			var ch_m: MeshInstance3D = ch["mesh"]
			if ch_m != null:
				ch_m.visible = false
	chunks_broken = chunks.size()
	hp = 0.0
	stage = 3
	collision_layer = 0
	if col_shape != null:
		col_shape.set_deferred("disabled", true)
	if core_mesh != null:
		core_mesh.visible = false
	if rebar_group != null:
		rebar_group.visible = false
	if stump_mesh != null:
		stump_mesh.visible = true
	if main_ref != null:
		main_ref.register_destruction(4.5)
		main_ref.spawn_physics_debris(hit_pos, hit_norm, 14, true)
		main_ref.spawn_smoke_puff(hit_pos, 1.85, Color(0.84, 0.82, 0.78, 0.48))
		main_ref.play_sfx_at("explosion", hit_pos, -4.0, 30.0)
		main_ref.show_banner("PILLAR SHATTERED!", Color(0.32, 0.92, 1.0))

func reset() -> void:
	hp = max_hp
	stage = 0
	chunks_broken = 0
	collision_layer = 1
	if is_prop_mode:
		prop_broken = false
		if col_shape != null:
			col_shape.set_deferred("disabled", false)
		if intact_mesh != null:
			intact_mesh.visible = true
			intact_mesh.scale = Vector3.ONE
		if col_mat != null:
			col_mat.albedo_color = orig_color
			col_mat.roughness = orig_roughness
		return
	intact_active = true
	if intact_mesh != null:
		intact_mesh.visible = true
	for ch in chunks:
		ch["hp"] = ch["max_hp"]
		ch["broken"] = false
		var cmi: MeshInstance3D = ch["mesh"]
		var cmat: StandardMaterial3D = ch["mat"]
		cmi.visible = false
		cmi.scale = Vector3.ONE
		cmat.albedo_color = orig_color
		cmat.roughness = orig_roughness
	if core_mesh != null:
		core_mesh.visible = false
	if rebar_group != null:
		rebar_group.visible = false
		rebar_group.rotation = Vector3.ZERO
	if stump_mesh != null:
		stump_mesh.visible = false
