extends Node3D

## Isolated Terrain3D Forest Prototype (completely separate from Main.tscn):
## Generates a rolling sculpted forest valley via Terrain3D heightmap + pine trees
## + warm campfire for a direct visual & FPS comparison against screens/forest_before_terrain3d.png.

var terrain: Node = null
var cam: Camera3D = null

func _ready() -> void:
	_setup_env()
	_setup_terrain()
	_setup_trees_and_props()

func _setup_env() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.04, 0.06, 0.10)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.18, 0.28, 0.24)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.10
	env.fog_enabled = true
	env.fog_light_color = Color(0.08, 0.13, 0.16)
	env.fog_density = 0.012
	we.environment = env
	add_child(we)

	var moon := DirectionalLight3D.new()
	moon.rotation_degrees = Vector3(-42, 32, 0)
	moon.light_color = Color(0.72, 0.85, 1.0)
	moon.light_energy = 1.2
	moon.shadow_enabled = true
	add_child(moon)

	cam = Camera3D.new()
	cam.fov = 58.0
	cam.look_at_from_position(Vector3(0.0, 4.2, 24.0), Vector3(0.0, 1.8, -12.0), Vector3.UP)
	add_child(cam)

	var lbl := Label3D.new()
	lbl.text = "NACHHER: Terrain3D Forest Valley (Isolierter Test)"
	lbl.position = Vector3(0.0, 8.8, 0.0)
	lbl.font_size = 56
	lbl.pixel_size = 0.012
	lbl.modulate = Color(0.28, 0.98, 0.76)
	lbl.outline_size = 12
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(lbl)

func _setup_terrain() -> void:
	if not ClassDB.class_exists("Terrain3D"):
		push_error("Terrain3D GDExtension not loaded")
		return
	terrain = ClassDB.instantiate("Terrain3D")
	add_child(terrain)

	# Build a smooth rolling heightmap (256x256 float) with a flat playable clearing in the center & hills around
	var sz := 256
	var h_img := Image.create(sz, sz, false, Image.FORMAT_RF)
	for z in range(sz):
		for x in range(sz):
			var nx := (float(x) / float(sz) - 0.5) * 2.0
			var nz := (float(z) / float(sz) - 0.5) * 2.0
			var dist := sqrt(nx * nx + nz * nz)
			var clearing := smoothstep(0.18, 0.65, dist)
			var hills := (sin(nx * 9.0) * cos(nz * 8.0) * 0.5 + 0.5) * 14.0 + (sin(nx * 21.0 + nz * 15.0) * 0.5 + 0.5) * 2.5
			var rim := pow(clampf((dist - 0.35) * 1.4, 0.0, 1.0), 1.8) * 18.0
			h_img.set_pixel(x, z, Color(hills * clearing + rim, 0.0, 0.0, 1.0))

	# Import heightmap + rich forest moss/dirt color map into Terrain3D region (0, 0)
	var c_img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	for z in range(sz):
		for x in range(sz):
			var h_val := h_img.get_pixel(x, z).r
			var dirt := clampf(1.0 - h_val / 4.5, 0.0, 1.0)
			var grass := Color(0.11, 0.24, 0.12, 1.0)
			var soil := Color(0.22, 0.16, 0.10, 1.0)
			var rock := Color(0.22, 0.24, 0.26, 1.0)
			var col := grass.lerp(soil, dirt * 0.65).lerp(rock, clampf((h_val - 8.0) / 10.0, 0.0, 0.8))
			c_img.set_pixel(x, z, col)

	var t_data = terrain.get("data")
	if t_data != null and t_data.has_method("import_images"):
		t_data.call("import_images", [h_img, null, c_img], Vector3(-128.0, 0.0, -128.0), 0.0, 1.0)

	# Show our color map cleanly with real lighting
	var t_mat = terrain.get("material")
	if t_mat != null:
		t_mat.set("show_checkered", false)
		t_mat.set("auto_shader", false)
		t_mat.set("shader_override_enabled", true)
		var sh := Shader.new()
		sh.code = """
shader_type spatial;
varying vec3 v_wpos;
void vertex() {
	v_wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
void fragment() {
	float h = clamp(v_wpos.y / 14.0, 0.0, 1.0);
	float n = sin(v_wpos.x * 0.45) * cos(v_wpos.z * 0.45) * 0.5 + 0.5;
	vec3 grass = mix(vec3(0.08, 0.22, 0.10), vec3(0.14, 0.30, 0.13), n);
	vec3 rock = vec3(0.22, 0.25, 0.28);
	ALBEDO = mix(grass, rock, smoothstep(0.35, 0.85, h));
	ROUGHNESS = 0.88;
}
"""
		t_mat.set("shader_override", sh)

func _setup_trees_and_props() -> void:
	var trunk_mat := StandardMaterial3D.new()
	trunk_mat.albedo_color = Color(0.24, 0.15, 0.09)
	trunk_mat.roughness = 0.92
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.10, 0.28, 0.14)
	leaf_mat.roughness = 0.85

	var positions := [
		Vector3(-12, 0.0, -14), Vector3(12, 0.0, -14), Vector3(-16, 0.8, 2), Vector3(16, 0.8, 2),
		Vector3(-9, 0.0, -24), Vector3(9, 0.0, -24), Vector3(-22, 1.8, -8), Vector3(22, 1.8, -8),
		Vector3(-14, 0.2, 12), Vector3(14, 0.2, 12), Vector3(-6, 0.2, -32), Vector3(6, 0.2, -32),
		Vector3(-26, 2.5, -22), Vector3(26, 2.5, -22), Vector3(0, 0.5, -38),
	]
	for p in positions:
		var tree := Node3D.new()
		tree.position = p
		if terrain != null:
			var t_data = terrain.get("data")
			if t_data != null and t_data.has_method("get_height"):
				var hy: float = float(t_data.call("get_height", p))
				if not is_nan(hy):
					tree.position.y = hy
		var sc := randf_range(0.95, 1.55)
		tree.scale = Vector3.ONE * sc
		var trunk := MeshInstance3D.new()
		var tc := CylinderMesh.new(); tc.top_radius = 0.25; tc.bottom_radius = 0.36; tc.height = 3.2
		trunk.mesh = tc; trunk.position = Vector3(0, 1.6, 0); trunk.material_override = trunk_mat
		tree.add_child(trunk)
		for ti in range(3):
			var cone := MeshInstance3D.new()
			var cc := CylinderMesh.new()
			cc.top_radius = 0.05; cc.bottom_radius = 2.4 - float(ti) * 0.55; cc.height = 2.8; cc.radial_segments = 9
			cone.mesh = cc; cone.position = Vector3(0, 3.0 + float(ti) * 1.6, 0); cone.material_override = leaf_mat
			tree.add_child(cone)
		add_child(tree)

	# Stylized Vefects campfire right in the clearing!
	if ResourceLoader.exists("res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01_Infinite.tscn"):
		var fsc := load("res://Vefects/Stylized Fire/VFX/Flames/Particles/VFX_Stylized_Fire_01_Infinite.tscn") as PackedScene
		if fsc != null:
			var fi := fsc.instantiate() as Node3D
			fi.position = Vector3(0.0, 0.2, 2.0)
			fi.scale = Vector3.ONE * 1.25
			add_child(fi)
			var fl := OmniLight3D.new()
			fl.position = Vector3(0.0, 1.4, 2.0)
			fl.light_color = Color(1.0, 0.56, 0.16)
			fl.light_energy = 7.5
			fl.omni_range = 24.0
			add_child(fl)
