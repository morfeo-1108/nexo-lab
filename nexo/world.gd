extends Node3D
## Partida: ciudad elegida o cuartel. Une jugador, atmósfera, tráfico, vehículo, objetos, interacción, HUD, mapa y pausa.

const TERMINALS := {"bogota": Vector3(-9.2, .16, -31.5), "medellin": Vector3(-9.6, .16, -18), "cartagena": Vector3(-9.6, .16, -18), "panama": Vector3(-9.6, .16, -18), "barranca": Vector3(-9.6, .16, -18)}
var id := ""
var pl: NxPlayer
var hq: NxHQ
var city: NxCity
var atm: NxAtmosphere
var traffic: NxTraffic
var car: NxVehicle
var driving := false
var env: Environment
var refl: NxPlanarReflector
var things: Array = [] ## {pos, r, text, cb}
var near: Dictionary = {}
var map: NxMapUI
var big: NxMapUI
var blur: NxMotionBlur
var hint: Label
var info: Label
var speedo: Label
var say: Label
var say_name: Label
var pause: Control
var mapbox: Control
var fade: ColorRect
var help: Label
var hud: Control
var board: Node
var station: Dictionary = {}
var abril: NxHuman
var teo: NxHuman
var _age := 0.0
var _line := 0
var _who: NxHuman
var _wp: MeshInstance3D
var _busy := false

func _ready() -> void:
	id = Story.city; refl = NxPlanarReflector.new(); add_child(refl); pl = NxPlayer.new()
	if id == "hq":
		hq = NxHQ.new(true); add_child(hq); refl.add_material(hq.ground); env = NxEnv.hq(); RenderingServer.global_shader_parameter_set("nx_wet", .25); add_child(pl); pl.position = Vector3(3.0, .05, 12.6); _hq()
		var amb := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://audio/hq_hum.ogg"); s.loop = true; amb.stream = s; amb.volume_db = -14; add_child(amb); amb.play()
	else:
		city = NxCity.new(id, true); add_child(city); refl.add_material(city.ground); env = NxEnv.city(city.spec); add_child(pl); pl.position = Vector3(-9.0, .2, -22) if id == "bogota" else Vector3(-10.6, .2, -10); _city()
	var we := WorldEnvironment.new(); we.environment = env; add_child(we); Story.apply_quality(env, refl, atm.rain if atm else null); pl.cam.current = true
	if NxEnv.forward(): blur = NxMotionBlur.new(); blur.amount = Story.blur; var co := Compositor.new(); co.compositor_effects = [blur]; pl.cam.compositor = co
	_ui(); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; set_meta("ready", true)

func _thing(p: Vector3, r: float, t: String, cb: Callable) -> void: things.append({"pos": p, "r": r, "text": t, "cb": cb})

# --- cuartel ---------------------------------------------------------------
func _hq() -> void:
	abril = NxHuman.new("business_female_01"); abril.idle = "idle_neutral_01"; hq.add_child(abril); abril.position = Vector3(-1.9, 0, 1.0); abril.rotation.y = -.35; _body(abril); teo = NxHuman.new("male_adult_04"); var st: Dictionary = hq.stations[0]; hq.add_child(teo); teo.position = st.pos + Vector3(0, 0, -.74); teo.keyboard = st.kb; teo.typing = true; teo.sit_now.call_deferred(); (st.chair as Node3D).position.z = -.28
	_thing(abril.position, 2.2, "Hablar con Abril", _talk.bind(abril)); _thing(st.pos + Vector3(-.9, 0, .2), 1.5, "Hablar con Teo", _talk.bind(teo)); for i in [1, 2]: _thing(hq.stations[i].pos + Vector3(0, 0, -.2), 1.25, "Sentarse y usar el equipo", _sit.bind(i))
	_thing(Vector3(3.0, 0, 13.6), 1.5, "Salir a la calle", _leave_hq); _thing(Vector3(0, 0, -10.6), 2.2, "Ver la cadena de los 47 minutos", _wall)

func _body(h: Node3D) -> void: var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := CapsuleShape3D.new(); s.radius = .25; s.height = 1.75; c.shape = s; c.position.y = .88; b.add_child(c); h.add_child(b)

