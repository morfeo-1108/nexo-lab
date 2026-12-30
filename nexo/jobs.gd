class_name NxJobs
extends Node
## Rebusque: domicilios en moto y carreras en carro por las direcciones reales de la ciudad. La paga depende de la distancia, el tiempo y el cuidado al manejar.

const FILE := "user://nexo_trabajos.cfg"
const PLACES := ["Sale un almuerzo para %s. Que llegue caliente.", "Unas pilas y una linterna para %s. Desde lo de Bogotá todo el mundo guarda.", "Son unos medicamentos para %s. La nevera se apagó y quedaron pocos buenos.", "Un repuesto de radio para %s. Es para el señor que las arregla."]
const RIDE := ["Buenas, ¿me lleva a %s? Y me va contando si allá sí hay luz.", "Voy para %s, sin afán. Desde esa noche no manejo a oscuras.", "Hágame el favor, a %s. Por la carrilera no, que ese poste me da mala espina.", "A %s, y despacito que hay mucho hueco."]
## Lo que la gente vio la noche del corte: rumores que acompañan la campaña de Facatativá sin adelantar sus pruebas.
const RUMOR := ["¿Usted oyó? Cuarenta y siete minutos sin luz en Bogotá, y dicen que la orden salió de por aquí.", "Mi hermano vive en Bogotá. Se le fue la luz a las once y doce, en punto.", "Esa antena de la carrilera zumba de noche. Lleva como cuatro meses así.", "El señor que arregla radios dejó de venir. Trabajaba con unos de la capital.", "Aquí la luz no se fue. Raro, ¿no? Se fue allá y aquí ni parpadeó.", "Vino gente preguntando por el repetidor. Muy bien vestidos para este frío.", "Dicen que fue un ejercicio que se les salió de las manos.", "Mi vecina vio a alguien cerca de la reja esa noche, con una linterna."]
const THANKS := ["Muy amable. Que le vaya bien.", "Gracias, veci. Quédese con las vueltas.", "Quedó perfecto. Hasta luego."]
const MEH := ["Gracias… aunque casi me deja el almuerzo en el techo.", "Bueno, llegamos. Más suave la próxima."]
var w: Variant
var on := false
var stage := 0 ## 1 recoger, 2 entregar
var goal := Vector3.INF
var text := ""
var sub := ""
var left := 0.0
var total := 0.0
var care := 1.0
var fare := 0
var streak := 0
var cash := 0
var done := 0
var pax: NxHuman
var place := ""
var busy := false
var rng := RandomNumberGenerator.new()
var _v := Vector3.ZERO
var _next := 0.0
var _heard := 0
var _cool := 0.0

func _init(x: Node) -> void:
	w = x; name = "Jobs"; rng.randomize(); var c := ConfigFile.new()
	if c.load(FILE) == OK: cash = int(c.get_value("rebusque", "plata", 0)); done = int(c.get_value("rebusque", "hechos", 0))

static func saved() -> int: var c := ConfigFile.new(); return int(c.get_value("rebusque", "plata", 0)) if c.load(FILE) == OK else 0

func save() -> void: var c := ConfigFile.new(); c.set_value("rebusque", "plata", cash); c.set_value("rebusque", "hechos", done); c.save(FILE)

static func pesos(v: int) -> String:
	var s := str(absi(v)); var o := ""
	for i in s.length(): o += s[i]; if (s.length() - i - 1) % 3 == 0 and i < s.length() - 1: o += "."
	return "$" + o

## Suma plata al bolsillo, también dentro del taller, donde no hay turno de trabajo.
static func earn(j: NxJobs, v: int) -> void:
	if j: j.cash += v; j.save(); return
	var c := ConfigFile.new(); c.load(FILE); c.set_value("rebusque", "plata", int(c.get_value("rebusque", "plata", 0)) + v); c.save(FILE)

func pay(v: int) -> bool:
	if cash < v: return false
	cash -= v; save(); return true

func moto() -> bool: return w.car and w.car.car.two()

