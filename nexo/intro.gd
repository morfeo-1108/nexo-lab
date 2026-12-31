extends Node3D
## Intro narrado (100 s) en Facatativá, renderizado en tiempo real. Dos voces: Julia Moncada por la radio y el técnico del taller. Espacio, Esc o clic: saltar.

const END := 100.0
const HQ := Vector3(3000, 0, 0)
## Entrada de cada línea de data/voz.json; la música está compuesta sobre estos tiempos (tools/audio/tiempos.json).
const VOZ := {"i01": 1.6, "i02": 8.0, "i03": 15.0, "i04": 21.4, "i05": 26.9, "i06": 33.2, "i07": 39.6, "i08": 44.4, "i09": 50.0, "i10": 55.2, "i11": 62.1, "i12": 66.7, "i13": 73.0, "i14": 77.1, "i15": 83.0, "i16": 87.4}
const HITS := [26.0, 27.6, 29.2, 30.8] ## Bogotá se apaga por distritos
var glow: ShaderMaterial
var dog: NxDog
var farol: OmniLight3D
var atm: NxAtmosphere
var t := 0.0
var city: NxCity
var hq: NxHQ
var op: NxHuman
var cam: Camera3D
var refl: NxPlanarReflector
var we: WorldEnvironment
var env_hq: Environment
var key_light: OmniLight3D
var flash: DirectionalLight3D
var score: AudioStreamPlayer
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
	[0.0, Vector3(90, 32, -212), Vector3(150, 9, -66), 50.0, Vector3(121, 13, -152), Vector3(151, 9, -64), 44.0],
	[19.0, Vector3(-22, 47, -338), Vector3(22, 17, 100), 50.0, Vector3(-13, 41, -286), Vector3(24, 20, 130), 42.0],
	[38.4, Vector3(41.5, 1.05, -152.6), Vector3(33, 1.35, -153.4), 42.0, Vector3(43.0, 1.2, -152.4), Vector3(36, 1.45, -153.2), 46.0],
	[48.5, Vector3(-49, 1.3, -214), Vector3(-63, 7, -240), 50.0, Vector3(-55.5, 1.5, -225), Vector3(-66, 13, -245), 46.0],
	[54.0, Vector3(0, 60, 0), Vector3(0, 60, -10), 50.0, Vector3(0, 60, 0), Vector3(0, 60, -10), 50.0],
	[71.5, Vector3(3004.6, 2.4, 3.9), Vector3(2998.2, 1.1, -3.6), 58.0, Vector3(3002.6, 1.95, 2.0), Vector3(2997.6, 1.15, -3.8), 52.0],
	[82.0, Vector3(2997.9, 1.62, -1.2), Vector3(2996.2, 1.25, -3.6), 44.0, Vector3(2997.4, 1.56, -1.9), Vector3(2996.1, 1.3, -3.6), 38.0]]
const SKY := {0: [6.25, "nublado", 1.5], 1: [23.2, "nublado", 1.0], 2: [5.7, "nublado", 1.8], 3: [5.6, "nublado", 2.2]} ## hora, clima y densidad de niebla
var faca: NxFaca
var env_faca: Environment

