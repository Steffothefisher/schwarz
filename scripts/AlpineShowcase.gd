extends Node3D

## Alpine Valley Showcase — combining ALL 3 asset packs + Schwarz Player & Enemies:
##   1. SimpleGrassTextured 2.1.2 (dense GPU-instanced wind-swaying textured grass)
##   2. CosmoTreeGen v1.1.1 (hero ash/spruce/pine/bush procedural branching trees)
##   3. Stylized Nature MegaKit (real glTF boulders, pebbles, ferns, wildflowers, clover, mushrooms, background pines)
##   + Sculpted alpine valley floor with trimesh collision, craggy granite peak & cliff waterfall,
##     steel-blue winding stream, cumulus sky, and playable Schwarz character (WASD + mouse-look).

var _rng := RandomNumberGenerator.new()
var _rock_mat: StandardMaterial3D = null
var _rock_dark_mat: StandardMaterial3D = null
var _player_root: Node3D = null
var _tps_cam: Camera3D = null
var _yaw: float = 0.0
var _pitch: float = -0.05

var _player_spawn_xz := Vector2(-2.0, 22.0)
@export var embedded_mode: bool = false
var alpine_env: Environment = null
var boulder_footprints: Array[Vector3] = [] # (x, z, approx_radius)

func _ready() -> void:
	_rng.seed = 202612
	_build_rock_materials()
	_setup_sky_and_sun()
	_setup_valley_ground()
	_setup_craggy_mountains()
	_setup_river()
	_setup_waterfall()
	_setup_simple_grass()
	_setup_megakit_rocks_and_ground_flora()
	_setup_cosmo_trees()
	_setup_megakit_bg_forest()
	if not embedded_mode:
		_spawn_player()
		_spawn_enemies()

# ---------------------------------------------------------------------------
# Valley Height & River Math (shared everywhere so nothing floats or clips)
# ---------------------------------------------------------------------------
func _river_center_x(wz: float) -> float:
	return sin(wz * 0.062) * 4.8 + sin(wz * 0.025 + 0.4) * 2.2 - 1.0

func _height_at(wx: float, wz: float) -> float:
	var rx := _river_center_x(wz)
	var d_river := absf(wx - rx)
	var river_carve := smoothstep(2.4, 9.5, d_river)
	var left_bank := 0.0
	if wx < rx:
		left_bank = pow(clampf((rx - wx - 2.6) / 28.0, 0.0, 1.5), 1.38) * 11.2
	var right_bank := 0.0
	if wx > rx:
		right_bank = pow(clampf((wx - rx - 2.6) / 26.0, 0.0, 1.5), 1.32) * 9.2
	var detail := sin(wx * 0.14 + 0.4) * cos(wz * 0.13) * 1.1 + sin(wx * 0.31 - wz * 0.24) * 0.38
	var slope_back := clampf((-wz + 30.0) * 0.055, 0.0, 5.2)
	var h := (left_bank + right_bank + detail + slope_back) * river_carve
	if d_river < 4.3 and wz > -38.0:
		var bed := -0.82 + (d_river / 4.3) * 1.12
		h = minf(h, bed)
	return h

func _normal_at(wx: float, wz: float) -> Vector3:
	var eps := 0.45
	var hx := _height_at(wx + eps, wz) - _height_at(wx - eps, wz)
	var hz := _height_at(wx, wz + eps) - _height_at(wx, wz - eps)
	return Vector3(-hx, 2.0 * eps, -hz).normalized()

# ---------------------------------------------------------------------------
# Procedural Granite Rock Material for Hero Peak & Waterfall Cliff
# ---------------------------------------------------------------------------
func _make_noise_texture(size: int, base_a: Color, base_b: Color, freq: float, seed_off: int, is_normal := false) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = 1337 + seed_off
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_FBM
	n.fractal_octaves = 5
	n.frequency = freq
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			var v := n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			if is_normal:
				var vx := n.get_noise_2d(float(x + 1), float(y)) * 0.5 + 0.5
				var vy := n.get_noise_2d(float(x), float(y + 1)) * 0.5 + 0.5
				var nrm := Vector3((v - vx) * 4.5, (v - vy) * 4.5, 1.0).normalized()
				img.set_pixel(x, y, Color(nrm.x * 0.5 + 0.5, nrm.y * 0.5 + 0.5, nrm.z * 0.5 + 0.5, 1.0))
			else:
				img.set_pixel(x, y, base_a.lerp(base_b, clampf(v, 0.0, 1.0)))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

func _build_rock_materials() -> void:
	var rock_alb := _make_noise_texture(512, Color(0.14, 0.15, 0.17), Color(0.42, 0.43, 0.42), 0.018, 1)
	var rock_nrm := _make_noise_texture(512, Color.BLACK, Color.WHITE, 0.026, 2, true)
	_rock_mat = StandardMaterial3D.new()
	_rock_mat.albedo_texture = rock_alb
	_rock_mat.normal_enabled = true
	_rock_mat.normal_texture = rock_nrm
	_rock_mat.normal_scale = 2.6
	_rock_mat.roughness = 0.90
	_rock_mat.uv1_scale = Vector3(0.055, 0.055, 0.055)
	_rock_mat.uv1_triplanar = true
	_rock_mat.uv1_triplanar_sharpness = 4.0

	var rock_dark_alb := _make_noise_texture(512, Color(0.08, 0.09, 0.10), Color(0.27, 0.28, 0.30), 0.020, 3)
	_rock_dark_mat = StandardMaterial3D.new()
	_rock_dark_mat.albedo_texture = rock_dark_alb
	_rock_dark_mat.normal_enabled = true
	_rock_dark_mat.normal_texture = rock_nrm
	_rock_dark_mat.normal_scale = 2.8
	_rock_dark_mat.roughness = 0.88
	_rock_dark_mat.uv1_scale = Vector3(0.065, 0.065, 0.065)
	_rock_dark_mat.uv1_triplanar = true
	_rock_dark_mat.uv1_triplanar_sharpness = 4.0