func _sit(i: int) -> void:
	station = hq.stations[i]; _busy = true; pl.locked = true; if pl.first: pl.first = false; pl.human.first_person(false)
	pl.crouched = false; var p: Vector3 = station.pos + Vector3(0, 0, -.46); var h := pl.human; var tw := create_tween(); (pl.get_node("Shape") as CollisionShape3D).disabled = true
	h.speed = .9; pl.locked = true; tw.set_parallel(); tw.tween_property(pl, "position", Vector3(p.x, pl.position.y, p.z), .7); tw.tween_property(h, "rotation:y", lerp_angle(h.rotation.y, 0.0, 1.0), .6); tw.chain().tween_callback(func() -> void: h.speed = 0; h.sit(true)); tw.chain().tween_interval(2.9); tw.chain().tween_property(station.chair, "position:z", -.28, .8).set_trans(Tween.TRANS_SINE); tw.parallel().tween_property(pl, "position:z", p.z - .28, .8).set_trans(Tween.TRANS_SINE)
	pl.focus = {"pos": station.pos + Vector3(1.15, 1.55, .75), "look": station.pos + Vector3(-.10, 1.0, -.75)}; tw.chain().tween_callback(func() -> void: h.keyboard = station.kb; h.typing = true); tw.chain().tween_interval(1.6); tw.chain().tween_callback(_open_board)

func _open_board() -> void:
	board = load("res://scenes/nexo_lab.tscn").instantiate(); board.embedded = true; board.closed.connect(_close_board); add_child(board); hud.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_board() -> void:
	if board == null: return
	if station.is_empty(): pl.human.stop_act()
	board.queue_free(); board = null; hud.visible = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if station.is_empty(): _busy = false; pl.locked = false; return
	var h := pl.human; h.typing = false; var tw := create_tween(); tw.tween_interval(.3); tw.tween_property(station.chair, "position:z", 0.0, .7).set_trans(Tween.TRANS_SINE); tw.parallel().tween_property(pl, "position:z", station.pos.z - .46, .7).set_trans(Tween.TRANS_SINE); tw.tween_callback(func() -> void: h.sit(false); pl.focus = null); tw.tween_interval(2.55); tw.tween_property(pl, "position:x", station.pos.x + 1.25, .7); tw.tween_callback(func() -> void: (pl.get_node("Shape") as CollisionShape3D).disabled = false; pl.locked = false; _busy = false; station = {})

func _wall() -> void:
	_busy = true; pl.locked = true; pl.focus = {"pos": Vector3(1.6, 1.95, -7.4), "look": Vector3(-.3, 3.3, -13.3)}; pl.human.rotation.y = 0.0; hint.text = ""; await get_tree().create_timer(6.0).timeout; pl.focus = null; pl.locked = false; _busy = false

func _leave_hq() -> void:
	_busy = true; pl.locked = true; pl.human.rotation.y = PI; var tw := create_tween(); tw.tween_property(pl, "position", Vector3(3.12, pl.position.y, 13.42), .45); tw.tween_callback(func() -> void: pl.human.act("try_door_inwards", 0.0, 2.2)); tw.tween_interval(1.0); tw.tween_property(hq.door, "rotation:y", 1.35, 1.1).set_trans(Tween.TRANS_SINE); tw.tween_property(fade, "color:a", 1.0, .5); tw.tween_callback(func() -> void: Story.city = "bogota"; Story.go("world"))

const TALK := {"abril": ["El alcance va firmado o no va. Es la única regla que queda en esta sala.", "Tienes veinticinco contratos abiertos. Empieza por SURVEILLANCE: quiero saber quién contestó primero.", "Si encuentras algo con mi firma, me lo traes a mí antes que a nadie."], "teo": ["La réplica está detenida a las 23:11. Lo que rompas ahí no lo rompes afuera.", "Siéntate en cualquiera de los otros dos equipos. Los contratos entran por ahí.", "Hay dos versiones de la misma orden. Cambia un solo carácter y nadie me cree."]}

