extends Node3D
## Intro narrativo (92 s), renderizado en tiempo real con las ocho técnicas. Espacio, Esc o clic: saltar.

const END := 92.0
const HQ := Vector3(3000, 0, 0)
var t := 0.0
var city: NxCity
var hq: NxHQ
var op: NxHuman
var abril: NxHuman
var cam: Camera3D
var refl: NxPlanarReflector
var rain: NxRain
var we: WorldEnvironment
var env_city: Environment
var env_hq: Environment
var key_light: OmniLight3D
var flash: DirectionalLight3D
var score: AudioStreamPlayer
var rain_snd: AudioStreamPlayer
var hum: AudioStreamPlayer
var line: Label
var tag: Label
var tag_bar: ColorRect
var black: ColorRect
var doc: Control
var doc_scope: RichTextLabel
var logo: Control
var skip: Label
var _shot := -1
var _fired: Dictionary = {}
var _leaving := false
var _step_phase := 0.0

# [inicio, pos0, mira0, fov0, pos1, mira1, fov1]
const SHOTS := [
	[0.0, Vector3(-46, 74, 150), Vector3(40, 26, -160), 56.0, Vector3(-30, 58, 92), Vector3(44, 26, -170), 52.0],
	[14.0, Vector3(-40, 66, 86), Vector3(26, 14, -170), 56.0, Vector3(-36, 64, 66), Vector3(22, 14, -180), 54.0],
	[30.0, Vector3(3.4, .55, 19), Vector3(-.4, 1.6, 0), 40.0, Vector3(2.4, .75, 9), Vector3(-1.2, 1.7, -14), 44.0],
	[42.0, Vector3(-4.4, 1.55, -29.5), Vector3(-11.2, 2.2, -37.6), 52.0, Vector3(-6.3, 1.7, -33.0), Vector3(-11.8, 2.1, -38.0), 46.0],
	[52.0, Vector3(0, 60, 0), Vector3(0, 60, -10), 50.0, Vector3(0, 60, 0), Vector3(0, 60, -10), 50.0],
	[63.4, Vector3(3010.5, 4.6, 11.0), Vector3(2998, 2.0, -6), 58.0, Vector3(3007.6, 2.7, 6.0), Vector3(2999.4, 1.9, -7), 54.0],
	[76.0, Vector3(3002.0, 1.62, 1.6), Vector3(3000.9, 1.62, -8), 44.0, Vector3(3001.55, 1.6, .2), Vector3(3000.7, 1.7, -8), 40.0]]

func _ready() -> void:
	city = NxCity.new("bogota"); add_child(city); hq = NxHQ.new(); hq.position = HQ; add_child(hq); hq.visible = false
	op = NxHuman.new(); op.idle = "idle_neutral_01"; add_child(op); abril = NxHuman.new("business_female_01"); add_child(abril); abril.position = HQ + Vector3(-2.5, 0, -4.4); abril.rotation.y = PI * .92; abril.visible = false
	cam = Camera3D.new(); cam.far = 1500; cam.near = .08; add_child(cam); cam.current = true
	rain = NxRain.new(); add_child(rain); refl = NxPlanarReflector.new(); add_child(refl); refl.add_material(city.ground); refl.add_material(hq.ground)
	env_city = NxEnv.city(city.spec); env_hq = NxEnv.hq(); we = WorldEnvironment.new(); we.environment = env_city; add_child(we); Story.apply_quality(env_hq, null, null); Story.apply_quality(env_city, refl, rain)
	key_light = OmniLight3D.new(); key_light.light_color = Color("9fc6d8"); key_light.light_energy = 1.1; key_light.omni_range = 6.0; key_light.light_volumetric_fog_energy = 0; add_child(key_light)
	flash = DirectionalLight3D.new(); flash.light_color = Color("cfe0ff"); flash.light_energy = 0; flash.rotation_degrees = Vector3(-50, 70, 0); flash.visible = false; add_child(flash)
	city.set_power(Vector4.ONE); _sound(); _ui()
	for a in OS.get_cmdline_user_args(): if a.begins_with("t="): t = float(a.substr(2)); score.seek(t) # salto para pruebas
	_apply(0.0)

