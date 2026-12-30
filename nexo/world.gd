extends Node3D
## Partida: ciudad elegida o cuartel. Une jugador, atmósfera, tráfico, vehículo, objetos, interacción, HUD, mapa y pausa.

var id := ""
var pl: NxPlayer
var hq: NxHQ
var city: NxCity
var atm: NxAtmosphere
var traffic: NxTraffic
var car: NxVehicle
var rides: Array[NxVehicle] = [] ## lo que se puede conducir: carro y moto
var jobs: NxJobs
var ofi: NxOficios
var mhint2 := "" ## sugerencia de oficio, cede ante la de misión
var _vq: Array = [] ## voces en cola
var _vt := 0.0
var _vline := ""
var _vp: Node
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
var mis: NxMission
var radar: NxRadar
var nation: NxNation
var goal_lbl: Label
var sub_lbl: Label
var ban: VBoxContainer
var ban_t: Label
var ban_s: Label
var mhint := "" ## indicación de misión para este cuadro
var progress := 0.0
var bar: ProgressBar
var on_talk: Callable = Callable()
var talk_lines: Array = []
var _dlg: Dictionary = {}
var _mini: Control
var ctr: NxContratos
var _ui_root: Control
var _choice: Control
var _fast := false
static var fade_first := true

static func city_of(x: String) -> String: return "bogota" if x == "hq" else (x.substr(5) if x.begins_with("base_") else x)

static func base_of(c: String) -> String: return "hq" if c == "bogota" else "base_" + c

func _ready() -> void:
	id = Story.city; refl = NxPlanarReflector.new(); add_child(refl); pl = NxPlayer.new(); pl.set_meta("w", self)
	if hq_like():
		hq = NxHQ.new(true) if id == "hq" else NxBase.new(city_of(id), true); add_child(hq); refl.add_material(hq.ground); env = NxEnv.hq(); RenderingServer.global_shader_parameter_set("nx_wet", .25 if id == "hq" else .04); RenderingServer.global_shader_parameter_set("nx_power", Vector4.ONE); add_child(pl); pl.position = hq.exit + Vector3(0, .05, -2.6); pl.yaw = .22; pl.pitch = -.06; _door_block(); _hq()
		if id != "hq": env.volumetric_fog_density = .012; env.ambient_light_energy = .42
		var amb := AudioStreamPlayer.new(); var s: AudioStreamOggVorbis = load("res://audio/hq_hum.ogg"); s.loop = true; amb.stream = s; amb.volume_db = -14 if id == "hq" else -20; add_child(amb); amb.play()
	else:
		city = NxCity.make(id, true); add_child(city); refl.add_material(city.ground); env = NxEnv.city(city.spec); add_child(pl); var b: Array = city.spec.base_at; pl.position = city.at([b[0], 1.6 if id != "bogota" else .9, float(b[2]) + 1.2], .2); pl.yaw = -.35 * float(b[0]); pl.human.rotation.y = pl.yaw; _city()
	var we := WorldEnvironment.new(); we.environment = env; add_child(we); Story.apply_quality(env, refl, atm.rain if atm else null); pl.cam.current = true
	if NxEnv.forward() and not ("sin_msaa" in OS.get_cmdline_user_args()): blur = NxMotionBlur.new(); blur.amount = Story.blur; var co := Compositor.new(); co.compositor_effects = [blur]; pl.cam.compositor = co
	add_child(NxRitmo.new()); _ui(); mis = NxMission.new(self); add_child(mis); if city: apply_dark(false)
	if city_of(id) == "facatativa": ctr = NxContratos.new(self); add_child(ctr)
	mis.start(); Campaign.changed.connect(_hud_goal); Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; set_meta("ready", true)

func hq_like() -> bool: return id == "hq" or id.begins_with("base_")

## Posición actual (a pie o en carro).
func me() -> Vector3: return car.global_position if driving and car else pl.global_position

func door_pos() -> Vector3: var b: Array = city.spec.base_at; return city.at([b[0], 3.2, b[2]])

func spot(n: String) -> Vector3: return hq.stations[1].pos + Vector3(0, 0, -.2) if hq is NxHQ and not (hq is NxBase) else (hq as NxBase).spots[n]

func halted() -> bool: return pause.visible or mapbox.visible or board != null or not _dlg.is_empty() or _mini != null or _choice != null

func _thing(p: Vector3, r: float, t: String, cb: Callable) -> void: things.append({"pos": p, "r": r, "text": t, "cb": cb})

## Colisión del vano de la puerta: sin ella la cámara atraviesa el muro al entrar.
func _door_block() -> void:
	var b := StaticBody3D.new(); b.name = "DoorBlock"; var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(2.4, 3.2, .4); c.shape = x; b.position = hq.exit + Vector3(0, 1.6, .22); b.add_child(c); add_child(b)

