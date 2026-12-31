class_name NxEnv
## Entorno: cielo, niebla volumétrica (Forward+) y niebla de profundidad de respaldo (Compatibilidad).

static func forward() -> bool: return RenderingServer.get_current_rendering_method() == "forward_plus"

static func city(spec: Dictionary) -> Environment:
	var e := Environment.new(); e.background_mode = Environment.BG_SKY; var sky := Sky.new(); var m := ShaderMaterial.new(); m.shader = load("res://shaders/sky.gdshader")
	m.set_shader_parameter("top", Color(str(spec.top))); m.set_shader_parameter("hor", Color(str(spec.hor))); m.set_shader_parameter("cloud", Color(str(spec.hor))); if spec.has("hdri"): m.set_shader_parameter("hdri", load("res://assets/hdri/%s.hdr" % spec.hdri)); m.set_shader_parameter("hdri_gain", {"altiplano_night": 1.4, "urban_rain": .16, "coastal_night": 1.2}.get(str(spec.hdri).get_slice("/", 0), .5))
	sky.sky_material = m; sky.radiance_size = Sky.RADIANCE_SIZE_256; sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL; e.sky = sky # nunca QUALITY: recalcular el cielo entero cuesta medio cuadro
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color(str(spec.fog)).lightened(.38); e.ambient_light_energy = .74; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	_common(e); e.ssr_enabled = forward(); e.ssr_max_steps = 48; e.ssr_fade_in = .15; e.ssr_fade_out = 2.0; e.ssr_depth_tolerance = .3; e.fog_enabled = true; e.fog_light_color = Color(str(spec.hor)).lerp(Color(str(spec.fog)), .25); e.fog_light_energy = .5; e.fog_density = spec.dens; e.fog_sky_affect = .35; e.fog_aerial_perspective = .25; e.fog_height = 6.0; e.fog_height_density = .004
	if forward():
		e.ssao_enabled = true; e.ssao_radius = 1.6; e.ssao_intensity = 2.4; e.ssil_enabled = true; e.ssil_radius = 6.0; e.ssil_intensity = 1.6
		e.volumetric_fog_enabled = true; e.volumetric_fog_density = spec.vol; e.volumetric_fog_albedo = Color("c9d6dc"); e.volumetric_fog_emission = Color(str(spec.hor)); e.volumetric_fog_emission_energy = .2; e.volumetric_fog_length = 110.0; e.volumetric_fog_anisotropy = .45; e.volumetric_fog_ambient_inject = .25; e.volumetric_fog_detail_spread = 2.0; e.volumetric_fog_sky_affect = .3
	return e

static func hq() -> Environment:
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("030608"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("a3adb0"); e.ambient_light_energy = .95; _common(e)
	e.fog_enabled = true; e.fog_light_color = Color("0c1a1e"); e.fog_density = .003; e.ssao_enabled = forward(); e.ssao_radius = 1.2; e.ssao_intensity = 2.6; e.ssil_enabled = forward(); e.ssil_radius = 5.0; e.ssil_intensity = 2.0
	if forward(): e.volumetric_fog_enabled = true; e.volumetric_fog_density = .0045; e.volumetric_fog_albedo = Color("d4dcdc"); e.volumetric_fog_length = 48.0; e.volumetric_fog_anisotropy = .3; e.volumetric_fog_ambient_inject = .15
	return e

static func _common(e: Environment) -> void:
	e.tonemap_mode = Environment.TONE_MAPPER_AGX; e.tonemap_exposure = 1.55; e.tonemap_white = 8.0
	e.glow_enabled = true; e.glow_intensity = .62; e.glow_strength = 1.0; e.glow_bloom = .04; e.glow_hdr_threshold = 1.0; e.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	e.adjustment_enabled = true; e.adjustment_contrast = 1.2; e.adjustment_saturation = 1.22; e.adjustment_color_correction = grade()

static var _lut: GradientTexture1D

## Gradación de color por canal: sombras hacia azul petróleo, medios neutros y altas luces cálidas.
static func grade() -> GradientTexture1D:
	if _lut == null:
		var g := Gradient.new(); g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC; g.set_color(0, Color(.004, .012, .018)); g.set_offset(1, 1.0); g.set_color(1, Color(1.0, .985, .945))
		for q in [[.12, Color(.098, .118, .130)], [.30, Color(.288, .303, .310)], [.55, Color(.560, .552, .540)], [.80, Color(.832, .806, .764)]]: g.add_point(q[0], q[1])
		_lut = GradientTexture1D.new(); _lut.gradient = g; _lut.width = 256
	return _lut
