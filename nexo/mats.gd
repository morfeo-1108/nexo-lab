class_name NxMats
## Biblioteca de materiales PBR. Todos usan mapas reales: albedo, normal y ORM.

static var _cache: Dictionary = {}

static func tex(n: String) -> Texture2D: return load("res://tex/%s.png" % n) as Texture2D

static func pbr(set_name: String, meters: float, tint := Color.WHITE, wet := 1.0, triplanar := true) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s" % [set_name, meters, tint.to_html(), wet, triplanar]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex(set_name + "_a"); m.albedo_color = tint
	m.normal_enabled = true; m.normal_texture = tex(set_name + "_n"); m.normal_scale = 0.9
	var orm := tex(set_name + "_orm")
	m.ao_enabled = true; m.ao_texture = orm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	m.roughness_texture = orm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = wet
	m.metallic_texture = orm; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if triplanar:
		m.uv1_triplanar = true; m.uv1_world_triplanar = true; m.uv1_scale = Vector3.ONE / meters
	else: m.uv1_scale = Vector3.ONE / meters
	_cache[key] = m
	return m

static func glow(c: Color, e := 3.0) -> StandardMaterial3D:
	var key := "glow%s%s" % [c.to_html(), e]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.BLACK; m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = e
	_cache[key] = m
	return m

static func facade(style: String, lit: float, energy := 1.7) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/facade.gdshader")
	m.set_shader_parameter("tex_a", tex(style + "_a")); m.set_shader_parameter("tex_n", tex(style + "_n"))
	m.set_shader_parameter("tex_orm", tex(style + "_orm")); m.set_shader_parameter("tex_e", tex(style + "_e"))
	m.set_shader_parameter("lit", lit); m.set_shader_parameter("energy", energy)
	return m

static func ground(set_name: String, tile: float, base_reflect: float, tint := Color.WHITE) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/ground.gdshader")
	m.set_shader_parameter("tex_a", tex(set_name + "_a")); m.set_shader_parameter("tex_n", tex(set_name + "_n"))
	m.set_shader_parameter("tex_orm", tex(set_name + "_orm")); m.set_shader_parameter("tex_puddle", tex("puddle"))
	m.set_shader_parameter("tile", tile); m.set_shader_parameter("base_reflect", base_reflect); m.set_shader_parameter("tint", tint)
	return m

static func screen(n: Variant, gain := 1.4, alpha := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/screen.gdshader")
	m.set_shader_parameter("tex_e", n if n is Texture2D else tex(n)); m.set_shader_parameter("gain", gain); m.set_shader_parameter("alpha", alpha)
	return m
