class_name NxMission
extends Node3D
## Ejecuta en el mundo el objetivo actual de Campaign: coloca objetos, vigilantes y blancos, comprueba la condición y avanza.

signal finished_objective(result: String)
var w: Node3D ## world.gd
var pl: NxPlayer
var ob: Dictionary = {}
var goal := Vector3.INF
var text := ""
var sub := ""
var sense := 0.0
var guards: Array[NxGuard] = []
var npc: NxHuman
var tcar: Dictionary = {}
var points: Array = [] ## [Vector3, hecho]
var active := false
var hold := 0.0
var _props: Array[Node] = []
var _anchor := Vector3.INF
var _z0 := 0.0
var _lost := 0.0
var _close := 0.0
var _dir := -1.0
var _busy := false
var _seen: Dictionary = {} ## lecturas ya hechas: sobreviven a una captura

func _init(world: Node3D) -> void: w = world; name = "Mission"

func in_city() -> bool: return w.id == Campaign.city()

func in_base() -> bool: return w.city_of(w.id) == Campaign.city() and not in_city()

func _clear(keep_guards := false) -> void:
	w.things = w.things.filter(func(t: Dictionary) -> bool: return not t.has("m"))
	for p in _props: if is_instance_valid(p): p.queue_free()
	_props.clear(); points.clear(); hold = 0.0; sub = ""; goal = Vector3.INF; active = false; _lost = 0.0; _close = 0.0
	if not keep_guards:
		for g in guards: if is_instance_valid(g): g.queue_free()
		guards.clear()

func start() -> void:
	if Campaign.finished(): _clear(); ob = {}; text = "Campaña cerrada. Las seis ciudades siguen abiertas."; return
	ob = Campaign.objective(); _clear(bool(ob.get("keep_guards", 0)) or ob.kind == "evade"); text = ob.text; pl = w.pl; var need_base: bool = ob.get("scene", "") == "base"; var rg := Campaign.region()
	if not in_city() and not in_base(): text = "Viaja a %s" % rg.name; sub = "Abre el mapa con M"; return
	if ob.kind == "base":
		if in_base(): _done()
		else: goal = w.door_pos()
		return
	if ob.kind == "leave":
		_voices()
		if in_city(): _done()
		else: goal = w.hq.exit
		return
	if need_base and in_city(): goal = w.door_pos(); sub = "Entra a %s" % rg.base; return
	if not need_base and in_base(): goal = w.hq.exit; sub = "Sal a la calle"; return
	_voices(); active = true; call("_set_" + str(ob.kind))
	if ob.has("guards") and guards.is_empty(): _guards(ob.guards)

## Lo que se oye al llegar a cada punto de la historia; suena una vez por partida abierta.
const VOX := {"f1:0": ["f1a"], "f1:1": ["f1b", "f1c"], "f1:2": ["f1d"], "f1:3": ["f1e"], "f2:0": ["f1f", "f1g", "f2a", "f2b"], "f2:1": ["f2c"], "f2:2": ["f2d"], "f2:3": ["f2e", "f2f"], "f3:0": ["f2g", "f2h", "f2i", "f2j", "f3a"], "f3:2": ["f3b", "f3c"]}
static var _said: Dictionary = {}

func _voices() -> void:
	var k := "%s:%d" % [Campaign.mission().id, Campaign.oi]
	if VOX.has(k) and not _said.has(k): _said[k] = true; w.speak(VOX[k])

func _p(a: Array, y := .16) -> Vector3: return w.city.at(a, y)

func _thing(p: Vector3, r: float, t: String, cb: Callable) -> void: w.things.append({"pos": p, "r": r, "text": t, "cb": cb, "m": 1})

func _guards(list: Array) -> void:
	if Campaign.mission().id == "f2" and NxOficios.has("t1"): list = list.slice(0, 1) # el alto salió por un tinto
	var cast := ["male_adult_01", "male_adult_08", "male_adult_14", "male_adult_12"]; var i := 0
	for path in list:
		var pts: Array[Vector3] = []
		for q in path: pts.append(_p(q))
		var g := NxGuard.new(pts, pl, cast[i % 4]); w.add_child(g); g.caught.connect(_caught); guards.append(g); i += 1

