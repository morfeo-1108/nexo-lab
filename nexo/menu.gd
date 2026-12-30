extends Node3D
## Menú principal y Archivo 47: campañas, ciudades y cadena de los 25 eslabones, con la ciudad elegida viva al fondo.

const VIEWS := {"facatativa": [Vector3(120, 17, -186), Vector3(170, 9, -64), 50.0], "bogota": [Vector3(-5, 9, 36), Vector3(5, 13, -70), 56.0], "medellin": [Vector3(-5, 11, -30), Vector3(12, 15, -160), 58.0], "cali": [Vector3(-7, 7, 30), Vector3(6, 8, -70), 56.0], "cartagena": [Vector3(6, 7.5, 0), Vector3(34, 5, -90), 58.0], "santa_marta": [Vector3(12, 7, 6), Vector3(58, 2, -96), 56.0], "hq": [Vector3(5.4, 1.75, 1.2), Vector3(-1.2, 1.95, -10), 54.0]}
var stage: Node3D
var cam: Camera3D
var we: WorldEnvironment
var refl: NxPlanarReflector
var root: Control
var home: Control
var archive: Control
var fade: ColorRect
var list: VBoxContainer
var body: VBoxContainer
var place := ""
var sel := 0
var t := 0.0
var _busy := false

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; cam = Camera3D.new(); cam.far = 1500; add_child(cam); cam.current = true; we = WorldEnvironment.new(); add_child(we); _load(Campaign.city()); _ui()
	var p := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://audio/hq_hum.ogg"); s.loop = true; p.stream = s; p.volume_db = -16; add_child(p); p.play()
	for a in OS.get_cmdline_user_args(): if a.begins_with("archive="): sel = int(a.substr(8)); home.visible = false; archive.visible = true; _load(Story.data.campaigns[sel].env); _pick(sel) # para pruebas

func _load(id: String) -> void:
	if id == place: return
	place = id
	if stage: stage.queue_free(); refl.queue_free()
	stage = Node3D.new(); add_child(stage); refl = NxPlanarReflector.new(); add_child(refl); var e: Environment; var rain: NxRain = null
	if id == "hq":
		var h := NxHQ.new(); stage.add_child(h); refl.add_material(h.ground); e = NxEnv.hq(); RenderingServer.global_shader_parameter_set("nx_wet", .25); var o := NxHuman.new(); o.idle = "idle_neutral_01"; stage.add_child(o); o.position = Vector3(3.5, 0, -3.9); o.rotation.y = 2.5
	else:
		var c := NxCity.make(id); stage.add_child(c); refl.add_material(c.ground); e = NxEnv.city(c.spec); c.set_power(Vector4.ONE); RenderingServer.global_shader_parameter_set("nx_wet", 1.0 if c.spec.rain else .3)
		if c.spec.rain: rain = NxRain.new(3000); stage.add_child(rain)
	we.environment = e; Story.apply_quality(e, refl, rain); refl.camera.current = true; cam.current = true; t = 0; _cam()

func _cam() -> void:
	var v: Array = VIEWS[place]; var k := .4 if place == "hq" else 6.0; cam.position = v[0] + Vector3(sin(t * .07) * k, sin(t * .05) * k * .25, 0); cam.look_at(v[1]); cam.fov = v[2]

func _process(d: float) -> void: t += d; _cam()

func _ui() -> void:
	var cl := CanvasLayer.new(); add_child(cl); root = Control.new(); root.set_anchors_preset(Control.PRESET_FULL_RECT); root.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(root); _home(); _archive(); archive.visible = false
	fade = ColorRect.new(); fade.color = Color("020507"); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(fade); create_tween().tween_property(fade, "color:a", 0.0, .9)

func _shade(p: Control, w: float, solid := .25) -> void:
	var g := Gradient.new(); g.set_color(0, Color(.008, .022, .03, .95)); g.set_color(1, Color(.008, .022, .03, 0)); g.add_point(solid, Color(.008, .022, .03, .9)); var gt := GradientTexture2D.new(); gt.gradient = g; var r := TextureRect.new(); r.texture = gt; r.set_anchors_preset(Control.PRESET_LEFT_WIDE); r.offset_right = w; r.mouse_filter = Control.MOUSE_FILTER_IGNORE; p.add_child(r)

