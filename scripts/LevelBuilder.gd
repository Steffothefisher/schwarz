extends RefCounted
class_name LevelBuilder

## Modular builder for 5 multi-level (3-floor) themed maps with obstacles, destructible pillars,
## and glowing magnetic Hook/Zipline anchors so players can zip between floors 1–3 instantly.
## Maps: "cave" (Höhle), "forest" (Wald), "city" (Stadt), "cellar" (Riesenkeller), "subway" (U-Bahn)

static func build_map(main: Node, lvl: String) -> bool:
	match lvl:
		"cave":
			_build_cave(main)
			return true
		"forest":
			_build_forest(main)
			return true
		"alpine":
			_build_alpine(main)
			return true
		"city":
			_build_city(main)
			return true
		"cellar":
			_build_cellar(main)
			return true
		"subway":
			_build_subway(main)
			return true
		"spiral":
			_build_spiral(main)
			return true
		"disco":
			_build_disco(main)
			return true
		"warehouse_rave":
			_build_warehouse_rave(main)
			return true
		"dust2":
			_build_dust2(main)
			return true
		"ai_arena":
			_build_ai_arena(main)
			return true
	return false

# =============================================================================
# ALPINE VALLEY ("alpine") — Bright Daylight Valley (SimpleGrassTextured +
# CosmoTreeGen v1.1.1 + Stylized Nature MegaKit + Craggy Peak & Waterfall)
# =============================================================================
static func _build_alpine(main: Node) -> void:
	var parent: Node = main.level_root if ("level_root" in main and main.level_root != null) else main
	var alpine_script: GDScript = load("res://scripts/AlpineShowcase.gd") as GDScript
	if alpine_script == null:
		return
	var valley := alpine_script.new() as Node3D
	valley.name = "AlpineValleyMap"
	valley.set("embedded_mode", true)
	parent.add_child(valley)

	# Copy bright daytime alpine sky, clouds, fog & exposure onto Main's WorldEnvironment
	var a_env: Environment = valley.get("alpine_env") as Environment
	if a_env != null and "world_env" in main and main.world_env != null:
		var we_node: WorldEnvironment = null
		for c in main.get_children():
			if c is WorldEnvironment:
				we_node = c as WorldEnvironment
				break
		if we_node != null:
			we_node.environment = a_env
		main.world_env = a_env

	# Invisible perimeter walls keeping player & enemies safely inside the playable valley
	var wall_holder := Node3D.new()
	wall_holder.name = "AlpineBounds"
	parent.add_child(wall_holder)
	for spec in [
		[Vector3(-25.0, 10.0, 0.0), Vector3(1.0, 26.0, 72.0)],
		[Vector3(25.0, 10.0, 0.0), Vector3(1.0, 26.0, 72.0)],
		[Vector3(0.0, 10.0, -34.0), Vector3(52.0, 26.0, 1.0)],
		[Vector3(0.0, 10.0, 34.0), Vector3(52.0, 26.0, 1.0)],
	]:
		var sb := StaticBody3D.new()
		sb.position = spec[0]
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = spec[1]
		cs.shape = bs
		sb.add_child(cs)
		wall_holder.add_child(sb)

	# Place player safely on the sunny alpine meadow overlooking the river & peak
	if "player" in main and main.player != null and is_instance_valid(main.player):
		var px := -2.0
		var pz := 22.0
		var py := float(valley.call("_height_at", px, pz)) + 0.15
		main.player.global_position = Vector3(px, py, pz)

static func _make_mat(col: Color, rough: float = 0.78, metal: float = 0.05, tex_src: StandardMaterial3D = null, uv_s: float = 0.25) -> StandardMaterial3D:
	var m: StandardMaterial3D = tex_src.duplicate() if tex_src != null else StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	m.clearcoat_enabled = false
	if tex_src != null:
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(uv_s, uv_s, uv_s)
	return m

static func _add_mesh(main: Node, mesh: Mesh, pos: Vector3, rot_deg: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	main.level_root.add_child(mi)
	return mi

static func _add_cyl_col(main: Node, pos: Vector3, r: float, h: float, mat: Material) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = r * 0.92
	cyl.bottom_radius = r
	cyl.height = h
	cyl.radial_segments = 12
	_add_mesh(main, cyl, pos, Vector3.ZERO, mat)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var cs_box := BoxShape3D.new()
	cs_box.size = Vector3(r * 1.85, h, r * 1.85) # Supports non-uniform level_root scale cleanly in Jolt!
	cs.shape = cs_box
	sb.add_child(cs)
	main.level_root.add_child(sb)

static func _add_pillar(main: Node, pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var dp := DestructiblePillar.new()
	main.level_root.add_child(dp)
	dp.setup(pos, sz, mat, main)
	main.pillars.append(dp)

static func _add_cover(main: Node, pos: Vector3, sz: Vector3, body_mat: Material, _cap_mat: Material) -> void:
	main._add_destructible_box(pos, sz, body_mat, 120.0)

static func _add_hook_anchor(main: Node, pos: Vector3, glow_col: Color = Color(0.28, 0.98, 0.72)) -> void:
	# Register world position for magnetic hook snapping (Ctrl/Strg)
	main.hook_anchors.append(pos)
	var torus := TorusMesh.new()
	torus.inner_radius = 0.52
	torus.outer_radius = 0.72
	torus.rings = 16
	torus.ring_segments = 10
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = glow_col
	mat.emission_enabled = true
	mat.emission = glow_col
	mat.emission_energy_multiplier = 2.6
	_add_mesh(main, torus, pos, Vector3(90, 0, 0), mat)

	var orb := SphereMesh.new()
	orb.radius = 0.2
	_add_mesh(main, orb, pos, Vector3.ZERO, mat)

static func _add_light(main: Node, pos: Vector3, col: Color, energy: float, rng: float) -> void:
	var l := OmniLight3D.new()
	l.position = pos
	l.light_color = col
	l.light_energy = energy
	l.omni_range = rng
	main.level_root.add_child(l)
	main.lobby_lights.append(l)

static func _set_env(main: Node, bg: Color, amb_col: Color, amb_e: float, sun_col: Color, sun_e: float, exposure: float = 1.0) -> void:
	if main.world_env != null:
		main.world_env.background_color = bg
		main.world_env.ambient_light_color = amb_col
		main.world_env.ambient_light_energy = amb_e
		main.world_env.fog_enabled = false
		main.world_env.volumetric_fog_enabled = false
		main.world_env.tonemap_mode = Environment.TONE_MAPPER_ACES
		main.world_env.tonemap_exposure = exposure
	if main.sun_light != null:
		main.sun_light.light_color = sun_col
		main.sun_light.light_energy = sun_e
		main.sun_light.visible = (sun_e > 0.01)
		main.sun_light.shadow_enabled = (sun_e > 0.01)

# ─────────────────────────────────────────────────────────────────────────────
# 1. HÖHLE ("cave") — 3 Ebenen: Höhlenboden (0m), Felsbrücken (7.5m), Galerie (15m)
# ─────────────────────────────────────────────────────────────────────────────
static func _add_scene_collision(node: Node, layer: int = 1) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			var has_body := false
			for c in mi.get_children():
				if c is StaticBody3D:
					has_body = true
					break
			if not has_body:
				var sb := StaticBody3D.new()
				sb.collision_layer = layer
				sb.collision_mask = 0
				var cs := CollisionShape3D.new()
				cs.shape = mi.mesh.create_trimesh_shape()
				sb.add_child(cs)
				mi.add_child(sb)
	for ch in node.get_children():
		_add_scene_collision(ch, layer)

static func _build_cave(main: Node) -> void:
	_set_env(main, Color(0.02, 0.03, 0.05), Color(0.18, 0.26, 0.34), 0.16, Color(0.6, 0.8, 1.0), 0.0, 0.92)
	var rock_mat := _make_mat(Color(0.32, 0.30, 0.28), 0.9, 0.04, main.concrete_mat_pbr, 0.22)
	var floor_mat := _make_mat(Color(0.26, 0.24, 0.22), 0.86, 0.02, main.concrete_mat_pbr, 0.26)
	var crystal_mat := StandardMaterial3D.new()
	crystal_mat.albedo_color = Color(0.24, 0.92, 0.96)
	crystal_mat.emission_enabled = true
	crystal_mat.emission = Color(0.18, 0.82, 0.95)
	crystal_mat.emission_energy_multiplier = 1.1
	crystal_mat.roughness = 0.14
	var torch_mat := StandardMaterial3D.new()
	torch_mat.albedo_color = Color(1.0, 0.58, 0.18)
	torch_mat.emission_enabled = true
	torch_mat.emission = Color(1.0, 0.46, 0.1)
	torch_mat.emission_energy_multiplier = 1.35

	var w := 92.0; var l := 124.0; var h := 28.0
	# Cavern floor, vaulted walls & high ceiling
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), floor_mat)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), rock_mat)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(3.0, h, l), rock_mat)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(3.0, h, l), rock_mat)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 3.0), rock_mat)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 3.0), rock_mat)

	# Tier 2 (y = 7.5m): wide destructible rock ledges + central bridge
	main._add_destructible_box(Vector3(-28, 7.0, 0), Vector3(16, 1.0, 88), rock_mat, 180.0)
	main._add_destructible_box(Vector3(28, 7.0, 0), Vector3(16, 1.0, 88), rock_mat, 180.0)
	main._add_destructible_box(Vector3(0, 7.0, -10), Vector3(42, 0.9, 9.0), rock_mat, 180.0)
	main._add_destructible_box(Vector3(0, 7.0, 22), Vector3(42, 0.9, 7.5), rock_mat, 180.0)

	# Tier 3 (y = 15.0m): high upper destructible crystal ridge ledges
	main._add_destructible_box(Vector3(-34, 14.5, -16), Vector3(14, 1.0, 72), rock_mat, 180.0)
	main._add_destructible_box(Vector3(34, 14.5, -16), Vector3(14, 1.0, 72), rock_mat, 180.0)
	main._add_destructible_box(Vector3(0, 14.5, -42), Vector3(56, 1.0, 12), rock_mat, 180.0)

	# Destructible stalagmite/rock pillars
	for cz in [-36.0, -18.0, 0.0, 18.0, 36.0]:
		for cx in [-13.0, 13.0]:
			_add_pillar(main, Vector3(cx, 13.5, cz), Vector3(3.2, 27.0, 3.2), rock_mat)

	# Cover boulders & glowing crystal clusters
	for cp in [
		[Vector3(-6, 1.3, 14), Vector3(4.2, 2.6, 3.4)],
		[Vector3(6, 1.1, 4), Vector3(3.8, 2.2, 3.2)],
		[Vector3(-9, 1.4, -22), Vector3(4.4, 2.8, 3.6)],
		[Vector3(8, 1.5, -26), Vector3(4.8, 3.0, 3.0)],
		[Vector3(0, 1.2, 30), Vector3(5.0, 2.4, 2.6)],
	]:
		_add_cover(main, cp[0], cp[1], rock_mat, floor_mat)

	for cz in [-40.0, -16.0, 8.0, 32.0]:
		for side in [-1.0, 1.0]:
			var x: float = float(side) * 22.0
			main._add_destructible_box(Vector3(x, 2.0, cz), Vector3(2.4, 4.0, 2.4), crystal_mat, 60.0)
			_add_light(main, Vector3(x, 3.4, cz), Color(0.28, 0.92, 1.0), 1.35, 17.0)
			_add_light(main, Vector3(side * 30.0, 17.5, cz - 8.0), Color(1.0, 0.62, 0.24), 1.25, 16.0)
			_add_mesh(main, SphereMesh.new(), Vector3(side * 30.0, 16.0, cz - 8.0), Vector3.ZERO, torch_mat).scale = Vector3.ONE * 0.5

	# Hook Anchors connecting Floor 1 -> 2 -> 3 quickly!
	for az in [-38.0, -10.0, 22.0]:
		_add_hook_anchor(main, Vector3(-22, 8.8, az), Color(0.28, 0.96, 1.0))
		_add_hook_anchor(main, Vector3(22, 8.8, az), Color(0.28, 0.96, 1.0))
	for az in [-42.0, -16.0, 10.0]:
		_add_hook_anchor(main, Vector3(-28, 16.5, az), Color(1.0, 0.68, 0.2))
		_add_hook_anchor(main, Vector3(28, 16.5, az), Color(1.0, 0.68, 0.2))
	_add_hook_anchor(main, Vector3(0, 16.5, -42), Color(1.0, 0.68, 0.2))

# ─────────────────────────────────────────────────────────────────────────────
# 2. WALD ("forest") — 3 Ebenen: Waldboden (0m), Holzplattformen (7.2m), Baumkronen-Stege (14.5m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_forest(main: Node) -> void:
	_set_env(main, Color(0.16, 0.24, 0.22), Color(0.45, 0.62, 0.52), 0.55, Color(0.92, 0.96, 0.85), 1.35, 1.05)
	var grass_mat := _make_mat(Color(0.22, 0.34, 0.18), 0.92, 0.0, main.concrete_mat_pbr, 0.18)
	var bark_mat := _make_mat(Color(0.32, 0.22, 0.14), 0.9, 0.0, main.concrete_mat_pbr, 0.35)
	var wood_mat := _make_mat(Color(0.48, 0.32, 0.18), 0.82, 0.0, main.concrete_mat_pbr, 0.32)
	var leaf_mat := _make_mat(Color(0.14, 0.36, 0.16), 0.88, 0.0)
	var stone_mat := _make_mat(Color(0.44, 0.46, 0.44), 0.84, 0.0, main.concrete_mat_pbr, 0.3)

	var w := 112.0; var l := 132.0
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), grass_mat)
	# Surrounding rock/forest perimeter
	main._add_static_box(Vector3(-w * 0.5, 9, 0), Vector3(2.5, 18, l), stone_mat)
	main._add_static_box(Vector3(w * 0.5, 9, 0), Vector3(2.5, 18, l), stone_mat)
	main._add_static_box(Vector3(0, 9, -l * 0.5), Vector3(w, 18, 2.5), stone_mat)
	main._add_static_box(Vector3(0, 9, l * 0.5), Vector3(w, 18, 2.5), stone_mat)

	# Massive tree trunks + canopies across the forest
	var tree_positions := [
		Vector3(-24, 0, -34), Vector3(24, 0, -34), Vector3(-26, 0, -6), Vector3(26, 0, -6),
		Vector3(-24, 0, 22), Vector3(24, 0, 22), Vector3(-40, 0, -20), Vector3(40, 0, -20),
		Vector3(-40, 0, 12), Vector3(40, 0, 12), Vector3(0, 0, -44)
	]
	for tp in tree_positions:
		_add_cyl_col(main, tp + Vector3(0, 11.5, 0), 2.1, 23.0, bark_mat)
		var canopy := SphereMesh.new()
		canopy.radius = 6.8
		canopy.height = 8.4
		_add_mesh(main, canopy, tp + Vector3(0, 22.0, 0), Vector3.ZERO, leaf_mat)

	# Tier 2 (y = 7.2m): Destructible wooden treehouse platforms & catwalk bridges
	for z in [-34.0, -6.0, 22.0]:
		main._add_destructible_box(Vector3(-24, 6.8, z), Vector3(11.0, 0.7, 11.0), wood_mat, 160.0)
		main._add_destructible_box(Vector3(24, 6.8, z), Vector3(11.0, 0.7, 11.0), wood_mat, 160.0)
		main._add_destructible_box(Vector3(0, 6.8, z), Vector3(38.0, 0.55, 4.2), wood_mat, 160.0)

	# Tier 3 (y = 14.5m): High destructible canopy sniper walkways
	main._add_destructible_box(Vector3(-24, 14.1, -6), Vector3(7.5, 0.65, 68.0), wood_mat, 160.0)
	main._add_destructible_box(Vector3(24, 14.1, -6), Vector3(7.5, 0.65, 68.0), wood_mat, 160.0)
	main._add_destructible_box(Vector3(0, 14.1, -34), Vector3(44.0, 0.65, 5.5), wood_mat, 160.0)

	# Destructible timber/rock cover pillars
	for cz in [-20.0, 8.0, 32.0]:
		for cx in [-11.0, 11.0]:
			_add_pillar(main, Vector3(cx, 3.5, cz), Vector3(2.4, 7.0, 2.4), bark_mat)

	# Boulders & wooden supply stacks for ground cover
	for cp in [
		[Vector3(-7, 1.1, 14), Vector3(4.2, 2.2, 2.8)],
		[Vector3(8, 1.2, 0), Vector3(3.6, 2.4, 3.4)],
		[Vector3(0, 1.1, -18), Vector3(5.0, 2.2, 2.4)],
		[Vector3(-12, 1.3, -28), Vector3(3.8, 2.6, 3.2)],
		[Vector3(14, 1.2, 26), Vector3(4.4, 2.4, 2.8)],
	]:
		_add_cover(main, cp[0], cp[1], stone_mat, wood_mat)

	# Hook Anchors on treehouse tiers 2 & 3
	for az in [-34.0, -6.0, 22.0]:
		_add_hook_anchor(main, Vector3(-19, 8.6, az), Color(0.55, 1.0, 0.42))
		_add_hook_anchor(main, Vector3(19, 8.6, az), Color(0.55, 1.0, 0.42))
		_add_hook_anchor(main, Vector3(-21, 16.0, az), Color(1.0, 0.85, 0.28))
		_add_hook_anchor(main, Vector3(21, 16.0, az), Color(1.0, 0.85, 0.28))