func _prop(k: String, a: Array) -> void:
	if k in ["", "none", "boya"] or not in_city(): return
	var p := _p(a); var side := float(a[0]); var n: Node3D
	if k == "antena": n = Node3D.new()
	else: n = NxKit.node({"power_box": "city/power_box_01"}.get(k, ("office/" if k.begins_with("steel") else "city/") + k), "", true)
	if k == "antena":
		var g := NxGeo.new(); g.tube(Vector3.ZERO, Vector3(0, 2.7, 0), .045, .035, 10)
		for q in 3: var an := TAU * q / 3.0; g.tube(Vector3(0, .9, 0), Vector3(cos(an) * .55, 0, sin(an) * .55), .02, .02, 6)
		g.commit(n, NxMats.real("metal/metal_plate", 1.6, Color("9aa3a5")), "Mast"); var c := NxCity.new(w.id); c._ck = "x"; c._dish(Vector3(0, 2.3, .1), Vector3(.35, .35, 1).normalized(), .55)
		for q in c.geos: (c.geos[q] as NxGeo).commit(n, c._mat(q.get_slice("@", 0)), q.validate_node_name())
		c.free()
	elif k == "power_box": p.y = 1.35; var post := NxGeo.new(); post.tube(Vector3(0, -1.3, -.14), Vector3(0, .9, -.14), .05, .05, 10); post.commit(n, NxMats.real("metal/metal_plate", 1.6, Color("7d8688")), "Post")
	n.position = p; n.rotation.y = -side * PI * .5; w.add_child(n); _props.append(n); var l := OmniLight3D.new(); l.light_color = Color("f2b76b"); l.light_energy = .8; l.omni_range = 2.6; l.position = Vector3(0, .9, .6); n.add_child(l)

# --- preparación por tipo ------------------------------------------------------------
func _set_goto() -> void: goal = _p(ob.at)
func _set_drive() -> void: goal = _p(ob.at); sub = "Necesitas un carro"

func _set_interact() -> void:
	if ob.has("at_target"): goal = _target_pos(); _thing(goal, 3.2, ob.text, _interact); return
	_prop(ob.get("prop", ""), ob.at); goal = _p(ob.at); _thing(goal, 1.9, ob.text, _interact)

func _set_scan() -> void:
	if ob.has("at_target"): points = [[_target_pos(), false]]
	else:
		for a in [ob.at] + ob.get("extra", []): _prop(ob.get("prop", ""), a); points.append([_p(a), false])
	var k := _key()
	for i in _seen.get(k, []): if i < points.size(): points[i][1] = true
	goal = points[0][0]

func _key() -> String: return "%s:%d" % [Campaign.mission().id, Campaign.oi]

func _set_tune() -> void: _mini()
func _set_trace() -> void: _mini()
func _set_cut() -> void: _mini()
func _set_match() -> void: _mini()

func _mini() -> void:
	if ob.has("spot"): goal = w.spot(ob.spot)
	else: _prop(ob.get("prop", ""), ob.at); goal = _p(ob.at)
	_thing(goal, 1.7 if ob.has("spot") else 2.0, ob.text, _open)

func _set_evade() -> void: _anchor = pl.global_position if _anchor == Vector3.INF else _anchor; goal = Vector3.INF

func _set_talk() -> void:
	if not ob.has("ask"): w.dialog(ob.who, ob.lines, _done); return
	var o := ob; w.dialog(o.who, o.lines, func() -> void: w.ask(o.ask.title, o.ask.options, func(i: int) -> void: var q: Dictionary = o.ask.options[i]; Campaign.flags.append(q.flag); Campaign.save(); w.dialog(o.who, q.lines, func() -> void: w.speak(["f3k"]); _done())))

func _set_npc() -> void:
	var h: NxHuman = w.abril if ob.who == "abril" else w.teo; goal = h.global_position; w.on_talk = _done; w.talk_lines = ob.get("lines", []).duplicate()
	if ob.get("who", "") == "abril" and Campaign.mission().id == "b1" and Campaign.flags.has("dijo47"): w.talk_lines[0] = NxVoz.line("b1x").text # le dijiste cuarenta y siete

func _spawn_npc(m: String, p: Vector3) -> void: npc = NxHuman.new(m); w.add_child(npc); npc.position = p; _props.append(npc)

func _set_npcstreet() -> void: _spawn_npc(ob.model, _p(ob.at)); npc.idle = "idle_neutral_01"; goal = npc.position; _thing(goal, 2.4, "Hablar con " + str(ob.who), func() -> void: w.dialog(ob.who, ob.lines, _done, npc))

func _set_tail() -> void: _spawn_npc(ob.model, _p(ob.at)); npc.rotation.y = 0.0; _z0 = npc.position.z; sense = 0.0; sub = "Entre 5 y 35 metros"

func _set_chase() -> void:
	var p := _p(ob.at)
	if absf(pl.global_position.z - p.z) > 60.0: p.z = pl.global_position.z - 12.0
	_spawn_npc(ob.model, p); npc.rotation.y = 0.0; _z0 = p.z; sub = "Ctrl para sprint"