func _player(n: String, db: float, loop := false) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % n); s.loop = loop; p.stream = s; p.volume_db = db; add_child(p); return p

func _sound() -> void:
	score = _player("intro_score", -3); score.play(); rain_snd = _player("rain", -13, true); rain_snd.play(); hum = _player("hq_hum", -60, true); hum.play()
	for n in ["thunder", "key", "step", "power_down"]: var p := _player(n, {"thunder": -4, "key": -8, "step": -14, "power_down": -5}[n]); p.name = "s_" + n; p.max_polyphony = 3

func _sfx(n: String) -> void: (get_node("s_" + n) as AudioStreamPlayer).play()

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl); var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(root)
	var gt := GradientTexture2D.new(); var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0, 0, 0, .78)); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); var sh := TextureRect.new(); sh.texture = gt; sh.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); sh.offset_top = -260; sh.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(sh)
	black = ColorRect.new(); black.color = Color("020507"); black.set_anchors_preset(Control.PRESET_FULL_RECT); black.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(black)
	_doc(root); _logo(root)
	line = Story.label(root, "", 27, Color("eef4f3")); line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); line.offset_top = -128; line.offset_bottom = -52; line.offset_left = 140; line.offset_right = -140; line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8)); line.add_theme_constant_override("shadow_offset_y", 2); line.add_theme_constant_override("shadow_outline_size", 6)
	tag = Story.label(root, "", 21, Color("eef4f3"), "jetbrains-mono-latin-700-normal"); tag.position = Vector2(76, 60); tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8)); tag.add_theme_constant_override("shadow_outline_size", 6); tag_bar = ColorRect.new(); tag_bar.color = Story.CYAN; tag_bar.position = Vector2(56, 58); tag_bar.size = Vector2(5, 32); root.add_child(tag_bar)
	skip = Story.label(root, "Espacio para saltar", 15, Color("b8c6c9")); skip.set_anchors_preset(Control.PRESET_TOP_RIGHT); skip.offset_left = -260; skip.offset_right = -40; skip.offset_top = 40; skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _doc(root: Control) -> void:
	doc = Control.new(); doc.set_anchors_preset(Control.PRESET_CENTER); doc.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(doc); var m := "jetbrains-mono-latin-400-normal"; var b := "jetbrains-mono-latin-700-normal"; var y := -210.0
	for r in [["NEXO  /  ORDEN DE EJERCICIO 47", 22, Color("eef4f3"), b], ["Bogotá, réplica 3", 17, Color("8fa5ab"), m], ["", 10, Color.WHITE, m], ["Cliente     Consorcio Meridiano", 17, Color("c4d2d4"), m], ["Duración    47 minutos", 17, Color("c4d2d4"), m], ["Firma       J. Moncada, Operadora 00", 17, Color("c4d2d4"), m]]:
		var l := Story.label(doc, r[0], r[1], r[2], r[3]); l.position = Vector2(-380, y); y += 34 if r[1] > 12 else 14
	var ln := ColorRect.new(); ln.color = Color(Story.CYAN, .35); ln.position = Vector2(-380, y + 14); ln.size = Vector2(760, 1); doc.add_child(ln)
	var c := Story.label(doc, "Alcance autorizado", 17, Color("8fa5ab"), m); c.position = Vector2(-380, y + 36)
	doc_scope = RichTextLabel.new(); doc_scope.bbcode_enabled = true; doc_scope.scroll_active = false; doc_scope.fit_content = true; doc_scope.autowrap_mode = TextServer.AUTOWRAP_OFF; doc_scope.add_theme_font_override("normal_font", load("res://fonts/%s.woff2" % b)); doc_scope.add_theme_font_size_override("normal_font_size", 62); doc_scope.position = Vector2(-384, y + 62); doc_scope.size = Vector2(800, 90); doc.add_child(doc_scope); doc.visible = false

