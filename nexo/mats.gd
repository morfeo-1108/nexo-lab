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

## Material con mapas reales de assets/pbr (Poly Haven, CC0). `n` = "categoría/nombre".
static func real(n: String, meters: float, tint := Color.WHITE, wet := 1.0, vcol := false, triplanar := true) -> StandardMaterial3D:
	var key := "R%s|%s|%s|%s|%s|%s" % [n, meters, tint.to_html(), wet, vcol, triplanar]
	if _cache.has(key): return _cache[key]
	var m := StandardMaterial3D.new(); var p := "res://assets/pbr/" + n; m.albedo_texture = load(p + "_a.jpg"); m.albedo_color = tint; m.normal_enabled = true; m.normal_texture = load(p + "_n.jpg"); var orm: Texture2D = load(p + "_orm.jpg")
	m.ao_enabled = true; m.ao_texture = orm; m.ao_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED; m.roughness_texture = orm; m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN; m.roughness = wet; m.metallic_texture = orm; m.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_BLUE; m.metallic = 1.0
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; m.vertex_color_use_as_albedo = vcol; m.uv1_triplanar = triplanar; m.uv1_world_triplanar = triplanar; m.uv1_scale = Vector3.ONE / meters; _cache[key] = m; return m

## Muro con sombreador propio: una lectura por textura en vez de tres y detalle de uso.
static func muro(n: String, meters: float, tint := Color.WHITE, dirt := 1.0, relief := 1.0) -> ShaderMaterial:
	var key := "M%s|%s|%s|%s" % [n, meters, tint, dirt]
	if _cache.has(key): return _cache[key]
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/muro.gdshader"); var p := "res://assets/pbr/" + n; m.set_shader_parameter("tex_a", load(p + "_a.jpg")); m.set_shader_parameter("tex_n", load(p + "_n.jpg")); m.set_shader_parameter("tex_orm", load(p + "_orm.jpg")); m.set_shader_parameter("tex_var", puddles()); m.set_shader_parameter("meters", meters); m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b)); m.set_shader_parameter("dirt", dirt); m.set_shader_parameter("relief", relief); _cache[key] = m; return m

static func glass() -> ShaderMaterial:
	if not _cache.has("glass"): var m := ShaderMaterial.new(); m.shader = load("res://shaders/glass.gdshader"); m.set_shader_parameter("shop", tex("shop_e")); _cache["glass"] = m
	return _cache["glass"]

## Volumen de fondo con fachada fotográfica (ambientCG, CC0). `tile` = metros que cubre la foto.
static func photo(n: String, tile: float, lit: float) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/photo.gdshader"); var p := "res://assets/pbr/facade/" + n
	for q in [["tex_a", "_a"], ["tex_n", "_n"], ["tex_r", "_r"], ["tex_e", "_e"]]: m.set_shader_parameter(q[0], load(p + q[1] + ".jpg"))
	m.set_shader_parameter("tile", tile); m.set_shader_parameter("lit", lit); return m

static var _pud: NoiseTexture2D

## Charcos irregulares: FastNoiseLite con deformación de dominio.
static func puddles() -> NoiseTexture2D:
	if _pud == null:
		var f := FastNoiseLite.new(); f.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH; f.seed = 47; f.frequency = .0065; f.fractal_octaves = 4; f.fractal_gain = .45; f.domain_warp_enabled = true; f.domain_warp_amplitude = 38.0; f.domain_warp_frequency = .009; _pud = NoiseTexture2D.new(); _pud.width = 1024; _pud.height = 1024; _pud.seamless = true; _pud.generate_mipmaps = true; _pud.noise = f
		var g := Gradient.new(); g.set_color(0, Color.BLACK); g.set_offset(0, .52); g.set_color(1, Color.WHITE); g.set_offset(1, .66); _pud.color_ramp = g
	return _pud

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
	var real_ := set_name.contains("/"); var at := func(x: String) -> Texture2D: return load("res://assets/pbr/%s_%s.jpg" % [set_name, x]) if real_ else tex(set_name + "_" + x)
	m.set_shader_parameter("tex_a", at.call("a")); m.set_shader_parameter("tex_n", at.call("n")); m.set_shader_parameter("tex_orm", at.call("orm")); m.set_shader_parameter("tex_puddle", puddles())
	m.set_shader_parameter("tile", tile); m.set_shader_parameter("base_reflect", base_reflect); m.set_shader_parameter("tint", tint)
	return m

static func screen(n: Variant, gain := 1.4, alpha := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/screen.gdshader")
	m.set_shader_parameter("tex_e", n if n is Texture2D else tex(n)); m.set_shader_parameter("gain", gain); m.set_shader_parameter("alpha", alpha)
	return m