# --- cuartel ---------------------------------------------------------------
func _hq() -> void:
	_thing(hq.exit + Vector3(0, 0, -.7), 1.5, "Salir a la calle", _leave_hq)
	if hq is NxBase: _thing((hq as NxBase).spots.equipo, 1.35, "Sentarse y usar el equipo", _sit.bind(0)); return
	abril = NxHuman.new("business_female_01"); abril.idle = "idle_neutral_01"; hq.add_child(abril); abril.position = Vector3(-1.9, 0, 1.0); abril.rotation.y = -.35; _body(abril); teo = NxHuman.new("male_adult_04"); var st: Dictionary = hq.stations[0]; hq.add_child(teo); teo.position = st.pos + Vector3(0, 0, -.74); teo.keyboard = st.kb; teo.typing = true; teo.sit_now.call_deferred(); (st.chair as Node3D).position.z = -.28
	_thing(abril.position, 2.2, "Hablar con Abril", _talk.bind(abril)); _thing(st.pos + Vector3(-.9, 0, .2), 1.5, "Hablar con Teo", _talk.bind(teo)); for i in [1, 2]: _thing(hq.stations[i].pos + Vector3(0, 0, -.2), 1.25, "Sentarse y usar el equipo", _sit.bind(i))
	_thing(Vector3(0, 0, -10.6), 2.2, "Ver la cadena de los 47 minutos", _wall)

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
	_busy = true; pl.locked = true; pl.human.rotation.y = PI; var tw := create_tween(); tw.tween_property(pl, "position", Vector3(hq.exit.x + .12, pl.position.y, hq.exit.z - .82), .45); tw.tween_callback(func() -> void: pl.human.act("try_door_inwards", 0.0, 2.2)); tw.tween_interval(1.0); tw.tween_property(hq.door, "rotation:y", 1.35, 1.1).set_trans(Tween.TRANS_SINE); tw.tween_property(fade, "color:a", 1.0, .5); tw.tween_callback(func() -> void: Story.city = city_of(id); Story.go("world"))

const TALK := {"abril": ["El alcance va firmado o no va. Es la única regla que queda en esta sala.", "Los contratos del tablero son nuestros. La calle es tuya.", "Si encuentras algo con mi firma, me lo traes a mí antes que a nadie."], "teo": ["La réplica está detenida a las 23:11. Lo que rompas ahí no lo rompes afuera.", "Siéntate en cualquiera de los otros dos equipos.", "Hay dos versiones de la misma orden. Cambia un solo carácter y nadie me cree."]}

func _talk(h: NxHuman) -> void:
	if _who == null: _line = 0; _who = h
	var l: Array = talk_lines if on_talk.is_valid() and not talk_lines.is_empty() and mis.ob.get("who", "") == ("abril" if h == abril else "teo") else TALK["abril" if h == abril else "teo"]
	if _line >= l.size(): _end_talk(); return
	_busy = true; pl.locked = true; var v := h.global_position - pl.global_position; pl.human.rotation.y = atan2(-v.x, -v.z); if h == abril and _line == 0: create_tween().tween_property(h, "rotation:y", lerp_angle(h.rotation.y, atan2(v.x, v.z), 1.0), .6)
	var side := Vector3(-v.z, 0, v.x).normalized(); var hy := 1.52 if h == abril else 1.16; pl.focus = {"pos": pl.global_position - v.normalized() * .35 + side * .55 + Vector3(0, hy + .12, 0), "look": h.global_position + Vector3(0, hy, 0)}; h.talking = true; h.mod.look_target = pl.human.head_pos(); if h == abril: h.act("gestic_talk_self_assured_01" if h.lib.has_animation("gestic_talk_self_assured_01") else "gestic_talk_neutral_01", 0, 9.0)
	else: h.typing = false
	say_name.text = "Abril Santacruz" if h == abril else "Teo Rangel"; say.text = l[_line]; _line += 1; hint.text = "E: continuar"; if is_instance_valid(_vp): _vp.queue_free()
	var vi := NxVoz.find(say.text); if vi != "": _vp = NxVoz.play(self, vi)

func _end_talk() -> void:
	_who.talking = false; _who.mod.look_target = Vector3.INF; _who.stop_act()
	if _who == teo: teo.typing = true
	var asked: bool = on_talk.is_valid() and mis.ob.get("who", "") == ("abril" if _who == abril else "teo"); _who = null; say.text = ""; say_name.text = ""; pl.focus = null; pl.locked = false; _busy = false
	if asked: var cb := on_talk; on_talk = Callable(); talk_lines = []; cb.call()

# --- ciudad ----------------------------------------------------------------
func _city() -> void:
	var b: Array = city.spec.base_at; atm = NxAtmosphere.new(); atm.setup(city, env, refl, str(city.spec.weather), Story.hour); add_child(atm); traffic = NxTraffic.new(city, pl); add_child(traffic); var md: String = {"facatativa": "car_pickup", "bogota": "car_hatchback", "medellin": "car_suv", "cali": "car_sedan", "cartagena": "car_hatchback", "santa_marta": "car_pickup"}[id]; car = NxVehicle.new(city, md, Color("70787a") if id == "facatativa" else Color("8a9396")); add_child(car); car.position = Vector3(float(b[0]) * (city.hw - 1.9), .5, float(b[2]) - 8.5); rides = [car]; _props(); var t := term_pos(); _terminal(t); _thing(t + Vector3(.7, 0, 0), 1.6, "Abrir contratos", _open_term)
	_thing(door_pos() + Vector3(-float(b[0]) * .4, 0, 0), 2.4 if id == "bogota" else 1.9, "Entrar a %s" % str(city.spec.base) if id != "bogota" else "Entrar al cuartel", _enter_hq)
	if id == "bogota": _wind()
	if city is NxFaca: var mt := NxVehicle.new(city, "moto_trabajo", Color("a81d18")); add_child(mt); mt.position = car.position + Vector3(float(b[0]) * .4, 0, -5.4); rides.append(mt); jobs = NxJobs.new(self); add_child(jobs); ofi = NxOficios.new(self); add_child(ofi)

func term_pos() -> Vector3: var b: Array = city.spec.base_at; return city.at([b[0], 1.7, float(b[2]) + 9.0])

## Sectores sin energía por decisión del jugador.
func apply_dark(show: bool) -> void:
	var m := Vector4.ONE
	for d in Campaign.dark.get(id, []): m[int(d)] = 0.0
	city.mask = m; if show: banner("Sector sin energía", "Las luces y las cámaras de esa zona quedan fuera.")