func _ready() -> void:
	cam = Camera3D.new(); cam.far = 4200; cam.near = .08; add_child(cam); cam.position = SHOTS[0][1]; cam.current = true
	faca = NxCity.make("facatativa") as NxFaca; faca.pins = [Vector3(-13, 0, -286), Vector3(36, 0, -153), Vector3(-60, 0, -236)]; add_child(faca); faca.prepare(cam.position, faca.radius); city = faca; 
	if not ("sin_base" in OS.get_cmdline_user_args()): hq = NxBase.new("facatativa"); hq.position = HQ; add_child(hq); hq.visible = false # la bandera solo sirve para capturas con poca memoria
	op = NxHuman.new(); op.idle = "idle_neutral_01"; add_child(op); dog = NxDog.new(1, .86); add_child(dog); dog.visible = false
	refl = NxPlanarReflector.new(); add_child(refl); refl.add_material(faca.ground); 
	if hq: refl.add_material(hq.ground)
	env_hq = NxEnv.hq(); env_hq.volumetric_fog_density = .012; env_hq.ambient_light_energy = .42; env_faca = NxEnv.city(faca.spec); we = WorldEnvironment.new(); we.environment = env_faca; add_child(we)
	atm = NxAtmosphere.new(); atm.setup(faca, env_faca, refl, "nublado", 6.25); atm.auto_weather = false; atm.time_scale = 0.0; add_child(atm); Story.apply_quality(env_hq, null, null); Story.apply_quality(env_faca, refl, atm.rain)
	var gm := MeshInstance3D.new(); var gq := QuadMesh.new(); gq.size = Vector2(2700, 560); gm.mesh = gq; gm.position = Vector3(260, 215, 3050); gm.rotation.y = PI; glow = ShaderMaterial.new(); glow.shader = load("res://shaders/resplandor.gdshader"); gm.material_override = glow; gm.name = "Bogota"; gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(gm)
	key_light = OmniLight3D.new(); key_light.light_color = Color("9fc6d8"); key_light.light_energy = 1.1; key_light.omni_range = 6.0; key_light.light_volumetric_fog_energy = 0; add_child(key_light)
	var fl := NxKit.node("city/industrial_wall_lamp"); fl.position = Vector3(35.85, 2.75, -156.42); add_child(fl); for g in fl.find_children("*", "GeometryInstance3D", true, false) + ([fl] if fl is GeometryInstance3D else []): (g as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	farol = OmniLight3D.new(); farol.position = fl.position + Vector3(0, -.05, .55); farol.light_color = Color("ffb066"); farol.light_energy = 4.2; farol.omni_range = 11.0; farol.omni_attenuation = 1.15; farol.shadow_enabled = true; farol.light_volumetric_fog_energy = 2.0; farol.visible = false; add_child(farol)
	flash = DirectionalLight3D.new(); flash.light_color = Color("cfe0ff"); flash.light_energy = 0; flash.rotation_degrees = Vector3(-50, 70, 0); flash.visible = false; add_child(flash)
	_sound(); _ui()
	for a in OS.get_cmdline_user_args(): if a.begins_with("t="): t = float(a.substr(2)); score.seek(t) # salto para pruebas
	_apply(0.0)

func _player(n: String, db: float, loop := false) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://audio/%s.ogg" % n); s.loop = loop; p.stream = s; p.volume_db = db; add_child(p); return p

func _sound() -> void:
	add_child(NxRitmo.new())
	score = _player("intro_score", -4); score.play(); hum = _player("hq_hum", -60, true); hum.play()
	for n in ["key", "step", "power_down"]: var p := _player(n, {"key": -8, "step": -14, "power_down": -9}[n]); p.name = "s_" + n; p.max_polyphony = 3

func _sfx(n: String) -> void: (get_node("s_" + n) as AudioStreamPlayer).play()

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl); var root := Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(root)
	var gt := GradientTexture2D.new(); var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, 0)); g.set_color(1, Color(0, 0, 0, .78)); gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1); var sh := TextureRect.new(); sh.texture = gt; sh.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); sh.offset_top = -260; sh.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(sh)
	black = ColorRect.new(); black.color = Color("020507"); black.set_anchors_preset(Control.PRESET_FULL_RECT); black.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(black)
	_doc(root); _logo(root)
	line = Story.label(root, "", 27, Color("eef4f3")); line.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); line.offset_top = -128; line.offset_bottom = -52; line.offset_left = 140; line.offset_right = -140; line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; line.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8)); line.add_theme_constant_override("shadow_offset_y", 2); line.add_theme_constant_override("shadow_outline_size", 6)
	tag = Story.label(root, "", 21, Color("eef4f3"), "jetbrains-mono-latin-700-normal"); tag.position = Vector2(76, 60); tag.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8)); tag.add_theme_constant_override("shadow_outline_size", 6); tag_bar = ColorRect.new(); tag_bar.color = Story.CYAN; tag_bar.position = Vector2(56, 58); tag_bar.size = Vector2(5, 32); root.add_child(tag_bar)
	skip = Story.label(root, "Mantén Espacio para saltar", 15, Color("b8c6c9")); skip.set_anchors_preset(Control.PRESET_TOP_RIGHT); skip.offset_left = -260; skip.offset_right = -40; skip.offset_top = 40; skip.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

