class_name NxOficios
extends Node3D
## Los oficios de Facatativá al servicio de la investigación: testimonios, taxi, patrulla, bomberos y perro de guardia.

const FLAG := "testimonio:"
const DOM := ["t1", "t3", "t4", "t6"] ## los cuentan los clientes de domicilio
const CAR := ["t2", "t5"] ## los cuentan los pasajeros
const USE := {"t1": "Habrá un solo hombre cuidando el repetidor.", "t2": "Puedes entrar por la reja de atrás del repetidor.", "t3": "Una mujer en la reja, contando en voz alta. No huía.", "t4": "Compró una vela donde sí había luz. Ella ya sabía.", "t5": "El señor de saco que llevó la caja es el mismo que fue a tu taller.", "t6": "Tres minutos de silencio, cada noche a las 11:12. Puedes ir a oírlo."}
const RELAY := Vector3(-63, 0, -242)
const BACK := [Vector3(-73, .3, -264.6), Vector3(-73, .3, -259.2)] ## afuera y adentro de la reja trasera
const TALK := [Vector3(-52.2, .16, -230.5), Vector3(-46.5, .16, -232.0), Vector3(-16.8, .16, -234.5)]
var w: Variant
var patrol: Node3D
var truck: Node3D
var crew: Array[NxHuman] = []
var _bar: Array = [] ## [luz roja, luz azul, nodo]
var _t := 0.0
var _bark := 0.0
var _v := Vector3.ZERO
var _fine := 0.0
var _call := 0 ## 0 disponible, 1 en camino, 2 en el sitio, 3 ya vinieron
var _left := 0.0
var _path := PackedVector2Array()
var _s := 0.0
var _siren: AudioStreamPlayer3D
var _spark: OmniLight3D
var _fx: CPUParticles3D
var _cab: Dictionary = {}
var _busy := false
var _hum: AudioStreamPlayer3D
var _quiet := false

func _init(x: Node) -> void: w = x; name = "Oficios"

static func has(id: String) -> bool: return Campaign.flags.has(FLAG + id)

static func known() -> Array: return (DOM + CAR).filter(func(i: String) -> bool: return has(i))

## Siguiente testimonio pendiente de un cliente o de un pasajero.
static func pending(ride: bool) -> String:
	for i in (CAR if ride else DOM): if not has(i): return i
	return ""

func learn(id: String) -> void:
	if id == "" or has(id): return
	Campaign.flags.append(FLAG + id); Campaign.save(); w.speak([id]); w.banner("Testimonio para el cuaderno", USE[id], 6.0); w.ping()

func _ready() -> void:
	_hum = AudioStreamPlayer3D.new(); var hs: AudioStreamOggVorbis = load("res://audio/hq_hum.ogg").duplicate(); hs.loop = true; _hum.stream = hs; _hum.pitch_scale = 1.7; _hum.unit_size = 9.0; _hum.max_distance = 120.0; _hum.position = Vector3(-63, 6, -242); add_child(_hum); _hum.play()
	patrol = _service("car_suv", Color("eef2ee"), "POLICÍA", Color("1f7a3f")); patrol.position = Vector3(-9.4, 0, -196); patrol.rotation.y = PI; var o := NxHuman.new("male_adult_14"); (patrol.get_node("Car") as NxCar).add_child(o); o.position = NxCar.SPEC.car_suv.seat; o.sit_now.call_deferred()
	_spark = OmniLight3D.new(); _spark.light_color = Color("9fd4ff"); _spark.omni_range = 9.0; _spark.position = Vector3(-70.5, 5.4, -250); _spark.light_energy = 0.0; add_child(_spark); _fx = CPUParticles3D.new(); _fx.position = _spark.position; _fx.amount = 26; _fx.lifetime = .8; _fx.explosiveness = .85; _fx.direction = Vector3.DOWN; _fx.spread = 70.0; _fx.initial_velocity_min = 1.0; _fx.initial_velocity_max = 3.6; _fx.gravity = Vector3(0, -9.8, 0); var q := QuadMesh.new(); q.size = Vector2(.018, .07); var m := StandardMaterial3D.new(); m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; m.albedo_color = Color(3.2, 2.2, 1.1); m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; q.material = m; _fx.mesh = q; _fx.emitting = false; _fx.one_shot = true; add_child(_fx)

