class_name NxContratos
extends Node3D
## Encargos del mundo: cada uno sigue Encargo, Terreno, Prueba, Giro e Informe, con un gadget real y una decisión que queda escrita. Datos en data/contratos.json.
## El avance vive en Campaign.flags: «cpaso:<id>:<n>» y «contrato:<id>:<decisión>».

static var _all: Dictionary = {}
static var act := "" ## encargo que se está siguiendo
var w: Variant
var goal := Vector3.INF
var text := ""
var sub := ""
var npcs: Dictionary = {} ## id -> NxHuman
var _list: Array = []
var _y: Dictionary = {} ## alturas ya medidas
var _busy := false
var _told: Array = []
var _set := false

func _init(x: Node) -> void: w = x; name = "Contratos"

static func all(city: String) -> Array:
	if _all.is_empty(): _all = JSON.parse_string(FileAccess.get_file_as_string("res://data/contratos.json"))
	return _all.get(city, [])

static func done(id: String) -> String:
	for f in Campaign.flags: if str(f).begins_with("contrato:%s:" % id): return str(f).get_slice(":", 2)
	return ""

static func option(c: Dictionary) -> Dictionary:
	for o in c.steps[-1].options: if o.id == done(c.id): return o
	return {}

static func closed_count(city := "facatativa") -> int: return all(city).filter(func(c: Dictionary) -> bool: return done(c.id) != "").size()

static func is_open(c: Dictionary) -> bool: return closed_count() >= int(c.need) if not (c.need is String) else Campaign.mission_done(c.need)

static func step(id: String) -> int:
	for f in Campaign.flags: if str(f).begins_with("cpaso:%s:" % id): return int(str(f).get_slice(":", 2))
	return 0

static func _to(id: String, n: int) -> void: Campaign.flags = Campaign.flags.filter(func(f: Variant) -> bool: return not str(f).begins_with("cpaso:%s:" % id)); Campaign.flags.append("cpaso:%s:%d" % [id, n]); Campaign.save()

## Confianza del pueblo: suma de lo decidido en cada encargo cerrado.
static func trust(city := "facatativa") -> int:
	var t := 0
	for c in all(city): t += int(option(c).get("trust", 0))
	return t

func _ready() -> void:
	_list = all(w.city_of(w.id)); _told = _list.filter(func(c: Dictionary) -> bool: return is_open(c)).map(func(c: Dictionary) -> String: return c.id)
	if w.city: _yard(); _table(); _school()

func here(c: Dictionary) -> bool: return (str(c.get("scene", "city")) == "base") == (w.city == null)

func _follow() -> Dictionary:
	for c in _list: if c.id == act and done(c.id) == "" and is_open(c): return c
	return {}

## Altura del suelo en un punto; INF mientras la zona no esté cargada.
func _at(a: Array) -> Vector3:
	var k := "%s_%s" % [a[0], a[1]]
	if w.city == null: return Vector3(a[0], 0, a[1])
	if _y.has(k): return Vector3(a[0], _y[k], a[1])
	var q := PhysicsRayQueryParameters3D.create(Vector3(a[0], 2.4, a[1]), Vector3(a[0], -1.5, a[1])); var h: Dictionary = get_world_3d().direct_space_state.intersect_ray(q)
	if not h.is_empty(): _y[k] = (h.position as Vector3).y; return Vector3(a[0], _y[k], a[1])
	return Vector3(a[0], .16, a[1])

func _physics_process(_d: float) -> void:
	for c in _list:
		if not here(c): continue
		for n in c.npcs:
			var P := Vector3(n.at[0], 0, n.at[1]); var ds := NxMission._flat(w.me(), P); var on := is_open(c) and (done(c.id) == "" or w.city != null) and step(c.id) >= int(n.get("from", 0)) and ds < 95.0
			if on and not npcs.has(n.id) and (w.city == null or ds < 70.0):
				var p := _at(n.at)
				if w.city and not _y.has("%s_%s" % [n.at[0], n.at[1]]): continue
				var h := NxHuman.new(n.model); h.idle = "idle_waiting_01"; add_child(h); h.position = p; h.rotation.y = atan2(-(float(n.face[0]) - p.x), -(float(n.face[1]) - p.z)); w._body(h); npcs[n.id] = h
			elif not on and npcs.has(n.id): (npcs[n.id] as Node).queue_free(); npcs.erase(n.id)

func _pos(c: Dictionary, s: Dictionary) -> Vector3:
	if s.has("at"): return _at(s.at)
	for n in c.npcs: if n.id == s.who: return (npcs[n.id] as NxHuman).global_position if npcs.has(n.id) else _at(n.at)
	return Vector3.INF