func _home() -> void:
	home = Control.new(); home.set_anchors_preset(Control.PRESET_FULL_RECT); home.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(home); _shade(home, 760); var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 4); h.position = Vector2(68, 92); home.add_child(h)
	for p in [["NEXO", Color("eef4f3")], ["//", Story.CYAN], ["LAB", Color("eef4f3")]]: Story.label(h, p[0], 62, p[1], "Sora")
	var l := NxUI.wrap(Story.label(home, Story.data.logline, 18, Color("b9c8cb")), 440); l.position = Vector2(70, 184); l.size = Vector2(440, 90)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 8); v.position = Vector2(68, 320); v.custom_minimum_size = Vector2(330, 0); home.add_child(v)
	var first := NxUI.button(v, "Continuar" if Campaign.started() else "Empezar en Facatativá", func() -> void: Story.city = Campaign.city() if Campaign.started() else "base_facatativa"; Story.hour = float(NxCity.CITIES[Campaign.city()].hour); _to("world"), 20); _new_btn(v); NxUI.button(v, "Tablero de contratos", func() -> void: _to("nexo_lab"), 20); NxUI.button(v, "Archivo: historia y contratos", func() -> void: _open(true), 20); NxUI.button(v, "Ver el intro", func() -> void: _to("intro"), 20)
	var q := NxUI.button(v, "", func() -> void: pass, 20); var ql := func() -> void: q.text = "Calidad gráfica: " + ["baja", "media", "alta"][Story.quality]
	ql.call(); q.pressed.connect(func() -> void: Story.quality = (Story.quality + 1) % 3; Story.save_settings(); ql.call(); var p := place; place = ""; _load(p)); NxUI.button(v, "Ajustar a mi PC", func() -> void: _to("ajuste"), 20); NxUI.button(v, "Salir", func() -> void: get_tree().quit(), 20); first.grab_focus()

func _new_btn(v: Control) -> void:
	if not Campaign.started(): return
	var b := NxUI.button(v, "Campaña nueva", func() -> void: pass, 20); b.pressed.connect(func() -> void:
		if b.text == "Campaña nueva": b.text = "Borrar avance y empezar"; return
		Campaign.reset(); NxContratos.act = ""; Story.city = "base_facatativa"; Story.hour = float(NxCity.CITIES.facatativa.hour); Story.after_intro = "world"; _to("intro"))

func _archive() -> void:
	archive = Control.new(); archive.set_anchors_preset(Control.PRESET_FULL_RECT); archive.mouse_filter = Control.MOUSE_FILTER_IGNORE; root.add_child(archive); _shade(archive, 1180, .78); var a := Story.label(archive, "Archivo", 34, Color("eef4f3"), "Sora"); a.position = Vector2(56, 34)
	var bk := NxUI.button(archive, "Volver", func() -> void: _open(false), 16, false); bk.position = Vector2(56, 652); bk.custom_minimum_size = Vector2(120, 38)
	list = VBoxContainer.new(); list.position = Vector2(56, 104); list.custom_minimum_size = Vector2(286, 0); list.add_theme_constant_override("separation", 7); archive.add_child(list)
	for i in Story.data.campaigns.size(): var c: Dictionary = Story.data.campaigns[i]; NxUI.button(list, "%s    %s\n        %s" % [c.num, c.name, c.city], _pick.bind(i), 17)
	NxUI.button(list, "Personajes", _cast, 17); NxUI.button(list, "Los 47 minutos", _chain, 17); NxUI.button(list, "Créditos", _credits, 17)
	var sc := ScrollContainer.new(); sc.position = Vector2(378, 100); sc.size = Vector2(560, 590); sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; archive.add_child(sc); body = VBoxContainer.new(); body.custom_minimum_size = Vector2(540, 0); body.add_theme_constant_override("separation", 7); sc.add_child(body)

func _open(on: bool) -> void:
	archive.visible = on; home.visible = not on
	if on: _pick(sel)
	else: _swap(Campaign.city())

func _swap(id: String) -> void:
	if id == place or _busy: return
	_busy = true; var tw := create_tween(); tw.tween_property(fade, "color:a", .96, .22); tw.tween_callback(func() -> void: _load(id)); tw.tween_interval(.1); tw.tween_property(fade, "color:a", 0.0, .5); tw.tween_callback(func() -> void: _busy = false; if archive.visible and sel < Story.data.campaigns.size() and place != Story.data.campaigns[sel].env and body.has_meta("camp"): _swap(Story.data.campaigns[sel].env))

func _clear() -> void:
	body.remove_meta("camp")
	for n in body.get_children(): n.queue_free()
	(body.get_parent() as ScrollContainer).scroll_vertical = 0

func _txt(s: String, size: int, col: Color, font := "Figtree") -> Label: return NxUI.wrap(Story.label(body, s, size, col, font), 530)

func _name(id: String) -> String:
	for m in NexoBoard.MISSIONS: if m.id == id: return m.name
	return id