## Vehículo de servicio: carrocería real, barra de luces y rótulo genérico, sin escudos oficiales.
func _service(model: String, c: Color, text: String, band: Color) -> Node3D:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; add_child(b); var v := NxCar.new(model, c); v.name = "Car"; b.add_child(v); var S := v.sp(); var L := float(S.len); var W := float(S.get("w", 1.94)); var H := float(S.get("h", 1.78)); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(W * .94, H - .3, L - .1); cs.shape = x; cs.position = Vector3(0, H * .5 + .1, float(S.get("mid", 0.0))); b.add_child(cs)
	var fr := float(S.get("mid", 0.0)) - L * .5; var by := H + .07; var bz := .1 if model == "car_suv" else fr + 1.35
	if model != "car_suv": by = 2.32
	var g := NxGeo.new(); g.loft([NxCity._ring(-.13, .56, by - .05, by + .05), NxCity._ring(.13, .56, by - .05, by + .05)]); g.commit(v, NxStreet._pl(Color("16191c"), .4), "Barra").position.z = bz
	for s in [-1, 1]:
		var lens := NxGeo.new(); lens.loft([NxCity._ring(-.12, .24, by + .02, by + .15), NxCity._ring(.12, .24, by + .02, by + .15)]); var lm := StandardMaterial3D.new(); lm.albedo_color = Color("ff2a1c") if s < 0 else (Color("2f62ff") if model == "car_suv" else Color("ff2a1c")); lm.emission_enabled = true; lm.emission = lm.albedo_color; lm.emission_energy_multiplier = .2; lm.roughness = .15; var mi := lens.commit(v, lm, "Luz%d" % s); mi.position = Vector3(s * .29, 0, bz); var l := OmniLight3D.new(); l.light_color = lm.albedo_color; l.omni_range = 13.0; l.light_energy = 0.0; l.position = Vector3(s * .5, by + .4, bz); v.add_child(l); _bar.append([l, lm, b, s])
		var la := Label3D.new(); la.text = text; la.font = load("res://fonts/Sora.woff2"); la.font_size = 72; la.outline_size = 0; la.pixel_size = .0031 if model == "car_suv" else .0062; la.modulate = band; la.shaded = true; la.double_sided = false; la.rotation.y = s * PI * .5; la.position = Vector3(s * (W * .5 + .012), .82 if model == "car_suv" else 1.95, float(S.get("mid", 0.0)) + (.0 if model == "car_suv" else 1.0)); v.add_child(la)
	return b

## Distancia a la patrulla más cercana.
func police(p: Vector3) -> float: return patrol.global_position.distance_to(p) if is_instance_valid(patrol) else 999.0

func in_relay_job() -> bool: return Campaign.city() == "facatativa" and Campaign.mi == 1 and Campaign.oi <= 2

## El zumbido de la antena: calla de 23:12 a 23:15, como contó el tendero.
func _antenna(d: float) -> void:
	var h: float = w.atm.hour; var q := h >= 23.2 and h < 23.25; _hum.volume_db = move_toward(_hum.volume_db, -70.0 if q else 2.0, d * 160.0)
	if q != _quiet:
		_quiet = q; var near: bool = NxMission._flat(w.me(), RELAY) < 90.0
		if q and near: w.banner("23:12", "La antena se calló.", 5.0)
		elif near and not Campaign.flags.has("silencio") and has("t6"): Campaign.flags.append("silencio"); Campaign.save(); w.banner("23:15", "Tres minutos exactos. Alguien dejó esa pausa ahí para que la contaran.", 6.5); w.ping()

func _process(d: float) -> void:
	_antenna(d)
	_t += d; var blink := fmod(_t * 2.6, 1.0)
	for q in _bar:
		if not is_instance_valid(q[2]): continue
		var on: bool = (q[2] == truck and _call in [1, 2]) or (q[2] == patrol and _fine > 0.0); var k := (1.0 if (blink < .5) == (int(q[3]) < 0) else 0.0) if on else 0.0; (q[0] as OmniLight3D).light_energy = 5.0 * k; (q[1] as StandardMaterial3D).emission_energy_multiplier = .2 + 9.0 * k
	_fine = maxf(0.0, _fine - d); _bark -= d
	if w.halted() or w._busy or _busy: return
	var me: Vector3 = w.me(); _sparks(d, me); _truck(d); _drive_check(d, me); _guards(me)
	if w.driving or w.mhint != "": return
	if in_relay_job() and me.distance_to(RELAY) < 110.0 and _call == 0:
		w.mhint2 = "B: reportar las chispas a los bomberos"
		if Input.is_action_just_pressed("nx_call"): _fire()
	if has("t2") and in_relay_job():
		for i in 2: if NxMission._flat(me, BACK[i]) < 1.9: w.near = {"dist": .5, "t": {"text": "Pasar por la reja de atrás", "cb": _gate.bind(1 - i)}}; w.mhint2 = "E: pasar por la reja de atrás"
	_taxi(d, me)

# --- repetidor: chispas, reja trasera y bomberos --------------------------------------
func _sparks(d: float, me: Vector3) -> void:
	_spark.light_energy = maxf(0.0, _spark.light_energy - d * 30.0)
	if in_relay_job() and me.distance_to(RELAY) < 160.0 and fmod(_t, 3.7) < d: _spark.light_energy = 9.0; _fx.restart()