# ─────────────────────────────────────────────────────────────────────────────
# 3. STADT ("city") — 3 Ebenen: Straße (0m), Balkone/Skywalks (8m), Dächer (16m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_city(main: Node) -> void:
	_set_env(main, Color(0.05, 0.08, 0.14), Color(0.32, 0.40, 0.56), 0.44, Color(0.82, 0.88, 1.0), 0.65, 1.08)
	var asphalt_mat := _make_mat(Color(0.22, 0.23, 0.26), 0.86, 0.04, main.concrete_mat_pbr, 0.22)
	var tower_mat := _make_mat(Color(0.36, 0.39, 0.44), 0.65, 0.15, main.concrete_mat_pbr, 0.25)
	var glass_mat := _make_mat(Color(0.14, 0.28, 0.42), 0.18, 0.72, main.wall_mat_pbr, 0.3)
	var car_mat := _make_mat(Color(0.55, 0.18, 0.22), 0.36, 0.55)
	var car2_mat := _make_mat(Color(0.18, 0.36, 0.58), 0.36, 0.55)
	var neon_c := StandardMaterial3D.new()
	neon_c.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_c.albedo_color = Color(0.18, 0.88, 1.0)
	neon_c.emission_enabled = true
	neon_c.emission = Color(0.18, 0.88, 1.0)
	neon_c.emission_energy_multiplier = 1.1
	var neon_m := StandardMaterial3D.new()
	neon_m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	neon_m.albedo_color = Color(1.0, 0.24, 0.62)
	neon_m.emission_enabled = true
	neon_m.emission = Color(1.0, 0.24, 0.62)
	neon_m.emission_energy_multiplier = 1.1

	var w := 104.0; var l := 136.0
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), asphalt_mat)
	# Perimeter skyscraper walls
	main._add_static_box(Vector3(-w * 0.5, 16, 0), Vector3(4.0, 32, l), tower_mat)
	main._add_static_box(Vector3(w * 0.5, 16, 0), Vector3(4.0, 32, l), tower_mat)
	main._add_static_box(Vector3(0, 16, -l * 0.5), Vector3(w, 32, 4.0), tower_mat)
	main._add_static_box(Vector3(0, 16, l * 0.5), Vector3(w, 32, 4.0), tower_mat)

	# Flanked buildings forming a multi-tier urban canyon!
	for side in [-1.0, 1.0]:
		var bx: float = float(side) * 34.0
		# Tier 2 destructible balconies / fire escapes (y = 8.0m) — smooth curved corner ramps added by Main._add_corner_spiral_ramps()
		main._add_destructible_box(Vector3(side * 22.0, 7.6, 0), Vector3(7.5, 0.8, 104.0), tower_mat, 180.0)
		main._add_static_box(Vector3(side * 18.4, 8.6, 0), Vector3(0.35, 1.2, 104.0), neon_c if side < 0 else neon_m, false)
		# Tier 3 destructible rooftops (y = 16.0m)
		main._add_destructible_box(Vector3(bx, 15.5, -12.0), Vector3(24.0, 1.0, 98.0), tower_mat, 180.0)
		main._add_static_box(Vector3(side * 22.2, 16.6, -12.0), Vector3(0.4, 1.2, 98.0), glass_mat, false)
		# Glowing neon signs
		for nz in [-42.0, -14.0, 14.0, 42.0]:
			main._add_static_box(Vector3(side * 46.0, 18.5, nz), Vector3(0.4, 3.2, 12.0), neon_m if side < 0 else neon_c, false)
			_add_light(main, Vector3(side * 20.0, 11.5, nz), Color(0.24, 0.85, 1.0) if side < 0 else Color(1.0, 0.32, 0.65), 4.2, 32.0)

	# Destructible skybridges crossing the street on Tier 2 & Tier 3!
	main._add_destructible_box(Vector3(0, 7.6, -18), Vector3(38.0, 0.8, 7.0), glass_mat, 120.0)
	main._add_destructible_box(Vector3(0, 15.6, 8), Vector3(46.0, 0.8, 6.5), tower_mat, 180.0)

	# Destructible concrete street columns
	for cz in [-36.0, -12.0, 12.0, 36.0]:
		for cx in [-13.5, 13.5]:
			_add_pillar(main, Vector3(cx, 4.0, cz), Vector3(2.4, 8.0, 2.4), tower_mat)

	# Street cover cars (destructible!) & jersey barricade
	for cp in [
		[Vector3(-6.5, 0.9, 26), Vector3(2.4, 1.8, 4.8), car_mat, true],
		[Vector3(7.0, 0.9, 6), Vector3(2.4, 1.8, 4.8), car2_mat, true],
		[Vector3(-5.0, 0.9, -24), Vector3(4.8, 1.8, 2.4), car_mat, true],
		[Vector3(8.5, 0.9, -32), Vector3(2.4, 1.8, 4.8), car2_mat, true],
		[Vector3(0.0, 0.75, 14), Vector3(6.0, 1.5, 1.2), tower_mat, false],
	]:
		if cp[3]:
			main._add_destructible_box(cp[0], cp[1], cp[2], 140.0)
		else:
			_add_cover(main, cp[0], cp[1], cp[2], glass_mat)

	# Hook Anchors on Tier 2 & Tier 3 rooftops
	for az in [-38.0, -18.0, 8.0, 34.0]:
		_add_hook_anchor(main, Vector3(-19, 9.6, az), Color(0.18, 0.88, 1.0))
		_add_hook_anchor(main, Vector3(19, 9.6, az), Color(1.0, 0.24, 0.62))
		_add_hook_anchor(main, Vector3(-24, 17.6, az), Color(1.0, 0.88, 0.25))
		_add_hook_anchor(main, Vector3(24, 17.6, az), Color(1.0, 0.88, 0.25))

# ─────────────────────────────────────────────────────────────────────────────
# 4. RIESENKELLER ("cellar") — 3 Ebenen: Gewölbeboden (0m), Ziegel-Galerien (6.8m), Stahlstege (13.6m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_cellar(main: Node) -> void:
	_set_env(main, Color(0.04, 0.03, 0.02), Color(0.38, 0.28, 0.20), 0.36, Color(1.0, 0.75, 0.45), 0.0, 1.12)
	var brick_mat := _make_mat(Color(0.46, 0.26, 0.20), 0.86, 0.04, main.concrete_mat_pbr, 0.32)
	var floor_mat := _make_mat(Color(0.28, 0.24, 0.20), 0.78, 0.05, main.floor_mat_pbr, 0.28)
	var steel_mat := _make_mat(Color(0.26, 0.28, 0.30), 0.42, 0.68)
	var barrel_mat := _make_mat(Color(0.44, 0.28, 0.14), 0.78, 0.08)

	var w := 88.0; var l := 124.0; var h := 22.0
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), floor_mat)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), brick_mat)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), brick_mat)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), brick_mat)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 2.4), brick_mat)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 2.4), brick_mat)

	# Tier 2 (y = 6.8m): Destructible brick cellar galleries
	main._add_destructible_box(Vector3(-28, 6.3, 0), Vector3(14.0, 0.9, 102.0), brick_mat, 180.0)
	main._add_destructible_box(Vector3(28, 6.3, 0), Vector3(14.0, 0.9, 102.0), brick_mat, 180.0)
	main._add_destructible_box(Vector3(0, 6.3, -24), Vector3(44.0, 0.8, 6.5), steel_mat, 180.0)
	main._add_destructible_box(Vector3(0, 6.3, 18), Vector3(44.0, 0.8, 6.5), steel_mat, 180.0)

	# Tier 3 (y = 13.6m): Destructible suspended iron catwalks
	main._add_destructible_box(Vector3(-20, 13.2, -4), Vector3(7.0, 0.65, 86.0), steel_mat, 180.0)
	main._add_destructible_box(Vector3(20, 13.2, -4), Vector3(7.0, 0.65, 86.0), steel_mat, 180.0)
	main._add_destructible_box(Vector3(0, 13.2, -42), Vector3(46.0, 0.7, 7.0), steel_mat, 180.0)

	# Overhead brick vault ribs + warm cellar lanterns
	for rz in [-42.0, -21.0, 0.0, 21.0, 42.0]:
		main._add_static_box(Vector3(0, h - 1.2, rz), Vector3(w - 2.0, 1.8, 2.2), brick_mat, false)
		_add_light(main, Vector3(-16, 10.5, rz), Color(1.0, 0.70, 0.34), 4.8, 30.0)
		_add_light(main, Vector3(16, 10.5, rz), Color(1.0, 0.70, 0.34), 4.8, 30.0)

	# 12 Destructible stone vault columns
	for cz in [-36.0, -20.0, -4.0, 12.0, 28.0, 44.0]:
		for cx in [-13.0, 13.0]:
			_add_pillar(main, Vector3(cx, h * 0.5, cz), Vector3(2.8, h, 2.8), brick_mat)

	# Large destructible oak cellar barrel cover stacks
	for bp in [Vector3(-6, 1.2, 24), Vector3(7, 1.2, 8), Vector3(-8, 1.2, -10), Vector3(6, 1.2, -28), Vector3(0, 1.2, 0)]:
		main._add_destructible_box(bp, Vector3(3.0, 2.4, 3.0), barrel_mat, 100.0)

	# Hook Anchors connecting Floor 1 -> 2 -> 3
	for az in [-38.0, -14.0, 14.0, 38.0]:
		_add_hook_anchor(main, Vector3(-23, 8.2, az), Color(1.0, 0.68, 0.24))
		_add_hook_anchor(main, Vector3(23, 8.2, az), Color(1.0, 0.68, 0.24))
		_add_hook_anchor(main, Vector3(-20, 15.0, az), Color(1.0, 0.44, 0.16))
		_add_hook_anchor(main, Vector3(20, 15.0, az), Color(1.0, 0.44, 0.16))

# ─────────────────────────────────────────────────────────────────────────────
# 5. U-BAHN / BAHNHOF ("subway") — 3 Ebenen: Gleisbett (0m), Bahnsteige (6.5m), Brücken (13.2m)
# ─────────────────────────────────────────────────────────────────────────────
static func _build_subway(main: Node) -> void:
	_set_env(main, Color(0.03, 0.04, 0.05), Color(0.42, 0.48, 0.46), 0.34, Color(0.85, 0.96, 0.9), 0.0, 1.1)
	var tile_mat := _make_mat(Color(0.58, 0.62, 0.60), 0.68, 0.04, main.floor_mat_pbr, 0.32)
	var concrete_mat := _make_mat(Color(0.36, 0.38, 0.40), 0.80, 0.05, main.concrete_mat_pbr, 0.28)
	var train_mat := _make_mat(Color(0.18, 0.42, 0.68), 0.30, 0.62)
	var steel_mat := _make_mat(Color(0.32, 0.34, 0.36), 0.38, 0.72)
	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.98, 0.78, 0.12)
	stripe_mat.emission_enabled = true
	stripe_mat.emission = Color(0.95, 0.72, 0.1)
	stripe_mat.emission_energy_multiplier = 0.9

	var w := 92.0; var l := 136.0; var h := 21.0
	# Trackbed floor (Tier 1: y = 0m)
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), concrete_mat)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), concrete_mat)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), tile_mat)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(2.4, h, l), tile_mat)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 2.4), tile_mat)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 2.4), tile_mat)

	# Steel rail tracks along center
	for rx in [-7.5, -5.0, 5.0, 7.5]:
		main._add_static_box(Vector3(rx, 0.12, 0), Vector3(0.24, 0.24, l - 6.0), steel_mat, false)

	# Subway train cars as iconic long cover obstacles on Tier 1!
	main._add_static_box(Vector3(-6.2, 1.9, -18.0), Vector3(3.4, 3.8, 28.0), train_mat)
	main._add_static_box(Vector3(6.2, 1.9, 14.0), Vector3(3.4, 3.8, 28.0), train_mat)
	main._add_static_box(Vector3(-6.2, 2.3, -18.0), Vector3(3.55, 0.22, 28.0), stripe_mat, false)
	main._add_static_box(Vector3(6.2, 2.3, 14.0), Vector3(3.55, 0.22, 28.0), stripe_mat, false)

	# Tier 2 (y = 6.5m): Destructible elevated passenger platforms & yellow safety strips
	main._add_destructible_box(Vector3(-28, 6.0, 0), Vector3(18.0, 1.0, 114.0), tile_mat, 180.0)
	main._add_destructible_box(Vector3(28, 6.0, 0), Vector3(18.0, 1.0, 114.0), tile_mat, 180.0)
	main._add_static_box(Vector3(-19.1, 6.56, 0), Vector3(0.55, 0.12, 114.0), stripe_mat, false)
	main._add_static_box(Vector3(19.1, 6.56, 0), Vector3(0.55, 0.12, 114.0), stripe_mat, false)

	# Tier 3 (y = 13.2m): Destructible overhead steel pedestrian bridges & concourse deck
	main._add_destructible_box(Vector3(0, 12.7, -36.0), Vector3(68.0, 0.85, 8.5), steel_mat, 180.0)
	main._add_destructible_box(Vector3(0, 12.7, 0.0), Vector3(68.0, 0.85, 8.5), steel_mat, 180.0)
	main._add_destructible_box(Vector3(0, 12.7, 36.0), Vector3(68.0, 0.85, 8.5), steel_mat, 180.0)

	# Station lighting strips
	for sz in [-48.0, -24.0, 0.0, 24.0, 48.0]:
		_add_light(main, Vector3(0, 18.5, sz), Color(0.86, 0.96, 0.94), 4.6, 36.0)
		_add_light(main, Vector3(-28, 10.8, sz), Color(0.95, 0.92, 0.82), 3.4, 24.0)
		_add_light(main, Vector3(28, 10.8, sz), Color(0.95, 0.92, 0.82), 3.4, 24.0)

	# 12 Destructible tiled subway support pillars
	for cz in [-40.0, -24.0, -8.0, 8.0, 24.0, 40.0]:
		for cx in [-15.5, 15.5]:
			_add_pillar(main, Vector3(cx, h * 0.5, cz), Vector3(2.4, h, 2.4), tile_mat)

	# Hook Anchors connecting trackbed (1) -> platforms (2) -> bridges (3)
	for az in [-36.0, 0.0, 36.0]:
		_add_hook_anchor(main, Vector3(-20, 8.2, az), Color(0.98, 0.82, 0.16))
		_add_hook_anchor(main, Vector3(20, 8.2, az), Color(0.98, 0.82, 0.16))
		_add_hook_anchor(main, Vector3(-12, 14.6, az), Color(0.28, 0.96, 1.0))
		_add_hook_anchor(main, Vector3(12, 14.6, az), Color(0.28, 0.96, 1.0))

