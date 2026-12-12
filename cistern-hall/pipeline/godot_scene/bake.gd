extends SceneTree
## Node 7 - bake a ready-to-open Godot scene (.tscn) from the generated GLB plus
## the calibrated camera / parsed lighting, then report import integrity.
##
##   godot --headless --path godot_scene --script res://bake.gd -- \
##         --glb=res://assets/cistern.glb --out=res://cistern_scene.tscn

var cfg: Dictionary = {}
var glb_path := "res://assets/cistern.glb"
var out_path := "res://cistern_scene.tscn"

const VIGNETTE_SHADER := """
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


func _initialize() -> void:
	cfg = _read_json("res://lights.json")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--glb="):
			glb_path = a.substr(6)
		elif a.begins_with("--out="):
			out_path = a.substr(6)
	var root := Node3D.new()
	root.name = "CisternHall"
	_build_env(root)
	_build_camera(root)
	_build_lights(root)
	_build_glb(root)
	_build_post(root)

	var ps := PackedScene.new()
	var err := ps.pack(root)
	if err != OK:
		push_error("BAKE: pack failed %d" % err)
		quit(1)
		return
	err = ResourceSaver.save(ps, out_path)
	print("BAKE_SAVED ", out_path, " err=", err)
	print("BAKE_STATS ", JSON.stringify(_stats(root)))
	quit(0)


func _read_json(p: String) -> Dictionary:
	var txt := FileAccess.get_file_as_string(p)
	return JSON.parse_string(txt) if txt != "" else {}


func _build_env(root: Node3D) -> void:
	var e: Dictionary = cfg.get("environment", {})
	var env := Environment.new()
	env.resource_name = "CisternEnv"
	env.background_mode = Environment.BG_COLOR
	env.background_color = _c(e.get("background", [0.02, 0.02, 0.025]))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _c(e.get("ambient_color", [0.52, 0.48, 0.42])).darkened(float(e.get("ambient_darken", 0.0)))
	env.ambient_light_energy = float(e.get("ambient_energy", 0.9))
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
		env.fog_light_energy = float(f.get("energy", 1.05))
		env.fog_sun_scatter = float(f.get("sun_scatter", 0.45))
		env.fog_density = float(f.get("density", 0.014))
		env.fog_aerial_perspective = float(f.get("aerial", 0.35))
		env.fog_sky_affect = float(f.get("sky_affect", 0.15))
	env.adjustment_enabled = true
	env.adjustment_brightness = float(e.get("brightness", 1.0))
	env.adjustment_contrast = float(e.get("contrast", 1.04))
	env.adjustment_saturation = float(e.get("saturation", 0.88))
	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	root.add_child(we)
	we.owner = root


func _build_camera(root: Node3D) -> void:
	var c: Dictionary = cfg.get("camera", {})
	var cam := Camera3D.new()
	cam.name = "PreviewCamera"
	cam.fov = float(c.get("fov", 30.2))
	cam.near = float(c.get("near", 0.05))
	cam.far = float(c.get("far", 90.0))
	cam.current = true
	root.add_child(cam)
	cam.look_at_from_position(_v(c.get("position", [0, 1.545, 16])),
		_v(c.get("look_at", [0, 1.545, 0])), Vector3.UP)
	cam.owner = root


func _build_lights(root: Node3D) -> void:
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
		root.add_child(sun)
		sun.look_at_from_position(Vector3.ZERO, _v(k.get("direction_vector", [0.5, -0.6, 0.6])) * 10.0, Vector3.UP)
		sun.owner = root
	for sp in cfg.get("spots", []):
		var s3 := SpotLight3D.new()
		s3.name = "Shaft_" + String(sp.get("id", "s"))
		s3.light_color = _c(sp.get("color", [1.0, 0.85, 0.6]))
		s3.light_energy = float(sp.get("energy", 2.0))
		s3.spot_range = float(sp.get("range", 14.0))
		s3.spot_angle = float(sp.get("angle", 36.0))
		s3.spot_angle_attenuation = 1.9
		s3.spot_attenuation = 1.5
		s3.shadow_enabled = bool(sp.get("shadow", false))
		s3.light_specular = 0.0
		root.add_child(s3)
		s3.look_at_from_position(_v(sp.get("position", [0, 3, 4])),
			_v(sp.get("target", [0, 0, 6])), Vector3.UP)
		s3.owner = root
	for p in cfg.get("points", []):
		var pl := OmniLight3D.new()
		pl.name = "Lamp_" + String(p.get("id", "pt"))
		pl.light_color = _c(p.get("color", [1, 0.7, 0.4]))
		pl.light_energy = float(p.get("energy", 3.0))
		pl.omni_range = float(p.get("range", 3.0))
		pl.omni_attenuation = 1.4
		pl.shadow_enabled = bool(p.get("shadow", false))
		root.add_child(pl)
		pl.position = _v(p.get("position", [0, 1, 0]))
		pl.owner = root


func _build_glb(root: Node3D) -> void:
	var packed := load(glb_path) as PackedScene
	if packed == null:
		push_error("BAKE: GLB load failed " + glb_path)
		return
	var inst := packed.instantiate()
	inst.name = "CisternGeometry"
	root.add_child(inst)
	# ONLY the instance root gets the owner: setting it recursively would make
	# the packer inline every mesh *and* keep the instance (geometry doubles).
	inst.owner = root


func _build_post(root: Node3D) -> void:
	var strength := float(cfg.get("environment", {}).get("vignette", 0.55))
	if strength <= 0.0:
		return
	var layer := CanvasLayer.new()
	layer.name = "Post"
	layer.layer = 10
	root.add_child(layer)
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.anchor_right = 1.0
	rect.anchor_bottom = 1.0
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = VIGNETTE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("strength", strength)
	rect.material = mat
	layer.add_child(rect)
	rect.owner = root
	layer.owner = root


func _stats(n: Node) -> Dictionary:
	var tris := 0
	var meshes := 0
	var mats := {}
	var lights := 0
	var stack: Array[Node] = [n]
	while stack.size() > 0:
		var nd: Node = stack.pop_back()
		if nd is Light3D:
			lights += 1
		if nd is MeshInstance3D and (nd as MeshInstance3D).mesh:
			meshes += 1
			var mi := nd as MeshInstance3D
			for s in mi.mesh.get_surface_count():
				var idx: int = mi.mesh.surface_get_array_index_len(s)
				tris += int(idx / 3.0) if idx > 0 else int(mi.mesh.surface_get_array_len(s) / 3.0)
				var m := mi.mesh.surface_get_material(s)
				if m:
					mats[m.resource_name] = true
		stack.append_array(nd.get_children())
	return {"triangles": tris, "mesh_instances": meshes, "materials": mats.size(), "lights": lights}


func _c(v: Array) -> Color:
	return Color(float(v[0]), float(v[1]), float(v[2]))


func _v(v: Array) -> Vector3:
	return Vector3(float(v[0]), float(v[1]), float(v[2]))