func _gate(to: int) -> void:
	_busy = true; w._busy = true; w.pl.locked = true; w.pl.human.rotation.y = 0.0 if to == 0 else PI; w.pl.human.act("try_door_inwards", 0.0, 1.6); var tw := create_tween(); tw.tween_interval(.8); tw.tween_property(w.fade, "color:a", 1.0, .35); tw.tween_callback(func() -> void: w.pl.global_position = BACK[to]; w.pl.velocity = Vector3.ZERO); tw.tween_property(w.fade, "color:a", 0.0, .45); tw.tween_callback(func() -> void: w.pl.human.stop_act(); w.pl.locked = false; w._busy = false; _busy = false)

func _fire() -> void:
	_call = 1; w.speak(["b1", "b2"]); w.banner("Bomberos en camino", "Aléjate de la entrada: van a sacar a los hombres.", 4.0); _path = NxFaca.route(Vector2(-6.8, -470), Vector2(-9.0, -238), true); _s = 0.0
	truck = _service("camion_reparto", Color("b3170f"), "BOMBEROS", Color("f4f1e6")); truck.position = Vector3(-6.8, 0, -470); _siren = AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/sirena.ogg"); s.loop = true; _siren.stream = s; _siren.unit_size = 14.0; _siren.max_distance = 420.0; _siren.volume_db = 2.0; truck.add_child(_siren); _siren.play()

func _truck(d: float) -> void:
	if _call == 1:
		var L := NxTraffic._len(_path); var v := clampf((L - _s) * .8, 1.2, 15.0); _s = minf(L, _s + v * d); var S := (truck.get_node("Car") as NxCar).sp(); var a := NxTraffic._at(_path, _s - float(S.wf)); var b := NxTraffic._at(_path, maxf(0.0, _s - float(S.wr))); var p := b.lerp(a, .5); truck.position = Vector3(p.x, 0, p.y); var f := a - b; if f.length() > .3: truck.rotation.y = atan2(-f.x, -f.y)
		(truck.get_node("Car") as NxCar).roll(v, 0.0, d)
		if L - _s < 1.6: _arrive()
	elif _call == 2:
		_left -= d; if _left <= 0.0: _leave()

func _arrive() -> void:
	_call = 2; _left = 55.0; create_tween().tween_property(_siren, "volume_db", -60.0, 2.0)
	for i in 2: var h := NxHuman.new(["male_adult_12", "female_adult_05"][i]); h.idle = "idle_look_around_01"; add_child(h); h.position = Vector3(-12.6, .16, -236.4 + i * 2.8); h.rotation.y = PI * .5; h._wear(Color("c81e14")); crew.append(h)
	NxVoz.play(self, "b3", true, crew[1])
	for g in w.mis.guards: if is_instance_valid(g): (g as NxGuard).errand(TALK, _left - 6.0)
	var one := true
	for g in w.mis.guards: if is_instance_valid(g) and one: NxVoz.play(self, "g5", true, g); one = false
	w.banner("Los hombres salieron a responder", "Tienes menos de un minuto para abrir el gabinete.", 4.0)

func _leave() -> void:
	_call = 3; for h in crew: h.queue_free()
	crew.clear(); var tw := create_tween(); tw.tween_property(truck, "position:z", truck.position.z + 170.0, 15.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN); tw.tween_callback(truck.queue_free)

## Tras una captura se puede volver a llamar.
func reset() -> void:
	if _call in [1, 2] and is_instance_valid(truck): truck.queue_free()
	for h in crew: h.queue_free()
	crew.clear(); _call = 0

# --- policía -----------------------------------------------------------------------------
func _guards(me: Vector3) -> void:
	for g in w.mis.guards:
		if not is_instance_valid(g): continue
		if g.state == NxGuard.CHASE and police(me) < 24.0: g.retreat(); NxVoz.play(self, "g4", true, g); w.speak(["p3"]); w.banner("Se devolvieron", "Con la patrulla al lado no se atreven.", 3.5)
	if _bark <= 0.0: for q in w.traffic.dogs: if float(q.f) > 0.0 and w.mis.guards.any(func(g: NxGuard) -> bool: return is_instance_valid(g) and g.global_position.distance_to(q.op.global_position) < 24.0): _bark = 3.4; _woof(q.op); w.mhint = "El perro siente a alguien cerca"

func _woof(n: Node3D) -> void: var p := AudioStreamPlayer3D.new(); p.stream = load("res://audio/ladrido.ogg"); p.unit_size = 7.0; p.volume_db = 3.0; p.pitch_scale = randf_range(.92, 1.1); n.add_child(p); p.play(); p.finished.connect(p.queue_free)