static func _add_parked_car(main: Node, pos: Vector3, yaw_rad: float, body_col: Color) -> void:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = yaw_rad
	main.level_root.add_child(car)

	var body_mat := _make_mat(body_col, 0.28, 0.62)
	var glass_mat := _make_mat(Color(0.10, 0.16, 0.22), 0.10, 0.40)
	var wheel_mat := _make_mat(Color(0.08, 0.08, 0.09), 0.88, 0.05)
	var head_mat := StandardMaterial3D.new()
	head_mat.albedo_color = Color(1.0, 0.96, 0.82)
	head_mat.emission_enabled = true
	head_mat.emission = Color(1.0, 0.92, 0.72)
	head_mat.emission_energy_multiplier = 2.0
	var tail_mat := StandardMaterial3D.new()
	tail_mat.albedo_color = Color(1.0, 0.16, 0.12)
	tail_mat.emission_enabled = true
	tail_mat.emission = Color(1.0, 0.16, 0.12)
	tail_mat.emission_energy_multiplier = 1.8

	# Lower chassis + collider
	var ch_mesh := BoxMesh.new()
	ch_mesh.size = Vector3(2.05, 0.68, 4.45)
	var ch_mi := MeshInstance3D.new()
	ch_mi.mesh = ch_mesh
	ch_mi.position = Vector3(0.0, 0.64, 0.0)
	ch_mi.material_override = body_mat
	car.add_child(ch_mi)

	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(2.08, 1.42, 4.48)
	cs.shape = bs
	cs.position = Vector3(0.0, 0.78, 0.0)
	sb.add_child(cs)
	car.add_child(sb)

	# Upper cabin
	var cab_mesh := BoxMesh.new()
	cab_mesh.size = Vector3(1.82, 0.60, 2.35)
	var cab_mi := MeshInstance3D.new()
	cab_mi.mesh = cab_mesh
	cab_mi.position = Vector3(0.0, 1.24, -0.15)
	cab_mi.material_override = glass_mat
	car.add_child(cab_mi)

	# Roof cap matching car body
	var roof_mesh := BoxMesh.new()
	roof_mesh.size = Vector3(1.76, 0.10, 2.18)
	var roof_mi := MeshInstance3D.new()
	roof_mi.mesh = roof_mesh
	roof_mi.position = Vector3(0.0, 1.56, -0.15)
	roof_mi.material_override = body_mat
	car.add_child(roof_mi)

	# 4 Wheels
	var w_cyl := CylinderMesh.new()
	w_cyl.top_radius = 0.34
	w_cyl.bottom_radius = 0.34
	w_cyl.height = 0.28
	w_cyl.radial_segments = 10
	for wx in [-0.98, 0.98]:
		for wz in [-1.35, 1.35]:
			var wmi := MeshInstance3D.new()
			wmi.mesh = w_cyl
			wmi.position = Vector3(wx, 0.34, wz)
			wmi.rotation_degrees = Vector3(0.0, 0.0, 90.0)
			wmi.material_override = wheel_mat
			car.add_child(wmi)

	# Headlights & taillights
	var l_box := BoxMesh.new()
	l_box.size = Vector3(0.42, 0.18, 0.08)
	for lx in [-0.66, 0.66]:
		var hl := MeshInstance3D.new()
		hl.mesh = l_box
		hl.position = Vector3(lx, 0.72, -2.24)
		hl.material_override = head_mat
		car.add_child(hl)
		var tl := MeshInstance3D.new()
		tl.mesh = l_box
		tl.position = Vector3(lx, 0.72, 2.24)
		tl.material_override = tail_mat
		car.add_child(tl)

static func _build_spiral(main: Node) -> void:
	# SPIRALTURM: Fight from ground floor (y=0) UP a 2.5-turn ascending spiral parking ramp (y=20m)!
	var conc_src: StandardMaterial3D = main.concrete_mat_pbr if "concrete_mat_pbr" in main else null
	var ramp_mat := _make_mat(Color(0.30, 0.32, 0.34), 0.78, 0.04, conc_src, 0.18)
	var core_mat := _make_mat(Color(0.18, 0.20, 0.22), 0.72, 0.12, conc_src, 0.20)
	var wall_mat := _make_mat(Color(0.42, 0.44, 0.45), 0.80, 0.05, conc_src, 0.22)
	var hazard_mat := _make_mat(Color(0.95, 0.72, 0.10), 0.52, 0.10)
	var drum_mat := _make_mat(Color(0.76, 0.18, 0.12), 0.55, 0.35)
	var crate_mat := _make_mat(Color(0.46, 0.34, 0.20), 0.86, 0.02)

	# Massive central cylindrical tower core (r = 8.5m, h = 60m for 10-floor 50m tower)
	_add_cyl_col(main, Vector3(0.0, 29.0, 0.0), 8.5, 60.0, core_mat)
	# Wide ground floor base slab (60x60m reference footprint)
	main._add_static_box(Vector3(0.0, -0.5, 0.0), Vector3(64.0, 1.0, 64.0), ramp_mat)

	var total_turns: float = 5.0
	var total_angle: float = total_turns * TAU
	var total_height: float = 50.0 # 10 floors x 5.0m rise (10.0m clearance per full turn, ~9.5% real garage slope!)
	var ramp_r: float = 15.5
	var ramp_w: float = 11.0
	var segs: int = 200

	# Build a 100% seamless continuous poured-concrete spiral parking garage ramp (zero stairs, zero seams!)
	var r_in: float = 8.4 # Slightly overlaps central core (r=8.5) so zero gap
	var r_out: float = ramp_r + ramp_w * 0.5
	var thick: float = 0.8
	var st_deck := SurfaceTool.new()
	st_deck.begin(Mesh.PRIMITIVE_TRIANGLES)
	var st_par := SurfaceTool.new()
	st_par.begin(Mesh.PRIMITIVE_TRIANGLES)

	var par_in: float = r_out - 0.85
	var par_out: float = r_out + 0.15
	var par_h: float = 1.45

	for i in range(segs):
		var u0: float = float(i) / float(segs)
		var u1: float = float(i + 1) / float(segs)
		# Negative angle (-u * total_angle) winds LEFT around the central core -> open right-hand peek for OTS Right Shoulder!
		var a0: float = -u0 * total_angle
		var a1: float = -u1 * total_angle
		var y0: float = u0 * total_height
		var y1: float = u1 * total_height

		# Deck corners (top & bottom)
		var t_in0 := Vector3(cos(a0) * r_in, y0, sin(a0) * r_in)
		var t_out0 := Vector3(cos(a0) * r_out, y0, sin(a0) * r_out)
		var t_in1 := Vector3(cos(a1) * r_in, y1, sin(a1) * r_in)
		var t_out1 := Vector3(cos(a1) * r_out, y1, sin(a1) * r_out)

		var b_in0 := t_in0 - Vector3(0.0, thick, 0.0)
		var b_out0 := t_out0 - Vector3(0.0, thick, 0.0)
		var b_in1 := t_in1 - Vector3(0.0, thick, 0.0)
		var b_out1 := t_out1 - Vector3(0.0, thick, 0.0)

		# Winding flipped to preserve upward top-deck normal & outward parapet normals!
		_add_quad(st_deck, t_out0, t_in0, t_in1, t_out1, Vector2(0, u0 * 18.0), Vector2(1, u1 * 18.0))
		# Underside ceiling
		_add_quad(st_deck, b_in0, b_out0, b_out1, b_in1, Vector2(0, u0 * 18.0), Vector2(1, u1 * 18.0))
		# Outer slab thickness edge
		_add_quad(st_deck, b_out1, b_out0, t_out0, t_out1, Vector2(0, u0 * 18.0), Vector2(1, u1 * 18.0))

		# Continuous outer concrete safety parapet wall
		var p_bi0 := Vector3(cos(a0) * par_in, y0, sin(a0) * par_in)
		var p_bo0 := Vector3(cos(a0) * par_out, y0, sin(a0) * par_out)
		var p_bi1 := Vector3(cos(a1) * par_in, y1, sin(a1) * par_in)
		var p_bo1 := Vector3(cos(a1) * par_out, y1, sin(a1) * par_out)
		var p_ti0 := p_bi0 + Vector3(0.0, par_h, 0.0)
		var p_to0 := p_bo0 + Vector3(0.0, par_h, 0.0)
		var p_ti1 := p_bi1 + Vector3(0.0, par_h, 0.0)
		var p_to1 := p_bo1 + Vector3(0.0, par_h, 0.0)

		_add_quad(st_par, p_ti0, p_bi0, p_bi1, p_ti1, Vector2(0, u0 * 18.0), Vector2(1, u1 * 18.0)) # inner face (points inward!)
		_add_quad(st_par, p_to1, p_bo1, p_bo0, p_to0, Vector2(0, u0 * 18.0), Vector2(1, u1 * 18.0)) # outer face
		_add_quad(st_par, p_to0, p_ti0, p_ti1, p_to1, Vector2(0, u0 * 18.0), Vector2(1, u1 * 18.0)) # top cap

	st_deck.generate_normals()
	var deck_arr_mesh := st_deck.commit()
	var deck_mi := MeshInstance3D.new()
	deck_mi.mesh = deck_arr_mesh
	deck_mi.material_override = ramp_mat
	main.level_root.add_child(deck_mi)
	var deck_sb := StaticBody3D.new()
	deck_sb.collision_layer = 1
	deck_sb.collision_mask = 0
	var deck_cs := CollisionShape3D.new()
	var deck_shape := deck_arr_mesh.create_trimesh_shape()
	deck_shape.backface_collision = true
	deck_cs.shape = deck_shape
	deck_sb.add_child(deck_cs)
	main.level_root.add_child(deck_sb)

	st_par.generate_normals()
	var par_arr_mesh := st_par.commit()
	var par_mi := MeshInstance3D.new()
	par_mi.mesh = par_arr_mesh
	par_mi.material_override = wall_mat
	main.level_root.add_child(par_mi)
	var par_sb := StaticBody3D.new()
	par_sb.collision_layer = 1
	par_sb.collision_mask = 0
	var par_cs := CollisionShape3D.new()
	var par_shape := par_arr_mesh.create_trimesh_shape()
	par_shape.backface_collision = true
	par_cs.shape = par_shape
	par_sb.add_child(par_cs)
	main.level_root.add_child(par_sb)

	var car_colors := [
		Color(0.78, 0.14, 0.16),
		Color(0.16, 0.34, 0.68),
		Color(0.86, 0.86, 0.88),
		Color(0.94, 0.74, 0.12),
		Color(0.28, 0.32, 0.34),
		Color(0.18, 0.44, 0.28),
	]

	var slope_rad: float = atan2(total_height / float(100), ramp_r * (total_angle / 100.0))
	for i in range(100):
		var u: float = (float(i) + 0.5) / 100.0
		var ang: float = -u * total_angle
		var y: float = u * total_height
		var px: float = cos(ang) * ramp_r
		var pz: float = sin(ang) * ramp_r
		var yaw: float = -ang

		# Yellow parking garage hazard stripes flush along outer parapet
		if i % 3 == 0:
			var stripe_mesh := BoxMesh.new()
			stripe_mesh.size = Vector3(0.62, 0.20, 1.8)
			var st_mi := _add_mesh(main, stripe_mesh, Vector3(cos(ang) * (r_out - 0.26), y + 1.15, sin(ang) * (r_out - 0.26)), Vector3(rad_to_deg(slope_rad), rad_to_deg(yaw), 0.0), hazard_mat)
			st_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		# Every ~9m (every 2 steps): parked cars, jersey barriers, crates, drums & lighting!
		if i >= 2 and i % 2 == 0:
			var side_sign: float = -1.0 if ((i / 2) % 2 == 0) else 1.0
			var radial_off: float = side_sign * 3.05
			var ox: float = cos(ang) * (ramp_r + radial_off)
			var oz: float = sin(ang) * (ramp_r + radial_off)
			var kind_idx: int = (i / 2) % 3
			if kind_idx == 0:
				# Parked 3D car obstacle!
				var c_col: Color = car_colors[(i / 2) % car_colors.size()]
				_add_parked_car(main, Vector3(ox, y, oz), yaw + (0.14 if side_sign > 0.0 else -0.14), c_col)
			elif kind_idx == 1:
				# Concrete jersey barrier + hazard bollard
				var b_mesh := BoxMesh.new()
				b_mesh.size = Vector3(3.4, 1.15, 0.85)
				var b_mi := _add_mesh(main, b_mesh, Vector3(ox, y + 0.58, oz), Vector3(rad_to_deg(slope_rad), rad_to_deg(yaw), 0.0), wall_mat)
				var bsb := StaticBody3D.new()
				bsb.collision_layer = 1
				bsb.collision_mask = 0
				bsb.position = b_mi.position
				bsb.rotation = b_mi.rotation
				var bcs := CollisionShape3D.new()
				var bbs := BoxShape3D.new()
				bbs.size = Vector3(3.4, 1.15, 0.85)
				bcs.shape = bbs
				bsb.add_child(bcs)
				main.level_root.add_child(bsb)
			else:
				# Oil drum + wooden crate cluster
				var drum_cyl := CylinderMesh.new()
				drum_cyl.top_radius = 0.42
				drum_cyl.bottom_radius = 0.42
				drum_cyl.height = 1.18
				_add_mesh(main, drum_cyl, Vector3(ox, y + 0.59, oz), Vector3.ZERO, drum_mat)
				var cr_box := BoxMesh.new()
				cr_box.size = Vector3(1.25, 1.1, 1.25)
				var cr_pos := Vector3(ox - sin(ang) * 1.35, y + 0.55, oz + cos(ang) * 1.35)
				var c_mi := _add_mesh(main, cr_box, cr_pos, Vector3(rad_to_deg(slope_rad), rad_to_deg(yaw) + 18.0, 0.0), crate_mat)
				var csb := StaticBody3D.new()
				csb.collision_layer = 1
				csb.collision_mask = 0
				csb.position = c_mi.position
				csb.rotation = c_mi.rotation
				var ccs := CollisionShape3D.new()
				var cbs := BoxShape3D.new()
				cbs.size = Vector3(1.25, 1.1, 1.25)
				ccs.shape = cbs
				csb.add_child(ccs)
				main.level_root.add_child(csb)

		# Overhead warm garage lights + inner atrium & outer facade zipline anchors
		if i % 6 == 0:
			_add_light(main, Vector3(px, y + 4.8, pz), Color(0.95, 0.88, 0.72), 3.6, 22.0)
			_add_hook_anchor(main, Vector3(cos(ang) * 11.0, y + 2.8, sin(ang) * 11.0), Color(0.98, 0.82, 0.16))

	# --- ONION-LAYER EXTERIOR FACADE: 10 Floors, Scaffolding Balconies, Red Emergency Entries & Ziplines ---
	var exit_red := StandardMaterial3D.new()
	exit_red.albedo_color = Color(0.95, 0.14, 0.16)
	exit_red.emission_enabled = true
	exit_red.emission = Color(0.95, 0.14, 0.16)
	exit_red.emission_energy_multiplier = 2.8
	var balc_mat := _make_mat(Color(0.24, 0.26, 0.28), 0.76, 0.35)

	for fl in range(10):
		var floor_num: int = fl + 1
		var fu: float = (float(fl) + 0.5) / 10.0
		var fang: float = -fu * total_angle
		var fy: float = fu * total_height
		var fyaw: float = -fang

		# Exterior Scaffolding Balcony projecting out past parapet (High-Mobility flanking zone!)
		var br: float = 22.8
		var bx: float = cos(fang) * br
		var bz: float = sin(fang) * br
		var balc := Node3D.new()
		balc.position = Vector3(bx, fy, bz)
		balc.rotation = Vector3(0.0, fyaw, 0.0)
		main.level_root.add_child(balc)

		var deck_b := BoxMesh.new(); deck_b.size = Vector3(4.6, 0.45, 7.6)
		var db_mi := MeshInstance3D.new(); db_mi.mesh = deck_b; db_mi.position = Vector3(0, -0.22, 0); db_mi.material_override = balc_mat; balc.add_child(db_mi)
		var db_sb := StaticBody3D.new(); db_sb.collision_layer = 1; db_sb.collision_mask = 0
		var db_cs := CollisionShape3D.new(); var db_bs := BoxShape3D.new(); db_bs.size = Vector3(4.6, 0.45, 7.6); db_cs.shape = db_bs; db_cs.position = Vector3(0, -0.22, 0)
		db_sb.add_child(db_cs); balc.add_child(db_sb)

		# Clear Visual Affordance: Red Emergency Exit Frame leading from Balcony onto Ramp!
		var post_m := BoxMesh.new(); post_m.size = Vector3(0.32, 3.2, 0.32)
		var lint_m := BoxMesh.new(); lint_m.size = Vector3(0.36, 0.36, 3.2)
		for sz in [-1.45, 1.45]:
			var pmi := MeshInstance3D.new(); pmi.mesh = post_m; pmi.position = Vector3(-2.1, 1.6, sz); pmi.material_override = exit_red; balc.add_child(pmi)
		var lmi := MeshInstance3D.new(); lmi.mesh = lint_m; lmi.position = Vector3(-2.1, 3.15, 0.0); lmi.material_override = exit_red; balc.add_child(lmi)

		# Exterior high-mobility Zipline Hook Anchor on EVERY floor balcony!
		_add_hook_anchor(main, Vector3(cos(fang) * 24.4, fy + 3.2, sin(fang) * 24.4), Color(0.24, 0.98, 0.72))

		# Glowing Floor Number Sign (01..10) visible from both exterior & ramp
		var fl_lbl := Label3D.new()
		fl_lbl.text = "ETAGE %02d" % floor_num
		fl_lbl.font_size = 72
		fl_lbl.pixel_size = 0.014
		fl_lbl.modulate = Color(1.0, 0.25, 0.22) if floor_num >= 8 else (Color(1.0, 0.78, 0.20) if floor_num >= 4 else Color(0.28, 1.0, 0.72))
		fl_lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.92)
		fl_lbl.outline_size = 14
		fl_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		fl_lbl.position = Vector3(0.0, 4.1, 0.0)
		balc.add_child(fl_lbl)

	# --- 4 CORNER STAIRWELL SHAFTS (NW, NO, SO, SW) with red emergency lighting ---
	var shaft_mat := _make_mat(Color(0.20, 0.22, 0.24), 0.78, 0.14, conc_src, 0.20)
	var sw_box := BoxMesh.new(); sw_box.size = Vector3(4.8, 52.0, 4.8)
	var red_strip := BoxMesh.new(); red_strip.size = Vector3(5.05, 0.28, 5.05)
	for sx in [-25.5, 25.5]:
		for sz in [-25.5, 25.5]:
			var smi := _add_mesh(main, sw_box, Vector3(sx, 26.0, sz), Vector3.ZERO, shaft_mat)
			smi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var ssb := StaticBody3D.new(); ssb.collision_layer = 1; ssb.collision_mask = 0
			ssb.position = Vector3(sx, 26.0, sz)
			var scs := CollisionShape3D.new(); var sbs := BoxShape3D.new(); sbs.size = Vector3(4.8, 52.0, 4.8); scs.shape = sbs
			ssb.add_child(scs); main.level_root.add_child(ssb)
			# Red emergency bands every 10m (marking stairwell entries!)
			for ry in [5.0, 15.0, 25.0, 35.0, 45.0]:
				_add_mesh(main, red_strip, Vector3(sx, ry, sz), Vector3.ZERO, exit_red)

	# --- ROOF HELIPAD BOSS ARENA (y = 50.0 m) ---
	var heli_mat := _make_mat(Color(0.16, 0.18, 0.20), 0.72, 0.18, conc_src, 0.20)
	var white_paint := _make_mat(Color(0.92, 0.92, 0.90), 0.65, 0.05)
	main._add_static_box(Vector3(0.0, 49.6, 0.0), Vector3(24.0, 0.8, 24.0), heli_mat)
	# Painted white "H" Helipad marking
	_add_mesh(main, BoxMesh.new(), Vector3(-3.0, 50.02, 0.0), Vector3.ZERO, white_paint).scale = Vector3(1.1, 0.06, 9.0)
	_add_mesh(main, BoxMesh.new(), Vector3(3.0, 50.02, 0.0), Vector3.ZERO, white_paint).scale = Vector3(1.1, 0.06, 9.0)
	_add_mesh(main, BoxMesh.new(), Vector3(0.0, 50.02, 0.0), Vector3.ZERO, white_paint).scale = Vector3(6.2, 0.06, 1.1)
	_add_hook_anchor(main, Vector3(12.0, 51.8, 0.0), Color(0.28, 1.0, 0.72))
	_add_hook_anchor(main, Vector3(-12.0, 51.8, 0.0), Color(0.28, 1.0, 0.72))
	_add_hook_anchor(main, Vector3(0.0, 51.8, 12.0), Color(0.28, 1.0, 0.72))
	_add_hook_anchor(main, Vector3(0.0, 51.8, -12.0), Color(0.28, 1.0, 0.72))

	# --- INTRO SKYSCRAPER ("HOCHHAUS") BEFORE THE SPIRAL ---
	# Street plaza where player spawns looking up at the glowing Zipline anchor!
	var glass_tower_mat := _make_mat(Color(0.08, 0.13, 0.18), 0.18, 0.76)
	var plaza_mat := _make_mat(Color(0.22, 0.24, 0.26), 0.80, 0.08, conc_src, 0.18)
	var win_glow := StandardMaterial3D.new()
	win_glow.albedo_color = Color(0.28, 0.96, 0.72)
	win_glow.emission_enabled = true
	win_glow.emission = Color(0.28, 0.96, 0.72)
	win_glow.emission_energy_multiplier = 2.4

	# Street plaza (z = 80..114)
	main._add_static_box(Vector3(0.0, -0.5, 97.0), Vector3(44.0, 1.0, 34.0), plaza_mat)
	# Skyscraper tower body (z = 50..78, y = 0..32m)
	main._add_static_box(Vector3(0.0, 16.0, 64.0), Vector3(38.0, 32.0, 28.0), glass_tower_mat)
	# Glowing horizontal window stripes facing the street plaza
	var stripe_win := BoxMesh.new(); stripe_win.size = Vector3(36.0, 0.35, 0.3)
	for wy in [6.0, 12.0, 18.0, 24.0, 30.0]:
		_add_mesh(main, stripe_win, Vector3(0.0, wy, 78.1), Vector3.ZERO, win_glow)
	# Skyscraper Rooftop Arena Deck (y = 32.0m, 40 enemies wait here!)
	main._add_static_box(Vector3(0.0, 31.6, 64.0), Vector3(40.0, 0.8, 30.0), ramp_mat)
	# Low rooftop safety parapets so the 40 Level-1 enemies stay on the roof
	main._add_static_box(Vector3(0.0, 32.6, 49.3), Vector3(40.0, 1.4, 0.8), wall_mat)
	main._add_static_box(Vector3(0.0, 32.6, 78.7), Vector3(40.0, 1.4, 0.8), wall_mat)
	main._add_static_box(Vector3(-19.6, 32.6, 64.0), Vector3(0.8, 1.4, 30.0), wall_mat)
	main._add_static_box(Vector3(19.6, 32.6, 64.0), Vector3(0.8, 1.4, 30.0), wall_mat)
	# 3 Glowing Hero Zipline Hook Anchors along front roof edge (easy [F] snap from street!)
	_add_hook_anchor(main, Vector3(-8.0, 34.8, 77.2), Color(0.98, 0.84, 0.16))
	_add_hook_anchor(main, Vector3(0.0, 34.8, 77.2), Color(0.28, 1.0, 0.72))
	_add_hook_anchor(main, Vector3(8.0, 34.8, 77.2), Color(0.98, 0.84, 0.16))
	# Rooftop lights & visual cue sign
	_add_light(main, Vector3(0.0, 39.0, 64.0), Color(0.85, 0.96, 1.0), 6.0, 46.0)
	_add_light(main, Vector3(0.0, 35.5, 79.0), Color(0.28, 1.0, 0.72), 4.8, 28.0)
	var zip_lbl := Label3D.new()
	zip_lbl.text = "ZIPLINE [F] — 40 GEGNER (LVL 1)"
	zip_lbl.font_size = 64
	zip_lbl.pixel_size = 0.018
	zip_lbl.modulate = Color(0.28, 1.0, 0.72)
	zip_lbl.outline_modulate = Color(0.0, 0.0, 0.0, 0.95)
	zip_lbl.outline_size = 14
	zip_lbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	zip_lbl.position = Vector3(0.0, 37.5, 77.5)
	main.level_root.add_child(zip_lbl)

