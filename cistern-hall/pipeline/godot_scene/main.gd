extends Node3D
## Node 6 - lighting match + preview render for the drowned colonnade.
## Everything (camera, lights, exposure) is driven by res://lights.json which
## the python stage builder emits from scene_analysis.json - no hand tuning here.

@export var out_path := "res://render.png"

var cfg: Dictionary = {}


func _ready() -> void:
	_load_cfg()
	if OS.get_cmdline_user_args().has("--calib"):
		await _run_calib()
		return
	_build_environment()
	_build_post()
	_build_camera()
	_build_lights()
	_instance_scene()
	await _capture()


func _load_cfg() -> void:
	var txt := FileAccess.get_file_as_string("res://lights.json")
	cfg = JSON.parse_string(txt) if txt != "" else {}
	if cfg.is_empty():
		push_error("LIGHTS: lights.json missing or invalid")


func _run_calib() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0, 0, 0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = 1.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_build_camera()
	var packed := load("res://assets/calib.glb")
	if packed:
		add_child(packed.instantiate())
	for i in 6:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("res://calib.png")
	print("CALIB_RENDER done")
	get_tree().quit()


func _build_environment() -> void:
	var env := Environment.new()
	var e: Dictionary = cfg.get("environment", {})
	env.background_mode = Environment.BG_COLOR
	env.background_color = _c(e.get("background", [0.02, 0.02, 0.025]))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _c(e.get("ambient_color", [0.42, 0.40, 0.36])).darkened(float(e.get("ambient_darken", 0.0)))
	env.ambient_light_energy = float(e.get("ambient_energy", 0.6))
	match String(e.get("tonemap", "aces")):
		"linear":
			env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		"filmic":
			env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		"reinhard":
			env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
		_:
			env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = float(e.get("exposure", 1.0))
	env.tonemap_white = float(e.get("white", 2.0))
	env.ssao_enabled = bool(e.get("ssao", true))
	env.ssao_radius = 1.2
	env.ssao_intensity = 2.4
	env.ssao_power = 1.6
	env.ssao_detail = 0.7
	env.glow_enabled = bool(e.get("glow", true))
	env.glow_intensity = float(e.get("glow_intensity", 0.6))
	env.glow_strength = 1.0
	env.glow_bloom = 0.10
	env.glow_hdr_threshold = 1.15
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	var f: Dictionary = e.get("fog", {})
	if bool(f.get("enabled", true)):
		env.fog_enabled = true
		env.fog_light_color = _c(f.get("color", [0.82, 0.72, 0.56]))
		env.fog_light_energy = float(f.get("energy", 1.15))
		env.fog_sun_scatter = float(f.get("sun_scatter", 0.35))
		env.fog_density = float(f.get("density", 0.045))
		env.fog_aerial_perspective = float(f.get("aerial", 0.55))
		env.fog_sky_affect = float(f.get("sky_affect", 0.15))
	if bool(f.get("volumetric", false)):
		env.volumetric_fog_enabled = true
		env.volumetric_fog_density = float(f.get("vol_density", 0.035))
		env.volumetric_fog_albedo = _c(f.get("vol_color", [0.95, 0.86, 0.70]))
		env.volumetric_fog_emission = Color(0.0, 0.0, 0.0)
		env.volumetric_fog_length = 40.0
		env.volumetric_fog_detail_spread = 1.2
		env.volumetric_fog_gi_inject = 0.6
		env.volumetric_fog_anisotropy = 0.55
	env.adjustment_enabled = true
	env.adjustment_brightness = float(e.get("brightness", 1.0))
	env.adjustment_contrast = float(e.get("contrast", 1.06))
	env.adjustment_saturation = float(e.get("saturation", 0.86))
	var we := WorldEnvironment.new()
	we.environment = env
	we.name = "WorldEnvironment"
	add_child(we)