func _who(c: Dictionary, id: String) -> Dictionary:
	for n in c.npcs: if n.id == id: return n
	return {}

func _process(_d: float) -> void:
	goal = Vector3.INF; text = ""; sub = ""; var f := _follow()
	if not f.is_empty():
		var s: Dictionary = f.steps[step(f.id)]; text = s.text; sub = "%s    J: volver a la misión" % f.name
		if here(f): goal = _pos(f, s)
		elif w.city: goal = w.door_pos()
		else: sub = "Sal a la calle"
	for c in _list:
		if is_open(c) and c.id not in _told and not w.halted() and w.ban.modulate.a < .05 and not w._busy: _told.append(c.id); w.banner("Encargo nuevo: " + c.name, c.intro + " Está en el mapa y en el cuaderno.", 6.0); w.ping()
	if w.halted() or w._busy or w.driving or _busy: return
	if Input.is_action_just_pressed("nx_alt"): _toggle(); return
	if w.mhint != "": return
	for c in _list:
		if not here(c) or not is_open(c): continue
		if done(c.id) != "": _after(c); continue
		var s: Dictionary = c.steps[step(c.id)]; var p := _pos(c, s)
		if not p.is_finite() or NxMission._flat(w.me(), p) > (2.6 if s.has("who") else 2.0) or (s.has("who") and not npcs.has(s.who)): continue
		var tx: String = ("Hablar con " + str(_who(c, s.who).name) if s.has("who") else str(s.prompt)); w.near = {"dist": .4, "t": {"text": tx, "cb": run.bind(c)}}; w.hint.text = "E: " + tx; return

## Al volver donde un cliente, recuerda lo que decidiste.
func _after(c: Dictionary) -> void:
	var n: Dictionary = c.npcs[0]
	if npcs.has(n.id) and NxMission._flat(w.me(), (npcs[n.id] as NxHuman).global_position) < 2.4: var v := NxVoz.line(option(c).lines[-1]); w.near = {"dist": .6, "t": {"text": "Saludar a " + str(n.name), "cb": func() -> void: w.dialog(n.name, [v.text], func() -> void: pass, npcs[n.id])}}; w.hint.text = "E: saludar a " + str(n.name)

func _toggle() -> void:
	if act != "": act = ""; w.banner("Sigues la misión", w.mis.text, 2.5); return
	for c in _list: if is_open(c) and done(c.id) == "": act = c.id; w.banner("Sigues el encargo: " + c.name, c.steps[step(c.id)].text, 2.5); return
	w.banner("No hay encargos abiertos", "Avanza en la misión y el pueblo te buscará.", 2.5)

func run(c: Dictionary) -> void:
	act = c.id; var n := step(c.id); var s: Dictionary = c.steps[n]; var nx := func() -> void: _to(c.id, n + 1); w.ping()
	match str(s.k):
		"talk": w.dialog(_who(c, s.who).name, _texts(s.lines), nx, npcs[s.who])
		"use":
			_busy = true; w._busy = true; w.pl.locked = true; w.pl.human.act("work_mid", 0.0, float(s.secs)); await get_tree().create_timer(float(s.secs)).timeout; w.pl.human.stop_act(); w.pl.locked = false; w._busy = false; _busy = false; w.banner(s.found, "", 5.0); nx.call()
		"gadget":
			var g: NxGadget = w.gadget(s.gadget, int(s.arg), c.name); g.closed.connect(func(ok: bool) -> void:
				w.end_minigame()
				if ok: nx.call(); w.speak(s.get("say", [])))
		"ask":
			w.ask(s.title, s.options, func(i: int) -> void: var o: Dictionary = s.options[i]; w.dialog(_who(c, s.who).name, _texts(o.lines), _close.bind(c, o), npcs[s.who]))

func _texts(ids: Array) -> Array: return ids.map(func(i: String) -> String: return NxVoz.line(i).text)

func _close(c: Dictionary, o: Dictionary) -> void:
	Campaign.flags.append("contrato:%s:%s" % [c.id, o.id]); Campaign.save(); act = ""; NxJobs.earn(w.jobs, int(o.pay)); w.ping(); w.banner("Encargo cerrado: " + c.name, "%s Te pagan %s." % [o.note, NxJobs.pesos(int(o.pay))], 6.5)

## Marcas para el mapa: clientes por atender y encargo en curso.
func marks() -> Array:
	var m: Array = []
	for c in _list:
		if not is_open(c) or done(c.id) != "": continue
		var p: Vector3 = _pos(c, c.steps[step(c.id)]) if here(c) else w.door_pos(); if p.is_finite(): m.append([p, c.name, Color("c79bff")])
	return m