func _talk(h: NxHuman) -> void:
	if _who == null: _line = 0; _who = h
	var l: Array = TALK["abril" if h == abril else "teo"]
	if _line >= l.size(): _end_talk(); return
	_busy = true; pl.locked = true; var v := h.global_position - pl.global_position; pl.human.rotation.y = atan2(-v.x, -v.z); if h == abril and _line == 0: create_tween().tween_property(h, "rotation:y", lerp_angle(h.rotation.y, atan2(v.x, v.z), 1.0), .6)
	var side := Vector3(-v.z, 0, v.x).normalized(); var hy := 1.52 if h == abril else 1.16; pl.focus = {"pos": pl.global_position - v.normalized() * .35 + side * .55 + Vector3(0, hy + .12, 0), "look": h.global_position + Vector3(0, hy, 0)}; h.talking = true; h.mod.look_target = pl.human.head_pos(); if h == abril: h.act("gestic_talk_self_assured_01" if h.lib.has_animation("gestic_talk_self_assured_01") else "gestic_talk_neutral_01", 0, 9.0)
	else: h.typing = false
	say_name.text = "Abril Santacruz" if h == abril else "Teo Rangel"; say.text = l[_line]; _line += 1; hint.text = "E: continuar"

func _end_talk() -> void:
	_who.talking = false; _who.mod.look_target = Vector3.INF; _who.stop_act()
	if _who == teo: teo.typing = true
	_who = null; say.text = ""; say_name.text = ""; pl.focus = null; pl.locked = false; _busy = false

# --- ciudad ----------------------------------------------------------------
func _city() -> void:
	atm = NxAtmosphere.new(); atm.setup(city, env, refl, "lluvia" if city.spec.rain else "despejado", Story.hour); add_child(atm); traffic = NxTraffic.new(city, pl); add_child(traffic); car = NxVehicle.new(city); add_child(car); car.position = Vector3(6.1, .5, -16.0); _props(); var t: Vector3 = TERMINALS[id]; _terminal(t); _thing(t + Vector3(.7, 0, 0), 1.6, "Abrir contratos", _open_term)
	if id == "bogota": _thing(Vector3(-10.4, 0, -38), 2.6, "Entrar al cuartel", _enter_hq); _wind()

func _wind() -> void: city.gate.capsules.append([func() -> Vector3: return pl.global_position + Vector3(0, .3, 0), func() -> Vector3: return pl.global_position + Vector3(0, 1.6, 0), .36])

func _terminal(p: Vector3) -> void:
	var n := Node3D.new(); n.position = p; add_child(n); var g := NxGeo.new(); g.loft([NxCity._ring(-.16, .30, 0, .06), NxCity._ring(.16, .30, 0, .06)]); g.box(Vector3(0, .62, 0), Vector3(.12, 1.15, .42), Color.WHITE, 1.0); g.box(Vector3(-.02, 1.42, 0), Vector3(.07, .60, .96), Color.WHITE, 1.0, 0, true); g.box(Vector3(.06, 1.76, 0), Vector3(.24, .04, 1.0), Color.WHITE, 1.0, 0, true); g.box(Vector3(.12, 1.03, 0), Vector3(.22, .035, .46), Color.WHITE, 1.0, 0, true); g.commit(n, NxMats.pbr("metal", 1.5, Color("5c686d"), .6), "Kiosk"); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.88, .5); m.mesh = q; m.material_override = NxMats.screen(NxOpsUI.feed(self, 2), 1.5); m.position = Vector3(.025, 1.42, 0); m.rotation.y = PI * .5; n.add_child(m); var l := OmniLight3D.new(); l.light_color = Color("a6e9e2"); l.light_energy = 1.1; l.omni_range = 3.2; l.position = Vector3(.6, 1.5, 0); n.add_child(l)
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(.3, 1.8, 1.0); c.shape = s; c.position.y = .9; b.add_child(c); n.add_child(b)

func _open_term() -> void:
	_busy = true; pl.locked = true; pl.human.rotation.y = PI * .5; pl.human.act("cell_phone_textmessage", 0, 600.0); for c in Story.data.campaigns: if c.env == id: Story.focus_mission = c.missions[0].id
	_open_board()