func _doc(root: Control) -> void: # registro de la noche: los tres primeros renglones están vacíos
	doc = Control.new(); doc.set_anchors_preset(Control.PRESET_CENTER); doc.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(doc); var h := Story.label(doc, "NODO 0  /  GRABACIONES DE LA NOCHE", 21, Color("eef4f3"), "jetbrains-mono-latin-700-normal"); h.position = Vector2(-380, -262); var ln := ColorRect.new(); ln.color = Color(Story.CYAN, .35); ln.position = Vector2(-380, -220); ln.size = Vector2(760, 1); doc.add_child(ln)
	doc_scope = RichTextLabel.new(); doc_scope.bbcode_enabled = true; doc_scope.scroll_active = false; doc_scope.autowrap_mode = TextServer.AUTOWRAP_OFF; doc_scope.add_theme_font_override("normal_font", load("res://fonts/jetbrains-mono-latin-400-normal.woff2")); doc_scope.add_theme_font_size_override("normal_font_size", 20); doc_scope.add_theme_constant_override("line_separation", 8); doc_scope.position = Vector2(-380, -204); doc_scope.size = Vector2(780, 470); doc.add_child(doc_scope); doc.visible = false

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
	_skip(d)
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
	var bk := 0.0; bk = maxf(bk, 1.0 - clampf((t - 5.6) / 2.6, 0, 1)); for k in range(1, SHOTS.size()): bk = maxf(bk, 1.0 - clampf(absf(t - float(SHOTS[k][0])) / .45, 0, 1))
	if i == 4: bk = 1.0
	if t >= 91.25: bk = 1.0 # la lámpara se apaga
	black.color.a = bk
	doc.visible = t > 54.5 and t < 71.2; doc.modulate.a = clampf((t - 54.5) / .9, 0, 1) * clampf((71.2 - t) / .5, 0, 1); if doc.visible: _scope()
	logo.visible = t > 91.5; logo.modulate.a = clampf((t - 91.5) / .35, 0, 1) * clampf((99.6 - t) / 1.4, 0, 1); skip.modulate.a = clampf((t - 3.0) / 1.0, 0, 1) * clampf((90.0 - t), 0, 1) * .85
	hum.volume_db = lerpf(hum.volume_db, -14.0 if i >= 5 else -60.0, minf(d * 3, 1))

func _enter(i: int) -> void:
	var inside := i >= 5; var e := env_hq if inside else env_faca; we.environment = e; refl.set_env(e); if hq: hq.visible = inside
	faca.visible = not inside; atm.set_process(not inside); refl.camera.current = true
	if SKY.has(i): atm.hour = SKY[i][0]; atm.weather = SKY[i][1]; atm.now = (NxAtmosphere.WEATHER[SKY[i][1]] as Dictionary).duplicate(); atm.now.fog = SKY[i][2]; atm.now.rain = 0.0; atm.now.wet = {1: .08, 2: .7}.get(i, .3); atm.weather_lock = true; atm._apply()
	if inside: RenderingServer.global_shader_parameter_set("nx_wet", .04); RenderingServer.global_shader_parameter_set("nx_power", Vector4.ONE)
	match i:
		2: op.position = Vector3(29.6, .18, -153.6); op.rotation.y = -PI * .5; op.speed = 1.4; _recoat(op); dog.position = Vector3(30.5, .02, -154.75); dog.rotation.y = -PI * .5; dog.to_mode("paso"); dog.speed = 1.4
		5: op.stop_act(); op.position = HQ + Vector3(-3.8, 0, -3.15); op.rotation.y = 0.0; op.speed = 0; _recoat(op); op.act("work_table", 0.0, 60.0)
	farol.visible = i == 2; op.visible = i in [2, 5, 6]; dog.visible = i == 2; glow.set_shader_parameter("gain", 1.0 if i == 1 else 0.0)