func _pick(i: int) -> void:
	sel = i; _clear(); body.set_meta("camp", true); var c: Dictionary = Story.data.campaigns[i]; _swap(c.env); var done := Story.completed(); var tr := Story.trust(); var n := 0
	for m in c.missions: if m.id in done: n += 1
	_txt(c.name, 29, Color("eef4f3"), "Sora"); _txt("%s. %s" % [c.city, c.place], 16, Story.AMBER); _txt(c.premise, 18, Color("d5e0e2"))
	var hb := HBoxContainer.new(); hb.add_theme_constant_override("separation", 8); body.add_child(hb); _visit(hb, c); NxUI.button(hb, "Abrir contratos", func() -> void: Story.focus_mission = c.missions[0].id; _to("nexo_lab"), 16)
	for m in c.missions:
		var gap := Control.new(); gap.custom_minimum_size.y = 6; body.add_child(gap)
		var ok: bool = m.id in done; var need := 0
		for q in NexoBoard.MISSIONS: if q.id == m.id: need = q.trust
		_txt("%s   %s%s" % [Story.clock(int(m.minute)), _name(m.id), "" if tr >= need else "   (Trust %d)" % need], 15, Story.CYAN if tr >= need else Color("8ba0a6"), "jetbrains-mono-latin-700-normal"); _txt(m.hook, 16, Color("bccacd")); _txt(m.clue if ok else "Pista sellada hasta cerrar el contrato.", 16, Color("eef4f3") if ok else Color("7f9399"))
	if n == c.missions.size(): _txt(c.closing, 18, Story.AMBER)

func _visit(hb: Control, c: Dictionary) -> void:
	if Campaign.unlocked(c.env): NxUI.button(hb, "Recorrer " + c.city, func() -> void: Story.city = c.env; Story.hour = float(NxCity.CITIES[c.env].hour); _to("world"), 16)
	else: var b := NxUI.button(hb, Campaign.requirement(c.env), func() -> void: pass, 16); b.disabled = true

func _cast() -> void:
	_clear(); _txt("Personajes", 29, Color("eef4f3"), "Sora")
	for p in Story.data.cast: _txt(p.name, 20, Story.CYAN); _txt(p.role, 15, Story.AMBER); _txt(p.text, 17, Color("d5e0e2"))

func _chain() -> void:
	_clear(); _txt("Los 47 minutos", 29, Color("eef4f3"), "Sora"); _txt("Los veinticinco contratos en el orden en que ocurrieron. Los abres en otro orden; la noche se arma aquí.", 17, Color("d5e0e2")); var all: Array = []; var done := Story.completed()
	for c in Story.data.campaigns: for m in c.missions: all.append([int(m.minute), m.id, c.city])
	all.sort_custom(func(x: Array, y: Array) -> bool: return x[0] < y[0])
	for r in all: _txt("%s   %s, %s" % [Story.clock(r[0]), _name(r[1]), r[2]], 15, Story.CYAN if r[1] in done else Color("9bb0b6"), "jetbrains-mono-latin-400-normal")

func _credits() -> void:
	_clear(); _txt("Créditos", 29, Color("eef4f3"), "Sora"); _txt("Recursos de terceros usados con su licencia. La lista completa va en LICENSES.md.", 17, Color("d5e0e2"))
	for q in [["Facatativá real", "Construcciones y pisos: Agencia Catastral de Cundinamarca. Cartografía 1:1.000: IGAC. Nombres y sentidos de las vías: © colaboradores de OpenStreetMap (ODbL)."], ["Personas", "Microsoft Rocketbox (MIT)."], ["Voces", "Sintéticas, hechas con el modelo Kokoro-82M (Apache-2.0). No imitan a ninguna persona real."], ["Motos y bicicleta", "drydoctoregg, harish58, stevelamuerte y patrakeevasveta (CC BY 4.0)."], ["Buseta, camión, taxi y compacto", "nokillnando, mekanismo, solid3ddd y GraveDiggerMonsterTruck (CC BY 4.0). Modificados: sin emblemas y recoloreados."], ["Bus intermunicipal y adaptación de las mallas", "Bogotown, Julián Núñez y colaboradores (MIT)."], ["Perros", "«Dog rigged», Nyilonelycompany (CC BY 4.0), animados por Bogotown."], ["Carros, objetos y texturas", "Innerscene, Poly Haven y ambientCG (CC0)."]]: _txt(q[0], 20, Story.CYAN); _txt(q[1], 16, Color("d5e0e2"))

func _to(s: String) -> void:
	var tw := create_tween(); tw.tween_property(fade, "color:a", 1.0, .35); tw.tween_callback(func() -> void: RenderingServer.global_shader_parameter_set("nx_power", Vector4.ONE); Story.go(s))

func _unhandled_input(e: InputEvent) -> void: if e.is_action_pressed("ui_cancel") and archive.visible: _open(false)