# ---------------------------------------------------------------------------
# Rich Blue Sky + Distinct White Cumulus Clouds + Golden-Hour-Tilted Sun
# ---------------------------------------------------------------------------
func _setup_sky_and_sun() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ShaderMaterial.new()
	var sky_sh := Shader.new()
	sky_sh.code = """
shader_type sky;
float hash21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.5); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x), mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.54; mat2 rot = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8));
	for (int i = 0; i < 5; i++) { v += a * vnoise(p); p = rot * p * 2.05; a *= 0.5; }
	return v;
}
void sky() {
	float h = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 zenith = vec3(0.06, 0.21, 0.60);
	vec3 mid = vec3(0.16, 0.40, 0.78);
	vec3 horizon = vec3(0.54, 0.71, 0.90);
	vec3 col = mix(horizon, mid, smoothstep(0.0, 0.20, h));
	col = mix(col, zenith, smoothstep(0.16, 0.70, h));
	if (EYEDIR.y > 0.015) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.22) * 1.15;
		float n = fbm(uv + vec2(1.2, -0.3));
		float d = fbm(uv * 2.7 - vec2(1.4, 2.2));
		float cloud = smoothstep(0.40, 0.66, n * 0.85 + d * 0.28);
		float h_fade = smoothstep(0.015, 0.12, EYEDIR.y);
		float lit = smoothstep(0.36, 0.72, fbm(uv + vec2(0.7, -0.55)));
		vec3 c_col = mix(vec3(0.74, 0.80, 0.88), vec3(1.0, 1.0, 1.0), lit);
		col = mix(col, c_col, cloud * h_fade * 0.94);
	}
	COLOR = col;
}
"""
	sky_mat.shader = sky_sh
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.36
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.86
	env.fog_enabled = true
	env.fog_light_color = Color(0.48, 0.65, 0.86)
	env.fog_density = 0.0018
	env.fog_aerial_perspective = 0.26
	env.glow_enabled = false
	alpine_env = env
	if not embedded_mode:
		we.environment = env
		add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-31, 44, 0)
	sun.light_color = Color(1.0, 0.95, 0.86)
	sun.light_energy = 1.95
	sun.shadow_enabled = true
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_max_distance = 160.0
	add_child(sun)

# ---------------------------------------------------------------------------
# Valley Ground Mesh (smooth analytical normals + trimesh collision)
# ---------------------------------------------------------------------------
func _setup_valley_ground() -> void:
	var segs := 140
	var span_x := 112.0
	var span_z := 112.0
	var z_off := -12.0
	var grid := []
	for iz in range(segs + 1):
		var row := []
		var wz := (float(iz) / float(segs) - 0.5) * span_z + z_off
		for ix in range(segs + 1):
			var wx := (float(ix) / float(segs) - 0.5) * span_x
			row.append(Vector3(wx, _height_at(wx, wz), wz))
		grid.append(row)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(segs):
		for ix in range(segs):
			var pts: Array[Vector3] = [
				grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix],
				grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix],
			]
			for p in pts:
				st.set_normal(_normal_at(p.x, p.z))
				st.add_vertex(p)
	var ground := MeshInstance3D.new()
	ground.name = "ValleyGround"
	ground.mesh = st.commit()
	var gmat := ShaderMaterial.new()
	var gsh := Shader.new()
	gsh.code = """
shader_type spatial;
varying vec3 v_wpos;
varying vec3 v_wnrm;
float h21(vec2 p) { p = fract(p * vec2(127.1, 311.7)); p += dot(p, p + 34.5); return fract(p.x * p.y); }
float vnoise(vec2 p) {
	vec2 i = floor(p); vec2 f = fract(p); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(h21(i), h21(i + vec2(1.0, 0.0)), f.x), mix(h21(i + vec2(0.0, 1.0)), h21(i + vec2(1.0, 1.0)), f.x), f.y);
}
float fbm(vec2 p) {
	float v = 0.0; float a = 0.5;
	for (int i = 0; i < 4; i++) { v += a * vnoise(p); p *= 2.07; a *= 0.5; }
	return v;
}
void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
void fragment() {
	float rx = sin(v_wpos.z * 0.062) * 4.8 + sin(v_wpos.z * 0.025 + 0.4) * 2.2 - 1.0;
	float d_river = abs(v_wpos.x - rx);
	float slope = 1.0 - clamp(v_wnrm.y, 0.0, 1.0);
	float n1 = fbm(v_wpos.xz * 0.18);
	float n2 = fbm(v_wpos.xz * 1.15);
	float n3 = vnoise(v_wpos.xz * 6.0);
	vec3 grass_a = vec3(0.08, 0.18, 0.05);
	vec3 grass_b = vec3(0.18, 0.28, 0.08);
	vec3 grass = mix(grass_a, grass_b, clamp(n1 * 0.7 + n2 * 0.3, 0.0, 1.0)) * (0.80 + 0.36 * n3);
	vec3 gravel = mix(vec3(0.10, 0.10, 0.10), vec3(0.24, 0.23, 0.21), n2 * 0.65 + n3 * 0.35);
	vec3 rock = mix(vec3(0.13, 0.14, 0.15), vec3(0.28, 0.29, 0.29), n1 * 0.6 + n2 * 0.4);
	float grass_mask = smoothstep(3.2, 6.0, d_river + (n1 - 0.5) * 2.0);
	vec3 col = mix(gravel, grass, grass_mask);
	float bank_scree = smoothstep(0.20, 0.46, slope) * 0.85;
	float shore_rock = (1.0 - smoothstep(4.2, 7.6, d_river)) * smoothstep(0.42, 0.75, n1) * 0.72;
	col = mix(col, rock, max(bank_scree, shore_rock));
	col = mix(col, rock, smoothstep(8.5, 15.0, v_wpos.y) * 0.65);
	ALBEDO = col;
	ROUGHNESS = mix(0.62, 0.94, grass_mask);
	SPECULAR = mix(0.42, 0.14, grass_mask);
}
"""
	gmat.shader = gsh
	ground.material_override = gmat
	add_child(ground)
	ground.create_trimesh_collision()
	for gc in ground.get_children():
		if gc is StaticBody3D:
			var sb := gc as StaticBody3D
			sb.collision_layer = 1
			sb.collision_mask = 0
			for sc in sb.get_children():
				if sc is CollisionShape3D and sc.shape is ConcavePolygonShape3D:
					(sc.shape as ConcavePolygonShape3D).backface_collision = true