func _logo(root: Control) -> void:
	logo = Control.new(); logo.set_anchors_preset(Control.PRESET_CENTER); logo.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(logo); logo.visible = false
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 6); logo.add_child(h); h.name = "Row"
	for p in [["NEXO", Color("eef4f3")], ["//", Story.CYAN], ["LAB", Color("eef4f3")]]: var l := Story.label(h, p[0], 104, p[1], "Sora"); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .28)); l.add_theme_constant_override("shadow_offset_y", 3); l.add_theme_constant_override("shadow_outline_size", 3)
	h.position = Vector2(-300, -120); h.resized.connect(func() -> void: h.position = Vector2(-h.size.x * .5, -h.size.y * .5 - 40))

func _once(k: String, at: float) -> bool:
	if t < at or _fired.has(k): return false
	_fired[k] = true; return t < at + 1.0

func _ease(x: float) -> float: return x * x * (3.0 - 2.0 * x)

func _process(d: float) -> void:
	t += d
	if t >= END and not _leaving: _leave()
	_apply(d)

func _apply(d: float) -> void:
	var i := 0
	for k in SHOTS.size(): if t >= SHOTS[k][0]: i = k
	var a: Array = SHOTS[i]; var e: float = SHOTS[i + 1][0] if i + 1 < SHOTS.size() else END; var u := clampf((t - a[0]) / (e - a[0]), 0, 1); var us := lerpf(u, _ease(u), .5)
	cam.position = (a[1] as Vector3).lerp(a[4], us) + Vector3(sin(t * .9), sin(t * 1.27), 0) * .012; cam.look_at((a[2] as Vector3).lerp(a[5], us)); cam.fov = lerpf(a[3], a[6], us)
	if i != _shot: _shot = i; _enter(i)
	_power(); _actors(i, d); _text(); _light(d)
	var bk := 0.0; bk = maxf(bk, 1.0 - clampf(t / 2.4, 0, 1)); for k in range(1, SHOTS.size()): if k != 1: bk = maxf(bk, 1.0 - clampf(absf(t - float(SHOTS[k][0])) / .45, 0, 1))
	if i == 4: bk = 1.0
	bk = maxf(bk, clampf((t - 90.2) / 1.6, 0, 1)); black.color.a = bk
	doc.visible = t > 52.4 and t < 63.0; doc.modulate.a = clampf((t - 52.4) / .7, 0, 1) * clampf((63.0 - t) / .5, 0, 1); if doc.visible: _scope()
	logo.visible = t > 78.0; logo.modulate.a = clampf((t - 78.0) / 1.6, 0, 1); skip.modulate.a = clampf((t - 3.0) / 1.0, 0, 1) * clampf((76.0 - t), 0, 1) * .85
	rain_snd.volume_db = lerpf(rain_snd.volume_db, -13.0 if i < 2 else (-9.0 if i < 4 else (-26.0 if i == 4 else -34.0)), minf(d * 3, 1)); hum.volume_db = lerpf(hum.volume_db, -14.0 if i >= 5 else -60.0, minf(d * 3, 1))

func _enter(i: int) -> void:
	var inside := i >= 5; var e := env_hq if inside else env_city; we.environment = e; refl.set_env(e); RenderingServer.global_shader_parameter_set("nx_wet", .25 if inside else 1.0); hq.visible = inside; city.visible = not inside and i != 4; rain.visible = not inside and i != 4; abril.visible = inside
	refl.camera.current = true
	match i:
		2: op.position = Vector3(-1.4, 0, 6.0); op.rotation.y = 0; op.speed = 1.4; _recoat(op)
		3: op.position = Vector3(-7.6, 0, -34.4); op.rotation.y = 1.18; op.speed = 0; _recoat(op); city.gate.gust = 1.7
		5: op.position = HQ + Vector3(4.6, 0, -4.4); op.rotation.y = 1.0; op.speed = 0; _recoat(op); hq.banner.reset()
		6: op.position = HQ + Vector3(1.0, 0, -.35); op.rotation.y = 0; _recoat(op)
	op.visible = i in [2, 3, 5, 6]

func _recoat(o: NxHuman) -> void: o.force_update_transform(); o._sp = o.speed