func _enter_hq() -> void:
	_busy = true; pl.locked = true; pl.human.rotation.y = PI * .5; var tw := create_tween(); tw.tween_property(pl, "position", Vector3(-10.75, pl.position.y, -38.1), .8); tw.parallel().tween_property(city.gate, "gust", 2.6, .4); tw.tween_callback(func() -> void: pl.human.act("try_door_inwards", 0.0, 3.0)); tw.tween_interval(1.7); tw.tween_property(fade, "color:a", 1.0, .6); tw.tween_callback(func() -> void: Story.hour = atm.hour; Story.city = "hq"; Story.go("world"))

func _props() -> void:
	var wood := NxMats.pbr("fabric", .8, Color("a8814f"), .95, false); var r := RandomNumberGenerator.new(); r.seed = 5; var t: Vector3 = TERMINALS[id]
	for i in 7: var s := r.randf_range(.36, .52); var p := NxProp.new(Vector3(s, s * .8, s), wood, 5.0, true); add_child(p); p.position = Vector3(-10.9 + (i % 2) * .6, .45 + (i / 4) * .5, t.z + 7.5 + (i % 4) * .62); p.rotation.y = r.randf() * .5
	for i in 5: var c := NxProp.new(Vector3(.30, .52, .30), NxMats.pbr("fabric", 1.0, Color("e0591f"), .6, false), 2.0); add_child(c); c.position = Vector3(5.0, .3, t.z - 26 - i * 1.6)

func _drive(on: bool) -> void:
	if on: pl.locked = true; driving = true; (pl.get_node("Shape") as CollisionShape3D).disabled = true; pl.reparent(car); pl.position = Vector3(-.36, -.34, -.22); pl.human.rotation.y = 0; pl.human.mod.foot_ik = false; pl.human.sit_now(); car.set_driving(true)
	else:
		driving = false; car.set_driving(false); pl.reparent(self); pl.global_position = car.global_position - car.global_basis.x * 1.55 + Vector3(0, .25, 0); pl.global_rotation = Vector3.ZERO; pl.human.seat = ""; pl.human.tree.set("parameters/mode/transition_request", "free"); pl.human.mod.foot_ik = true; (pl.get_node("Shape") as CollisionShape3D).disabled = false; pl.focus = null; pl.locked = false; pl.yaw = car.global_rotation.y

# --- ciclo -----------------------------------------------------------------
func _process(d: float) -> void:
	_age += d; near = {}
	if _busy and _who == null: hint.text = ""
	if not _busy and not driving and not pause.visible and not mapbox.visible:
		for t in things: var v: Vector3 = t.pos - pl.global_position; v.y = 0; if v.length() < t.r and (near.is_empty() or v.length() < near.dist): near = {"dist": v.length(), "t": t}
		var cd := pl.global_position.distance_to(car.global_position) if car else 99.0; hint.text = ("E: " + str(near.t.text)) if not near.is_empty() else ("F: subir al carro" if cd < 2.8 else "")
	if driving:
		hint.text = ""; speedo.text = "%d km/h" % int(car.kmh()); var b := car.global_basis; var back := (b.z * Vector3(1, 0, 1)).normalized(); var k := clampf(car.kmh() / 90.0, 0, 1); pl.focus = {"pos": car.global_position + back.rotated(Vector3.UP, pl.yaw * .0) * (5.4 + k * 1.6) + Vector3(0, 2.0, 0), "look": car.global_position + Vector3(0, 1.0, 0) - back * 3.0}; pl._w = 1.0
	else: speedo.text = ""
	if atm: atm.time_scale = 1.0; traffic.night = atm.night; info.text = "%s    %s" % [atm.clock(), atm.weather]
	else: var n := Time.get_time_dict_from_system(); info.text = "%02d:%02d" % [n.hour, n.minute]
	help.modulate.a = clampf(14.0 - _age, 0, 1); if blur: blur.amount = Story.blur
	if big and big.way.is_finite(): map.way = big.way; _wp.visible = true; _wp.position = big.way + Vector3(0, 30, 0); if Vector2(pl.global_position.x - big.way.x, pl.global_position.z - big.way.z).length() < 5.0: big.way = Vector3.INF
	elif map: map.way = Vector3.INF; _wp.visible = false