static func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0: Vector2, uv1: Vector2) -> void:
	st.set_smooth_group(-1)
	st.set_uv(Vector2(uv0.x, uv0.y)); st.add_vertex(a)
	st.set_uv(Vector2(uv1.x, uv0.y)); st.add_vertex(b)
	st.set_uv(Vector2(uv1.x, uv1.y)); st.add_vertex(c)
	st.set_uv(Vector2(uv0.x, uv0.y)); st.add_vertex(a)
	st.set_uv(Vector2(uv1.x, uv1.y)); st.add_vertex(c)
	st.set_uv(Vector2(uv0.x, uv1.y)); st.add_vertex(d)

static func _add_pine_tree(main: Node, pos: Vector3, s: float = 1.0, trunk_mat: Material = null, leaf_mat: Material = null) -> void:
	var t_mat: Material = trunk_mat if trunk_mat != null else _make_mat(Color(0.32, 0.21, 0.13), 0.94, 0.0)
	var l_mat: Material = leaf_mat if leaf_mat != null else _make_mat(Color(0.11, 0.30, 0.14), 0.84, 0.0)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.28 * s
	trunk.bottom_radius = 0.42 * s
	trunk.height = 3.2 * s
	trunk.radial_segments = 8
	_add_mesh(main, trunk, pos + Vector3(0.0, 1.6 * s, 0.0), Vector3.ZERO, t_mat)
	# 3 layered alpine pine cone tiers
	for ti in range(3):
		var cone := CylinderMesh.new()
		cone.top_radius = 0.08 * s
		cone.bottom_radius = (2.3 - float(ti) * 0.55) * s
		cone.height = (3.4 - float(ti) * 0.45) * s
		cone.radial_segments = 8
		_add_mesh(main, cone, pos + Vector3(0.0, (3.8 + float(ti) * 2.05) * s, 0.0), Vector3.ZERO, l_mat)

static func _add_brazier(main: Node, pos: Vector3) -> void:
	var iron := _make_mat(Color(0.16, 0.16, 0.18), 0.55, 0.75)
	var ember := StandardMaterial3D.new()
	ember.albedo_color = Color(1.0, 0.45, 0.08)
	ember.emission_enabled = true
	ember.emission = Color(1.0, 0.45, 0.08)
	ember.emission_energy_multiplier = 3.2
	var stand := CylinderMesh.new()
	stand.top_radius = 0.45
	stand.bottom_radius = 0.30
	stand.height = 1.15
	stand.radial_segments = 8
	_add_mesh(main, stand, pos + Vector3(0.0, 0.58, 0.0), Vector3.ZERO, iron)
	var coal := SphereMesh.new()
	coal.radius = 0.34
	coal.height = 0.38
	_add_mesh(main, coal, pos + Vector3(0.0, 1.22, 0.0), Vector3.ZERO, ember)
	_add_light(main, pos + Vector3(0.0, 1.85, 0.0), Color(1.0, 0.52, 0.14), 3.4, 16.0)

