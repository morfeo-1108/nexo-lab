class_name NxAtmosphere
extends Node3D
## Ciclo de día y noche con cinco estados de clima y transiciones continuas. Gobierna sol, cielo, niebla, lluvia, humedad, luces urbanas y rayos.

const WEATHER := {
	"despejado": {"cover": .18, "rain": 0.0, "fog": .5, "wet": .05, "sun": 1.0, "storm": 0.0},
	"nublado": {"cover": .55, "rain": 0.0, "fog": .7, "wet": .15, "sun": .75, "storm": 0.0},
	"niebla": {"cover": .75, "rain": 0.0, "fog": 2.3, "wet": .3, "sun": .55, "storm": 0.0},
	"lluvia": {"cover": 1.0, "rain": .65, "fog": 1.3, "wet": 1.0, "sun": .22, "storm": 0.0},
	"tormenta": {"cover": 1.0, "rain": 1.0, "fog": 1.7, "wet": 1.0, "sun": .12, "storm": 1.0}}
const DAY_SECONDS := 1440.0

var hour := 23.2
var weather := "lluvia"
var auto_weather := true
var time_scale := 1.0
var city: NxCity
var env: Environment
var refl: NxPlanarReflector
var rain: NxRain
var sun: DirectionalLight3D
var bolt: DirectionalLight3D
var thunder: AudioStreamPlayer
var rain_snd: AudioStreamPlayer
var now: Dictionary = {}
var night := 1.0
var weather_lock := false ## escenas: los valores fijados a mano no regresan al clima
var _next := 95.0
var _bolt_t := 9.0
var _bolt := 0.0
var _rng := RandomNumberGenerator.new()

func setup(c: NxCity, e: Environment, r: NxPlanarReflector, w: String, h: float) -> void:
	city = c; env = e; refl = r; weather = w; hour = h; now = (WEATHER[w] as Dictionary).duplicate()

func _ready() -> void:
	sun = DirectionalLight3D.new(); sun.name = "Sun"; sun.shadow_enabled = true; sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if Story.quality > 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; sun.directional_shadow_max_distance = [90.0, 140.0, 260.0][Story.quality]; sun.shadow_blur = 1.4; sun.light_angular_distance = .6; add_child(sun)
	bolt = DirectionalLight3D.new(); bolt.light_color = Color("cfe0ff"); bolt.rotation_degrees = Vector3(-55, 70, 0); bolt.visible = false; add_child(bolt)
	rain = NxRain.new([1800, 3600, 6000][Story.quality]); add_child(rain)
	thunder = AudioStreamPlayer.new(); thunder.stream = load("res://audio/thunder.ogg"); thunder.volume_db = -5; add_child(thunder)
	rain_snd = AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://audio/rain.ogg"); s.loop = true; rain_snd.stream = s; rain_snd.volume_db = -60; add_child(rain_snd); rain_snd.play(); _apply()

func clock() -> String: return "%02d:%02d" % [int(hour), int(fposmod(hour, 1.0) * 60.0)]

func set_weather(w: String) -> void: weather = w; auto_weather = false

## Presupuesto de luces: solo las lámparas más cercanas alumbran y, de ellas, unas pocas proyectan sombra.
var _lt := 0.0
func _budget(d: float) -> void:
	_lt -= d
	if _lt > 0.0 or night < .02 or not is_inside_tree(): return
	_lt = .4; var cam := get_viewport().get_camera_3d(); if cam == null: return
	var o := cam.global_position; var l: Array = []
	for e in city.lamps(): if is_instance_valid(e[0]) and city.mask[int(e[1])] > .01: l.append([(e[0] as Light3D).global_position.distance_squared_to(o), e[0]])
	l.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0]); var lit: int = [16, 36, 96][Story.quality]; var sh: int = [1, 4, 12][Story.quality]
	for i in l.size(): var li: Light3D = l[i][1]; li.visible = i < lit; if not li.has_meta("sh"): li.set_meta("sh", li.shadow_enabled)
	for i in l.size(): var li: Light3D = l[i][1]; li.shadow_enabled = i < sh and bool(li.get_meta("sh"))

func _process(d: float) -> void:
	_budget(d); hour = fposmod(hour + d * time_scale * 24.0 / DAY_SECONDS, 24.0); var to: Dictionary = WEATHER[weather]
	if not weather_lock: for k in to: now[k] = move_toward(now[k], to[k], d * (.05 if k == "wet" and to[k] < now[k] else .14) * (3.0 if k == "fog" else 1.0))
	if auto_weather:
		_next -= d
		if _next <= 0.0: _next = _rng.randf_range(80, 170); weather = WEATHER.keys()[_rng.randi() % 5]
	_bolt = maxf(0.0, _bolt - d * 4.5)
	if now.storm > .5:
		_bolt_t -= d
		if _bolt_t <= 0.0: _bolt_t = _rng.randf_range(6, 17); _bolt = 1.0; get_tree().create_timer(_rng.randf_range(.5, 2.2)).timeout.connect(thunder.play)
	_apply()