# ---------------------------------------------------------------------------
# Craggy Hero Peak & Left Waterfall Cliff
# ---------------------------------------------------------------------------
func _build_crag_mountain(center: Vector3, radius_x: float, radius_z: float, peak_h: float, ridge_bias: float, seed_off: int, mat: Material, sharpness := 1.25, plateau_cap := 1.0) -> MeshInstance3D:
	var n := FastNoiseLite.new()
	n.seed = seed_off; n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.fractal_type = FastNoiseLite.FRACTAL_RIDGED; n.fractal_octaves = 5; n.frequency = 0.062
	var n_sec := FastNoiseLite.new()
	n_sec.seed = seed_off + 99; n_sec.fractal_octaves = 4; n_sec.frequency = 0.14
	var segs := 68
	var grid := []
	for iz in range(segs + 1):
		var row := []
		var vz := float(iz) / float(segs) * 2.0 - 1.0
		for ix in range(segs + 1):
			var vx := float(ix) / float(segs) * 2.0 - 1.0
			var dist := sqrt(vx * vx + vz * vz)
			var base := maxf(0.0, 1.0 - dist)
			var falloff := pow(base, sharpness)
			if plateau_cap < 0.99:
				falloff = minf(falloff, plateau_cap)
			else:
				falloff = minf(falloff, 0.86) + maxf(0.0, falloff - 0.86) * 0.25
			var lx := vx * radius_x; var lz := vz * radius_z
			var r_val := n.get_noise_2d(lx * 0.9, lz * 0.9) * 0.5 + 0.5
			var detail := n_sec.get_noise_2d(lx, lz) * 0.5 + 0.5
			var ridge := pow(r_val, ridge_bias) * 0.48 + detail * 0.16
			var h := falloff * peak_h * (0.72 + ridge)
			if h > 2.0:
				h += sin(h * 0.85 + lx * 0.22) * 0.65 * falloff
			row.append(Vector3(center.x + lx, center.y + h - 1.8, center.z + lz))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for iz in range(segs):
		for ix in range(segs):
			var p00: Vector3 = grid[iz][ix]; var p10: Vector3 = grid[iz][ix + 1]
			var p01: Vector3 = grid[iz + 1][ix]; var p11: Vector3 = grid[iz + 1][ix + 1]
			if maxf(maxf(p00.y, p10.y), maxf(p01.y, p11.y)) <= center.y - 1.4:
				continue
			st.add_vertex(p00); st.add_vertex(p10); st.add_vertex(p01)
			st.add_vertex(p10); st.add_vertex(p11); st.add_vertex(p01)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	return mi

func _add_solid_trimesh(mi: MeshInstance3D) -> void:
	if mi == null or mi.mesh == null:
		return
	mi.create_trimesh_collision()
	for gc in mi.get_children():
		if gc is StaticBody3D:
			var sb := gc as StaticBody3D
			sb.collision_layer = 1
			sb.collision_mask = 0
			for sc in sb.get_children():
				if sc is CollisionShape3D and sc.shape is ConcavePolygonShape3D:
					(sc.shape as ConcavePolygonShape3D).backface_collision = true

func _add_solid_trimesh_recursive(n: Node) -> void:
	if n is MeshInstance3D:
		_add_solid_trimesh(n as MeshInstance3D)
	for c in n.get_children():
		_add_solid_trimesh_recursive(c)

func _setup_craggy_mountains() -> void:
	for m in [
		_build_crag_mountain(Vector3(-0.5, 0.0, -56.0), 30.0, 27.0, 32.0, 1.35, 701, _rock_mat, 1.12, 1.0),
		_build_crag_mountain(Vector3(17.5, 0.0, -53.0), 23.0, 21.0, 20.5, 1.3, 702, _rock_mat, 1.25, 1.0),
		_build_crag_mountain(Vector3(-25.5, 0.0, -25.0), 23.0, 22.0, 27.5, 1.2, 703, _rock_dark_mat, 0.58, 0.72),
		_build_crag_mountain(Vector3(46.0, 0.0, -40.0), 26.0, 24.0, 16.0, 1.25, 704, _rock_dark_mat, 1.15, 0.85),
	]:
		add_child(m)
		_add_solid_trimesh(m)

func is_inside_boulder(wx: float, wz: float, pad: float = 1.4) -> bool:
	for bf in boulder_footprints:
		var dx := wx - bf.x
		var dz := wz - bf.y
		var r := bf.z + pad
		if dx * dx + dz * dz < r * r:
			return true
	return false