static func add_map_details(main: Node, lvl: String) -> void:
	var conc_src: StandardMaterial3D = main.concrete_mat_pbr if "concrete_mat_pbr" in main else null
	var wood_mat := _make_mat(Color(0.42, 0.28, 0.16), 0.88, 0.02)
	var dark_metal := _make_mat(Color(0.18, 0.20, 0.22), 0.45, 0.78)
	var stone_mat := _make_mat(Color(0.50, 0.52, 0.50), 0.82, 0.04, conc_src, 0.22)
	var drum_mat := _make_mat(Color(0.76, 0.16, 0.12), 0.52, 0.35)
	var yellow_mat := _make_mat(Color(0.95, 0.76, 0.10), 0.52, 0.12)
	var leaf_alpine := _make_mat(Color(0.10, 0.28, 0.15), 0.84, 0.0)
	var leaf_lush := _make_mat(Color(0.14, 0.38, 0.14), 0.82, 0.0)
	var trunk_mat := _make_mat(Color(0.30, 0.19, 0.11), 0.94, 0.0)

	match lvl:
		"castle":
			# Alpine pine trees framing the courtyard + stone fountain + flickering braziers!
			for tpos in [
				Vector3(-24, 0, -28), Vector3(24, 0, -28), Vector3(-26, 0, -10), Vector3(26, 0, -10),
				Vector3(-22, 0, 12), Vector3(22, 0, 12), Vector3(-28, 0, 28), Vector3(28, 0, 28),
				Vector3(-16, 0, 36), Vector3(16, 0, 36), Vector3(-18, 0, -34), Vector3(18, 0, -34),
			]:
				_add_pine_tree(main, tpos, randf_range(0.95, 1.55), trunk_mat, leaf_alpine)
			# Courtyard stone fountain
			var basin := CylinderMesh.new(); basin.top_radius = 4.2; basin.bottom_radius = 4.5; basin.height = 0.85; basin.radial_segments = 12
			_add_mesh(main, basin, Vector3(0, 0.42, -6), Vector3.ZERO, stone_mat)
			var water_mat := _make_mat(Color(0.14, 0.48, 0.68), 0.08, 0.18)
			var water := CylinderMesh.new(); water.top_radius = 3.6; water.bottom_radius = 3.6; water.height = 0.2; water.radial_segments = 12
			_add_mesh(main, water, Vector3(0, 0.82, -6), Vector3.ZERO, water_mat)
			var spire := CylinderMesh.new(); spire.top_radius = 0.35; spire.bottom_radius = 0.72; spire.height = 2.8; spire.radial_segments = 10
			_add_mesh(main, spire, Vector3(0, 1.9, -6), Vector3.ZERO, stone_mat)
			# Torch braziers lining the main castle approach
			for bz in [-26.0, -12.0, 8.0, 24.0]:
				_add_brazier(main, Vector3(-11.0, 0.0, bz))
				_add_brazier(main, Vector3(11.0, 0.0, bz))

		"forest":
			# Dense extra pine & bush clusters + fallen mossy logs + warm campfire!
			for tpos in [
				Vector3(-18, 0, -40), Vector3(18, 0, -40), Vector3(-28, 0, -24), Vector3(28, 0, -24),
				Vector3(-14, 0, -18), Vector3(14, 0, -18), Vector3(-24, 0, -2), Vector3(24, 0, -2),
				Vector3(-16, 0, 14), Vector3(16, 0, 14), Vector3(-26, 0, 26), Vector3(26, 0, 26),
				Vector3(-10, 0, 36), Vector3(10, 0, 36), Vector3(-30, 0, 10), Vector3(30, 0, 10),
			]:
				_add_pine_tree(main, tpos, randf_range(0.9, 1.65), trunk_mat, leaf_lush)
			# Low fern / bush clusters
			for bpos in [
				Vector3(-8, 0, -28), Vector3(9, 0, -22), Vector3(-12, 0, 4), Vector3(11, 0, 12),
				Vector3(-6, 0, 24), Vector3(8, 0, 30), Vector3(-20, 0, -12), Vector3(19, 0, 2),
			]:
				var bush := SphereMesh.new(); bush.radius = randf_range(0.9, 1.45); bush.height = randf_range(1.1, 1.6)
				_add_mesh(main, bush, bpos + Vector3(0, 0.45, 0), Vector3.ZERO, leaf_lush)
			# Fallen mossy logs
			var log_m := CylinderMesh.new(); log_m.top_radius = 0.48; log_m.bottom_radius = 0.54; log_m.height = 6.2; log_m.radial_segments = 8
			_add_mesh(main, log_m, Vector3(-7.5, 0.45, -8.0), Vector3(0, 24, 90), trunk_mat)
			_add_mesh(main, log_m, Vector3(8.5, 0.45, 16.0), Vector3(0, -32, 90), trunk_mat)
			_add_brazier(main, Vector3(0.0, 0.0, 4.0))

		"lobby":
			# Sleek emerald planters with trimmed shrubs + security turnstile counters (all destructible!)
			var planter_mat := _make_mat(Color(0.14, 0.16, 0.15), 0.35, 0.55)
			for pz in [-32.0, -12.0, 8.0, 28.0]:
				for px in [-20.0, 20.0]:
					main._add_destructible_box(Vector3(px, 0.45, pz), Vector3(2.8, 0.9, 1.8), planter_mat, 85.0)
					main._add_destructible_box(Vector3(px, 1.15, pz), Vector3(2.3, 0.75, 1.3), leaf_alpine, 35.0)
			# Security desk island near lobby entrance
			main._add_destructible_box(Vector3(0, 0.55, 36.0), Vector3(7.0, 1.1, 1.8), planter_mat, 110.0)

		"warehouse":
			# Cargo pallets, oil drums & yellow hazard safety strips
			for pz in [-28.0, -12.0, 6.0, 22.0]:
				for px in [-18.0, 18.0]:
					var crate := BoxMesh.new(); crate.size = Vector3(2.1, 1.6, 2.1)
					_add_mesh(main, crate, Vector3(px, 0.8, pz), Vector3(0, randf_range(-12, 12), 0), wood_mat)
					var drum := CylinderMesh.new(); drum.top_radius = 0.44; drum.bottom_radius = 0.44; drum.height = 1.2
					_add_mesh(main, drum, Vector3(px + (2.0 if px < 0 else -2.0), 0.6, pz + 0.6), Vector3.ZERO, drum_mat)
			var stripe := BoxMesh.new(); stripe.size = Vector3(14.0, 0.04, 0.35)
			_add_mesh(main, stripe, Vector3(0, 0.03, 18.0), Vector3.ZERO, yellow_mat)
			_add_mesh(main, stripe, Vector3(0, 0.03, -18.0), Vector3.ZERO, yellow_mat)

		"city":
			# Parked 3D cars + glowing streetlamps along the avenue!
			_add_parked_car(main, Vector3(-14.0, 0.0, -24.0), 0.12, Color(0.82, 0.16, 0.14))
			_add_parked_car(main, Vector3(14.0, 0.0, -10.0), PI - 0.10, Color(0.95, 0.76, 0.12))
			_add_parked_car(main, Vector3(-14.0, 0.0, 14.0), 0.05, Color(0.18, 0.36, 0.68))
			_add_parked_car(main, Vector3(14.0, 0.0, 26.0), PI + 0.08, Color(0.86, 0.88, 0.90))
			for lz in [-30.0, -6.0, 18.0]:
				for lx in [-20.0, 20.0]:
					var pole := CylinderMesh.new(); pole.top_radius = 0.14; pole.bottom_radius = 0.18; pole.height = 7.5
					_add_mesh(main, pole, Vector3(lx, 3.75, lz), Vector3.ZERO, dark_metal)
					_add_light(main, Vector3(lx * 0.88, 7.6, lz), Color(0.75, 0.88, 1.0), 4.0, 22.0)

			# Real Downtown City MegaKit buildings framing both sides of the avenue!
			var b_lg: PackedScene = load("res://assets/city/building_large.scn")
			var b_md: PackedScene = load("res://assets/city/building_medium.scn")
			var b_sm: PackedScene = load("res://assets/city/building_small.scn")
			var b_pl: PackedScene = load("res://assets/city/planter.scn")
			var b_bo: PackedScene = load("res://assets/city/bollard.scn")
			var b_ac: PackedScene = load("res://assets/city/ac_unit.scn")
			var placements := [
				[b_lg, Vector3(-39.0, 0.0, -34.0), 90.0],
				[b_md, Vector3(-37.0, 0.0, -8.0), 90.0],
				[b_sm, Vector3(-36.0, 0.0, 18.0), 90.0],
				[b_md, Vector3(37.0, 0.0, -30.0), -90.0],
				[b_lg, Vector3(39.0, 0.0, -2.0), -90.0],
				[b_sm, Vector3(36.0, 0.0, 26.0), -90.0],
			]
			for pl in placements:
				if pl[0] != null:
					var bi := (pl[0] as PackedScene).instantiate() as Node3D
					bi.position = pl[1]
					bi.rotation_degrees = Vector3(0.0, float(pl[2]), 0.0)
					main.level_root.add_child(bi)
					_add_scene_collision(bi, 1)
			# Sidewalk planters, bollards & AC units for grounded street realism
			for pz in [-28.0, -14.0, 4.0, 20.0]:
				for sx in [-22.0, 22.0]:
					if b_pl != null:
						var pi := b_pl.instantiate() as Node3D
						pi.position = Vector3(sx, 0.0, pz)
						main.level_root.add_child(pi)
						_add_scene_collision(pi, 1)
					if b_bo != null:
						var boi := b_bo.instantiate() as Node3D
						boi.position = Vector3(sx * 0.86, 0.0, pz + 3.2)
						main.level_root.add_child(boi)
						_add_scene_collision(boi, 1)
					if b_ac != null and pz in [-14.0, 4.0]:
						var aci := b_ac.instantiate() as Node3D
						aci.position = Vector3(sx * 1.18, 0.0, pz - 2.0)
						aci.rotation_degrees = Vector3(0.0, 90.0 if sx < 0.0 else -90.0, 0.0)
						main.level_root.add_child(aci)
						_add_scene_collision(aci, 1)

		"cave":
			# Glowing crystal clusters & hanging ceiling stalactites
			var cry_cyan := StandardMaterial3D.new()
			cry_cyan.albedo_color = Color(0.18, 0.92, 1.0)
			cry_cyan.emission_enabled = true
			cry_cyan.emission = Color(0.18, 0.92, 1.0)
			cry_cyan.emission_energy_multiplier = 2.6
			var cry_viol := StandardMaterial3D.new()
			cry_viol.albedo_color = Color(0.78, 0.28, 1.0)
			cry_viol.emission_enabled = true
			cry_viol.emission = Color(0.78, 0.28, 1.0)
			cry_viol.emission_energy_multiplier = 2.4
			for ci in range(10):
				var cx: float = (-18.0 if ci % 2 == 0 else 18.0) + randf_range(-4, 4)
				var cz: float = -36.0 + float(ci) * 8.0
				var ch: float = randf_range(2.2, 3.8)
				main._add_destructible_box(Vector3(cx, ch * 0.5, cz), Vector3(1.1, ch, 1.1), cry_cyan if ci % 2 == 0 else cry_viol, 55.0)
				var sh: float = randf_range(3.5, 6.0)
				main._add_destructible_box(Vector3(cx * 0.7, 17.5, cz), Vector3(1.4, sh, 1.4), stone_mat, 75.0)

		"cellar":
			# Warm candle lanterns & stacked oak wine barrels
			for bz in [-30.0, -10.0, 10.0, 30.0]:
				_add_brazier(main, Vector3(-14.0, 0.0, bz))
				_add_brazier(main, Vector3(14.0, 0.0, bz))
				var brl := CylinderMesh.new(); brl.top_radius = 1.05; brl.bottom_radius = 1.05; brl.height = 1.65; brl.radial_segments = 12
				_add_mesh(main, brl, Vector3(-22.0, 0.82, bz + 3.0), Vector3(0, 0, 90), wood_mat)
				_add_mesh(main, brl, Vector3(22.0, 0.82, bz - 3.0), Vector3(0, 0, 90), wood_mat)

		"subway":
			# Platform benches & glowing yellow ticket kiosks
			var bench := BoxMesh.new(); bench.size = Vector3(1.1, 0.55, 3.6)
			var kiosk := BoxMesh.new(); kiosk.size = Vector3(1.4, 2.2, 1.8)
			for bz in [-26.0, -4.0, 18.0]:
				for sx in [-24.0, 24.0]:
					_add_mesh(main, bench, Vector3(sx, 6.85, bz), Vector3.ZERO, wood_mat)
					_add_mesh(main, kiosk, Vector3(sx * 1.12, 7.6, bz + 6.5), Vector3.ZERO, yellow_mat)

		"spiral":
			# Entrance warning bollards & glowing emerald crown beacon at top of tower!
			for bx in [-4.5, 4.5]:
				var bol := CylinderMesh.new(); bol.top_radius = 0.22; bol.bottom_radius = 0.24; bol.height = 1.15
				_add_mesh(main, bol, Vector3(15.0 + bx, 0.58, 0.0), Vector3.ZERO, yellow_mat)
			var beacon_mat := StandardMaterial3D.new()
			beacon_mat.albedo_color = Color(0.28, 1.0, 0.72)
			beacon_mat.emission_enabled = true
			beacon_mat.emission = Color(0.28, 1.0, 0.72)
			beacon_mat.emission_energy_multiplier = 3.5
			var b_sph := SphereMesh.new(); b_sph.radius = 2.2; b_sph.height = 4.4
			_add_mesh(main, b_sph, Vector3(0.0, 61.0, 0.0), Vector3.ZERO, beacon_mat)
			_add_light(main, Vector3(0.0, 61.0, 0.0), Color(0.28, 1.0, 0.72), 6.5, 52.0)

			# --- ENVIRONMENTAL STORYTELLING & FLOOR LANDMARKS ---
			_add_spiral_storytelling(main, wood_mat, dark_metal, stone_mat, yellow_mat)

static func _spiral_pt(u: float, rad_off: float = 0.0) -> Dictionary:
	var ang: float = -u * 5.0 * TAU
	var y: float = u * 50.0
	var r: float = 15.5 + rad_off
	return {"pos": Vector3(cos(ang) * r, y, sin(ang) * r), "yaw": -ang, "ang": ang}

static func _add_spiral_storytelling(main: Node, wood_mat: Material, dark_metal: Material, stone_mat: Material, yellow_mat: Material) -> void:
	# ETAGE 1 LANDMARK: Abandoned Moving Van with open tailgate, scattered boxes & blood trail to stairwell!
	var f1 := _spiral_pt(0.09, 2.2)
	var van := Node3D.new()
	van.position = f1["pos"]
	van.rotation = Vector3(0.0, f1["yaw"] + 0.12, 0.0)
	main.level_root.add_child(van)
	var white_mat := _make_mat(Color(0.86, 0.85, 0.82), 0.52, 0.18)
	var glass_mat := _make_mat(Color(0.10, 0.16, 0.22), 0.10, 0.72)
	var wheel_mat := _make_mat(Color(0.08, 0.08, 0.09), 0.88, 0.04)
	# Cargo box
	var cbox := BoxMesh.new(); cbox.size = Vector3(2.55, 2.65, 5.4)
	var cmi := MeshInstance3D.new(); cmi.mesh = cbox; cmi.position = Vector3(0, 1.85, 0.4); cmi.material_override = white_mat; van.add_child(cmi)
	var csb := StaticBody3D.new(); csb.collision_layer = 1; csb.collision_mask = 0
	var ccs := CollisionShape3D.new(); var cbs := BoxShape3D.new(); cbs.size = Vector3(2.55, 2.65, 5.4); ccs.shape = cbs; ccs.position = Vector3(0, 1.85, 0.4)
	csb.add_child(ccs); van.add_child(csb)
	# Cab
	var cab := BoxMesh.new(); cab.size = Vector3(2.35, 2.0, 2.1)
	var cab_mi := MeshInstance3D.new(); cab_mi.mesh = cab; cab_mi.position = Vector3(0, 1.45, -3.2); cab_mi.material_override = white_mat; van.add_child(cab_mi)
	var ws := BoxMesh.new(); ws.size = Vector3(2.1, 0.85, 0.12)
	var ws_mi := MeshInstance3D.new(); ws_mi.mesh = ws; ws_mi.position = Vector3(0, 1.88, -4.22); ws_mi.material_override = glass_mat; van.add_child(ws_mi)
	# Open tilted rear loading ramp!
	var ramp_m := BoxMesh.new(); ramp_m.size = Vector3(2.2, 0.12, 2.6)
	var ramp_mi := MeshInstance3D.new(); ramp_mi.mesh = ramp_m; ramp_mi.position = Vector3(0, 0.55, 4.15); ramp_mi.rotation_degrees = Vector3(24, 0, 0); ramp_mi.material_override = dark_metal; van.add_child(ramp_mi)
	# 4 Wheels
	var w_cyl := CylinderMesh.new(); w_cyl.top_radius = 0.42; w_cyl.bottom_radius = 0.42; w_cyl.height = 0.30; w_cyl.radial_segments = 10
	for wx in [-1.18, 1.18]:
		for wz in [-2.8, 1.9]:
			var wmi := MeshInstance3D.new(); wmi.mesh = w_cyl; wmi.position = Vector3(wx, 0.42, wz); wmi.rotation_degrees = Vector3(0, 0, 90); wmi.material_override = wheel_mat; van.add_child(wmi)
	# Scattered moving boxes + crimson blood trail leading toward central stairwell core!
	for bi in range(4):
		var bx := BoxMesh.new(); bx.size = Vector3(0.95, 0.72, 0.85)
		var bmi := MeshInstance3D.new(); bmi.mesh = bx; bmi.position = Vector3(-1.8 + float(bi) * 0.9, 0.36, 4.8 + float(bi % 2) * 0.9); bmi.rotation_degrees = Vector3(0, 22.0 * float(bi), 0); bmi.material_override = wood_mat; van.add_child(bmi)
	var blood_mat := StandardMaterial3D.new()
	blood_mat.albedo_color = Color(0.42, 0.03, 0.04)
	blood_mat.roughness = 0.22
	blood_mat.metallic = 0.15
	for ti in range(5):
		var bspot := CylinderMesh.new(); bspot.top_radius = 0.42 - float(ti) * 0.04; bspot.bottom_radius = 0.45; bspot.height = 0.03; bspot.radial_segments = 10
		var smi := MeshInstance3D.new(); smi.mesh = bspot; smi.position = Vector3(-2.6 - float(ti) * 0.75, 0.04, 3.6 - float(ti) * 0.45); smi.material_override = blood_mat; van.add_child(smi)

	# ETAGE 2 LANDMARK: Bright Yellow Crane/Tow Truck with angled boom & orange strobe beacon!
	var f2 := _spiral_pt(0.42, 2.35)
	var crane := Node3D.new()
	crane.position = f2["pos"]
	crane.rotation = Vector3(0.0, f2["yaw"] - 0.18, 0.0)
	main.level_root.add_child(crane)
	var cr_body := BoxMesh.new(); cr_body.size = Vector3(2.4, 1.8, 5.2)
	var cb_mi := MeshInstance3D.new(); cb_mi.mesh = cr_body; cb_mi.position = Vector3(0, 1.25, 0); cb_mi.material_override = yellow_mat; crane.add_child(cb_mi)
	var cr_sb := StaticBody3D.new(); cr_sb.collision_layer = 1; cr_sb.collision_mask = 0
	var cr_cs := CollisionShape3D.new(); var cr_bs := BoxShape3D.new(); cr_bs.size = Vector3(2.4, 1.8, 5.2); cr_cs.shape = cr_bs; cr_cs.position = Vector3(0, 1.25, 0)
	cr_sb.add_child(cr_cs); crane.add_child(cr_sb)
	# Angled steel crane boom towering upward as a clear visual landmark
	var boom := BoxMesh.new(); boom.size = Vector3(0.55, 0.55, 6.2)
	var boom_mi := MeshInstance3D.new(); boom_mi.mesh = boom; boom_mi.position = Vector3(0, 3.4, 1.5); boom_mi.rotation_degrees = Vector3(-38, 0, 0); boom_mi.material_override = yellow_mat; crane.add_child(boom_mi)
	var strobe_mat := StandardMaterial3D.new()
	strobe_mat.albedo_color = Color(1.0, 0.55, 0.08)
	strobe_mat.emission_enabled = true
	strobe_mat.emission = Color(1.0, 0.55, 0.08)
	strobe_mat.emission_energy_multiplier = 4.2
	var strobe := SphereMesh.new(); strobe.radius = 0.28; strobe.height = 0.42
	var st_mi := MeshInstance3D.new(); st_mi.mesh = strobe; st_mi.position = Vector3(0, 2.38, -1.6); st_mi.material_override = strobe_mat; crane.add_child(st_mi)
	_add_light(main, f2["pos"] + Vector3(0, 3.0, 0), Color(1.0, 0.62, 0.14), 4.6, 20.0)

	# ETAGE 3 LANDMARK: Collapsed Ventilation Shaft + Survivor Camp (sleeping bags + flickering generator!)
	var f3 := _spiral_pt(0.72, -2.1)
	var camp := Node3D.new()
	camp.position = f3["pos"]
	camp.rotation = Vector3(0.0, f3["yaw"], 0.0)
	main.level_root.add_child(camp)
	# Collapsed metallic air duct lying diagonally on deck
	var duct := BoxMesh.new(); duct.size = Vector3(1.5, 1.15, 5.2)
	var duct_mi := MeshInstance3D.new(); duct_mi.mesh = duct; duct_mi.position = Vector3(-1.8, 0.58, 0.2); duct_mi.rotation_degrees = Vector3(4, 24, 10); duct_mi.material_override = stone_mat; camp.add_child(duct_mi)
	# 2 Sleeping bags
	var bag1_mat := _make_mat(Color(0.16, 0.42, 0.66), 0.85, 0.0)
	var bag2_mat := _make_mat(Color(0.68, 0.22, 0.18), 0.85, 0.0)
	var bag_m := BoxMesh.new(); bag_m.size = Vector3(0.95, 0.22, 2.1)
	var b1 := MeshInstance3D.new(); b1.mesh = bag_m; b1.position = Vector3(1.2, 0.12, -1.1); b1.rotation_degrees = Vector3(0, 14, 0); b1.material_override = bag1_mat; camp.add_child(b1)
	var b2 := MeshInstance3D.new(); b2.mesh = bag_m; b2.position = Vector3(2.2, 0.12, 0.4); b2.rotation_degrees = Vector3(0, -18, 0); b2.material_override = bag2_mat; camp.add_child(b2)
	# Emergency generator (Notstromaggregat) with warm camp glow
	var gen := BoxMesh.new(); gen.size = Vector3(1.15, 0.92, 0.82)
	var gen_mi := MeshInstance3D.new(); gen_mi.mesh = gen; gen_mi.position = Vector3(0.6, 0.46, 1.8); gen_mi.material_override = yellow_mat; camp.add_child(gen_mi)
	var gen_lamp := SphereMesh.new(); gen_lamp.radius = 0.18; gen_lamp.height = 0.36
	var gl_mi := MeshInstance3D.new(); gl_mi.mesh = gen_lamp; gl_mi.position = Vector3(0.6, 1.12, 1.8); gl_mi.material_override = strobe_mat; camp.add_child(gl_mi)
	_add_light(main, f3["pos"] + Vector3(0.6, 2.1, 1.8), Color(1.0, 0.72, 0.26), 4.2, 18.0)

	# ETAGE 8-10: Death Zone red warning braziers & heavy roadblocks!
	for d_u in [0.76, 0.86, 0.95]:
		var dp := _spiral_pt(d_u, 0.0)
		_add_brazier(main, dp["pos"] + Vector3(0.0, 0.0, 0.0))

	# ROOF LANDMARK: Giant Glowing Neon Rooftop Sign ("SCHWARZ") above Helipad
	var roof_sign := Label3D.new()
	roof_sign.text = "SCHWARZ"
	roof_sign.font_size = 180
	roof_sign.pixel_size = 0.052
	roof_sign.modulate = Color(0.28, 1.0, 0.76, 1.0)
	roof_sign.outline_modulate = Color(0.02, 0.12, 0.10, 0.95)
	roof_sign.outline_size = 24
	roof_sign.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	roof_sign.position = Vector3(0.0, 57.5, 0.0)
	main.level_root.add_child(roof_sign)
	var pole_m := CylinderMesh.new(); pole_m.top_radius = 0.35; pole_m.bottom_radius = 0.45; pole_m.height = 10.0
	_add_mesh(main, pole_m, Vector3(0.0, 54.0, 0.0), Vector3.ZERO, dark_metal)