func toggle() -> void:
	if on: stop("Turno terminado", "Llevas %s en el bolsillo." % pesos(cash)); return
	if not w.driving: return
	on = true; streak = 0; _offer()

func stop(t := "", s := "") -> void:
	on = false; _next = 0.0; stage = 0; goal = Vector3.INF; text = ""; sub = ""; _drop_pax(); if w.car and w.car.car.two(): w.car.car.box(false)
	if t != "": w.banner(t, s, 3.5)

func _drop_pax() -> void:
	if is_instance_valid(pax): pax.queue_free()
	pax = null

## Dirección real: vía del tramo y la que la cruza.
static func address(i: int) -> String:
	var N := NxFaca.town(); var e: Array = N.edges[i]; var nm := str(e[5])
	for nd in [e[0], e[1]]: for a in NxFaca._adj.get(int(nd), []): var o := str(N.edges[a[0]][5]); if o != "" and o != nm and int(N.edges[a[0]][4]) >= 1 and not o.begins_with("Parq"): return "%s con %s" % [nm, o]
	return nm

func _pick(from: Vector3, lo: float, hi: float) -> Dictionary:
	var N := NxFaca.town(); var f := Vector2(from.x, from.z)
	for k in 400:
		var i := rng.randi() % int(N.edges.size()); var e: Array = N.edges[i]; if int(e[4]) < 1 or str(e[5]) == "" or float(e[7]) < 34.0: continue
		var v: PackedVector2Array = e[6]; var m := NxTraffic._at(v, float(e[7]) * .5); var ds := m.distance_to(f); if ds < lo or ds > hi: continue
		var r := NxFaca.route(f, m, true); var L := NxTraffic._len(r); if r.size() < 2 or L > hi * 2.2: continue
		var t := (NxTraffic._at(v, float(e[7]) * .5 + 1.0) - m).normalized(); var n := Vector2(-t.y, t.x); return {"i": i, "road": Vector3(m.x, 0, m.y), "curb": Vector3(m.x + n.x * (float(e[3]) * .5 + 1.0), .16, m.y + n.y * (float(e[3]) * .5 + 1.0)), "face": atan2(n.x, n.y), "L": L, "name": address(i)}
	return {}

func _wait_at(q: Dictionary) -> void:
	_drop_pax(); pax = NxHuman.new(["female_adult_01", "male_adult_08", "female_adult_08", "male_adult_14", "female_adult_13"][rng.randi() % 5]); pax.idle = "idle_waiting_01"; w.add_child(pax); pax.position = q.curb; pax.rotation.y = q.face

func _offer() -> void:
	var q := _pick(w.me(), 120.0, 420.0); if q.is_empty(): stop("Sin pedidos cerca", "Acércate a una calle del centro."); return
	stage = 1; goal = q.road; place = q.name; care = 1.0; _wait_at(q); text = ("Recoge el pedido en %s" if moto() else "Recoge al pasajero en %s") % place; sub = "Detente a su lado"; w.ping()

func _go() -> void:
	var q := _pick(w.me(), 240.0, 640.0); if q.is_empty(): stop("Se canceló el servicio", ""); return
	stage = 2; goal = q.road; place = q.name; total = float(q.L) / 7.2 * 1.25 + 25.0; left = total; care = 1.0; fare = roundi(((2800 if moto() else 4200) + float(q.L) * (5.2 if moto() else 6.4)) / 100.0) * 100
	_say("Cliente" if moto() else "Pasajero", (PLACES if moto() else RIDE)[rng.randi() % 4] % place)
	if moto(): _wait_at(q)
	text = ("Entrega en %s" if moto() else "Lleva al pasajero a %s") % place

func _say(who: String, t: String, secs := 4.5) -> void: w.say_name.text = who; w.say.text = t; get_tree().create_timer(secs).timeout.connect(func() -> void: if w.say.text == t: w.say.text = ""; w.say_name.text = "")