func _recoat(o: NxHuman) -> void: o.force_update_transform(); o._sp = o.speed

## Bogotá se apaga en el horizonte; Facatativá sigue encendida.
func _power() -> void:
	if t < 19.0 or t > 38.5: return
	var v := Vector4.ONE
	for k in 4:
		if t >= HITS[k]:
			var x: float = t - HITS[k]; v[[2, 0, 3, 1][k]] = 0.0 if x > .5 else (.9 if fmod(x * 9.0, 1.0) > .5 else .15)
			if _once("p%d" % k, HITS[k]): _sfx("power_down")
	glow.set_shader_parameter("sector", v)

func _actors(i: int, d: float) -> void:
	if i == 2:
		op.position.x += op.speed * d; dog.position.x += dog.speed * d; dog.step(d); var s := floorf(op.phase / PI); if s != _step_phase: _step_phase = s; _sfx("step")
	match i:
		2: key_light.position = op.position + Vector3(2.2, 2.3, 1.3); key_light.light_energy = .6
		5: key_light.position = op.position + Vector3(.8, 2.4, 1.6); key_light.light_energy = .5
		6: key_light.position = op.position + Vector3(1.3, 2.2, 1.0); key_light.light_energy = .8
		_: key_light.light_energy = 0

func _light(_d: float) -> void:
	if _once("lampara", 91.2): _sfx("key")
	for k in VOZ: if _once("v" + k, VOZ[k]): NxVoz.play(self, k, false)

func _scope() -> void:
	var n := int(clampf((t - 55.0) * 2.6, 0, 11)); var out := ""; var miss := t > 62.0; var bl := fmod(t, .9) < .5
	for i in n:
		var m := i + 1 if i < 10 else 47; var clk := Story.clock(m - 1); if i == 10: out += "[color=#3c5058]   ···[/color]\n"
		if m <= 3: out += "[color=%s]%02d   %s   %s[/color]\n" % ["#f2b76b" if miss else "#6d8088", m, clk, ("                              " if not miss or bl else "sin audio") if miss else ""]
		else: out += "[color=%s]%02d   %s   J. M.   00:59   %s[/color]\n" % ["#3f545b" if miss else "#c4d2d4", m, clk, "▁▂▅▃▂▆▃▁▂▃▅▂▁▃".substr(m % 5, 9)]
	if doc_scope.text != out: doc_scope.text = out

func _text() -> void:
	line.modulate.a = 0; tag.modulate.a = 0; tag_bar.modulate.a = 0
	for b in Story.data.intro:
		if t < b.a or t > b.b: continue
		var n := int(clampf((t - b.a) * 34.0, 0, str(b.t).length())); tag.text = str(b.t).substr(0, n); tag.modulate.a = clampf((b.b - t) / .3, 0, 1); tag_bar.modulate.a = tag.modulate.a
	for k in VOZ:
		var v := NxVoz.line(k); var x: float = t - float(VOZ[k]); if x < 0.0 or x > float(v.dur) + .5: continue
		line.text = v.text; line.add_theme_color_override("font_color", Color("a9e6e0") if v.who == "julia" else Color("eef4f3")); line.modulate.a = clampf(x / .25, 0, 1) * clampf((float(v.dur) + .5 - x) / .4, 0, 1)

func _input(e: InputEvent) -> void:
	if _leaving or t < .6: return
	if e is InputEventJoypadButton and e.pressed: _leave()

## Se salta manteniendo la tecla un segundo: un toque suelto no lo corta.
var _hold := 0.0
func _skip(d: float) -> void:
	if _leaving or t < .6: return
	_hold = _hold + d if Input.is_physical_key_pressed(KEY_SPACE) or Input.is_physical_key_pressed(KEY_ESCAPE) else 0.0
	if _hold > 1.0: _leave()

func _leave() -> void:
	_leaving = true; Story.intro_seen = true; Story.save_settings(); RenderingServer.global_shader_parameter_set("nx_power", Vector4.ONE); var to := Story.after_intro; Story.after_intro = "menu"; Story.go(to)