static func _add_solid(main: Node, sz: Vector3, pos: Vector3, mat: Material) -> void:
	var bm := BoxMesh.new()
	bm.size = sz
	_add_mesh(main, bm, pos, Vector3.ZERO, mat)
	var sb := StaticBody3D.new()
	sb.collision_layer = 1
	sb.collision_mask = 0
	sb.position = pos
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = sz
	cs.shape = bs
	sb.add_child(cs)
	main.level_root.add_child(sb)

# ─────────────────────────────────────────────────────────────────────────────
# WAREHOUSE RAVE ("warehouse_rave") — Industrial Hall, Animated LED Ceiling
# Screen, DJ Booth + Animated 3D Hologram Sculpture, 14 Sweeping Color Lasers!
# ─────────────────────────────────────────────────────────────────────────────
static func _build_warehouse_rave(main: Node) -> void:
	_set_env(main, Color(0.015, 0.015, 0.028), Color(0.14, 0.12, 0.24), 0.34, Color(0.5, 0.6, 1.0), 0.0, 1.15)
	var concrete_m := _make_mat(Color(0.14, 0.15, 0.18), 0.42, 0.18, main.concrete_mat_pbr, 0.24)
	var wall_m := _make_mat(Color(0.11, 0.12, 0.15), 0.80, 0.12, main.concrete_mat_pbr, 0.20)
	var steel_m := _make_mat(Color(0.20, 0.22, 0.26), 0.34, 0.82)
	var booth_m := _make_mat(Color(0.09, 0.10, 0.13), 0.28, 0.72)

	var w := 64.0; var l := 84.0; var h := 19.0
	# Industrial floor, walls & high roof
	main._add_static_box(Vector3(0, -1, 0), Vector3(w, 2, l), concrete_m)
	main._add_static_box(Vector3(0, h + 0.5, 0), Vector3(w, 1.5, l), wall_m)
	main._add_static_box(Vector3(-w * 0.5, h * 0.5, 0), Vector3(2.0, h, l), wall_m)
	main._add_static_box(Vector3(w * 0.5, h * 0.5, 0), Vector3(2.0, h, l), wall_m)
	main._add_static_box(Vector3(0, h * 0.5, -l * 0.5), Vector3(w, h, 2.0), wall_m)
	main._add_static_box(Vector3(0, h * 0.5, l * 0.5), Vector3(w, h, 2.0), wall_m)

	# Side concrete industrial columns & 2nd-floor steel galleries (matches reference warehouse!)
	for side in [-1.0, 1.0]:
		main._add_destructible_box(Vector3(side * 25.0, 5.8, -2.0), Vector3(9.0, 0.75, 68.0), steel_m, 180.0)
		for cz in [-28.0, -14.0, 0.0, 14.0, 28.0]:
			main._add_destructible_box(Vector3(side * 20.5, 9.0, cz), Vector3(1.4, 18.0, 1.4), wall_m, 220.0)
		for az in [-26.0, -4.0, 18.0]:
			_add_hook_anchor(main, Vector3(side * 21.5, 7.6, az), Color(0.18, 0.78, 1.0) if side < 0 else Color(0.62, 0.24, 1.0))

	# Overhead steel truss beams
	for tz in [-30.0, -14.0, 2.0, 18.0, 32.0]:
		main._add_static_box(Vector3(0.0, h - 1.2, tz), Vector3(w - 2.0, 0.7, 0.9), steel_m, false)

	# Destructible dancefloor cover crates & speaker stacks
	for cp in [
		[Vector3(-9.5, 1.1, 14.0), Vector3(3.4, 2.2, 2.2)],
		[Vector3(9.5, 1.1, 14.0), Vector3(3.4, 2.2, 2.2)],
		[Vector3(-12.0, 1.2, -4.0), Vector3(3.8, 2.4, 2.6)],
		[Vector3(12.0, 1.2, -4.0), Vector3(3.8, 2.4, 2.6)],
		[Vector3(0.0, 0.95, 2.0), Vector3(5.2, 1.9, 1.8)],
	]:
		main._add_destructible_box(cp[0], cp[1], booth_m, 120.0)

	# Elevated DJ Stage & Booth at -Z end
	main._add_static_box(Vector3(0.0, 0.75, -31.5), Vector3(24.0, 1.5, 9.5), steel_m)
	main._add_destructible_box(Vector3(0.0, 2.35, -28.4), Vector3(7.6, 1.7, 1.6), booth_m, 140.0)
	# Glowing neon front strip on DJ desk
	var dj_neon := StandardMaterial3D.new()
	dj_neon.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dj_neon.albedo_color = Color(0.18, 0.94, 1.0)
	dj_neon.emission_enabled = true
	dj_neon.emission = Color(0.18, 0.94, 1.0)
	dj_neon.emission_energy_multiplier = 3.0
	_add_mesh(main, BoxMesh.new(), Vector3(0.0, 2.4, -27.55), Vector3.ZERO, dj_neon).scale = Vector3(7.2, 0.22, 0.08)
	# Giant speaker stacks flanking the DJ booth
	for sx in [-10.0, 10.0]:
		main._add_destructible_box(Vector3(sx, 4.2, -31.0), Vector3(3.2, 5.4, 2.8), booth_m, 150.0)
		for wy in [2.7, 4.2, 5.7]:
			_add_mesh(main, CylinderMesh.new(), Vector3(sx, wy, -29.55), Vector3(90, 0, 0), steel_m).scale = Vector3(1.15, 0.08, 1.15)

	# HUGE Animated LED Ceiling Screen ("Deckenleinwand")
	var ceil_screen := MeshInstance3D.new()
	ceil_screen.name = "RaveCeilingScreen"
	var c_plane := PlaneMesh.new()
	c_plane.size = Vector2(36.0, 56.0)
	ceil_screen.mesh = c_plane
	ceil_screen.position = Vector3(0.0, h - 1.75, -2.0)
	ceil_screen.rotation_degrees = Vector3(180.0, 0.0, 0.0) # Face straight down onto the dance floor!
	var c_smat := ShaderMaterial.new()
	c_smat.shader = load("res://assets/shaders/rave_ceiling.gdshader")
	var vortex_tex := _load_rave_tex("res://assets/textures/rave/rave_ceiling_vortex.png")
	if vortex_tex != null:
		c_smat.set_shader_parameter("vortex_tex", vortex_tex)
	ceil_screen.material_override = c_smat
	ceil_screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	main.level_root.add_child(ceil_screen)

	# Longitudinal steel truss girder cutting cleanly down the center of the ceiling vortex screen!
	main._add_static_box(Vector3(0.0, h - 1.55, -2.0), Vector3(1.1, 0.55, 58.0), steel_m, false)
	main._add_static_box(Vector3(-18.2, h - 1.55, -2.0), Vector3(0.95, 0.65, 58.0), steel_m, false)
	main._add_static_box(Vector3(18.2, h - 1.55, -2.0), Vector3(0.95, 0.65, 58.0), steel_m, false)

	# Self-contained animator node (sweeping lasers + DJ Titan stage screen + 3D hologram + beat lights)
	var ctrl_script: GDScript = load("res://scripts/WarehouseRaveController.gd") as GDScript
	var ctrl := ctrl_script.new() as Node3D
	ctrl.name = "WarehouseRaveController"
	main.level_root.add_child(ctrl)

	# GIANT Backlit LED Stage Wall behind the DJ showing the chrome Titan from the reference video!
	var tex_calm := _load_rave_tex("res://assets/textures/rave/rave_stage_titan_calm.png")
	var tex_spark := _load_rave_tex("res://assets/textures/rave/rave_stage_titan.png")
	if tex_calm != null or tex_spark != null:
		var use_tex: Texture2D = tex_calm if tex_calm != null else tex_spark
		var stage_wall := MeshInstance3D.new()
		stage_wall.name = "RaveStageTitanScreen"
		var sw_m := QuadMesh.new()
		sw_m.size = Vector2(28.0, 14.5)
		stage_wall.mesh = sw_m
		stage_wall.position = Vector3(0.0, 8.2, -37.2)
		var sw_mat := StandardMaterial3D.new()
		sw_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sw_mat.albedo_texture = use_tex
		sw_mat.emission_enabled = true
		sw_mat.emission = Color.WHITE
		sw_mat.emission_texture = use_tex
		sw_mat.emission_energy_multiplier = 1.65
		stage_wall.material_override = sw_mat
		stage_wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		main.level_root.add_child(stage_wall)
		ctrl.set("stage_screen_mat", sw_mat)
		ctrl.set("stage_tex_calm", tex_calm)
		ctrl.set("stage_tex_spark", tex_spark)
		# Also give the DJ booth front panel the matching vortex glow!
		var dj_front := MeshInstance3D.new()
		var dj_qm := QuadMesh.new()
		dj_qm.size = Vector2(7.3, 1.45)
		dj_front.mesh = dj_qm
		dj_front.position = Vector3(0.0, 2.35, -27.52)
		var dj_fm := StandardMaterial3D.new()
		dj_fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dj_fm.albedo_texture = vortex_tex if vortex_tex != null else use_tex
		dj_fm.emission_enabled = true
		dj_fm.emission_texture = vortex_tex if vortex_tex != null else use_tex
		dj_fm.emission_energy_multiplier = 2.0
		dj_front.material_override = dj_fm
		main.level_root.add_child(dj_front)

	# Put the glowing 3D gyroscope sculpture cleanly OFF to the flanks / removed from the Titan's face!
	var holo_root := Node3D.new()
	holo_root.position = Vector3(0.0, 7.4, -36.0)
	holo_root.visible = (tex_calm == null and tex_spark == null) # Only shown as fallback if Titan screen texture is missing!
	main.level_root.add_child(holo_root)
	ctrl.set("holo_root", holo_root)

	var ring_cols := [
		Color(0.10, 0.94, 1.0),
		Color(1.0, 0.16, 0.72),
		Color(0.26, 1.0, 0.56),
	]
	var ring_radii := [4.8, 3.6, 2.5]
	var rings_arr: Array[Node3D] = []
	for ri in range(3):
		var rm := StandardMaterial3D.new()
		rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		rm.albedo_color = ring_cols[ri]
		rm.emission_enabled = true
		rm.emission = ring_cols[ri]
		rm.emission_energy_multiplier = 3.2
		var torus := TorusMesh.new()
		torus.inner_radius = ring_radii[ri] - 0.16
		torus.outer_radius = ring_radii[ri]
		torus.rings = 40
		torus.ring_segments = 12
		var rmi := MeshInstance3D.new()
		rmi.mesh = torus
		rmi.material_override = rm
		rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holo_root.add_child(rmi)
		rings_arr.append(rmi)
	ctrl.set("holo_rings", rings_arr)

	# Pulsing central crystal core inside the gyroscope rings
	var core_mi := MeshInstance3D.new()
	var core_sph := SphereMesh.new()
	core_sph.radius = 1.45
	core_sph.height = 2.9
	core_sph.radial_segments = 8
	core_sph.rings = 4 # Crisp faceted geometric crystal look!
	core_mi.mesh = core_sph
	var core_mat := StandardMaterial3D.new()
	core_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	core_mat.albedo_color = Color(1.0, 0.78, 0.18)
	core_mat.emission_enabled = true
	core_mat.emission = Color(1.0, 0.52, 0.14)
	core_mat.emission_energy_multiplier = 3.4
	core_mi.material_override = core_mat
	core_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holo_root.add_child(core_mi)
	ctrl.set("holo_core", core_mi)

	# 14 Sweeping Laser Fans (Ice-Blue, Electric Violet & Red matching reference video!)
	var laser_palette := [
		Color(0.18, 0.78, 1.0, 0.68),  # Ice Blue
		Color(0.54, 0.24, 1.0, 0.68),  # Electric Violet
		Color(0.14, 0.92, 1.0, 0.68),  # Cyan
		Color(1.0, 0.16, 0.26, 0.62),  # Stage Red
		Color(0.42, 0.56, 1.0, 0.68),  # Cobalt Blue
		Color(0.76, 0.22, 1.0, 0.68),  # Ultraviolet
	]
	var lasers_arr: Array[Dictionary] = []
	for li in range(14):
		var col: Color = laser_palette[li % laser_palette.size()]
		var lmat := StandardMaterial3D.new()
		lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		lmat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		lmat.albedo_color = col
		lmat.emission_enabled = true
		lmat.emission = Color(col.r, col.g, col.b)
		lmat.emission_energy_multiplier = 2.8

		var piv := Node3D.new()
		var from_stage: bool = (li < 6)
		var lx: float = lerpf(-16.0, 16.0, float(li) / 5.0) if from_stage else ((-26.0 if li % 2 == 0 else 26.0))
		var ly: float = 11.5 if from_stage else (h - 1.6)
		var lz: float = -34.0 if from_stage else (-22.0 + float((li - 6) / 2) * 18.0)
		piv.position = Vector3(lx, ly, lz)
		main.level_root.add_child(piv)

		var beam := MeshInstance3D.new()
		var bm := CylinderMesh.new()
		bm.top_radius = 0.055
		bm.bottom_radius = 0.085
		bm.height = 68.0
		bm.radial_segments = 6
		beam.mesh = bm
		beam.material_override = lmat
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		beam.position = Vector3(0.0, 0.0, 34.0) # Projects outward from pivot along +Z!
		piv.add_child(beam)

		lasers_arr.append({
			"pivot": piv,
			"phase": float(li) * 0.92,
			"spd": 0.95 + float(li % 4) * 0.32,
			"base_x": 14.0 if from_stage else 32.0,
			"base_y": 0.0 if from_stage else (38.0 if lx < 0.0 else -38.0),
			"amp_x": 16.0,
			"amp_y": 32.0 if from_stage else 26.0,
		})
	ctrl.set("lasers", lasers_arr)

	# Beat-reactive colored OmniLights washing the concrete floor & enemies!
	var rlights: Array[OmniLight3D] = []
	for spec in [
		[Vector3(-12.0, 10.5, -22.0), Color(0.10, 0.92, 1.0)],
		[Vector3(12.0, 10.5, -22.0),  Color(1.0, 0.16, 0.72)],
		[Vector3(-12.0, 10.5, 6.0),   Color(0.24, 1.0, 0.50)],
		[Vector3(12.0, 10.5, 6.0),    Color(1.0, 0.62, 0.14)],
		[Vector3(0.0, 9.0, 22.0),     Color(0.65, 0.32, 1.0)],
	]:
		var ol := OmniLight3D.new()
		ol.position = spec[0]
		ol.light_color = spec[1]
		ol.light_energy = 7.0
		ol.omni_range = 42.0
		main.level_root.add_child(ol)
		rlights.append(ol)
	ctrl.set("rave_lights", rlights)