func find_safe_spawn(target_x: float, target_z: float, used_positions: Array = []) -> Vector3:
	# Full open walkable valley bounds (perimeter walls at x=±25, z=±34; player spawns at z=22)
	var x := clampf(target_x, -18.0, 18.0)
	var z := clampf(target_z, -26.0, 12.0)
	var ok := false
	for tries in range(48):
		var cand_x := x if tries == 0 else clampf(target_x + cos(float(tries) * 1.15) * (2.2 + float(tries) * 0.55), -18.0, 18.0)
		var cand_z := z if tries == 0 else clampf(target_z + sin(float(tries) * 1.15) * (2.2 + float(tries) * 0.55), -26.0, 12.0)
		var d_riv := absf(cand_x - _river_center_x(cand_z))
		if d_riv < 4.2 and cand_z > -36.0:
			continue
		if is_inside_boulder(cand_x, cand_z, 1.8):
			continue
		var too_close := false
		for up in used_positions:
			var uv := up as Vector3
			if Vector2(cand_x - uv.x, cand_z - uv.z).length() < 1.8:
				too_close = true
				break
		if too_close:
			continue
		x = cand_x
		z = cand_z
		ok = true
		break
	if not ok:
		x = clampf(target_x, -18.0, 18.0)
		z = clampf(target_z, -26.0, 12.0)
		var rcx := _river_center_x(z)
		if absf(x - rcx) < 4.5:
			x = clampf(rcx + (5.2 if x >= rcx else -5.2), -18.0, 18.0)

	# Real downward physics raycast starting at y=24 against ValleyGround + Boulders + Mountains
	var y := _height_at(x, z) + 0.35
	if is_inside_tree():
		var space := get_world_3d().direct_space_state
		var q := PhysicsRayQueryParameters3D.create(Vector3(x, 24.0, z), Vector3(x, -12.0, z), 1)
		var hit := space.intersect_ray(q)
		if hit:
			y = float(hit["position"].y) + 0.25
	return Vector3(x, y, z)

# ---------------------------------------------------------------------------
# Clear Steel-Blue Winding River + Cascading Waterfall
# ---------------------------------------------------------------------------
func _setup_river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 72
	for i in range(segs):
		var t0 := float(i) / float(segs); var t1 := float(i + 1) / float(segs)
		var z0 := lerpf(44.0, -42.0, t0); var z1 := lerpf(44.0, -42.0, t1)
		var x0 := _river_center_x(z0); var x1 := _river_center_x(z1)
		var hw0 := lerpf(4.0, 2.2, t0); var hw1 := lerpf(4.0, 2.2, t1)
		var y0 := 0.36 + maxf(0.0, (-z0 + 18.0) * 0.016)
		var y1 := 0.36 + maxf(0.0, (-z1 + 18.0) * 0.016)
		st.set_uv(Vector2(0, t0 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x0 - hw0, y0, z0))
		st.set_uv(Vector2(1, t0 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x0 + hw0, y0, z0))
		st.set_uv(Vector2(0, t1 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x1 - hw1, y1, z1))
		st.set_uv(Vector2(1, t0 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x0 + hw0, y0, z0))
		st.set_uv(Vector2(1, t1 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x1 + hw1, y1, z1))
		st.set_uv(Vector2(0, t1 * 16.0)); st.set_normal(Vector3.UP); st.add_vertex(Vector3(x1 - hw1, y1, z1))
	var water := MeshInstance3D.new()
	water.mesh = st.commit()
	var wmat := ShaderMaterial.new()
	var wsh := Shader.new()
	wsh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, specular_schlick_ggx;