## Encola voces de la historia con su subtítulo.
func speak(ids: Array) -> void: _vq += ids

func _voices(d: float) -> void:
	_vt -= d
	if _vt > 0.0 or not _dlg.is_empty() or _who != null or _mini != null or pause.visible: return
	if _vline != "" and say.text == _vline: say.text = ""; say_name.text = ""
	_vline = ""
	if _vq.is_empty(): return
	var id: String = _vq.pop_front(); var v := NxVoz.line(id); if v.text == "": return
	NxVoz.play(self, id); _vt = float(v.dur) + .45; _vline = v.text; say.text = v.text; say_name.text = NxVoz.NAMES.get(v.who, "")

## Destino vigente: el del trabajo en curso o el de la misión.
func aim() -> Vector3: return jobs.goal if jobs and jobs.on else (ctr.goal if ctr and ctr.text != "" else mis.goal)

## Compra en el puesto ambulante más cercano.
func _shop() -> void:
	var s := traffic.shop(pl.global_position); if s.is_empty(): return
	var it: Array = NxStreet.SELL[int(s[1])]; near = {"dist": 1.0, "t": {"text": "Comprar %s, %s" % [it[0], NxJobs.pesos(it[1])], "cb": _buy.bind(s[0], it)}}

func _buy(h: NxHuman, it: Array) -> void:
	var v := h.global_position - pl.global_position; pl.human.rotation.y = atan2(-v.x, -v.z); h.rotation.y = atan2(v.x, v.z); var ok := jobs.pay(int(it[1])); if ok: pl.boost = 90.0; h.act("work_mid", 0.0, 1.6)
	jobs._say("Vendedora" if h.female() else "Vendedor", "Con mucho gusto, veci. Que lo disfrute." if ok else "Son %s, veci. Con un domicilio o una carrera los hace." % NxJobs.pesos(it[1])); ping()

func _wind() -> void: city.gate.capsules.append([func() -> Vector3: return pl.global_position + Vector3(0, .3, 0), func() -> Vector3: return pl.global_position + Vector3(0, 1.6, 0), .36])

func _terminal(p: Vector3) -> void:
	var n := Node3D.new(); n.position = p; add_child(n); var g := NxGeo.new(); g.loft([NxCity._ring(-.16, .30, 0, .06), NxCity._ring(.16, .30, 0, .06)]); g.box(Vector3(0, .62, 0), Vector3(.12, 1.15, .42), Color.WHITE, 1.0); g.box(Vector3(-.02, 1.42, 0), Vector3(.07, .60, .96), Color.WHITE, 1.0, 0, true); g.box(Vector3(.06, 1.76, 0), Vector3(.24, .04, 1.0), Color.WHITE, 1.0, 0, true); g.box(Vector3(.12, 1.03, 0), Vector3(.22, .035, .46), Color.WHITE, 1.0, 0, true); g.commit(n, NxMats.pbr("metal", 1.5, Color("5c686d"), .6), "Kiosk"); var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = Vector2(.88, .5); m.mesh = q; m.material_override = NxMats.screen(NxOpsUI.feed(self, 2), 1.5); m.position = Vector3(.025, 1.42, 0); m.rotation.y = PI * .5; n.add_child(m); var l := OmniLight3D.new(); l.light_color = Color("a6e9e2"); l.light_energy = 1.1; l.omni_range = 3.2; l.position = Vector3(.6, 1.5, 0); n.add_child(l)
	var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = Vector3(.3, 1.8, 1.0); c.shape = s; c.position.y = .9; b.add_child(c); n.add_child(b)

func _open_term() -> void:
	_busy = true; pl.locked = true; pl.human.rotation.y = PI * .5; pl.human.act("cell_phone_textmessage", 0, 600.0); for c in Story.data.campaigns: if c.env == id: Story.focus_mission = c.missions[0].id
	_open_board()

func _enter_hq() -> void:
	_busy = true; pl.locked = true; var b: Array = city.spec.base_at; var sd := float(b[0]); pl.human.rotation.y = -sd * PI * .5 if id != "bogota" else PI * .5; var tw := create_tween(); tw.tween_property(pl, "position", Vector3(sd * (city.fx - 1.0), pl.position.y, float(b[2])), .8)
	if city.gate: tw.parallel().tween_property(city.gate, "gust", 2.6, .4)
	tw.tween_callback(func() -> void: pl.human.act("try_door_inwards", 0.0, 3.0)); tw.tween_interval(1.7); tw.tween_property(fade, "color:a", 1.0, .6); tw.tween_callback(func() -> void: Story.hour = atm.hour; Story.city = base_of(id); Story.go("world"))

func _props() -> void:
	var wood := NxMats.pbr("fabric", .8, Color("a8814f"), .95, false); var r := RandomNumberGenerator.new(); r.seed = 5; var t := term_pos()
	for i in 7: var s := r.randf_range(.36, .52); var p := NxProp.new(Vector3(s, s * .8, s), wood, 5.0, true); add_child(p); p.position = Vector3(t.x + (i % 2) * .6, .45 + (i / 4) * .5, t.z + 7.5 + (i % 4) * .62); p.rotation.y = r.randf() * .5

func _nearest() -> NxVehicle:
	var o := car; for v in rides: if v.global_position.distance_to(pl.global_position) < o.global_position.distance_to(pl.global_position): o = v
	return o