func _unhandled_input(e: InputEvent) -> void:
	if board:
		if e.is_action_pressed("ui_cancel"): _close_term()
		return
	if e.is_action_pressed("ui_cancel"):
		if mapbox.visible: _map(false)
		else: _toggle()
	elif e.is_action_pressed("nx_map") and map and not pause.visible: _map(not mapbox.visible)
	elif pause.visible or mapbox.visible: return
	elif e.is_action_pressed("nx_use"):
		if _who: _talk(_who)
		elif not near.is_empty(): (near.t.cb as Callable).call()
	elif e.is_action_pressed("nx_car") and car:
		if driving: _drive(false)
		elif not _busy and pl.global_position.distance_to(car.global_position) < 2.8: _drive(true)

func _close_term() -> void:
	if station.is_empty(): pl.human.stop_act()
	_close_board()

func _map(on: bool) -> void:
	mapbox.visible = on; pl.locked = on or driving or _busy; if on: big.center = Vector2(pl.global_position.x, pl.global_position.z)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

func _toggle() -> void: pause.visible = not pause.visible; pl.locked = pause.visible or driving or _busy; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pause.visible else Input.MOUSE_MODE_CAPTURED; get_tree().paused = pause.visible; Story.save_settings()

# --- interfaz --------------------------------------------------------------
func _where(radar: bool) -> Array: return [car.global_position, car.global_rotation.y] if driving else [pl.global_position, pl.yaw if radar else pl.human.rotation.y]

func _shadow(l: Label) -> Label: l.add_theme_constant_override("shadow_outline_size", 7); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .7)); return l

func _ui() -> void:
	var cl := CanvasLayer.new(); cl.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(cl); var r := Control.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(r); hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(hud); var nm: String = "Cuartel subterráneo" if id == "hq" else NxCity.CITIES[id].name
	var l := _shadow(Story.label(hud, nm, 24, Color("eef4f3"), "Sora")); l.position = Vector2(40, 28); info = _shadow(Story.label(hud, "", 17, Color("d5e0e2"))); info.position = Vector2(40, 62)
	hint = _shadow(Story.label(hud, "", 19, Color("ffffff"))); hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_left = 0; hint.offset_right = 0; hint.offset_top = -92; hint.offset_bottom = -60; hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say_name = _shadow(Story.label(hud, "", 18, Story.CYAN)); say_name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); say_name.offset_left = 0; say_name.offset_right = 0; say_name.offset_top = -192; say_name.offset_bottom = -166; say_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say = _shadow(Story.label(hud, "", 23, Color("ffffff"))); say.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); say.offset_left = 240; say.offset_right = -240; say.offset_top = -164; say.offset_bottom = -100; say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speedo = _shadow(Story.label(hud, "", 34, Color("ffffff"), "Sora")); speedo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); speedo.offset_left = -240; speedo.offset_top = -90; speedo.offset_bottom = -40; speedo.offset_right = -40; speedo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help = _shadow(Story.label(hud, "WASD caminar    Mayús correr    Ctrl sprint    C agacharse    Espacio saltar\nE usar    F carro    V primera persona    M mapa    Esc pausa", 16, Color("d5e0e2"))); help.set_anchors_preset(Control.PRESET_TOP_RIGHT); help.offset_left = -640; help.offset_right = -40; help.offset_top = 30; help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mapbox = Control.new(); mapbox.set_anchors_preset(Control.PRESET_FULL_RECT); r.add_child(mapbox); mapbox.visible = false
	if id != "hq":
		var mk: Array = [[TERMINALS[id], "Terminal de contratos", Story.CYAN]]; if id == "bogota": mk.append([Vector3(-11, 0, -38), "Cuartel", Story.AMBER])
		map = NxMapUI.new(); map.cid = id; map.who = _where.bind(true); map.marks = mk; map.zoom = 1.7; hud.add_child(map); map.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); map.offset_left = 40; map.offset_right = 230; map.offset_top = -190; map.offset_bottom = -40
		big = NxMapUI.new(); big.mini = false; big.cid = id; big.who = _where.bind(false); big.marks = mk; mapbox.add_child(big); big.set_anchors_preset(Control.PRESET_FULL_RECT); big.offset_left = 60; big.offset_top = 60; big.offset_right = -60; big.offset_bottom = -90; var ml := _shadow(Story.label(mapbox, "Clic: marcar destino    Clic derecho: mover    Rueda: acercar    M: cerrar", 17, Color("eef4f3"))); ml.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); ml.offset_left = 0; ml.offset_right = 0; ml.offset_top = -70; ml.offset_bottom = -40; ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_wp = MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .5; cm.bottom_radius = .5; cm.height = 60; _wp.mesh = cm; var wm := StandardMaterial3D.new(); wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wm.albedo_color = Color(1, .62, .77, .22); _wp.material_override = wm; _wp.visible = false; _wp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(_wp)
	_pause(r, nm); fade = ColorRect.new(); fade.color = Color("020507"); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(fade); create_tween().tween_property(fade, "color:a", 0.0, 1.0)

