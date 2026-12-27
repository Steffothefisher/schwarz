extends SceneTree

var _frames := 0
var _hook: Node3D = null
var _cable: MeshInstance3D = null

func _init() -> void:
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.08, 0.11, 0.14)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.72)
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_intensity = 0.45
	we.environment = env
	root.add_child(we)

	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-32, 36, 0)
	key.light_color = Color(1.0, 0.96, 0.92)
	key.light_energy = 2.0
	root.add_child(key)

	var rim := DirectionalLight3D.new()
	rim.rotation_degrees = Vector3(-18, -145, 0)
	rim.light_color = Color(0.45, 0.95, 0.80)
	rim.light_energy = 1.4
	root.add_child(rim)

	var ps: GDScript = load("res://scripts/Player.gd")
	var dummy: Node = ps.new()
	_hook = dummy.call("_build_grapple_hook_mesh")
	dummy.free()
	_hook.position = Vector3(0.15, 0.0, 0.0)
	_hook.rotation_degrees = Vector3(-14.0, -48.0, 12.0)
	root.add_child(_hook)

	# Braided steel cable tied right into the rear eyelet ring
	_cable = MeshInstance3D.new()
	var zcyl := CylinderMesh.new()
	zcyl.top_radius = 0.015; zcyl.bottom_radius = 0.015; zcyl.radial_segments = 10; zcyl.height = 1.6
	_cable.mesh = zcyl
	var zmat := ShaderMaterial.new()
	var zsh := Shader.new()
	zsh.code = """
shader_type spatial;
render_mode specular_schlick_ggx;
void fragment() {
	float twist = sin(UV.y * 160.0 + UV.x * 18.84955) * 0.5 + 0.5;
	float strand = smoothstep(0.25, 0.85, twist);
	ALBEDO = mix(vec3(0.08, 0.09, 0.10), vec3(0.32, 0.34, 0.37), strand);
	METALLIC = 0.86;
	ROUGHNESS = mix(0.58, 0.30, strand);
}
"""
	zmat.shader = zsh
	_cable.material_override = zmat
	var eye_local := Vector3(0.0, 0.0, 0.98)
	_cable.position = eye_local
	_cable.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_hook.add_child(_cable)

	var cam := Camera3D.new()
	cam.fov = 42.0
	cam.look_at_from_position(Vector3(0.0, 0.42, 1.45), Vector3(0.05, 0.0, 0.0), Vector3.UP)
	root.add_child(cam)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 20:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://screens"))
		var img := root.get_texture().get_image()
		if img:
			img.save_png(ProjectSettings.globalize_path("res://screens/zipline_hook_preview.png"))
			print("SAVED: screens/zipline_hook_preview.png (%dx%d)" % [img.get_width(), img.get_height()])
		quit(0)
		return true
	return false