func _drive(on: bool) -> void:
	if on:
		car = _nearest(); pl.locked = true; driving = true; (pl.get_node("Shape") as CollisionShape3D).disabled = true; pl.reparent(car); pl.position = car.seat; pl.human.rotation.y = 0; pl.human.mod.foot_ik = false; pl.human.sit_now(); car.set_driving(true)
		if car.car.two(): pl.reparent(car.car); pl.transform = Transform3D.IDENTITY; pl.human.position.y = 0.0; pl.human.ride(car.car.sp().mount, 0.0, Color("dfe2e4"))
	else:
		if car.car.two(): pl.human.unride()
		driving = false; car.set_driving(false); pl.reparent(self); pl.global_position = car.global_position - car.global_basis.x * 1.55 + Vector3(0, .25, 0); pl.global_rotation = Vector3.ZERO; pl.human.seat = ""; pl.human.tree.set("parameters/mode/transition_request", "free"); pl.human.mod.foot_ik = true; (pl.get_node("Shape") as CollisionShape3D).disabled = false; pl.focus = null; pl.locked = false; pl.yaw = car.global_rotation.y

# --- ciclo -----------------------------------------------------------------
func _process(d: float) -> void:
	_age += d; near = {}; if _mini == null and not halted(): progress = progress
	if _busy and _who == null: hint.text = ""
	if not _busy and not driving and not pause.visible and not mapbox.visible:
		for t in things: var v: Vector3 = t.pos - pl.global_position; v.y = 0; var q := v.length() * (.2 if t.has("m") else 1.0); if v.length() < t.r and (near.is_empty() or q < near.dist): near = {"dist": q, "t": t}
		var cv := _nearest() if car else null; var cd := pl.global_position.distance_to(cv.global_position) if cv else 99.0; if near.is_empty() and jobs: _shop()
		hint.text = mhint if mhint != "" else (mhint2 if mhint2 != "" else (("E: " + str(near.t.text)) if not near.is_empty() else (("F: subir a la moto" if cv.car.two() else "F: subir al carro") if cd < 3.3 else "")))
	if driving:
		hint.text = mhint if mhint != "" or jobs == null or jobs.on or car.kmh() > 25.0 or mis.goal.is_finite() and mis.ob.get("kind", "") == "drive" else "K: trabajar (%s)" % ("domicilios" if car.car.two() else "carreras"); car.night = atm.night; var b := car.global_basis; var back := (b.z * Vector3(1, 0, 1)).normalized(); var k := clampf(car.kmh() / 90.0, 0, 1); pl.focus = {"pos": car.global_position + back.rotated(Vector3.UP, pl.yaw * .0) * ((5.4 if not car.car.two() else 3.7) + k * 1.6) + Vector3(0, 2.0, 0), "look": car.global_position + Vector3(0, 1.0, 0) - back * 3.0}; pl._w = 1.0
	if atm: atm.time_scale = 1.0; traffic.night = atm.night; info.text = "%s    %s" % [atm.clock(), atm.weather]
	else: var n := Time.get_time_dict_from_system(); info.text = "%02d:%02d" % [n.hour, n.minute]
	_voices(d); mhint = ""; mhint2 = ""; bar.visible = progress > .01; bar.value = progress * 100.0; var jb := jobs != null and jobs.on; var cb := ctr != null and ctr.text != ""; goal_lbl.text = jobs.text if jb else (ctr.text if cb else mis.text); sub_lbl.text = jobs.sub if jb else (ctr.sub if cb else mis.sub)
	if radar: radar.speed = car.kmh() if driving else -1.0; radar.sense = mis.sense; radar.goal = aim(); map.drive = driving; big.drive = driving; map.route_to = aim(); big.route_to = aim(); map.zoom = lerpf(map.zoom, 1.15 if driving else 1.75, minf(d * 2, 1)); var mk: Array = _marks(); map.marks = mk; big.marks = mk
	_pin_goal()
	help.modulate.a = clampf(14.0 - _age, 0, 1); if blur: blur.amount = Story.blur
	if big and big.way.is_finite(): map.way = big.way; _wp.visible = true; _wp.position = big.way + Vector3(0, 30, 0); if Vector2(pl.global_position.x - big.way.x, pl.global_position.z - big.way.z).length() < 5.0: big.way = Vector3.INF
	elif map: map.way = Vector3.INF; _wp.visible = false

func _unhandled_input(e: InputEvent) -> void:
	if board:
		if e.is_action_pressed("ui_cancel"): _close_term()
		return
	if _mini or _choice: return
	if not _dlg.is_empty():
		if e.is_action_pressed("nx_use") or e.is_action_pressed("ui_accept"): _dlg_next()
		return
	if e.is_action_pressed("ui_cancel"):
		if mapbox.visible: _map(false)
		else: _toggle()
	elif e.is_action_pressed("nx_map") and not pause.visible: _map(not mapbox.visible)
	elif pause.visible or mapbox.visible: return
	elif e.is_action_pressed("nx_use"):
		if _who: _talk(_who)
		elif not near.is_empty(): (near.t.cb as Callable).call()
	elif e.is_action_pressed("nx_car") and car:
		if driving: _drive(false)
		elif not _busy and pl.global_position.distance_to(_nearest().global_position) < 3.3: _drive(true)
	elif e.is_action_pressed("nx_job") and jobs: jobs.toggle()

func _close_term() -> void:
	if station.is_empty(): pl.human.stop_act()
	_close_board()

func _map(on: bool) -> void:
	mapbox.visible = on; pl.locked = on or driving or _busy; if on and big: big.center = Vector2(me().x, me().z)
	if on: nation.sel = Campaign.city(); nation.here = city_of(id); _tab(city == null or not Campaign.city() == id)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if on else Input.MOUSE_MODE_CAPTURED

func _toggle() -> void: pause.visible = not pause.visible; pl.locked = pause.visible or driving or _busy; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if pause.visible else Input.MOUSE_MODE_CAPTURED; get_tree().paused = pause.visible; Story.save_settings()