func _slider(p: Node, t: String, a: float, b: float, v: float, cb: Callable) -> void:
	var h := HBoxContainer.new(); p.add_child(h); var l := Story.label(h, t, 17, Color("d5e0e2")); l.custom_minimum_size.x = 210; var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = .05; s.value = v; s.custom_minimum_size = Vector2(230, 26); s.value_changed.connect(cb); h.add_child(s)

func _pause(r: Control, nm: String) -> void:
	pause = Control.new(); pause.set_anchors_preset(Control.PRESET_FULL_RECT); r.add_child(pause); pause.visible = false; var bg := ColorRect.new(); bg.color = Color(.008, .02, .028, .86); bg.set_anchors_preset(Control.PRESET_FULL_RECT); pause.add_child(bg); var h := HBoxContainer.new(); h.set_anchors_preset(Control.PRESET_CENTER); h.offset_left = -430; h.offset_top = -220; h.add_theme_constant_override("separation", 60); pause.add_child(h); var v := VBoxContainer.new(); v.custom_minimum_size.x = 320; v.add_theme_constant_override("separation", 8); h.add_child(v); Story.label(v, nm, 28, Color("eef4f3"), "Sora"); var go := func(s: String, c := "") -> void:
		get_tree().paused = false
		if c != "": Story.city = c
		if atm: Story.hour = atm.hour
		Story.save_settings(); Story.go(s)
	NxUI.button(v, "Seguir", _toggle, 19); if id != "hq": NxUI.button(v, "Ir al cuartel", go.bind("world", "hq"), 19)
	for c in NxCity.CITIES: if c != id: NxUI.button(v, "Viajar a " + str(NxCity.CITIES[c].name), go.bind("world", c), 17)
	NxUI.button(v, "Menú principal", go.bind("menu"), 19); var o := VBoxContainer.new(); o.add_theme_constant_override("separation", 10); h.add_child(o); Story.label(o, "Ajustes", 28, Color("eef4f3"), "Sora"); _slider(o, "Sensibilidad", .2, 3, Story.sens, func(x: float) -> void: Story.sens = x); _slider(o, "Distancia de cámara", 1.4, 5.5, Story.cam_dist, func(x: float) -> void: Story.cam_dist = x); _slider(o, "Desenfoque de movimiento", 0, 1, Story.blur, func(x: float) -> void: Story.blur = x); _slider(o, "Escala de render (FSR 2)", .5, 1, Story.scale3d, func(x: float) -> void: Story.scale3d = x; Story.apply_scale())
	var q := NxUI.button(o, "Calidad gráfica: " + ["baja", "media", "alta"][Story.quality], func() -> void: pass, 17); q.pressed.connect(func() -> void: Story.quality = (Story.quality + 1) % 3; q.text = "Calidad gráfica: " + ["baja", "media", "alta"][Story.quality]; Story.apply_quality(env, refl, atm.rain if atm else null))
	if atm:
		_slider(o, "Hora", 0, 23.95, atm.hour, func(x: float) -> void: atm.hour = x; atm._apply()); var w := HBoxContainer.new(); o.add_child(w)
		for k in NxAtmosphere.WEATHER: NxUI.button(w, k.capitalize(), func() -> void: atm.set_weather(k), 14, false)