void fragment() {
	float flow = TIME * 1.15;
	float r1 = sin(UV.y * 9.0 + flow + sin(UV.x * 8.0) * 1.6) * 0.5 + 0.5;
	float r2 = sin(UV.y * 19.0 + flow * 1.6 - UV.x * 13.0) * 0.5 + 0.5;
	float edge = abs(UV.x - 0.5) * 2.0;
	float foam = smoothstep(0.66, 0.94, r1 * r2 * 0.92 + pow(edge, 2.2) * 0.58);
	vec3 deep = vec3(0.04, 0.14, 0.30);
	vec3 sky_refl = vec3(0.18, 0.38, 0.68);
	vec3 base = mix(deep, sky_refl, r1 * 0.6 + 0.12);
	ALBEDO = mix(base, vec3(0.90, 0.95, 1.0), foam * 0.78);
	ROUGHNESS = mix(0.05, 0.35, foam);
	METALLIC = 0.25;
	ALPHA = 0.92;
	NORMAL = normalize(vec3((r1 - 0.5) * 0.24, 1.0, (r2 - 0.5) * 0.24));
}
"""
	wmat.shader = wsh
	water.material_override = wmat
	add_child(water)

func _setup_waterfall() -> void:
	var ribbon := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(1.9, 13.5); pm.subdivide_depth = 16
	ribbon.mesh = pm
	ribbon.position = Vector3(-16.2, 10.6, -10.8)
	ribbon.rotation_degrees = Vector3(86.0, 18.0, 0.0)
	var rmat := ShaderMaterial.new()
	var rsh := Shader.new()
	rsh.code = """
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;
void fragment() {
	float t = TIME * 1.45;
	float s1 = sin(UV.x * 26.0 + sin(UV.y * 10.0 - t * 3.2)) * 0.5 + 0.5;
	float s2 = sin(UV.x * 46.0 - t * 0.4 + UV.y * 16.0 - t * 5.0) * 0.5 + 0.5;
	float edge_x = 1.0 - smoothstep(0.18, 0.50, abs(UV.x - 0.5));
	float fade_top = smoothstep(0.0, 0.08, UV.y);
	float fade_bot = 1.0 - smoothstep(0.68, 1.0, UV.y);
	float foam = (0.55 + 0.45 * (s1 * 0.65 + s2 * 0.35));
	ALBEDO = mix(vec3(0.76, 0.85, 0.94), vec3(0.98, 0.99, 1.0), foam);
	ALPHA = edge_x * fade_top * fade_bot * (0.48 + 0.42 * foam);
}
"""
	rmat.shader = rsh
	ribbon.material_override = rmat
	add_child(ribbon)

	var mist := GPUParticles3D.new()
	mist.position = Vector3(-16.2, 5.2, -10.2)
	mist.amount = 70; mist.lifetime = 2.4
	var mpm := ParticleProcessMaterial.new()
	mpm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	mpm.emission_box_extents = Vector3(1.8, 0.6, 1.2)
	mpm.direction = Vector3(0.15, 0.65, 0.35); mpm.spread = 48.0
	mpm.initial_velocity_min = 0.8; mpm.initial_velocity_max = 2.2
	mpm.gravity = Vector3(0.0, -0.45, 0.0)
	mpm.scale_min = 2.8; mpm.scale_max = 5.6
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	g.colors = PackedColorArray([Color(0.94, 0.97, 1.0, 0.0), Color(0.94, 0.97, 1.0, 0.36), Color(0.94, 0.97, 1.0, 0.0)])
	var gt := GradientTexture1D.new(); gt.gradient = g
	mpm.color_ramp = gt
	mist.process_material = mpm
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var d := Vector2((x - 31.5) / 31.5, (y - 31.5) / 31.5).length()
			img.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 1.8)))
	var qm := QuadMesh.new(); qm.size = Vector2(2.6, 2.6)
	var qmat := StandardMaterial3D.new()
	qmat.albedo_texture = ImageTexture.create_from_image(img)
	qmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qmat.vertex_color_use_as_albedo = true
	qmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	qmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qmat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	qm.material = qmat
	mist.draw_pass_1 = qm
	add_child(mist)

# ---------------------------------------------------------------------------
# 1. SimpleGrassTextured 2.1.2 (Dense GPU-Instanced Wind-Swaying Grass!)
# ---------------------------------------------------------------------------
func _setup_simple_grass() -> void:
	# Uses SimpleGrassTextured's real default_mesh.tres & grassbushcc008.png with a zero-warning wind shader
	var g_mesh := load("res://addons/simplegrasstextured/default_mesh.tres") as Mesh
	var g_tex := load("res://addons/simplegrasstextured/textures/grassbushcc008.png") as Texture2D
	if g_mesh == null or g_tex == null:
		return

	var grass_node := MultiMeshInstance3D.new()
	grass_node.name = "SimpleGrassField"
	var gmat := ShaderMaterial.new()
	var gsh := Shader.new()
	gsh.code = """
shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_disabled;
uniform sampler2D grass_tex : source_color, filter_linear_mipmap;
uniform vec3 tint_base : source_color = vec3(0.24, 0.38, 0.12);
uniform vec3 tint_tip : source_color = vec3(0.48, 0.62, 0.22);
varying float v_height;
varying float v_var;

void vertex() {
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	v_var = INSTANCE_CUSTOM.r;
	vec3 wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float sway = sin(TIME * 1.65 + wpos.x * 0.42 + wpos.z * 0.38 + v_var * 6.28) * 0.11 * v_height * v_height;
	VERTEX.x += sway;
	VERTEX.z += sway * 0.6;
}