# --- interfaz --------------------------------------------------------------
func _where(radar: bool) -> Array: return [car.global_position, car.global_rotation.y] if driving else [pl.global_position, pl.yaw if radar else pl.human.rotation.y]

func _shadow(l: Label) -> Label: l.add_theme_constant_override("shadow_outline_size", 7); l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .7)); return l

func _ui() -> void:
	var cl := CanvasLayer.new(); cl.process_mode = Node.PROCESS_MODE_ALWAYS; add_child(cl); var r := Control.new(); r.set_anchors_preset(Control.PRESET_FULL_RECT); r.mouse_filter = Control.MOUSE_FILTER_IGNORE; cl.add_child(r); hud = Control.new(); hud.set_anchors_preset(Control.PRESET_FULL_RECT); hud.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(hud); _ui_root = r; var nm: String = str(NxCity.CITIES[city_of(id)].base) if hq_like() else NxCity.CITIES[id].name
	var l := _shadow(Story.label(hud, nm, 24, Color("eef4f3"), "Sora")); l.position = Vector2(40, 28); info = _shadow(Story.label(hud, "", 17, Color("d5e0e2"))); info.position = Vector2(40, 62)
	hint = _shadow(Story.label(hud, "", 19, Color("ffffff"))); hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); hint.offset_left = 0; hint.offset_right = 0; hint.offset_top = -92; hint.offset_bottom = -60; hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say_name = _shadow(Story.label(hud, "", 18, Story.CYAN)); say_name.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); say_name.offset_left = 0; say_name.offset_right = 0; say_name.offset_top = -192; say_name.offset_bottom = -166; say_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say = _shadow(Story.label(hud, "", 23, Color("ffffff"))); say.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); say.offset_left = 240; say.offset_right = -240; say.offset_top = -164; say.offset_bottom = -100; say.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	speedo = _shadow(Story.label(hud, "", 34, Color("ffffff"), "Sora")); speedo.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT); speedo.offset_left = -240; speedo.offset_top = -90; speedo.offset_bottom = -40; speedo.offset_right = -40; speedo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	help = _shadow(Story.label(hud, "WASD caminar    Mayús correr    Ctrl sprint    C agacharse    Espacio saltar\nE usar    F carro o moto    K trabajar    J misión o encargo    T taxi    B bomberos    V primera persona    M mapa y viajes    Esc pausa", 16, Color("d5e0e2"))); help.set_anchors_preset(Control.PRESET_TOP_RIGHT); help.offset_left = -640; help.offset_right = -40; help.offset_top = 30; help.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	goal_lbl = NxUI.wrap(_shadow(Story.label(hud, "", 19, Color("f7f3ea"))), 420); goal_lbl.position = Vector2(40, 100); sub_lbl = _shadow(Story.label(hud, "", 16, Story.AMBER)); sub_lbl.position = Vector2(40, 152)
	bar = ProgressBar.new(); bar.show_percentage = false; bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); bar.offset_left = -130; bar.offset_right = 130; bar.offset_top = -54; bar.offset_bottom = -46; bar.add_theme_stylebox_override("background", NxUI.box(Color(0, 0, 0, .6), Color(0, 0, 0, 0), 0)); bar.add_theme_stylebox_override("fill", NxUI.box(Story.CYAN, Color(0, 0, 0, 0), 0)); bar.visible = false; hud.add_child(bar)
	ban = VBoxContainer.new(); ban.set_anchors_preset(Control.PRESET_TOP_WIDE); ban.offset_top = 190; ban.offset_left = 0; ban.offset_right = 0; ban.mouse_filter = Control.MOUSE_FILTER_IGNORE; ban.modulate.a = 0; hud.add_child(ban); ban_t = _shadow(Story.label(ban, "", 38, Color.WHITE, "Sora")); ban_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ban_s = _shadow(Story.label(ban, "", 20, Color("e9e2d2"))); ban_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; ban_s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	mapbox = Control.new(); mapbox.set_anchors_preset(Control.PRESET_FULL_RECT); r.add_child(mapbox); mapbox.visible = false; var mb := ColorRect.new(); mb.color = Color(.01, .03, .04, .94); mb.set_anchors_preset(Control.PRESET_FULL_RECT); mapbox.add_child(mb)
	var tb := HBoxContainer.new(); tb.position = Vector2(60, 18); tb.add_theme_constant_override("separation", 8); mapbox.add_child(tb); if city: NxUI.button(tb, "Ciudad", _tab.bind(false), 16)
	NxUI.button(tb, "Colombia", _tab.bind(true), 16); nation = NxNation.new(); mapbox.add_child(nation); nation.set_anchors_preset(Control.PRESET_FULL_RECT); nation.offset_left = 60; nation.offset_top = 66; nation.offset_right = -60; nation.offset_bottom = -40; nation.here = city_of(id); nation.travel.connect(_travel)
	if city:
		map = NxMapUI.new(); map.cid = id; map.who = _where.bind(true); map.zoom = 1.75; map.guards = _guard_marks; radar = NxRadar.new(map); hud.add_child(radar); radar.set_anchors_preset(Control.PRESET_BOTTOM_LEFT); radar.offset_left = 40; radar.offset_right = 252; radar.offset_top = -262; radar.offset_bottom = -50
		big = NxMapUI.new(); big.mini = false; big.cid = id; big.who = _where.bind(false); big.guards = _guard_marks; mapbox.add_child(big); big.set_anchors_preset(Control.PRESET_FULL_RECT); big.offset_left = 60; big.offset_top = 66; big.offset_right = -60; big.offset_bottom = -70; big.set_meta("tip", _tip())
		_wp = _pillar(Color(1, .62, .77, .05), 60.0)
	_pause(r, nm); fade = ColorRect.new(); fade.color = Color("020507"); fade.set_anchors_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; r.add_child(fade); create_tween().tween_property(fade, "color:a", 0.0, 1.0)