func _spawn_car(z: float, dir: float, v: float) -> void:
	var b := AnimatableBody3D.new(); b.sync_to_physics = false; var c: NxCity = w.city; var lane := 4.0 if c.hw > 11 else c.hw * .34; b.position = Vector3(lane if dir < 0 else -lane, 0, z); b.rotation.y = 0.0 if dir < 0 else PI; w.traffic.add_child(b); tcar = w.traffic.add_car(b, int(dir), ob.model, v); tcar["mission"] = true; _z0 = z; _dir = dir

func _drop_car() -> void:
	if not tcar.is_empty() and is_instance_valid(tcar.node): w.traffic.cars.erase(tcar); tcar.node.queue_free()
	tcar = {}

func _set_tailcar() -> void: _drop_car(); _spawn_car(w.me().z - 24.0, -1.0, 8.2); sub = "Entre 8 y 70 metros"

func _set_pursue() -> void: _drop_car(); var d := -1.0 if w.me().z > -120.0 else 1.0; _spawn_car(w.me().z + d * 42.0, d, 10.5); sub = "Mantente a menos de 14 metros"

func _set_choice() -> void: w.choice(func(id: String) -> void: Campaign.ending = id; _done())

func _target_pos() -> Vector3:
	if not tcar.is_empty() and is_instance_valid(tcar.node): return (tcar.node as Node3D).global_position + (tcar.node as Node3D).global_basis.x * 1.6
	return _anchor if _anchor != Vector3.INF else pl.global_position

# --- acciones ----------------------------------------------------------------------------
func _interact() -> void:
	if _busy: return
	_busy = true; pl.locked = true; w._busy = true; var v := goal - pl.global_position
	if v.length() > .3: pl.human.rotation.y = atan2(-v.x, -v.z)
	pl.human.act("work_mid", 0.0, float(ob.time) + .3); await get_tree().create_timer(float(ob.time)).timeout
	if not is_inside_tree(): return
	pl.human.stop_act(); pl.locked = false; w._busy = false; _busy = false; _done()

func _open() -> void:
	if _busy: return
	_busy = true; var v := goal - pl.global_position
	if ob.has("spot"): pl.human.rotation.y = 0.0
	elif v.length() > .3: pl.human.rotation.y = atan2(-v.x, -v.z)
	pl.human.act("work_mid", 0.0, 600.0); var m: NxMinigame = w.minigame(str(ob.kind), int(ob.get("level", 1)), ob.text); var ok: bool = await m.closed; pl.human.stop_act(); w.end_minigame(); _busy = false
	if ok: _done()

func _done() -> void:
	_anchor = pl.global_position if pl else Vector3.INF; active = false; var fx: bool = ob.has("power")
	if ob.kind == "tailcar": _drop_car()
	if ob.kind in ["evade"] and not tcar.is_empty(): _drop_car()
	var r := Campaign.advance()
	if fx and w.city: w.apply_dark(true)
	finished_objective.emit(r); w.on_progress(r); start.call_deferred()

func _caught() -> void:
	if _busy and get_tree().paused: return
	w.caught(); Campaign.rewind(); _anchor = Vector3.INF

func _fail(msg: String) -> void: w.banner("Lo perdiste", msg); sense = 0.0; _drop_car(); start.call_deferred()

# --- ciclo ---------------------------------------------------------------------------------
func _process(d: float) -> void:
	sense = 0.0 if npc == null or not is_instance_valid(npc) or ob.is_empty() or ob.kind != "tail" else sense
	for g in guards: if is_instance_valid(g): sense = maxf(sense, g.sense)
	if not active or pl == null or w.halted(): return
	var me: Vector3 = w.me()
	match str(ob.kind):
		"goto": if _flat(me, goal) < float(ob.r): _done()
		"drive":
			sub = "" if w.driving else "Sube a un carro con F"
			if w.driving and _flat(me, goal) < float(ob.r): _done()
		"evade":
			var al := guards.any(func(g: NxGuard) -> bool: return is_instance_valid(g) and g.state == NxGuard.CHASE); var q := _flat(me, _anchor); sub = "%d de %d metros" % [mini(int(q), int(ob.dist)), int(ob.dist)]
			if q > float(ob.dist) and not al: _done()
		"scan": _scan(d, me)
		"tail": _tail(d, me)
		"chase": _chase(d, me)
		"tailcar": _tailcar(d, me)
		"pursue": _pursue(d, me)