void fragment() {
	vec4 tex = texture(grass_tex, UV);
	if (tex.a < 0.45) discard;
	vec3 col = tex.rgb * mix(tint_base, tint_tip, v_height) * (0.85 + 0.30 * v_var);
	ALBEDO = col;
	ROUGHNESS = 0.88;
}
"""
	gmat.shader = gsh
	gmat.set_shader_parameter("grass_tex", g_tex)
	grass_node.material_override = gmat
	grass_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grass_node)

	var transforms: Array[Transform3D] = []
	for _i in range(9500):
		var gz := _rng.randf_range(-28.0, 34.0)
		var rx := _river_center_x(gz)
		var side := -1.0 if _rng.randf() < 0.54 else 1.0
		var d := _rng.randf_range(3.6, 25.0)
		var gx := rx + side * d
		if Vector2(gx - _player_spawn_xz.x, gz - _player_spawn_xz.y).length() < 0.65:
			continue
		var gy := _height_at(gx, gz)
		var nrm := _normal_at(gx, gz)
		if nrm.y < 0.72:
			continue
		var sc := _rng.randf_range(0.58, 1.18)
		var up := nrm.lerp(Vector3.UP, 0.58).normalized()
		var yaw := _rng.randf_range(0.0, TAU)
		var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
		var right := up.cross(fwd).normalized()
		fwd = right.cross(up).normalized()
		transforms.append(Transform3D(Basis(right * sc, up * sc, fwd * sc), Vector3(gx, gy - 0.05, gz)))

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.use_custom_data = true
	mm.mesh = g_mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_custom_data(i, Color(_rng.randf(), 0.0, 0.0, 1.0))
	grass_node.multimesh = mm

# ---------------------------------------------------------------------------
# 2. Stylized Nature MegaKit — Rocks, Pebbles, Ferns, Flowers, Clover, Mushrooms
# ---------------------------------------------------------------------------
func _spawn_gltf(file_name: String, pos: Vector3, scale_v: Vector3, rot_y: float, tint := Color.WHITE) -> Node3D:
	var path := "res://assets/nature_megakit/" + file_name
	if not ResourceLoader.exists(path):
		return null
	var scn := load(path) as PackedScene
	if scn == null:
		return null
	var inst := scn.instantiate() as Node3D
	inst.position = pos
	inst.rotation.y = rot_y
	inst.scale = scale_v
	add_child(inst)
	if tint != Color.WHITE:
		_tint_meshes(inst, tint)
	return inst

func _tint_meshes(n: Node, tint: Color) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		if mi.mesh != null:
			for s in range(mi.mesh.get_surface_count()):
				var mat := mi.get_active_material(s)
				if mat is StandardMaterial3D:
					var dup := mat.duplicate() as StandardMaterial3D
					dup.albedo_color = dup.albedo_color * tint
					mi.set_surface_override_material(s, dup)
	for c in n.get_children():
		_tint_meshes(c, tint)

func _setup_megakit_rocks_and_ground_flora() -> void:
	var rocks := ["Rock_Medium_1.gltf", "Rock_Medium_2.gltf", "Rock_Medium_3.gltf"]
	var pebbles := ["Pebble_Round_1.gltf", "Pebble_Round_2.gltf", "Pebble_Round_3.gltf", "Pebble_Round_4.gltf", "Pebble_Round_5.gltf"]
	var flowers := ["Flower_3_Group.gltf", "Flower_4_Group.gltf", "Clover_1.gltf", "Clover_2.gltf"]
	var plants := ["Fern_1.gltf", "Plant_1_Big.gltf", "Plant_7_Big.gltf"]

	# Medium boulders along both riverbanks & poking out of the rushing stream (REAL trimesh collision!)
	boulder_footprints.clear()
	for i in range(42):
		var rz := _rng.randf_range(-24.0, 32.0)
		var rx_c := _river_center_x(rz)
		var in_stream := (i % 4 == 0)
		var rx := rx_c + (_rng.randf_range(-2.4, 2.4) if in_stream else (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(2.8, 6.2))
		var sc := _rng.randf_range(0.55, 0.95) if in_stream else _rng.randf_range(0.85, 1.75)
		var rfile: String = rocks[i % rocks.size()]
		var ry := _height_at(rx, rz) + (-0.15 if not in_stream else 0.12)
		var r_inst := _spawn_gltf(rfile, Vector3(rx, ry, rz), Vector3(sc, sc * _rng.randf_range(0.68, 1.05), sc), _rng.randf_range(0, TAU), Color(0.82, 0.84, 0.86))
		if r_inst != null:
			_add_solid_trimesh_recursive(r_inst)
			boulder_footprints.append(Vector3(rx, rz, sc * 1.45))

	# Smooth pebbles carpeting the wet shoreline
	for i in range(65):
		var pz := _rng.randf_range(-16.0, 31.0)
		var px := _river_center_x(pz) + (1.0 if i % 2 == 0 else -1.0) * _rng.randf_range(2.2, 5.2)
		var psc := _rng.randf_range(0.65, 1.45)
		_spawn_gltf(pebbles[i % pebbles.size()], Vector3(px, _height_at(px, pz) - 0.05, pz), Vector3.ONE * psc, _rng.randf_range(0, TAU))

	# Ferns & lush broad-leaf plants along tree bases and shady slopes (realistic scale!)
	for i in range(52):
		var fz := _rng.randf_range(-16.0, 30.0)
		var side := -1.0 if _rng.randf() < 0.56 else 1.0
		var fx := _river_center_x(fz) + side * _rng.randf_range(4.0, 15.5)
		if Vector2(fx - _player_spawn_xz.x, fz - _player_spawn_xz.y).length() < 2.2:
			continue
		var sc := _rng.randf_range(0.32, 0.62)
		_spawn_gltf(plants[i % plants.size()], Vector3(fx, _height_at(fx, fz) - 0.05, fz), Vector3.ONE * sc, _rng.randf_range(0, TAU))

	# Wildflowers & clover dotting both sunny meadows (delicate alpine scale!)
	for i in range(85):
		var wz := _rng.randf_range(-12.0, 31.0)
		var side := -1.0 if _rng.randf() < 0.58 else 1.0
		var wx := _river_center_x(wz) + side * _rng.randf_range(4.2, 16.0)
		if Vector2(wx - _player_spawn_xz.x, wz - _player_spawn_xz.y).length() < 1.6:
			continue
		var sc := _rng.randf_range(0.24, 0.42)
		_spawn_gltf(flowers[i % flowers.size()], Vector3(wx, _height_at(wx, wz) - 0.02, wz), Vector3.ONE * sc, _rng.randf_range(0, TAU))

	# Flowering bushes accenting the riverbanks
	for i in range(10):
		var bz := _rng.randf_range(-10.0, 26.0)
		var side := -1.0 if i % 2 == 0 else 1.0
		var bx := _river_center_x(bz) + side * _rng.randf_range(5.2, 12.5)
		if Vector2(bx - _player_spawn_xz.x, bz - _player_spawn_xz.y).length() < 3.6:
			continue
		var sc := _rng.randf_range(0.75, 1.15)
		_spawn_gltf("Bush_Common_Flowers.gltf" if i % 2 == 0 else "Bush_Common.gltf", Vector3(bx, _height_at(bx, bz) - 0.12, bz), Vector3.ONE * sc, _rng.randf_range(0, TAU))

	# Small mushrooms tucked near foreground boulders
	for i in range(10):
		var mz := _rng.randf_range(10.0, 28.0)
		var mx := _river_center_x(mz) + (-1.0 if i % 2 == 0 else 1.0) * _rng.randf_range(4.5, 9.0)
		_spawn_gltf("Mushroom_Common.gltf", Vector3(mx, _height_at(mx, mz) - 0.02, mz), Vector3.ONE * _rng.randf_range(0.26, 0.46), _rng.randf_range(0, TAU))

# ---------------------------------------------------------------------------
# 3. CosmoTreeGen v1.1.1 — Hero Trees & Bushes
# ---------------------------------------------------------------------------
func _spawn_cosmo_tree(preset_path: String, seed_val: int, pos: Vector3, scale_f: float, foliage_tint := Color.WHITE) -> void:
	var preset: Resource = load(preset_path)
	if preset == null:
		return
	var tree_script: GDScript = load("res://addons/cosmo_tree_gen/core/cosmo_tree_gen.gd") as GDScript
	var t := tree_script.new() as Node3D
	t.set("auto_generate", false)
	t.set("noise_seed", seed_val)
	t.position = pos
	t.rotation.y = _rng.randf_range(0.0, TAU)
	t.scale = Vector3.ONE * scale_f
	add_child(t)
	if t.has_method("apply_preset"):
		t.call("apply_preset", preset)
	if t.has_method("generate"):
		t.call("generate")
	if foliage_tint != Color.WHITE:
		_tint_meshes(t, foliage_tint)

func _setup_cosmo_trees() -> void:
	# Hero broadleaf trees (CosmoTreeGen ash.tres)
	var ash_coords := [
		Vector3(-9.8, 0.0, -7.5),   # Frames waterfall base
		Vector3(-12.5, 0.0, -10.5),
		Vector3(7.2, 0.0, 9.0),     # Hero right-side framing tree
		Vector3(11.0, 0.0, 4.5),
		Vector3(12.5, 0.0, -3.5),
		Vector3(9.2, 0.0, -8.0),
		Vector3(-11.8, 0.0, 17.5),
	]
	for i in range(ash_coords.size()):
		var c: Vector3 = ash_coords[i]
		_spawn_cosmo_tree("res://addons/cosmo_tree_gen/presets/ash.tres", 100 + i * 17, Vector3(c.x, _height_at(c.x, c.z) - 0.15, c.z), _rng.randf_range(0.95, 1.32))

	# Hero alpine conifers (CosmoTreeGen spruce.tres & pine.tres, darker alpine green tint)
	var conifer_coords := [
		Vector3(-18.5, 0.0, -1.5), Vector3(-20.5, 0.0, -15.5),
		Vector3(15.5, 0.0, -14.0), Vector3(19.0, 0.0, -18.5), Vector3(12.2, 0.0, -23.0),
		Vector3(5.2, 0.0, -27.5),  Vector3(8.8, 0.0, -30.0),  Vector3(2.8, 0.0, -31.5),
		Vector3(22.0, 0.0, -4.0),  Vector3(24.5, 0.0, -10.0),
	]
	for i in range(conifer_coords.size()):
		var c: Vector3 = conifer_coords[i]
		var is_spruce := (i % 3 != 0)
		var pp := "res://addons/cosmo_tree_gen/extra/extra_presets/spruce.tres" if is_spruce else "res://addons/cosmo_tree_gen/extra/extra_presets/pine.tres"
		var sc := _rng.randf_range(0.95, 1.42) if is_spruce else _rng.randf_range(1.45, 2.0)
		_spawn_cosmo_tree(pp, 400 + i * 23, Vector3(c.x, _height_at(c.x, c.z) - 0.2, c.z), sc, Color(0.36, 0.48, 0.36) if is_spruce else Color(0.68, 0.78, 0.62))

	# Hero Cosmo bushes (keep 4.2m clearance around player spawn!)
	for bi in range(10):
		var side := -1.0 if bi % 2 == 0 else 1.0
		var bz := _rng.randf_range(-14.0, 26.0)
		var bx := _river_center_x(bz) + side * _rng.randf_range(5.8, 13.5)
		if Vector2(bx - _player_spawn_xz.x, bz - _player_spawn_xz.y).length() < 4.5:
			continue
		_spawn_cosmo_tree("res://addons/cosmo_tree_gen/presets/bush.tres", 800 + bi * 13, Vector3(bx, _height_at(bx, bz) - 0.08, bz), _rng.randf_range(0.85, 1.25))

# ---------------------------------------------------------------------------
# Stylized Nature MegaKit — Background Pines for Deep Forest Silhouette
# ---------------------------------------------------------------------------
func _setup_megakit_bg_forest() -> void:
	var pines := ["Pine_1.gltf", "Pine_2.gltf", "Pine_3.gltf", "Pine_4.gltf", "Pine_5.gltf"]
	var bg_spots := [
		Vector3(-24.0, 0.0, 4.0),  Vector3(-22.5, 0.0, 12.0), Vector3(-18.5, 0.0, 26.0),
		Vector3(20.0, 0.0, 12.0),  Vector3(23.5, 0.0, 20.0),  Vector3(17.5, 0.0, 24.0),
		Vector3(-9.5, 0.0, -24.5), Vector3(-5.0, 0.0, -29.0), Vector3(14.0, 0.0, -28.0),
		Vector3(27.0, 0.0, -18.0), Vector3(-28.0, 0.0, -8.0), Vector3(29.0, 0.0, 2.0),
	]
	for i in range(bg_spots.size()):
		var p: Vector3 = bg_spots[i]
		var sc := _rng.randf_range(1.15, 1.85)
		_spawn_gltf(pines[i % pines.size()], Vector3(p.x, _height_at(p.x, p.z) - 0.25, p.z), Vector3.ONE * sc, _rng.randf_range(0, TAU), Color(0.76, 0.86, 0.72))

# ---------------------------------------------------------------------------
# Playable Schwarz Character + Enemies for Scale + 3rd-Person Camera
# ---------------------------------------------------------------------------
func _find_skeleton(n: Node) -> Skeleton3D:
	if n is Skeleton3D: return n as Skeleton3D
	for c in n.get_children():
		var r := _find_skeleton(c)
		if r != null: return r
	return null

func _find_anim_player(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer: return n as AnimationPlayer
	for c in n.get_children():
		var r := _find_anim_player(c)
		if r != null: return r
	return null

func _apply_idle_pose(model: Node, use_schwarz_remap := false) -> void:
	var ap := _find_anim_player(model)
	if ap == null:
		ap = AnimationPlayer.new()
		model.add_child(ap)
	var skel := _find_skeleton(model)
	if use_schwarz_remap and skel != null and ResourceLoader.exists("res://assets/animations/schwarz_anim_lib.tres"):
		var raw_lib := load("res://assets/animations/schwarz_anim_lib.tres") as AnimationLibrary
		var tmp_e: Node = load("res://scripts/Enemy.gd").new()
		var mapped_lib: AnimationLibrary = tmp_e.call("_get_remapped_lib", raw_lib, model, skel, "res://assets/models/player_ch15.scn")
		tmp_e.free()
		if mapped_lib != null:
			if ap.has_animation_library(&"schwarz"): ap.remove_animation_library(&"schwarz")
			ap.add_animation_library(&"schwarz", mapped_lib)
			if ap.has_animation(&"schwarz/pistol_idle"): ap.play(&"schwarz/pistol_idle"); return
	if ap.has_animation("Idle"): ap.play("Idle"); return
	for an in ap.get_animation_list():
		if "idle" in an.to_lower() or "walk" in an.to_lower(): ap.play(an); return

func _spawn_player() -> void:
	var px := _player_spawn_xz.x; var pz := _player_spawn_xz.y
	_player_root = Node3D.new()
	_player_root.position = Vector3(px, _height_at(px, pz), pz)
	add_child(_player_root)
	var p_scn := load("res://assets/models/player_ch15.scn") as PackedScene
	if p_scn != null:
		var model := p_scn.instantiate() as Node3D
		model.rotation.y = PI
		_player_root.add_child(model)
		_apply_idle_pose(model, true)
		if ResourceLoader.exists("res://assets/weapons/styloo/katana.res"):
			var k_mesh := load("res://assets/weapons/styloo/katana.res") as Mesh
			var skel := _find_skeleton(model)
			if k_mesh != null and skel != null:
				for bname in ["mixamorig_RightHand", "RightHand", "hand_r"]:
					var bi := skel.find_bone(bname)
					if bi >= 0:
						var ba := BoneAttachment3D.new(); ba.bone_idx = bi; skel.add_child(ba)
						var km := MeshInstance3D.new(); km.mesh = k_mesh; km.scale = Vector3.ONE * 0.85
						km.position = Vector3(0.02, 0.06, 0.02); km.rotation_degrees = Vector3(82, 0, -10)
						ba.add_child(km); break
	_tps_cam = Camera3D.new()
	_tps_cam.fov = 60.0
	_tps_cam.current = true
	add_child(_tps_cam)
	_update_cam()

func _spawn_enemies() -> void:
	if not ResourceLoader.exists("res://assets/models/Soldier.glb"):
		return
	var s_scn := load("res://assets/models/Soldier.glb") as PackedScene
	for es in [Vector3(3.4, 0.0, 5.0), Vector3(-4.5, 0.0, -3.0), Vector3(1.5, 0.0, -13.0)]:
		var en := s_scn.instantiate() as Node3D
		en.position = Vector3(es.x, _height_at(es.x, es.z), es.z)
		en.look_at_from_position(en.position, _player_root.position, Vector3.UP)
		en.rotate_y(PI)
		add_child(en)
		_apply_idle_pose(en, false)

func _update_cam() -> void:
	if _player_root == null or _tps_cam == null: return
	var b := Basis.from_euler(Vector3(_pitch, _yaw, 0.0))
	var cam_pos := _player_root.global_position + b * Vector3(0.75, 2.1, 4.35)
	var look_t := _player_root.global_position + b * Vector3(0.25, 1.95, -18.0)
	_tps_cam.look_at_from_position(cam_pos, look_t, Vector3.UP)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED:
		_yaw -= event.relative.x * 0.0028
		_pitch = clampf(_pitch - event.relative.y * 0.0025, -0.55, 0.45)

func _physics_process(delta: float) -> void:
	if _player_root == null: return
	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): inp.y -= 1.0
	if Input.is_key_pressed(KEY_S): inp.y += 1.0
	if Input.is_key_pressed(KEY_A): inp.x -= 1.0
	if Input.is_key_pressed(KEY_D): inp.x += 1.0
	if inp.length_squared() > 0.001:
		inp = inp.normalized()
		var dir := (Basis(Vector3.UP, _yaw) * Vector3(inp.x, 0.0, inp.y)).normalized()
		_player_root.position.x += dir.x * 6.5 * delta
		_player_root.position.z += dir.z * 6.5 * delta
		_player_root.position.y = lerpf(_player_root.position.y, _height_at(_player_root.position.x, _player_root.position.z), clampf(delta * 14.0, 0.0, 1.0))
		_player_root.rotation.y = lerp_angle(_player_root.rotation.y, atan2(dir.x, dir.z) + PI, clampf(delta * 10.0, 0.0, 1.0))
	_update_cam()