## El cielo solo se vuelve a calcular cuando cambió algo que se note; hacerlo en cada cuadro costaba 17 ms en una MX350.
var _sky_h := -9.0
var _sky_c := -9.0
func _sky_due(cov: float) -> bool:
	if absf(hour - _sky_h) < .035 and absf(cov - _sky_c) < .02: return false
	_sky_h = hour; _sky_c = cov; return true

func _apply() -> void:
	var a := (hour - 6.0) / 12.0 * PI; var el := sin(a); night = 1.0 - smoothstep(-.10, .16, el); var gold := exp(-pow((el - .08) / .20, 2.0)); var cov: float = now.cover; var sp: Dictionary = city.spec
	var n_top := Color(str(sp.top)); var n_hor := Color(str(sp.hor)); var d_top := Color("3f74b4").lerp(Color("828e98"), cov); var d_hor := Color("b4cde0").lerp(Color("a9b1b5"), cov); d_hor = d_hor.lerp(Color("ff9d5c"), gold * (1.0 - cov * .7)); d_top = d_top.lerp(Color("5a5f8e"), gold * .6)
	var top := d_top.lerp(n_top, night); var hor := d_hor.lerp(n_hor, night); var sm := env.sky.sky_material as ShaderMaterial; var dir := Vector3(cos(a) * .85, maxf(el, .02) if night < .5 else -el, .42).normalized()
	if _sky_due(cov): sm.set_shader_parameter("top", top); sm.set_shader_parameter("hor", hor); sm.set_shader_parameter("cloud", Color("eef1f3").lerp(Color("7d868c"), cov * .85).lerp(n_hor, night)); sm.set_shader_parameter("sun_col", Color("fff1dc").lerp(Color("ff8a45"), gold)); sm.set_shader_parameter("sun_dir", dir); sm.set_shader_parameter("cover", cov); sm.set_shader_parameter("night", night); sm.set_shader_parameter("flash", 0.0)
	sun.look_at_from_position(Vector3.ZERO, -dir, Vector3.UP); sun.light_color = Color("fff0da").lerp(Color("ff9350"), gold).lerp(Color("8fb0d8"), night); sun.light_energy = lerpf(2.6 * clampf(el * 3.0, 0, 1) * now.sun, .10 * (1.0 - cov * .7), night); sun.light_volumetric_fog_energy = 1.0
	env.ambient_light_color = d_hor.lerp(d_top, .4).lerp(Color(str(sp.fog)).lightened(.38), night); env.ambient_light_energy = lerpf(.85 - cov * .15, .52, night) + _bolt * .5
	env.fog_light_color = hor.lerp(Color(str(sp.fog)), .25 * night); env.fog_light_energy = lerpf(.85, .5, night); env.fog_density = float(sp.dens) * lerpf(float(sp.get("day_fog", .35)), 1.0, night) * float(now.fog)
	if env.volumetric_fog_enabled: env.volumetric_fog_density = float(sp.vol) * lerpf(float(sp.get("day_fog", .35)), 1.0, night) * float(now.fog); env.volumetric_fog_emission = hor; env.volumetric_fog_emission_energy = lerpf(.45, .2, night)
	RenderingServer.global_shader_parameter_set("nx_wet", now.wet); city.ground.set_shader_parameter("rain", now.rain); city.ground.set_shader_parameter("base_reflect", lerpf(.18, .55, now.wet))
	rain.visible = now.rain > .02; rain.drops.amount_ratio = clampf(now.rain, .05, 1.0); rain.splashes.amount_ratio = clampf(now.rain, .05, 1.0); rain_snd.volume_db = linear_to_db(clampf(float(now.rain) * .3, .0005, 1.0))
	bolt.visible = _bolt > .02; bolt.light_energy = _bolt * 2.0; var pw := snappedf(night, .05); city.set_power(Vector4(pw, pw, pw, pw))
	if refl and refl.reflect_env: var q := refl.reflect_env; q.ambient_light_color = env.ambient_light_color; q.ambient_light_energy = env.ambient_light_energy; q.fog_light_color = env.fog_light_color; q.fog_light_energy = env.fog_light_energy; q.fog_density = env.fog_density