var _pin: Control

## Marcador en pantalla del objetivo: rombo con distancia; si queda fuera de cuadro, se pega al borde.
func _pin_goal() -> void:
	if _pin == null:
		_pin = Control.new(); _pin.mouse_filter = Control.MOUSE_FILTER_IGNORE; hud.add_child(_pin); _pin.set_meta("d", 0.0); var f: Font = load("res://fonts/Sora.woff2"); _pin.draw.connect(func() -> void: _pin.draw_colored_polygon(PackedVector2Array([Vector2(0, -11), Vector2(9, 0), Vector2(0, 11), Vector2(-9, 0)]), Color(0, 0, 0, .55)); _pin.draw_colored_polygon(PackedVector2Array([Vector2(0, -8), Vector2(6.5, 0), Vector2(0, 8), Vector2(-6.5, 0)]), Story.AMBER); _pin.draw_string_outline(f, Vector2(-40, 30), "%d m" % int(_pin.get_meta("d")), HORIZONTAL_ALIGNMENT_CENTER, 80, 14, 5, Color(0, 0, 0, .7)); _pin.draw_string(f, Vector2(-40, 30), "%d m" % int(_pin.get_meta("d")), HORIZONTAL_ALIGNMENT_CENTER, 80, 14, Color("f7e6c8")))
	_pin.visible = aim().is_finite() and (pl.focus == null or driving)
	if not _pin.visible: return
	var g: Vector3 = aim() + Vector3(0, 2.1, 0); var sz := hud.size; var c := pl.cam; var b := c.is_position_behind(g); var p := c.unproject_position(g); if b: p = Vector2(sz.x - p.x, sz.y)
	_pin.position = p.clamp(Vector2(60, 180), sz - Vector2(60, 110)); _pin.set_meta("d", me().distance_to(aim())); _pin.queue_redraw()

func _tip() -> Label: var ml := _shadow(Story.label(mapbox, "Clic: marcar destino    Clic derecho: mover    Rueda: acercar    M: cerrar", 17, Color("eef4f3"))); ml.set_anchors_preset(Control.PRESET_BOTTOM_WIDE); ml.offset_left = 0; ml.offset_right = 0; ml.offset_top = -56; ml.offset_bottom = -26; ml.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; return ml

func _pillar(c: Color, h: float) -> MeshInstance3D: var m := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .55; cm.bottom_radius = .55; cm.height = h; cm.cap_top = false; cm.cap_bottom = false; m.mesh = cm; var wm := StandardMaterial3D.new(); wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; wm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; wm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; wm.cull_mode = BaseMaterial3D.CULL_DISABLED; wm.disable_fog = true; wm.albedo_color = c; m.material_override = wm; m.visible = false; m.layers = 4; m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return m

func _tab(national: bool) -> void:
	nation.visible = national; if big: big.visible = not national; (big.get_meta("tip") as Label).visible = not national

func _marks() -> Array:
	var b: Array = city.spec.base_at; var m: Array = [[term_pos(), "Terminal de contratos", Story.CYAN], [city.at([b[0], 4, b[2]]), str(city.spec.base), Color("9fd8ff")]]
	if ofi and ofi.patrol: m.append([ofi.patrol.global_position, "Policía", Color("6fb7ff")])
	for v in rides: m.append([v.global_position, "Moto" if v.car.two() else "Carro", Color("d5dcde")])
	if mis and aim().is_finite(): m.append([aim(), "Objetivo", Story.AMBER])
	if ctr: m += ctr.marks()
	if mis: for p in mis.points: if not p[1]: m.append([p[0], "", Color("e0c28a")])
	return m

func _guard_marks() -> Array: return mis.guards.filter(func(g: NxGuard) -> bool: return is_instance_valid(g)).map(func(g: NxGuard) -> Array: return [g.global_position, g.human.rotation.y]) if mis else []

func _travel(to: String) -> void:
	if not Campaign.unlocked(to): return
	if mis.guards.any(func(g: NxGuard) -> bool: return is_instance_valid(g) and g.state == NxGuard.CHASE): banner("No puedes viajar", "Primero piérdelos."); _map(false); return
	mapbox.visible = false; _busy = true; pl.locked = true; Story.hour = float(NxCity.CITIES[to].hour); var tw := create_tween(); tw.tween_property(fade, "color:a", 1.0, .6); tw.tween_callback(func() -> void: Story.city = to; Story.save_settings(); Story.go("world"))

# --- misión ------------------------------------------------------------------
func _hud_goal() -> void: goal_lbl.text = mis.text if mis else ""

var _ban_tw: Tween
func banner(t: String, s: String, secs := 4.5) -> void:
	ban_t.text = t; ban_s.text = s; if _ban_tw: _ban_tw.kill()
	_ban_tw = create_tween(); _ban_tw.tween_property(ban, "modulate:a", 1.0, .35); _ban_tw.tween_interval(secs); _ban_tw.tween_property(ban, "modulate:a", 0.0, .6)

func on_progress(r: String) -> void:
	ping()
	if r in ["mision", "ciudad", "final"]: var ev: Dictionary = Campaign.evidence[-1]; banner(ev.title, ev.text, 6.5)
	if r == "ciudad": get_tree().create_timer(7.6).timeout.connect(func() -> void: banner(Campaign.region().name + " se abre en el mapa", "Pulsa M para viajar.", 6.0))
	if r == "final": _ending()