# --- escenario ---------------------------------------------------------------------------------
func _yard() -> void: # patio de la cooperativa: tres camiones con unidad de frío y termo conectado
	for i in 3:
		var b := StaticBody3D.new(); add_child(b); b.position = Vector3(-44.6, .02, -103.5 + i * 7.5); b.rotation.y = PI * .5; var v := NxCar.new("camion_reparto", Color("e9ece8")); b.add_child(v); var S := v.sp(); var W := float(S.get("w", 1.94)); var L := float(S.len); var H := float(S.get("h", 2.6)); var mid := float(S.get("mid", 0.0)); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(W * .96, H, L); cs.shape = x; cs.position = Vector3(0, H * .5 + .1, mid); b.add_child(cs)
		for s in [-1, 1]:
			for q in [["COOPERATIVA LECHERA", .0040, 2.02, Color("1d4f8c")], ["Cadena de frío  0%d" % (i + 1), .0026, 1.66, Color("4a5a63")]]: var la := Label3D.new(); la.text = q[0]; la.font = load("res://fonts/Sora.woff2"); la.font_size = 72; la.pixel_size = q[1]; la.modulate = q[3]; la.outline_size = 0; la.shaded = true; la.double_sided = false; la.rotation.y = s * PI * .5; la.position = Vector3(s * (W * .5 + .014), q[2], mid + .9); v.add_child(la)
		var g := NxGeo.new(); NxGadget.shell(g, .46, .2, .04, 0, .34, .03, Color("cfd4d3")); NxGadget.shell(g, .2, .06, .015, .12, .22, .01, Color("1b1f22"), Vector3(0, 0, .09)); NxGadget.hose(g, [Vector3(.15, .3, .02), Vector3(.24, .5, .06), Vector3(.2, .8, .02), Vector3(.12, .98, 0)], .014, Color("16191b")); g.commit(v, NxStreet._pl(Color.WHITE, .45), "Termo").position = Vector3(W * .22, .92, mid + L * .5 + .05)

func _table() -> void: # mesa de la emisora en el parque
	var o := Vector3(121.4, .17, -84.4)
	for q in [["office/tool_cart", Vector3.ZERO, 0.0], ["office/vintage_radio_transceiver", Vector3(-.18, .955, -.05), PI], ["office/plastic_monobloc_chair_01", Vector3(1.0, 0, -.2), .6], ["office/metal_stool_02", Vector3(-.95, 0, -.35), 0.0]]:
		var n := NxKit.node(q[0], "", q[0] == "office/tool_cart"); n.position = o + q[1]; n.rotation.y = q[2]; add_child(n)
	NxStreet.warm(); var L: Dictionary = NxKit._src["st"]; var m := MeshInstance3D.new(); m.mesh = L["sombrilla1"][0]; m.position = o + Vector3(-.1, 0, -.62); add_child(m)

func _school() -> void: # tablero de la entrada y lector de tarjeta en las dos puertas
	for q in [[Vector3(-162.12, .16, -162.4), PI * .5, true], [Vector3(-179.0, .16, -262.4), PI, false]]:
		var n := Node3D.new(); n.position = q[0]; n.rotation.y = q[1]; add_child(n); var g := NxGeo.new(); g.tube(Vector3.ZERO, Vector3(0, 1.1, 0), .028, .028, 14, Color("5a656a")); NxGadget.shell(g, .13, .09, .02, 1.08, 1.27, .015, Color("1b2024")); g.commit(n, NxStreet._pl(Color.WHITE, .4, .2), "Lector"); var l := OmniLight3D.new(); l.light_color = Color("ff4a3a"); l.light_energy = .35; l.omni_range = .8; l.position = Vector3(0, 1.22, .12); n.add_child(l)
		if q[2]:
			var b := NxGeo.new(); for s in [-1, 1]: b.tube(Vector3(-1.7 + s * .74, 0, 0), Vector3(-1.7 + s * .74, 1.95, 0), .03, .03, 14, Color("39464c"))
			var pn := NxGeo.new(); NxGadget.shell(pn, 1.62, .78, .05, -.025, .025, .012, Color("1f4d3a")); var pm := pn.commit(n, NxStreet._pl(Color.WHITE, .5), "Tablero"); pm.rotation.x = PI * .5; pm.position = Vector3(-1.7, 1.5, 0); b.commit(n, NxStreet._pl(Color.WHITE, .4, .5), "Postes")
			for t in [["COLEGIO LOS CEREZOS", .00115, 1.6], ["Entrada con tarjeta", .00085, 1.36]]: var la := Label3D.new(); la.text = t[0]; la.font = load("res://fonts/Sora.woff2"); la.font_size = 96; la.pixel_size = t[1]; la.modulate = Color("f1efe6"); la.outline_size = 0; la.shaded = true; la.position = Vector3(-1.7, t[2], .032); n.add_child(la)