static func _flat(a: Vector3, b: Vector3) -> float: return Vector2(a.x - b.x, a.z - b.z).length()

func _scan(d: float, me: Vector3) -> void:
	var left := points.filter(func(p: Array) -> bool: return not p[1])
	if left.is_empty(): _done(); return
	left.sort_custom(func(a: Array, b: Array) -> bool: return _flat(me, a[0]) < _flat(me, b[0])); var t: Array = left[0]; var far := float(ob.get("far", 0)); var cam := pl.cam
	if far > 0.0: # apuntar a distancia con la cámara
		var best := .0
		for q in left: var c := (-cam.global_basis.z).dot(((q[0] as Vector3) + Vector3(0, .8, 0) - cam.global_position).normalized()); if c > best: best = c; t = q
		goal = t[0]; sub = "%d de %d" % [points.size() - left.size(), points.size()]
		if best > .994 and _flat(me, t[0]) < far + 40.0: w.mhint = "Mantén E para marcar"; hold = hold + d if Input.is_action_pressed("nx_use") else maxf(0.0, hold - d)
		else: hold = maxf(0.0, hold - d * 2.0)
	else:
		goal = t[0]; sub = "%d de %d" % [points.size() - left.size(), points.size()] if points.size() > 1 else ""
		if _flat(me, t[0]) < (4.0 if ob.has("at_target") else 3.0) and not w.driving: w.mhint = "Mantén E para leer"; hold = hold + d if Input.is_action_pressed("nx_use") else maxf(0.0, hold - d)
		else: hold = maxf(0.0, hold - d * 2.0)
	w.progress = clampf(hold / float(ob.time), 0, 1)
	if hold >= float(ob.time): t[1] = true; _seen[_key()] = _seen.get(_key(), []) + [points.find(t)]; hold = 0.0; w.progress = 0.0; w.ping()

func _walk_npc(d: float, v: float) -> void:
	npc.speed = v; npc.position.z -= v * d; var cz := fposmod(npc.position.z + 7.0, NxCity.PITCH); npc.position.y = move_toward(npc.position.y, .16 if cz > 7.0 and cz < NxCity.PITCH - 5.0 else 0.0, d * .9)

func _tail(d: float, me: Vector3) -> void:
	_walk_npc(d, 1.45); var q := _flat(me, npc.position); goal = npc.position; var run: bool = pl.human.speed > 3.4; sense = clampf(sense + (d * .55 if q < 5.0 or (run and q < 13.0) else -d * .25), 0, 1); _lost = _lost + d if q > 36.0 else 0.0; sub = "%d metros" % int(q)
	if sense >= 1.0: _fail("Te vio la cara. Dale distancia y camina."); return
	if _lost > 5.0: _fail("Dobló una esquina y ya no está."); return
	if _z0 - npc.position.z >= float(ob.meters): npc.speed = 0.0; _done()

func _chase(d: float, me: Vector3) -> void:
	var q := _flat(me, npc.position); var run := _z0 - npc.position.z; _walk_npc(d, lerpf(4.9, 4.2, clampf(run / float(ob.dist), 0, 1))); goal = npc.position; sub = "%d metros" % int(q)
	if q < 1.7: npc.speed = 0.0; _done()
	elif q > 45.0 or run > float(ob.dist) + 40.0: _fail("Se metió en la estación. Vuelve a cortarle el paso.")

func _tailcar(d: float, me: Vector3) -> void:
	if not is_instance_valid(tcar.node): start(); return
	var p: Vector3 = tcar.node.global_position; var q := _flat(me, p); goal = p; sub = "%d metros" % int(q); _lost = _lost + d if q > 78.0 else 0.0; _close = _close + d if q < 7.0 else maxf(0.0, _close - d)
	if _lost > 5.0: _fail("La camioneta tomó otra calle."); return
	if _close > 4.0: _fail("El conductor te vio en el espejo."); return
	if (_z0 - p.z) >= float(ob.meters) or p.z < NxTraffic.Z0 + 6.0: _done()

func _pursue(d: float, me: Vector3) -> void:
	if not is_instance_valid(tcar.node): start(); return
	var p: Vector3 = tcar.node.global_position; var q := _flat(me, p); goal = p; hold = hold + d if q < 14.0 else maxf(0.0, hold - d * .5); w.progress = clampf(hold / float(ob.hold), 0, 1); sub = "%d metros" % int(q)
	if hold >= float(ob.hold): tcar.max = 0.0; w.progress = 0.0; _done(); return
	if (p.z - _z0) * _dir > 240.0 or q > 130.0: _fail("La camioneta salió de la avenida.")