func _drive_check(d: float, me: Vector3) -> void:
	if not w.driving: _v = Vector3.ZERO; return
	var vel: Vector3 = w.car.linear_velocity * Vector3(1, 0, 1); var dv := (vel - _v).length(); _v = _v.lerp(vel, minf(1.0, d * 9.0))
	if dv < 3.4 or _fine > 0.0 or police(me) > 85.0: return
	_fine = 9.0; var v := mini(w.jobs.cash, 6000); w.jobs.cash -= v; w.jobs.save(); w.speak(["p1", "p2"]); w.banner("Comparendo", "Chocaste frente a la patrulla: %s." % NxJobs.pesos(v) if v > 0 else "Chocaste frente a la patrulla. Hoy te salvas: no llevas plata.", 5.0); w.car.linear_velocity *= .15

# --- taxi --------------------------------------------------------------------------------
func _taxi(_d: float, me: Vector3) -> void:
	if w.mis.guards.any(func(g: NxGuard) -> bool: return is_instance_valid(g) and g.state != NxGuard.PATROL): return
	if not _cab.is_empty():
		if not is_instance_valid(_cab.node) or _cab.node.global_position.distance_to(me) > 45.0: _free_cab(); return
		w.mhint2 = "Acércate al taxi" if _cab.node.global_position.distance_to(me) > 5.0 else "T: subir. " + _fare_text()
		if Input.is_action_just_pressed("nx_taxi") and _cab.node.global_position.distance_to(me) <= 5.0: _ride()
		return
	for c in w.traffic.cars:
		if c.has("pts") and c.vis.model == "taxi_base" and c.node.visible and c.node.global_position.distance_to(me) < 26.0:
			w.mhint2 = "T: parar el taxi"
			if Input.is_action_just_pressed("nx_taxi"): _cab = c; c["max0"] = c.max; c.max = 0.0; w.speak(["x1"])
			return

func _free_cab() -> void: _cab.max = _cab.get("max0", 9.0); _cab = {}

func _dest() -> Vector3: var g: Vector3 = w.aim(); return g if g.is_finite() else w.door_pos()

func _fare() -> int: var g := _dest(); return roundi((3500.0 + 4.5 * NxTraffic._len(NxFaca.route(Vector2(w.me().x, w.me().z), Vector2(g.x, g.z), true))) * (.5 if NxContratos.trust() >= 3 else 1.0) / 100.0) * 100 # con la confianza del pueblo, el taxi cobra la mitad

func _fare_text() -> String: return "%s, %s" % ["Al objetivo" if w.aim().is_finite() else "Al taller", NxJobs.pesos(_fare())]

## Punto de la calle más cercano al destino; si hay vigilantes, deja a una cuadra.
static func drop(g: Vector3, gap: float) -> Vector3:
	var N := NxFaca.town(); var b := Vector3(g.x, .3, g.z); var bd := 1e9; var G := Vector2(g.x, g.z)
	for e in N.edges:
		if int(e[4]) < 1 or not (e[8] as Rect2).grow(gap + 90.0).has_point(G): continue
		for s in range(3, int(e[7]) - 3, 6):
			var p := NxTraffic._at(e[6], s); var q := p.distance_to(G); if q < gap or q > bd: continue
			var t := (NxTraffic._at(e[6], s + 1.0) - p).normalized(); bd = q; b = Vector3(p.x - t.y * (float(e[3]) * .5 + .9), .4, p.y + t.x * (float(e[3]) * .5 + .9))
	return b

func _ride() -> void:
	var f := _fare()
	if not w.jobs.pay(f): w.banner("No te alcanza", "La carrera vale %s y llevas %s." % [NxJobs.pesos(f), NxJobs.pesos(w.jobs.cash)], 3.5); _free_cab(); return
	_busy = true; w._busy = true; w.pl.locked = true; var g := _dest(); var to := drop(g, 45.0 if not w.mis.guards.is_empty() or in_relay_job() else 4.0); var m := NxMission._flat(w.me(), g); var tw := create_tween(); tw.tween_property(w.fade, "color:a", 1.0, .6)
	tw.tween_callback(func() -> void: w.pl.global_position = to; w.pl.velocity = Vector3.ZERO; w.pl.yaw = atan2(-(g.x - to.x), -(g.z - to.z)); w.pl.human.rotation.y = w.pl.yaw; w.atm.hour = fposmod(w.atm.hour + m / 9000.0, 24.0); (w.city as NxFaca).prepare(to, 90.0); _free_cab()); tw.tween_interval(.5); tw.tween_property(w.fade, "color:a", 0.0, .8); tw.tween_callback(func() -> void: w.pl.locked = false; w._busy = false; _busy = false; w.speak(["x2"]))