static func _load_rave_tex(res_path: String) -> Texture2D:
	if ResourceLoader.exists(res_path):
		var lt = load(res_path)
		if lt is Texture2D:
			return lt as Texture2D
	var abs_p := ProjectSettings.globalize_path(res_path)
	if FileAccess.file_exists(abs_p):
		var img := Image.load_from_file(abs_p)
		if img != null and not img.is_empty():
			return ImageTexture.create_from_image(img)
	return null

static func _build_disco(main: Node) -> void:
	# Neon Club / Disco Arena: glowing beat-reactive LED dance floor, wide side stairs up to VIP balconies,
	# spinning mirror disco ball, DJ booth, speaker towers & dozens of colorful beat lights!
	# Dark glossy club floor (SSR-friendly roughness!) & walls
	var dark_floor := _make_mat(Color(0.04, 0.04, 0.06), 0.10, 0.42, main.floor_mat_pbr, 0.25)
	var wall_mat := _make_mat(Color(0.08, 0.06, 0.12), 0.42, 0.22, main.wall_mat_pbr, 0.22)
	var rail_mat := _make_mat(Color(0.18, 0.18, 0.24), 0.28, 0.72)
	var speaker_mat := _make_mat(Color(0.07, 0.07, 0.09), 0.65, 0.25)
	var chrome_mat := _make_mat(Color(0.92, 0.94, 0.98), 0.08, 0.98)

	# Outer club floor, walls & ceiling (matches spawn Z = 51 and arena X = +-19.5)
	_add_solid(main, Vector3(42.0, 1.0, 118.0), Vector3(0.0, -0.5, 0.0), dark_floor)
	_add_solid(main, Vector3(1.4, 20.0, 118.0), Vector3(-20.5, 10.0, 0.0), wall_mat)
	_add_solid(main, Vector3(1.4, 20.0, 118.0), Vector3(20.5, 10.0, 0.0), wall_mat)
	_add_solid(main, Vector3(42.0, 20.0, 1.4), Vector3(0.0, 10.0, -58.5), wall_mat)
	_add_solid(main, Vector3(42.0, 20.0, 1.4), Vector3(0.0, 10.0, 58.5), wall_mat)
	_add_solid(main, Vector3(42.0, 1.0, 118.0), Vector3(0.0, 19.5, 0.0), wall_mat)

	# Glowing Beat-Reactive LED Dance Floor in the center (6 x 10 = 60 tiles)
	var palette := [
		Color(1.0, 0.12, 0.62), # Hot Magenta
		Color(0.10, 0.88, 1.0), # Electric Cyan
		Color(1.0, 0.80, 0.10), # Gold
		Color(0.62, 0.16, 1.0), # UV Violet
		Color(0.18, 1.0, 0.42), # Neon Lime
		Color(1.0, 0.34, 0.12), # Club Orange
	]
	var tile_mesh := BoxMesh.new()
	tile_mesh.size = Vector3(3.1, 0.08, 3.1)
	for ix in range(6):
		for iz in range(10):
			var tx := (float(ix) - 2.5) * 3.25
			var tz := (float(iz) - 4.5) * 3.25
			var c_idx := (ix + iz) % palette.size()
			var col: Color = palette[c_idx]
			var tmat := StandardMaterial3D.new()
			tmat.albedo_color = col * 0.65
			tmat.roughness = 0.16
			tmat.metallic = 0.25
			tmat.emission_enabled = true
			tmat.emission = col
			tmat.emission_energy_multiplier = 1.6
			_add_mesh(main, tile_mesh, Vector3(tx, 0.04, tz), Vector3.ZERO, tmat)
			if "disco_tiles" in main:
				main.disco_tiles.append({"mat": tmat, "phase": c_idx, "ix": ix, "iz": iz})

	# Neon border strips framing the dance floor
	for side_x in [-10.2, 10.2]:
		var b_mat := StandardMaterial3D.new()
		b_mat.albedo_color = Color(0.15, 0.9, 1.0)
		b_mat.emission_enabled = true
		b_mat.emission = Color(0.15, 0.9, 1.0)
		b_mat.emission_energy_multiplier = 2.6
		var bm := BoxMesh.new(); bm.size = Vector3(0.32, 0.12, 33.4)
		_add_mesh(main, bm, Vector3(side_x, 0.06, 0.0), Vector3.ZERO, b_mat)

	# Left & Right Elevated VIP Balconies (y = 5.6m) + neon railings + hook anchors
	var balc_h := 5.6
	for sgn in [-1.0, 1.0]:
		var bx: float = sgn * 16.5
		_add_solid(main, Vector3(7.0, 0.55, 84.0), Vector3(bx, balc_h - 0.275, -10.0), dark_floor)
		# Balcony safety glass railing on inner edge
		var glass_mat := StandardMaterial3D.new()
		glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass_mat.albedo_color = Color(0.72, 0.88, 1.0, 0.22)
		glass_mat.roughness = 0.06
		glass_mat.metallic = 0.25
		_add_solid(main, Vector3(0.10, 1.05, 62.0), Vector3(sgn * 13.1, balc_h + 0.525, -20.0), glass_mat)
		_add_solid(main, Vector3(0.16, 0.08, 62.0), Vector3(sgn * 13.1, balc_h + 1.06, -20.0), rail_mat)
		# Neon strip along balcony underside
		var neon_col := Color(1.0, 0.14, 0.66) if sgn < 0.0 else Color(0.12, 0.92, 1.0)
		var nmat := StandardMaterial3D.new()
		nmat.albedo_color = neon_col
		nmat.emission_enabled = true
		nmat.emission = neon_col
		nmat.emission_energy_multiplier = 1.35
		var nm := BoxMesh.new(); nm.size = Vector3(0.22, 0.22, 84.0)
		_add_mesh(main, nm, Vector3(sgn * 13.0, balc_h - 0.35, -10.0), Vector3.ZERO, nmat)
		# Hook / Zipline anchors on VIP balconies
		_add_hook_anchor(main, Vector3(sgn * 14.5, balc_h + 1.8, 12.0))
		_add_hook_anchor(main, Vector3(sgn * 14.5, balc_h + 1.8, -12.0))
		_add_hook_anchor(main, Vector3(sgn * 14.5, balc_h + 1.8, -34.0))

	# Smooth curved spiral ramps at SW/SO/NW/NO are added by Main._add_corner_spiral_ramps()

	# DJ Booth & 20-bar Glowing Equalizer Wall at North End (z = -38)
	_add_solid(main, Vector3(11.0, 1.6, 3.2), Vector3(0.0, 0.8, -38.0), speaker_mat)
	for eqi in range(20):
		var ec: Color = palette[eqi % palette.size()]
		var emat := StandardMaterial3D.new()
		emat.albedo_color = ec
		emat.emission_enabled = true
		emat.emission = ec
		emat.emission_energy_multiplier = 3.0
		var eq_h: float = 1.6 + float(((eqi * 7) % 9)) * 0.48
		var em := BoxMesh.new(); em.size = Vector3(0.42, eq_h, 0.28)
		_add_mesh(main, em, Vector3((float(eqi) - 9.5) * 0.58, 1.8 + eq_h * 0.5, -39.5), Vector3.ZERO, emat)

	# Overhead black metal lighting trusses framing the disco ball & spots
	for tz in [-12.0, 0.0, 12.0]:
		var truss_m := BoxMesh.new(); truss_m.size = Vector3(26.0, 0.55, 0.55)
		_add_mesh(main, truss_m, Vector3(0.0, 17.8, tz), Vector3.ZERO, rail_mat)

	# Twin Giant Speaker Towers flanking the DJ Booth
	for sgn in [-1.0, 1.0]:
		_add_solid(main, Vector3(3.2, 8.0, 2.8), Vector3(sgn * 8.4, 4.0, -38.5), speaker_mat)
		for wy in [2.2, 5.2]:
			var woofer := CylinderMesh.new(); woofer.top_radius = 1.05; woofer.bottom_radius = 1.05; woofer.height = 0.25
			_add_mesh(main, woofer, Vector3(sgn * 8.4, wy, -37.0), Vector3(90, 0, 0), rail_mat)

	# Lounge Cover Tables & Glowing Pillars along floor edges
	for sgn in [-1.0, 1.0]:
		for lz in [-22.0, -6.0, 10.0, 24.0]:
			_add_solid(main, Vector3(2.4, 1.15, 2.4), Vector3(sgn * 11.4, 0.575, lz), speaker_mat)
	# 4 corner destructible dance-floor columns
	for px in [-10.5, 10.5]:
		for pz in [-16.5, 16.5]:
			_add_cyl_col(main, Vector3(px, 9.5, pz), 0.75, 19.0, wall_mat)

	# Giant Spinning Mirror Disco Ball hanging from center ceiling!
	var ball_root := Node3D.new()
	ball_root.position = Vector3(0.0, 14.5, 0.0)
	main.level_root.add_child(ball_root)
	var ball_mesh := SphereMesh.new(); ball_mesh.radius = 2.0; ball_mesh.height = 4.0; ball_mesh.radial_segments = 24; ball_mesh.rings = 16
	var ball_mi := MeshInstance3D.new(); ball_mi.mesh = ball_mesh; ball_mi.material_override = chrome_mat
	ball_root.add_child(ball_mi)
	# Hanging cable
	var rod_m := CylinderMesh.new(); rod_m.top_radius = 0.08; rod_m.bottom_radius = 0.08; rod_m.height = 5.0
	var rod_mi := MeshInstance3D.new(); rod_mi.mesh = rod_m; rod_mi.position = Vector3(0.0, 3.2, 0.0); rod_mi.material_override = rail_mat
	ball_root.add_child(rod_mi)
	# Colorful rotating spot beams radiating off the disco ball
	for bi in range(6):
		var ang := float(bi) * (TAU / 6.0)
		var bcol: Color = palette[bi % palette.size()]
		var beam_m := CylinderMesh.new(); beam_m.top_radius = 0.08; beam_m.bottom_radius = 1.1; beam_m.height = 14.0
		var bmat := StandardMaterial3D.new()
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(bcol.r, bcol.g, bcol.b, 0.16)
		bmat.emission_enabled = true
		bmat.emission = bcol
		bmat.emission_energy_multiplier = 2.2
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var bmi := MeshInstance3D.new()
		bmi.mesh = beam_m
		bmi.material_override = bmat
		bmi.position = Vector3(cos(ang) * 4.2, -4.5, sin(ang) * 4.2)
		bmi.rotation_degrees = Vector3(sin(ang) * 32.0, 0.0, -cos(ang) * 32.0)
		ball_root.add_child(bmi)
	if "disco_ball" in main:
		main.disco_ball = ball_root

	# Many Colorful Beat-Reactive Club Lights (OmniLight3D)
	var light_positions := [
		Vector3(-9.0, 12.0, -24.0), Vector3(9.0, 12.0, -24.0),
		Vector3(-9.0, 12.0, -8.0),  Vector3(9.0, 12.0, -8.0),
		Vector3(-9.0, 12.0, 8.0),   Vector3(9.0, 12.0, 8.0),
		Vector3(-9.0, 12.0, 24.0),  Vector3(9.0, 12.0, 24.0),
		Vector3(0.0, 11.5, 0.0),    Vector3(0.0, 8.0, -34.0),
		Vector3(-16.0, 9.0, 0.0),   Vector3(16.0, 9.0, 0.0),
	]
	for li in range(light_positions.size()):
		var l := OmniLight3D.new()
		l.position = light_positions[li]
		l.light_color = palette[li % palette.size()]
		l.light_energy = 3.2
		l.omni_range = 28.0
		l.shadow_enabled = false
		main.level_root.add_child(l)
		if "disco_lights" in main:
			main.disco_lights.append(l)

	# Glowing "DISCO" wall sign above DJ booth
	var dsign := Label3D.new()
	dsign.text = "DISCO"
	dsign.font_size = 160
	dsign.pixel_size = 0.036
	dsign.modulate = Color(1.0, 0.18, 0.72, 1.0)
	dsign.outline_modulate = Color(0.12, 0.92, 1.0, 0.95)
	dsign.outline_size = 20
	dsign.position = Vector3(0.0, 9.5, -42.0)
	main.level_root.add_child(dsign)

	# Outer-wall perimeter neon strips, vertical sconces & wall-wash lights so edges are bright & readable!
	var side_strip_m := BoxMesh.new()
	side_strip_m.size = Vector3(0.18, 0.28, 114.0)
	var end_strip_m := BoxMesh.new()
	end_strip_m.size = Vector3(39.0, 0.28, 0.18)
	var sconce_m := BoxMesh.new()
	sconce_m.size = Vector3(0.22, 6.2, 0.34)
	var end_sconce_m := BoxMesh.new()
	end_sconce_m.size = Vector3(0.34, 6.2, 0.22)

	for sgn in [-1.0, 1.0]:
		var wx: float = sgn * 19.65
		var s_col: Color = Color(1.0, 0.18, 0.72) if sgn < 0.0 else Color(0.14, 0.92, 1.0)
		var smat := StandardMaterial3D.new()
		smat.albedo_color = s_col
		smat.emission_enabled = true
		smat.emission = s_col
		smat.emission_energy_multiplier = 2.8
		# Lower & upper full-length perimeter LED strips
		_add_mesh(main, side_strip_m, Vector3(wx, 2.8, 0.0), Vector3.ZERO, smat)
		_add_mesh(main, side_strip_m, Vector3(wx, 9.2, 0.0), Vector3.ZERO, smat)
		_add_mesh(main, side_strip_m, Vector3(wx, 15.2, 0.0), Vector3.ZERO, smat)
		# Vertical glowing wall sconces + wall-wash OmniLight3Ds along the entire side wall
		var side_zs := [-46.0, -30.0, -14.0, 2.0, 18.0, 34.0, 48.0]
		for si in range(side_zs.size()):
			var wz: float = side_zs[si]
			var wcol: Color = palette[(si + (0 if sgn < 0.0 else 3)) % palette.size()]
			var vmat := StandardMaterial3D.new()
			vmat.albedo_color = wcol
			vmat.emission_enabled = true
			vmat.emission = wcol
			vmat.emission_energy_multiplier = 3.0
			_add_mesh(main, sconce_m, Vector3(wx, 8.8, wz), Vector3.ZERO, vmat)
			var wl := OmniLight3D.new()
			wl.position = Vector3(sgn * 17.8, 8.6, wz)
			wl.light_color = wcol.lerp(Color.WHITE, 0.25)
			wl.light_energy = 3.4
			wl.omni_range = 24.0
			wl.shadow_enabled = false
			main.level_root.add_child(wl)
			if "disco_lights" in main:
				main.disco_lights.append(wl)

	# North & South outer end walls (behind DJ booth & behind player spawn)
	for esgn in [-1.0, 1.0]:
		var ez: float = esgn * 57.6
		var ecol: Color = Color(0.68, 0.24, 1.0) if esgn < 0.0 else Color(0.22, 0.88, 1.0)
		var emat_end := StandardMaterial3D.new()
		emat_end.albedo_color = ecol
		emat_end.emission_enabled = true
		emat_end.emission = ecol
		emat_end.emission_energy_multiplier = 2.8
		_add_mesh(main, end_strip_m, Vector3(0.0, 3.0, ez), Vector3.ZERO, emat_end)
		_add_mesh(main, end_strip_m, Vector3(0.0, 9.6, ez), Vector3.ZERO, emat_end)
		_add_mesh(main, end_strip_m, Vector3(0.0, 15.2, ez), Vector3.ZERO, emat_end)
		for ex in [-12.0, 0.0, 12.0]:
			_add_mesh(main, end_sconce_m, Vector3(ex, 8.8, ez), Vector3.ZERO, emat_end)
			var el := OmniLight3D.new()
			el.position = Vector3(ex, 8.4, esgn * 54.5)
			el.light_color = ecol.lerp(Color.WHITE, 0.30)
			el.light_energy = 3.6
			el.omni_range = 26.0
			el.shadow_enabled = false
			main.level_root.add_child(el)
			if "disco_lights" in main:
				main.disco_lights.append(el)