func _build_post() -> void:
	## Vignette + warm grade: the reference is a painted frame whose corners fall
	## to near black. A cheap screen-space pass is enough at this size.
	var layer := CanvasLayer.new()
	layer.name = "Post"
	layer.layer = 10
	add_child(layer)
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = """
shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float strength : hint_range(0.0, 1.5) = 0.55;
uniform float radius : hint_range(0.2, 1.5) = 0.72;
uniform vec3 tint : source_color = vec3(1.02, 0.99, 0.94);
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	vec2 d = (SCREEN_UV - 0.5) * vec2(1.55, 1.0);
	float v = smoothstep(radius, radius * 0.35, length(d));
	c *= mix(1.0 - strength, 1.0, v);
	COLOR = vec4(c * tint, 1.0);
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("strength", float(cfg.get("environment", {}).get("vignette", 0.55)))
	rect.material = mat
	layer.add_child(rect)


func _build_camera() -> void:
	var c: Dictionary = cfg.get("camera", {})
	var cam := Camera3D.new()
	cam.name = "PreviewCamera"
	cam.fov = float(c.get("fov", 30.0))
	cam.near = float(c.get("near", 0.05))
	cam.far = float(c.get("far", 90.0))
	add_child(cam)
	var pos := _v(c.get("position", [0, 1.55, 16.0]))
	var look := _v(c.get("look_at", [0, 1.55, 0.0]))
	cam.look_at_from_position(pos, look, Vector3.UP)
	cam.current = true


func _build_lights() -> void:
	var k: Dictionary = cfg.get("key", {})
	if not k.is_empty():
		var sun := DirectionalLight3D.new()
		sun.name = "KeyWindowLight"
		sun.light_color = _c(k.get("color", [1.0, 0.92, 0.82]))
		sun.light_energy = float(k.get("energy", 1.6))
		sun.shadow_enabled = bool(k.get("shadow", true))
		sun.light_specular = 0.25
		sun.directional_shadow_max_distance = 30.0
		sun.shadow_bias = 0.05
		sun.shadow_normal_bias = 1.4
		sun.shadow_blur = 1.2
		var dv: Array = k.get("direction_vector", [0.5, -0.6, 0.6])
		add_child(sun)
		sun.look_at_from_position(Vector3.ZERO, _v(dv) * 10.0, Vector3.UP)
	for sp in cfg.get("spots", []):
		var s3 := SpotLight3D.new()
		s3.name = "Shaft_" + String(sp.get("id", "s"))
		s3.light_color = _c(sp.get("color", [1.0, 0.85, 0.6]))
		s3.light_energy = float(sp.get("energy", 4.0))
		s3.spot_range = float(sp.get("range", 14.0))
		s3.spot_angle = float(sp.get("angle", 30.0))
		s3.spot_angle_attenuation = 1.9
		s3.spot_attenuation = 1.5
		s3.shadow_enabled = bool(sp.get("shadow", false))
		s3.light_specular = 0.0
		add_child(s3)
		s3.look_at_from_position(_v(sp.get("position", [0, 3, 4])),
			_v(sp.get("target", [0, 0, 6])), Vector3.UP)
	for p in cfg.get("points", []):
		var pl := OmniLight3D.new()
		pl.name = "Lamp_" + String(p.get("id", "pt"))
		pl.position = _v(p.get("position", [0, 1, 0]))
		pl.light_color = _c(p.get("color", [1, 0.7, 0.4]))
		pl.light_energy = float(p.get("energy", 3.0))
		pl.omni_range = float(p.get("range", 3.0))
		pl.omni_attenuation = 1.4
		pl.shadow_enabled = bool(p.get("shadow", false))
		pl.light_specular = 0.0
		add_child(pl)


func _instance_scene() -> void:
	var packed := load("res://assets/cistern.glb")
	if packed == null:
		push_error("SCENE: failed to load assets/cistern.glb")
		return
	var inst: Node = packed.instantiate()
	inst.name = "Cistern"
	add_child(inst)
	var tris := 0
	var surfaces := 0
	var stack: Array[Node] = [inst]
	while stack.size() > 0:
		var n: Node = stack.pop_back()
		if n is MeshInstance3D and (n as MeshInstance3D).mesh:
			var mi := n as MeshInstance3D
			for si in mi.mesh.get_surface_count():
				surfaces += 1
				var idx_len: int = mi.mesh.surface_get_array_index_len(si)
				tris += int(idx_len / 3.0) if idx_len > 0 else int(mi.mesh.surface_get_array_len(si) / 3.0)
		stack.append_array(n.get_children())
	print("PREVIEW_STATS tris=", tris, " surfaces=", surfaces)


func _capture() -> void:
	for i in 12:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_path)
	print("PREVIEW_RENDER ", out_path, " ", img.get_width(), "x", img.get_height())
	get_tree().quit()


func _c(v: Array) -> Color:
	return Color(float(v[0]), float(v[1]), float(v[2]))


func _v(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))