func ping() -> void: var p := AudioStreamPlayer.new(); p.stream = load("res://audio/key.ogg"); p.volume_db = -6; add_child(p); p.play(); p.finished.connect(p.queue_free)

func dialog(who: String, lines: Array, cb: Callable, h: NxHuman = null) -> void:
	_dlg = {"who": who, "l": lines, "i": -1, "cb": cb, "h": h}; _busy = true; pl.locked = true
	if h: var v := h.global_position - pl.global_position; pl.human.rotation.y = atan2(-v.x, -v.z); h.rotation.y = atan2(v.x, v.z); var sd := Vector3(-v.z, 0, v.x).normalized(); pl.focus = {"pos": pl.global_position - v.normalized() * .35 + sd * .55 + Vector3(0, 1.62, 0), "look": h.global_position + Vector3(0, 1.5, 0)}; h.talking = true
	else: pl.human.act("cell_phone_talk_01", 0.0, 600.0)
	_dlg_next()

func _dlg_next() -> void:
	_dlg.i += 1
	if _dlg.i >= _dlg.l.size():
		var cb: Callable = _dlg.cb; if _dlg.h: (_dlg.h as NxHuman).talking = false
		else: pl.human.stop_act()
		_dlg = {}; say.text = ""; say_name.text = ""; hint.text = ""; pl.focus = null; pl.locked = driving; _busy = false; cb.call(); return
	say.text = _dlg.l[_dlg.i]; if is_instance_valid(_vp): _vp.queue_free()
	var vi := NxVoz.find(say.text); say_name.text = NxVoz.NAMES.get(NxVoz.line(vi).who, _dlg.who) if vi != "" else str(_dlg.who); if vi != "": _vp = NxVoz.play(self, vi)

func minigame(k: String, lv: int, t: String) -> NxMinigame: var m := NxMinigame.new(k, lv, t); _open(m); return m

## Gadget en 3D: mientras está abierto no se dibuja la ciudad.
func gadget(k: String, arg: int, t: String) -> NxGadget: var g := NxGadget.new(k, arg, t); _open(g); get_viewport().disable_3d = true; return g

func _open(m: Control) -> void: _mini = m; _ui_root.add_child(m); pl.locked = true; _busy = true; hud.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func end_minigame() -> void: get_viewport().disable_3d = false; _mini.queue_free(); _mini = null; pl.locked = false; _busy = false; hud.visible = true; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func caught() -> void:
	_busy = true; pl.locked = true; if _mini: _mini.closed.emit(false)
	banner("Te descubrieron", "Vuelves al último punto seguro."); var tw := create_tween(); tw.tween_property(fade, "color:a", 1.0, .5); tw.tween_callback(func() -> void:
		var b: Array = city.spec.base_at; var z := clampf(pl.global_position.z + 34.0, -300.0, 70.0); pl.global_position = city.at([b[0], 1.9, z], .3); _busy = false; pl.locked = false; if ofi: ofi.reset()
		mis.start()); tw.tween_property(fade, "color:a", 0.0, .8)

## Pregunta con opciones. Devuelve el índice elegido.
func ask(t: String, options: Array, cb: Callable) -> void:
	_choice = Control.new(); _choice.set_anchors_preset(Control.PRESET_FULL_RECT); _ui_root.add_child(_choice); var bg := ColorRect.new(); bg.color = Color(.01, .025, .035, .55); bg.set_anchors_preset(Control.PRESET_FULL_RECT); _choice.add_child(bg); var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER_BOTTOM); v.offset_left = -330; v.offset_right = 330; v.offset_top = -330; v.offset_bottom = -90; v.add_theme_constant_override("separation", 12); _choice.add_child(v); NxUI.wrap(Story.label(v, t, 25, Color.WHITE, "Sora"), 660); pl.locked = true; _busy = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; var first := true
	for i in options.size():
		var b := NxUI.button(v, str(options[i].t), func() -> void: _choice.queue_free(); _choice = null; _busy = false; pl.locked = driving; Input.mouse_mode = Input.MOUSE_MODE_CAPTURED; cb.call(i), 19); b.name = "Op_%d" % i
		if first: b.grab_focus(); first = false

func choice(cb: Callable) -> void:
	_choice = Control.new(); _choice.set_anchors_preset(Control.PRESET_FULL_RECT); _ui_root.add_child(_choice); var bg := ColorRect.new(); bg.color = Color(.01, .025, .035, .9); bg.set_anchors_preset(Control.PRESET_FULL_RECT); _choice.add_child(bg); var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER); v.offset_left = -330; v.offset_top = -190; v.add_theme_constant_override("separation", 14); _choice.add_child(v); Story.label(v, "Expediente 47", 34, Color.WHITE, "Sora"); NxUI.wrap(Story.label(v, Story.data.truth, 18, Color("cdd9da")), 660); pl.locked = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for e in Story.data.endings: var b := NxUI.button(v, "Firmar: " + str(e.name), func() -> void: _choice.queue_free(); _choice = null; cb.call(str(e.id)), 20); b.name = "End_" + str(e.id)

func _ending() -> void:
	var tx := ""; for e in Story.data.endings: if e.id == Campaign.ending: tx = e.text
	_choice = Control.new(); _choice.name = "Ending"; _choice.set_anchors_preset(Control.PRESET_FULL_RECT); _ui_root.add_child(_choice); var bg := ColorRect.new(); bg.color = Color("020507"); bg.set_anchors_preset(Control.PRESET_FULL_RECT); _choice.add_child(bg); var v := VBoxContainer.new(); v.set_anchors_preset(Control.PRESET_CENTER); v.offset_left = -330; v.offset_top = -140; v.add_theme_constant_override("separation", 18); _choice.add_child(v); Story.label(v, "Proyecto Cordilleras", 40, Color.WHITE, "Sora"); NxUI.wrap(Story.label(v, tx, 21, Color("dfe8e8")), 660); NxUI.button(v, "Volver al menú", func() -> void: Story.go("menu"), 19); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; _choice.modulate.a = 0; create_tween().tween_property(_choice, "modulate:a", 1.0, 1.6)