func _power() -> void:
	# apagón por distritos en 14.5 / 17.5 / 20.5 / 23.5; la ciudad vuelve a medias para la calle
	if t >= 42.0: return
	if t < 14.0 or t > 31.0: return
	var v := Vector4.ONE; var hits := [14.5, 17.5, 20.5, 23.5]; var order := [3, 2, 1, 0]
	if t >= 30.0: city.set_power(Vector4(.55, .0, .35, .0)); return
	for k in 4:
		if t >= hits[k]:
			var x: float = t - hits[k]; v[order[k]] = 0.0 if x > .42 else (1.0 if fmod(x * 11.0, 1.0) > .55 else .12)
			if _once("p%d" % k, hits[k]): _sfx("power_down")
	city.set_power(v)

func _actors(i: int, d: float) -> void:
	if i == 2:
		op.position.z -= op.speed * d; var s := floorf(op.phase / PI); if s != _step_phase: _step_phase = s; _sfx("step")
	if i == 3: op.look_yaw = .15 * sin(t * .6)
	if i == 5: op.look_yaw = .25; abril.look_yaw = -.2 + .1 * sin(t * .5)
	match i:
		2: key_light.position = op.position + Vector3(1.8, 2.3, 1.2); key_light.light_energy = 1.3
		3: key_light.position = op.position + Vector3(1.4, 2.2, .6); key_light.light_energy = .8
		5: key_light.position = op.position + Vector3(.8, 2.4, 1.6); key_light.light_energy = .5
		6: key_light.position = op.position + Vector3(1.3, 2.2, 1.0); key_light.light_energy = .8
		_: key_light.light_energy = 0

func _light(_d: float) -> void:
	var f := 0.0; for at in [9.6, 27.4, 37.2]: var x := t - float(at); if x > 0 and x < .7: f = maxf(f, exp(-x * 7.0) * (1.0 if fmod(x * 9.0, 1.0) < .6 else .3))
	flash.visible = f > .01; flash.light_energy = f * 1.6; ((env_city.sky.sky_material) as ShaderMaterial).set_shader_parameter("flash", f * .9)
	for k in [10.7, 28.6, 38.6]: if _once("th%s" % k, k): _sfx("thunder")

func _scope() -> void:
	var s := "10.47.0.0/28"; var cur := "" if t > 57.4 else "[color=#55e9df]|[/color]" if fmod(t, .8) < .45 else "[color=#00000000]|[/color]"; var out := ""
	if t < 54.6: out = "[color=#eef4f3]%s[/color]" % s
	elif t < 55.7: out = "[color=#eef4f3]10.47.0.0/2[/color]%s[color=#eef4f3]8[/color]" % cur
	else:
		if _once("k0", 55.7): _sfx("key")
		out = "[color=#eef4f3]10.47.0.0/[/color]%s[color=#f2b76b]8[/color]" % cur
	if doc_scope.text != out: doc_scope.text = out

func _text() -> void:
	line.modulate.a = 0; tag.modulate.a = 0; tag_bar.modulate.a = 0
	for b in Story.data.intro:
		if t < b.a or t > b.b: continue
		var al: float = clampf((t - b.a) / .5, 0, 1) * clampf((b.b - t) / .45, 0, 1)
		if b.k == "tag":
			var n := int(clampf((t - b.a) * 34.0, 0, str(b.t).length())); tag.text = str(b.t).substr(0, n); tag.modulate.a = clampf((b.b - t) / .3, 0, 1); tag_bar.modulate.a = tag.modulate.a
		else: line.text = b.t; line.modulate.a = al

func _input(e: InputEvent) -> void:
	if _leaving or t < .6: return
	if (e is InputEventKey and e.pressed and e.physical_keycode in [KEY_SPACE, KEY_ESCAPE, KEY_ENTER]) or (e is InputEventMouseButton and e.pressed) or (e is InputEventJoypadButton and e.pressed): _leave()

func _leave() -> void:
	_leaving = true; Story.intro_seen = true; Story.save_settings(); RenderingServer.global_shader_parameter_set("nx_power", Vector4.ONE); Story.go("menu")