static func _build_dust2(main: Node) -> void:
	# Iconic Dust 2 inspired 3-lane desert sandstone arena (Mid Doors, A-Long, A-Short/Catwalk, B-Tunnels, Sites A & B!)
	var sand_floor := _make_mat(Color(0.76, 0.64, 0.44), 0.92, 0.02, main.concrete_mat_pbr, 0.18)
	var wall_sand := _make_mat(Color(0.70, 0.56, 0.38), 0.88, 0.02, main.wall_mat_pbr, 0.16)
	var wall_trim := _make_mat(Color(0.56, 0.43, 0.28), 0.86, 0.04, main.concrete_mat_pbr, 0.22)
	var crate_mat := _make_mat(Color(0.54, 0.38, 0.22), 0.82, 0.05)
	var door_mat := _make_mat(Color(0.24, 0.36, 0.30), 0.62, 0.35) # Classic olive-green Dust 2 double doors!
	var site_mat := _make_mat(Color(0.62, 0.52, 0.36), 0.90, 0.02)

	# Ground & Outer Perimeter Walls (76m x 88m)
	_add_solid(main, Vector3(78.0, 1.0, 90.0), Vector3(0.0, -0.5, 0.0), sand_floor)
	_add_solid(main, Vector3(2.0, 12.0, 90.0), Vector3(-38.0, 6.0, 0.0), wall_sand)
	_add_solid(main, Vector3(2.0, 12.0, 90.0), Vector3(38.0, 6.0, 0.0), wall_sand)
	_add_solid(main, Vector3(78.0, 12.0, 2.0), Vector3(0.0, 6.0, -44.0), wall_sand)
	_add_solid(main, Vector3(78.0, 12.0, 2.0), Vector3(0.0, 6.0, 44.0), wall_sand)

	# --- 3-LANE SEPARATING WALLS ---
	# Left divider (separates B-Tunnels/B-Site from Mid) with central Mid-to-B archway
	_add_solid(main, Vector3(2.2, 8.0, 26.0), Vector3(-13.5, 4.0, 24.0), wall_sand)
	_add_solid(main, Vector3(2.2, 8.0, 24.0), Vector3(-13.5, 4.0, -14.0), wall_sand)
	_add_solid(main, Vector3(2.2, 3.0, 12.0), Vector3(-13.5, 6.5, 5.0), wall_trim) # Arch lintel
	# Right divider (separates Mid from A-Long) with Mid-to-Short gap
	_add_solid(main, Vector3(2.2, 8.0, 24.0), Vector3(13.5, 4.0, 24.0), wall_sand)
	_add_solid(main, Vector3(2.2, 8.0, 20.0), Vector3(13.5, 4.0, -18.0), wall_sand)
	_add_solid(main, Vector3(2.2, 3.0, 14.0), Vector3(13.5, 6.5, 5.0), wall_trim)

	# --- MID: XBOX & CLASSIC MID DOUBLE DOORS (Sniper gap!) ---
	_add_solid(main, Vector3(3.4, 2.2, 3.4), Vector3(-1.2, 1.1, 10.0), crate_mat) # Xbox
	_add_solid(main, Vector3(2.4, 1.4, 2.4), Vector3(5.0, 0.7, 18.0), crate_mat)
	# Mid Doors walls & olive double doors with narrow sniper sightline gap
	_add_solid(main, Vector3(9.5, 7.5, 1.8), Vector3(-8.8, 3.75, -8.0), wall_sand)
	_add_solid(main, Vector3(9.5, 7.5, 1.8), Vector3(8.8, 3.75, -8.0), wall_sand)
	_add_solid(main, Vector3(8.5, 2.8, 1.8), Vector3(0.0, 6.1, -8.0), wall_trim) # Doorway lintel
	_add_solid(main, Vector3(3.2, 4.7, 0.35), Vector3(-2.6, 2.35, -7.8), door_mat) # Left mid door
	_add_solid(main, Vector3(3.2, 4.7, 0.35), Vector3(2.6, 2.35, -8.2), door_mat)  # Right mid door (sniper gap = 2.0m!)

	# --- A-LONG (Right Lane) & A-SITE (North-East) ---
	# A-Long Doors
	_add_solid(main, Vector3(12.0, 7.0, 1.8), Vector3(20.0, 3.5, 18.0), wall_sand)
	_add_solid(main, Vector3(6.5, 7.0, 1.8), Vector3(34.5, 3.5, 18.0), wall_sand)
	_add_solid(main, Vector3(3.0, 4.8, 0.35), Vector3(27.2, 2.4, 17.8), door_mat)
	# A-Long corner cover & car
	_add_solid(main, Vector3(3.0, 2.0, 3.0), Vector3(28.0, 1.0, 2.0), crate_mat)
	_add_parked_car(main, Vector3(32.5, 0.0, -8.0), 0.15, Color(0.56, 0.62, 0.66))
	# Elevated A-Site platform (y = 1.6m) + ramp + cover crates
	_add_solid(main, Vector3(18.0, 1.6, 16.0), Vector3(25.0, 0.8, -28.0), site_mat)
	_add_solid(main, Vector3(4.5, 0.8, 6.0), Vector3(25.0, 0.4, -17.0), site_mat) # Approach ramp step
	_add_solid(main, Vector3(2.6, 2.2, 2.6), Vector3(22.0, 2.7, -26.0), crate_mat)
	_add_solid(main, Vector3(2.6, 2.2, 2.6), Vector3(28.0, 2.7, -30.0), crate_mat)
	_add_solid(main, Vector3(3.6, 1.6, 2.2), Vector3(19.0, 2.4, -31.0), crate_mat)

	# --- A-SHORT / CATWALK ---
	_add_solid(main, Vector3(6.0, 1.6, 16.0), Vector3(9.5, 0.8, -18.0), site_mat)
	_add_solid(main, Vector3(5.0, 0.8, 5.0), Vector3(9.5, 0.4, -8.0), site_mat)
	_add_solid(main, Vector3(2.0, 1.5, 2.0), Vector3(8.5, 2.35, -20.0), crate_mat)

	# --- B-TUNNELS (Left Lane) & B-SITE (North-West) ---
	# Upper/Lower B-Tunnel roof slab & sandstone columns
	_add_solid(main, Vector3(22.0, 1.2, 26.0), Vector3(-26.0, 6.2, 16.0), wall_trim)
	_add_solid(main, Vector3(2.0, 6.2, 2.0), Vector3(-20.0, 3.1, 20.0), wall_sand)
	_add_solid(main, Vector3(2.0, 6.2, 2.0), Vector3(-20.0, 3.1, 8.0), wall_sand)
	_add_solid(main, Vector3(2.0, 6.2, 2.0), Vector3(-31.0, 3.1, 14.0), wall_sand)
	# Elevated B-Site platform + classic B-site box cluster + car
	_add_solid(main, Vector3(18.0, 1.4, 16.0), Vector3(-26.0, 0.7, -28.0), site_mat)
	_add_solid(main, Vector3(4.5, 0.7, 5.0), Vector3(-26.0, 0.35, -17.5), site_mat)
	_add_solid(main, Vector3(2.8, 2.4, 2.8), Vector3(-24.0, 2.6, -26.0), crate_mat)
	_add_solid(main, Vector3(2.8, 2.0, 2.8), Vector3(-30.0, 2.4, -22.0), crate_mat)
	_add_solid(main, Vector3(2.4, 1.8, 2.4), Vector3(-19.5, 2.3, -30.5), crate_mat)
	_add_parked_car(main, Vector3(-33.0, 0.0, -34.0), -0.35, Color(0.58, 0.24, 0.20))

	# Iconic red "A" and "B" bombsite markers
	for site_pair in [[Vector3(25.0, 6.5, -28.0), "A"], [Vector3(-26.0, 6.5, -28.0), "B"]]:
		var slbl := Label3D.new()
		slbl.text = str(site_pair[1])
		slbl.font_size = 180
		slbl.pixel_size = 0.032
		slbl.modulate = Color(0.95, 0.22, 0.16, 1.0)
		slbl.outline_modulate = Color(0.10, 0.06, 0.04, 0.95)
		slbl.outline_size = 20
		slbl.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		slbl.position = site_pair[0]
		main.level_root.add_child(slbl)

	# Warm desert lighting accents inside B-Tunnels & sites
	_add_light(main, Vector3(-25.0, 4.8, 16.0), Color(1.0, 0.82, 0.56), 2.8, 22.0)
	_add_light(main, Vector3(25.0, 7.0, -26.0), Color(1.0, 0.90, 0.70), 2.4, 24.0)
	_add_light(main, Vector3(-26.0, 7.0, -26.0), Color(1.0, 0.90, 0.70), 2.4, 24.0)

	# Hook / Zipline anchors across Mid, A-Site & B-Site
	_add_hook_anchor(main, Vector3(0.0, 5.2, -12.0))
	_add_hook_anchor(main, Vector3(25.0, 4.5, -24.0))
	_add_hook_anchor(main, Vector3(-26.0, 4.5, -24.0))
	_add_hook_anchor(main, Vector3(9.5, 4.5, -16.0))

static func _build_ai_arena(main: Node) -> void:
	# Symmetrical 88 x 64 m 20v20 AI Sandbox Arena (Blue on -X West, Red on +X East)
	_set_env(main, Color(0.06, 0.08, 0.11), Color(0.32, 0.36, 0.44), 0.22, Color(0.92, 0.96, 1.0), 0.95, 1.05)
	var floor_mat := _make_mat(Color(0.14, 0.16, 0.20), 0.72, 0.12, main.concrete_mat_pbr, 0.18)
	var wall_mat := _make_mat(Color(0.18, 0.20, 0.25), 0.65, 0.18, main.wall_mat_pbr, 0.20)
	var cover_mat := _make_mat(Color(0.28, 0.32, 0.38), 0.55, 0.22)
	var blue_glow := StandardMaterial3D.new()
	blue_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blue_glow.albedo_color = Color(0.18, 0.62, 1.0)
	var red_glow := StandardMaterial3D.new()
	red_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	red_glow.albedo_color = Color(1.0, 0.24, 0.22)

	var w := 88.0; var l := 64.0
	_add_solid(main, Vector3(w, 1.0, l), Vector3(0.0, -0.5, 0.0), floor_mat)
	_add_solid(main, Vector3(1.5, 14.0, l), Vector3(-w * 0.5, 7.0, 0.0), wall_mat)
	_add_solid(main, Vector3(1.5, 14.0, l), Vector3(w * 0.5, 7.0, 0.0), wall_mat)
	_add_solid(main, Vector3(w, 14.0, 1.5), Vector3(0.0, 7.0, -l * 0.5), wall_mat)
	_add_solid(main, Vector3(w, 14.0, 1.5), Vector3(0.0, 7.0, l * 0.5), wall_mat)
	# Team neon end strips (Blue = West, Red = East)
	_add_mesh(main, _make_box_mesh(Vector3(0.4, 1.4, l - 4.0)), Vector3(-w * 0.5 + 1.0, 2.2, 0.0), Vector3.ZERO, blue_glow)
	_add_mesh(main, _make_box_mesh(Vector3(0.4, 1.4, l - 4.0)), Vector3(w * 0.5 - 1.0, 2.2, 0.0), Vector3.ZERO, red_glow)
	# Elevated south spectator balcony for the player (y = 8.5m)
	_add_solid(main, Vector3(30.0, 0.8, 7.0), Vector3(0.0, 8.1, l * 0.5 - 4.0), cover_mat)

	# Symmetrical tactical cover blocks & flanking pillars
	for cx in [-20.0, 0.0, 20.0]:
		for cz in [-16.0, 0.0, 16.0]:
			if cx == 0.0 and cz == 0.0:
				_add_solid(main, Vector3(2.8, 2.6, 8.0), Vector3(0.0, 1.3, 0.0), cover_mat)
			else:
				_add_solid(main, Vector3(2.8, 4.2, 2.8), Vector3(cx, 2.1, cz), cover_mat)
	for side_x in [-11.0, 11.0]:
		for lz in [-10.0, 10.0]:
			_add_solid(main, Vector3(2.0, 1.8, 5.2), Vector3(side_x, 0.9, lz), cover_mat)

	# Bright overhead arena lights
	for lx in [-24.0, 0.0, 24.0]:
		for lz in [-16.0, 16.0]:
			var lcol := Color(0.72, 0.88, 1.0) if lx < 0 else (Color(1.0, 0.78, 0.76) if lx > 0 else Color(0.95, 0.96, 1.0))
			_add_light(main, Vector3(lx, 13.0, lz), lcol, 4.2, 42.0)

static func _make_box_mesh(sz: Vector3) -> BoxMesh:
	var bm := BoxMesh.new()
	bm.size = sz
	return bm