func _slider(p: Node, t: String, a: float, b: float, v: float, cb: Callable) -> void:
	var h := HBoxContainer.new(); p.add_child(h); var l := Story.label(h, t, 17, Color("d5e0e2")); l.custom_minimum_size.x = 210; var s := HSlider.new(); s.min_value = a; s.max_value = b; s.step = .05; s.value = v; s.custom_minimum_size = Vector2(230, 26); s.value_changed.connect(cb); h.add_child(s)

func _pause(r: Control, nm: String) -> void:
	pause = Control.new(); pause.set_anchors_preset(Control.PRESET_FULL_RECT); r.add_child(pause); pause.visible = false; var bg := ColorRect.new(); bg.color = Color(.008, .02, .028, .86); bg.set_anchors_preset(Control.PRESET_FULL_RECT); pause.add_child(bg); var h := HBoxContainer.new(); h.set_anchors_preset(Control.PRESET_CENTER); h.offset_left = -430; h.offset_top = -220; h.add_theme_constant_override("separation", 60); pause.add_child(h); var v := VBoxContainer.new(); v.custom_minimum_size.x = 320; v.add_theme_constant_override("separation", 8); h.add_child(v); Story.label(v, nm, 28, Color("eef4f3"), "Sora"); var go := func(s: String, c := "") -> void:
		get_tree().paused = false
		if c != "": Story.city = c
		if atm: Story.hour = atm.hour
		Story.save_settings(); Story.go(s)
	NxUI.button(v, "Seguir", _toggle, 19); NxUI.button(v, "Mapa y viajes", func() -> void: _toggle(); _map(true); _tab(true), 19)
	NxUI.button(v, "Menú principal", go.bind("menu"), 19); var o := VBoxContainer.new(); o.add_theme_constant_override("separation", 10); h.add_child(o); Story.label(o, "Ajustes", 28, Color("eef4f3"), "Sora"); _slider(o, "Sensibilidad", .2, 3, Story.sens, func(x: float) -> void: Story.sens = x); _slider(o, "Distancia de cámara", 1.4, 5.5, Story.cam_dist, func(x: float) -> void: Story.cam_dist = x); _slider(o, "Voces", 0, 1, NxVoz.volume, func(x: float) -> void: NxVoz.volume = x); _slider(o, "Desenfoque de movimiento", 0, 1, Story.blur, func(x: float) -> void: Story.blur = x); _slider(o, "Resolución interna", .5, 1, Story.scale3d, func(x: float) -> void: Story.scale3d = x; Story.apply_scale(); for n in get_children(): if n is NxRitmo: n.top = x)
	var ab := NxUI.button(o, "Resolución automática: " + ("sí" if Story.auto_res else "no"), func() -> void: pass, 17); ab.pressed.connect(func() -> void: Story.auto_res = not Story.auto_res; ab.text = "Resolución automática: " + ("sí" if Story.auto_res else "no"))
	var q := NxUI.button(o, "Calidad gráfica: " + ["baja", "media", "alta"][Story.quality], func() -> void: pass, 17); q.pressed.connect(func() -> void: Story.quality = (Story.quality + 1) % 3; q.text = "Calidad gráfica: " + ["baja", "media", "alta"][Story.quality]; Story.apply_quality(env, refl, atm.rain if atm else null))
	if city_of(id) == "facatativa":
		var nb := VBoxContainer.new(); nb.custom_minimum_size.x = 330; nb.add_theme_constant_override("separation", 6); h.add_child(nb); h.offset_left = -590; pause.visibility_changed.connect(func() -> void:
			if not pause.visible: return
			for q2 in nb.get_children(): q2.queue_free()
			Story.label(nb, "Cuaderno", 28, Color("eef4f3"), "Sora"); Story.label(nb, "Llevas %s    Confianza del pueblo: %d de 8" % [NxJobs.pesos(jobs.cash if jobs else NxJobs.saved()), NxContratos.trust()], 16, Story.AMBER)
			for c3 in NxContratos.all("facatativa"):
				if not NxContratos.is_open(c3): continue
				if NxContratos.done(c3.id) != "": NxUI.wrap(Story.label(nb, "%s: %s" % [c3.name, NxContratos.option(c3).note], 15, Color("d5e0e2")), 330); continue
				var on := NxContratos.act == str(c3.id); NxUI.button(nb, ("Siguiendo: " if on else "Encargo: ") + str(c3.name), func() -> void: NxContratos.act = "" if on else str(c3.id); _toggle(), 16).tooltip_text = c3.intro
			var kn := NxOficios.known()
			if kn.is_empty(): NxUI.wrap(Story.label(nb, "Nadie te ha contado nada todavía. Un domicilio o una carrera abre conversación.", 16, Color("b8c6c9")), 320)
			for k2 in kn: NxUI.wrap(Story.label(nb, "«%s»" % NxVoz.line(k2).text, 15, Color("d5e0e2")), 320); NxUI.wrap(Story.label(nb, NxOficios.USE[k2], 14, Story.CYAN), 320))
	if atm:
		_slider(o, "Hora", 0, 23.95, atm.hour, func(x: float) -> void: atm.hour = x; atm._apply()); var w := HBoxContainer.new(); o.add_child(w)
		for k in NxAtmosphere.WEATHER: NxUI.button(w, k.capitalize(), func() -> void: atm.set_weather(k), 14, false)