func _physics_process(d: float) -> void:
	if not on: return
	if not w.driving: sub = "Vuelve a subirte para seguir (K para terminar)"; _v = Vector3.ZERO; return
	if _next > 0.0:
		_next -= d; if _next <= 0.0: _offer()
		return
	if stage == 0 or busy: return
	var c: NxVehicle = w.car; var vel := c.linear_velocity * Vector3(1, 0, 1); var dv := (vel - _v).length(); _v = _v.lerp(vel, minf(1.0, d * 9.0)); _cool -= d # diferencia contra la velocidad de hace ~0,1 s
	if stage == 2:
		if not moto() and _heard <= done and left < total * .6:
			_heard = done + 1; var p := NxOficios.pending(true); if p != "": w.ofi.learn(p)
			else: _say("Pasajero", RUMOR[done % RUMOR.size()], 7.0)
		left -= d; if _cool <= 0.0 and dv > 1.15: care = maxf(0.0, care - (.03 if dv < 2.6 else .12)); _cool = 1.0 # frenazo o golpe
		sub = "%s   %d:%02d   Cuidado %d %%" % [pesos(fare), int(maxf(0, left)) / 60, int(maxf(0, left)) % 60, roundi(care * 100)]
	if Vector2(c.global_position.x - goal.x, c.global_position.z - goal.z).length() < 9.0 and c.kmh() < 4.0: _arrive()

func _arrive() -> void:
	busy = true; var c: NxVehicle = w.car
	if stage == 1:
		if moto(): pax.act("work_mid", 0.0, 1.4); await get_tree().create_timer(1.3).timeout; c.car.box(true)
		else: await _board(c)
		if on: _go()
	else:
		if moto(): pax.act("work_mid", 0.0, 1.4); await get_tree().create_timer(1.2).timeout; c.car.box(false)
		else: await _alight(c)
		if on: _settle()
	busy = false

func _settle() -> void:
	streak += 1; var late := left < 0.0; var k := lerpf(.55, 1.0, care) * (.75 if late else 1.0); var tip := roundi(float(fare) * (.12 * care + .04 * minf(streak - 1, 5)) / 100.0) * 100 if care > .7 and not late else 0; var got := roundi(float(fare) * k / 100.0) * 100 + tip; cash += got; done += 1; save()
	var tk := NxOficios.pending(false) if moto() else ""
	if tk != "": get_tree().create_timer(3.2).timeout.connect(func() -> void: w.ofi.learn(tk))
	else: _say("Cliente" if moto() else "Pasajero", (THANKS if care > .7 else MEH)[rng.randi() % (3 if care > .7 else 2)])
	w.banner("+ " + pesos(got), ("Propina de %s. " % pesos(tip) if tip > 0 else ("Llegaste tarde. " if late else "")) + "Llevas %s." % pesos(cash), 3.0); w.ping(); stage = 0; goal = Vector3.INF; text = "Esperando el próximo servicio"; sub = "K para terminar el turno"; _next = 4.0

## El pasajero camina hasta la puerta derecha y se sienta.
func _board(c: NxVehicle) -> void:
	var p := pax; var to := c.global_position + c.global_basis.x * 1.35; to.y = p.position.y; var v := to - p.position; p.rotation.y = atan2(-v.x, -v.z); p.speed = 1.3; var s := maxf(.3, v.length() / 1.3); p.create_tween().tween_property(p, "position", to, s); await get_tree().create_timer(s).timeout
	if not is_instance_valid(p): return
	p.speed = 0.0; p.reparent(c, false); p.position = Vector3(-c.seat.x, c.seat.y, c.seat.z); p.rotation = Vector3.ZERO; p.sit_now()

func _alight(c: NxVehicle) -> void:
	var p := pax; if not is_instance_valid(p): return
	p.seat = ""; p.tree.set("parameters/mode/transition_request", "free"); p.reparent(w); p.global_position = c.global_position + c.global_basis.x * 1.35; p.position.y = .16; p.global_rotation = Vector3(0, c.global_rotation.y - PI * .5, 0); pax = null; p.speed = 1.3; var tw := p.create_tween(); tw.tween_property(p, "position", p.position - p.global_basis.z * 5.0, 3.8); tw.tween_callback(p.queue_free); await get_tree().create_timer(.6).timeout
