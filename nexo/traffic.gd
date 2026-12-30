class_name NxTraffic
extends Node3D
## Tráfico con seguimiento de distancia y semáforos, y peatones con esqueleto en las aceras.

const Z0 := -330.0
const Z1 := 95.0
const GREEN := 15.0
const RED := 8.0
var city: NxCity
var player: Node3D
var cars: Array = [] ## {node, dir, v, max, wheels}
var peds: Array = [] ## {op, dir, v, x}
var t := 0.0
var green := true
var rng := RandomNumberGenerator.new()
var night := 1.0
var stops: Array = [] ## eje de cada cruce
var z0 := Z0
var z1 := Z1
var faca: NxFaca
var net: Dictionary = {} ## red vial real (solo Facatativá)
var free_: Array = [] ## tramos donde puede aparecer un carro
var fleet: Array = NxCar.MODELS.slice(0, 5)
## Mezcla del tráfico de Facatativá: [modelo, peso, ancho mínimo de calzada, nivel mínimo de vía]
const MIX := [["car_hatchback", 3.0, 0, 1], ["car_sedan", 2.2, 0, 1], ["car_suv", 1.6, 0, 1], ["car_pickup", 1.2, 0, 1], ["car_minivan", .6, 0, 1], ["compacto", 2.6, 0, 1], ["taxi_base", 2.4, 0, 1], ["moto_trabajo", 4.0, 0, 1], ["moto_barrio", 3.0, 0, 1], ["moto_trail", 1.6, 0, 1], ["bicicleta", 2.4, 0, 1], ["buseta", 2.6, 5.5, 2], ["camion_reparto", 1.4, 4.6, 1], ["intermunicipal", 1.6, 6.5, 2]]
const RIDERS := ["male_adult_08", "male_adult_12", "male_adult_14", "female_adult_05", "female_adult_09"] ## cabello que cabe en el casco
var dogs: Array = [] ## {n, w, i, d, t, home}
var sellers: Array = [] ## vendedores: {op, key}
var _vt := 0.0

func _init(c: NxCity, p: Node3D) -> void: city = c; player = p; name = "Traffic"

func _ready() -> void:
	if city.crosses.is_empty(): for k in range(-6, 3): stops.append(k * NxCity.PITCH - 7.0)
	else: stops = city.crosses; z0 = -590.0; z1 = 320.0
	rng.seed = 11 + int(city.spec.seed); var n: int = [6, 10, 14][Story.quality]; var wide := city.hw > 11.0
	if city.id == "cartagena": n = 3
	for i in n:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false; var dir := -1 if i % 2 == 0 else 1; var lane := (4.0 + (i / 2 % 2) * 3.4) if wide else city.hw * .34; b.position = Vector3(lane if dir < 0 else -lane, 0, lerpf(z0, z1, (i + rng.randf() * .5) / n)); b.rotation.y = 0.0 if dir < 0 else PI; add_child(b); add_car(b, dir, "city_bus" if i % 5 == 4 and city.hw > 7.0 and NxKit.has("vehicles/city_bus") else NxCar.MODELS[rng.randi() % 5], rng.randf_range(8.5, 13.0) * (.6 if city.id == "cartagena" else 1.0))
	var m: int = [6, 11, 18][Story.quality]; var cast := ["male_adult_01", "female_adult_01", "male_adult_08", "female_adult_05", "male_adult_12", "female_adult_08", "male_adult_14", "female_adult_09", "male_adult_04", "female_adult_13"]
	for i in m:
		var side := -1 if rng.randf() < .5 else 1; var o := NxHuman.new(cast[i % cast.size()]); o.umbrella = city.spec.rain and rng.randf() < .6; add_child(o); var dir := -1 if rng.randf() < .5 else 1
		var x := side * (city.hw + rng.randf_range(2.6, 3.4)); o.position = Vector3(x, .16, rng.randf_range(-150, 80)); o.rotation.y = 0.0 if dir < 0 else PI; o.scale = Vector3.ONE * rng.randf_range(.96, 1.03); var v := rng.randf_range(1.1, 1.5); o.speed = v; peds.append({"op": o, "dir": dir, "v": v, "x": x})

	if city is NxFaca: _town(city as NxFaca, m, cast)

## Carros por la red vial real, en su carril y sentido, y peatones por los andenes de los sectores cargados.
func _town(f: NxFaca, m: int, cast: Array) -> void:
	faca = f; net = NxFaca.town(); var k: int = [7, 12, 18][Story.quality]
	for i in net.edges.size(): var e: Array = net.edges[i]; if int(e[4]) >= 1 and float(e[7]) > 14.0 and not (absf(e[6][0].x) < 14.0 and absf(e[6][e[6].size() - 1].x) < 14.0 and e[6][0].y > -640.0 and e[6][0].y < 330.0): free_.append(i)
	for i in k:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false; add_child(b); var c := add_car(b, 1, _model(i), rng.randf_range(6.5, 10.5)); _dress(c); c["pts"] = PackedVector2Array(); _respawn(c, 25.0)
	for i in m + 8:
		var o := NxHuman.new(cast[(i * 3 + 1) % cast.size()]); add_child(o); o.scale = Vector3.ONE * rng.randf_range(.96, 1.03); var pd := {"op": o, "dir": 1, "v": rng.randf_range(1.0, 1.4), "x": 0.0, "w": PackedVector2Array(), "i": 1, "d": 1}; peds.append(pd); _seat(pd, i < f.strolls.size() * 2)
	for i in [2, 4, 7][Story.quality]: var g := NxDog.new(rng.randi() % 6, rng.randf_range(.72, 1.0)); add_child(g); dogs.append({"op": g, "w": PackedVector2Array(), "i": 1, "d": 1, "t": rng.randf_range(2, 9), "v": rng.randf_range(.8, 1.2), "home": i == 0, "f": 0.0}); _seat(dogs[-1], i == 0)
	for i in [1, 2, 4][Story.quality]: var o := NxHuman.new(["female_adult_13", "male_adult_12", "female_adult_08", "male_adult_01"][i]); o.idle = "idle_waiting_01"; add_child(o); o.visible = false; sellers.append({"op": o, "s": []})

## Reparte la flota por pesos; los primeros aseguran moto, buseta, bicicleta y bus en pantalla.
func _model(i: int) -> String:
	var sure := ["moto_trabajo", "car_hatchback", "buseta", "moto_barrio", "taxi_base", "bicicleta", "compacto", "intermunicipal", "moto_trail", "camion_reparto"]; if i < sure.size(): return sure[i]
	var s := 0.0; for m in MIX: s += float(m[1])
	var k := rng.randf() * s
	for m in MIX: k -= float(m[1]); if k <= 0.0: return m[0]
	return "car_sedan"

## Color de fábrica o de servicio de cada tipo de vehículo.
static func tone(m: String, r: RandomNumberGenerator) -> Color:
	match m:
		"taxi_base": return Color("f0b90f")
		"buseta": return [Color("e9ebe8"), Color("d9e4e0"), Color("2f6f53"), Color("c33a2b")][r.randi() % 4]
		"intermunicipal": return [Color("f1f2f0"), Color("c8342a"), Color("e7ddc4"), Color("2d5c9e")][r.randi() % 4]
		"camion_reparto": return [Color("eceeed"), Color("dfe3e6"), Color("3c5f8f")][r.randi() % 3]
		"moto_trabajo", "moto_barrio", "moto_trail", "bicicleta": return [Color("17191b"), Color("a81d18"), Color("1c3f86"), Color("d5d8da"), Color("e06a14"), Color("2c2f33")][r.randi() % 6]
	return NxCity.paint(r)

## Conductores, cajas de domicilio y letreros de ruta.
func _dress(c: Dictionary) -> void:
	var v: NxCar = c.vis; var m := v.model; c["sp"] = v.sp(); c["need"] = [0.0, 1]; for q in MIX: if q[0] == m: c.need = [float(q[2]), int(q[3])]
	if v.two():
		var bike := m == "bicicleta"; v.seat_rider(RIDERS[rng.randi() % RIDERS.size()], Color(0, 0, 0, 0) if bike and rng.randf() < .5 else [Color("15171a"), Color("dfe2e4"), Color("a3211b"), Color("1d3f7a"), Color("e8641b")][rng.randi() % 5])
		if rng.randf() < .4 or m == "moto_trabajo": v.box(true, [Color("e8641b"), Color("16181b"), Color("1f7a45"), Color("c5281f")][rng.randi() % 4])
		c.max = rng.randf_range(3.6, 5.2) if bike else float(c.max) * 1.18; c["side"] = 1.0 if bike else rng.randf_range(-.4, .8)
	elif m in ["buseta", "intermunicipal"]:
		var l := Label3D.new(); l.text = ["CENTRO · MANABLANCA", "PLAZA · CARTAGENITA", "TERMINAL · LLANO"][rng.randi() % 3] if m == "buseta" else ["BOGOTÁ · CALLE 80", "FACATATIVÁ · BOGOTÁ", "VILLETA · FACATATIVÁ"][rng.randi() % 3]; l.font = load("res://fonts/Sora.woff2"); l.font_size = 48; l.pixel_size = .0034 if m == "buseta" else .0042; l.modulate = Color("ffb33c"); l.outline_size = 0; l.shaded = false; l.rotation.y = PI; var fz := float(c.sp.mid) - float(c.sp.len) * .5; l.position = Vector3(0, float(c.sp.h) * .86, fz - .02); l.alpha_cut = Label3D.ALPHA_CUT_DISCARD; v.add_child(l); c["halt"] = rng.randf_range(12, 40)

func _fits(c: Dictionary, q: Array) -> bool: return int(q[4]) >= int(c.need[1]) and float(q[3]) >= float(c.need[0])

func _eye() -> Vector2: var p := player.global_position if is_instance_valid(player) and player.is_inside_tree() else faca.focus; return Vector2(p.x, p.z)

var _local: Array = [] ## tramos a menos de 200 m del jugador
var _local_at := Vector2(INF, INF)

func _streets(e: Vector2) -> Array:
	if _local_at.distance_to(e) > 30.0:
		_local_at = e; _local = free_.filter(func(i: int) -> bool: var v: PackedVector2Array = net.edges[i][6]; return (net.edges[i][8] as Rect2).grow(200.0).has_point(e) and v[v.size() / 2].distance_to(e) < 215.0)
	return _local

## Pone un carro en una calle real cercana, lejos de la vista directa.
func _respawn(c: Dictionary, lo: float) -> void:
	var e := _eye(); var near := _streets(e)
	for k in (90 if not near.is_empty() else 0):
		var i: int = near[rng.randi() % near.size()]; var q: Array = net.edges[i]; if not _fits(c, q): continue
		var m: Vector2 = q[6][q[6].size() / 2]; var ds := m.distance_to(e); if ds < lo or ds > 190.0: continue
		if cars.any(func(o: Dictionary) -> bool: return o != c and is_instance_valid(o.node) and Vector2(o.node.position.x, o.node.position.z).distance_to(m) < 22.0): continue
		c.pts = PackedVector2Array(); c["edge"] = i; c["way"] = 1 if int(q[2]) == 1 or rng.randf() < .5 else -1; c["s"] = 0.0; _extend(c); _extend(c); c.s = maxf(3.0, float(c.sp.wr) + 1.5); c.v = 3.0; c.node.visible = true; _on_path(c); return
	c.pts = PackedVector2Array(); c.node.position = Vector3(0, -40, 0); c.node.visible = false

## Añade al recorrido el tramo actual, corrido a su carril, y elige el siguiente.
func _extend(c: Dictionary) -> void:
	var e: Array = net.edges[c.edge]; var v: PackedVector2Array = (e[6] as PackedVector2Array).duplicate(); if int(c.way) < 0: v.reverse()
	var off := 0.0 if int(e[2]) == 1 else clampf(float(e[3]) * .24, .9, 2.0); off += float(c.get("side", 0.0)) * clampf(float(e[3]) * .12, .25, .8); var out := PackedVector2Array()
	for i in v.size():
		var t := (v[mini(i + 1, v.size() - 1)] - v[maxi(i - 1, 0)]).normalized(); var p := v[i] + Vector2(-t.y, t.x) * off
		if i == 0 and v.size() > 1: p += t * minf(3.0, float(e[7]) * .2)
		if i == v.size() - 1: p -= t * minf(3.0, float(e[7]) * .2)
		out.append(p)
	c.pts += out; var nd := int(e[1]) if int(c.way) > 0 else int(e[0]); var d0 := (v[v.size() - 1] - v[v.size() - 2]).normalized(); var best := -1; var bw := 1; var sum := 0.0
	for o in NxFaca._adj.get(nd, []): # de frente es más probable; nunca en U si hay otra salida
		if int(o[0]) == int(c.edge): continue
		var q: Array = net.edges[o[0]]; if int(q[4]) < 1 or not _fits(c, q): continue
		var w: PackedVector2Array = q[6]; var d1 := (w[1] - w[0]).normalized() if o[1] > 0 else (w[w.size() - 2] - w[w.size() - 1]).normalized(); var k := pow(clampf(d0.dot(d1) + 1.05, .02, 2.05), 1.6) * (1.0 + float(q[4])); sum += k; if rng.randf() * sum < k: best = o[0]; bw = o[1]
	if best < 0: c["end"] = true
	else: c.edge = best; c.way = bw

static func _len(v: PackedVector2Array) -> float:
	var l := 0.0; for i in v.size() - 1: l += v[i].distance_to(v[i + 1])
	return l

static func _at(v: PackedVector2Array, s: float) -> Vector2:
	for i in v.size() - 1:
		var l := v[i].distance_to(v[i + 1])
		if s <= l or i == v.size() - 2: return v[i].lerp(v[i + 1], clampf(s / maxf(l, .001), 0.0, 1.0))
		s -= l
	return v[0]

static func _soft(v: PackedVector2Array, s: float) -> Vector2: return (_at(v, maxf(0.0, s - 2.6)) + _at(v, maxf(0.0, s - 1.3)) + _at(v, s) + _at(v, s + 1.3) + _at(v, s + 2.6)) / 5.0

func _on_path(c: Dictionary) -> void:
	var wf := float(c.sp.wf); var wr := float(c.sp.wr); var a := _soft(c.pts, float(c.s) - wf); var b := _soft(c.pts, float(c.s) - wr); var p := b.lerp(a, wr / (wr - wf)); var d := (a - b).normalized(); var n: Node3D = c.node; # el eje trasero sigue al delantero n.position = Vector3(p.x, 0, p.y); if d.length() > .1: n.rotation.y = atan2(-d.x, -d.y)

func _drive_path(c: Dictionary, d: float) -> void:
	var n: Node3D = c.node
	if (c.pts as PackedVector2Array).size() < 2 or c.has("end") and float(c.s) > _len(c.pts) - 5.0 - float(c.sp.len) * .3 or Vector2(n.position.x, n.position.z).distance_to(_eye()) > 230.0:
		c["wait"] = float(c.get("wait", 0.0)) + d; if c.wait > .7: c.wait = 0.0; c.erase("end"); _respawn(c, 90.0)
		return
	var left := _len(c.pts) - float(c.s); if left < 34.0 and not c.has("end"): _extend(c)
	while c.pts.size() > 3 and float(c.s) > c.pts[0].distance_to(c.pts[1]) + 7.0 + float(c.sp.wr): c.s = float(c.s) - c.pts[0].distance_to(c.pts[1]); c.pts = c.pts.slice(1)
	var gap := 99.0; var target: float = c.max; var fw := -n.global_basis.z; var rt := n.global_basis.x
	for o in cars:
		if o == c or not is_instance_valid(o.node) or not o.node.visible: continue
		var r: Vector3 = o.node.position - n.position; var ah := r.dot(fw); if ah > 0.0 and ah < 26.0 and absf(r.dot(rt)) < 1.7 + ah * .05 and (-(o.node as Node3D).global_basis.z).dot(fw) > -.4: gap = minf(gap, ah - float(c.sp.len) * .5 - float((o.vis as NxCar).sp().len) * .5 - .7)
	for o in peds: var r: Vector3 = o.op.global_position - n.position; var ah := r.dot(fw); if ah > 0.0 and ah < 9.0 + float(c.sp.len) * .5 and absf(r.dot(rt)) < 1.1: gap = minf(gap, ah - 1.2 - float(c.sp.len) * .5)
	for o in dogs: var r: Vector3 = o.op.global_position - n.position; var ah := r.dot(fw); if ah > 0.0 and ah < 8.0 + float(c.sp.len) * .5 and absf(r.dot(rt)) < 1.0: gap = minf(gap, ah - 1.2 - float(c.sp.len) * .5)
	if is_instance_valid(player): var r := player.global_position - n.position; var ah := r.dot(fw); if ah > 0.0 and ah < 14.0 and absf(r.dot(rt)) < 1.6: gap = minf(gap, ah - 1.2 - float(c.sp.len) * .5)
	if c.has("halt"): # parada de la buseta: orilla, espera y arranca
		c.halt = float(c.halt) - d; if c.halt < 0.0: gap = minf(gap, .3); c.jam = 0.0; if c.halt < -5.0: c.halt = rng.randf_range(25, 60)
	c["jam"] = float(c.get("jam", 0.0)) + d if float(c.v) < .3 else 0.0; if c.jam > 9.0: gap = maxf(gap, 6.0) # deshace un bloqueo en el cruce
	if c.jam > 11.0: c.jam = 0.0
	var a0 := n.rotation.y; var tq := _soft(c.pts, float(c.s) + 9.0) - _soft(c.pts, float(c.s) + 6.0); var turn := absf(angle_difference(a0, atan2(-tq.x, -tq.y))) if tq.length() > .1 else 0.0; target = minf(target, lerpf(target, 3.0, clampf(turn / .9, 0.0, 1.0))); target = minf(target, sqrt(maxf(0.0, 2.0 * 3.4 * (gap - .4))))
	c.v = move_toward(c.v, target, d * (2.0 if target > c.v else 6.5)); c.s = float(c.s) + float(c.v) * d; _on_path(c); (c.vis as NxCar).roll(c.v, clampf(angle_difference(a0, n.rotation.y) / maxf(d, .001) * .25, -.5, .5), d); (c.vis as NxCar).set_lights(night > .25, target < c.v - .3); (c.au as AudioStreamPlayer3D).pitch_scale = .7 + float(c.v) * .06

## Sienta a un peatón en un andén real cercano.
func _seat(p: Dictionary, plaza := false) -> void: # peatones y perros
	var e := _eye(); var l: Array = faca.strolls if plaza else faca.walks(); p["home"] = plaza; if l.is_empty(): return
	for k in 14:
		var w: PackedVector2Array = l[rng.randi() % l.size()]; var q := rng.randi() % (w.size() - 1); var m := w[q].lerp(w[q + 1], rng.randf()); if not plaza and m.distance_to(e) > 95.0 and k < 13: continue
		p.w = w; p.i = q + 1; p.d = 1; p.op.position = Vector3(m.x, .18, m.y); return

func _walk_path(p: Dictionary, d: float) -> void:
	var o: NxHuman = p.op; var w: PackedVector2Array = p.w; if w.size() < 2 or (not p.home and Vector2(o.position.x, o.position.z).distance_to(_eye()) > 125.0): _seat(p); return
	var g := w[p.i]; var pos := Vector2(o.position.x, o.position.z); var r := g - pos; var v: float = p.v
	if r.length() < .4: p.i = int(p.i) + int(p.d); if int(p.i) >= w.size() or int(p.i) < 0: p.d = -int(p.d); p.i = clampi(int(p.i) + 2 * int(p.d), 0, w.size() - 1)
	var f := r.normalized(); if is_instance_valid(player): var q := player.global_position - o.global_position; if q.length() < 1.2 and Vector2(q.x, q.z).dot(f) > 0.0: v = 0.0
	o.rotation.y = lerp_angle(o.rotation.y, atan2(-f.x, -f.y), minf(1.0, d * 5.0)); o.speed = move_toward(o.speed, v, d * 3.0); o.position += Vector3(f.x, 0, f.y) * o.speed * d

func add_car(b: Node3D, dir: int, model: String, vmax: float) -> Dictionary:
	var v := NxCar.new(model, tone(model, rng)); b.add_child(v); if v.lamps.size() > 1: v.lamps[1].queue_free(); v.lamps.resize(1); v.lamps[0].position.x = 0.0; v.lamps[0].spot_angle = 32
	var S := v.sp(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(float(S.get("w", 1.95)) * .93, 1.4 if not S.has("h") else float(S.h) - .35, float(S.len) - .1); cs.shape = bx; cs.position = Vector3(0, bx.size.y * .5 + .2, float(S.get("mid", 0.0))); b.add_child(cs)
	var au := AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; au.stream = s; au.unit_size = 5; au.max_distance = 45; au.volume_db = -6; b.add_child(au); au.play(rng.randf() * 2); var e := {"node": b, "dir": dir, "v": 7.0, "max": vmax, "vis": v, "au": au}; cars.append(e); return e

func signal_green() -> bool: return fmod(t, GREEN + RED) < GREEN

func _physics_process(d: float) -> void:
	t += d; var g := signal_green()
	if g != green or t < d * 1.5: green = g; city.set_signal(g)
	for c in cars:
		if c.has("pts"): _drive_path(c, d); continue
		var n: Node3D = c.node; var z := n.position.z; var target: float = c.max; var gap := 999.0
		for o in cars: if o != c and not o.has("pts") and o.dir == c.dir and absf(o.node.position.x - n.position.x) < 1.6: var q: float = (o.node.position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 4.6)
		if is_instance_valid(player) and absf(player.global_position.x - n.position.x) < 1.7: var q: float = (player.global_position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 3.4)
		if not green: # línea de pare: 11 m antes del eje de cada cruce
			var stop := 999.0
			for k in stops: var q: float = ((k - c.dir * 11.4) - z) * c.dir - 2.2; if q > -.6: stop = minf(stop, q)
			gap = minf(gap, stop)
		target = minf(target, sqrt(maxf(0.0, 2.0 * 3.6 * (gap - .4)))); c.v = move_toward(c.v, target, d * (2.4 if target > c.v else 7.5)); n.position.z += c.v * c.dir * d
		if n.position.z > z1 or n.position.z < z0: n.position.z = z0 if c.dir > 0 else z1
		(c.vis as NxCar).roll(c.v, 0.0, d); (c.vis as NxCar).set_lights(night > .25, target < c.v - .3); (c.au as AudioStreamPlayer3D).pitch_scale = .7 + float(c.v) * .06
	if faca: _street(d)
	for p in peds:
		var o: NxHuman = p.op; var v: float = p.v
		if p.has("w"):
			_walk_path(p, d); _cull(o); continue
		if is_instance_valid(player):
			var dv := player.global_position - o.global_position; if dv.length() < 1.2 and dv.z * p.dir > 0.0: v = 0.0; o.look_yaw = lerpf(o.look_yaw, .5, d * 3)
			else: o.look_yaw = lerpf(o.look_yaw, 0.0, d * 3)
		var y := .16; for k in stops: if absf(o.position.z - k) < 6.0: y = 0.0
		o.position.y = move_toward(o.position.y, y, d * .9); o.speed = move_toward(o.speed, v, d * 3); o.position.z += o.speed * p.dir * d
		if o.position.z > 90 or o.position.z < -170: o.position.z = -168.0 if p.dir > 0 else 88.0
		_cull(o)

## Perros que caminan, olfatean, se echan y a veces acompañan al jugador; vendedores en los puestos cercanos.
func _street(d: float) -> void:
	var e := _eye()
	for g in dogs:
		var n: NxDog = g.op; var p := Vector2(n.position.x, n.position.z); var far := p.distance_to(e); n.visible = far < 95.0; g.t = float(g.t) - d
		if not g.home and far > 120.0: _seat(g); n.position.y = .15; continue
		if is_instance_valid(player) and player.is_inside_tree() and far < 2.6 and n.mode != "sentado" and float(g.f) <= 0.0 and n.mode != "echado": n.to_mode("sentado"); g.t = 4.0; g.f = 26.0 if rng.randf() < .5 else .0; n.rotation.y = lerp_angle(n.rotation.y, atan2(-(e.x - p.x), -(e.y - p.y)), .6)
		if g.t <= 0.0:
			if n.speed > 0.0 and rng.randf() < .6: n.to_mode(["olfatear", "quieto", "sentado", "echado"][rng.randi() % 4]); n.speed = 0.0; g.t = rng.randf_range(3, 11)
			else: n.to_mode("paso" if rng.randf() < .7 else "trote"); g.t = rng.randf_range(6, 16)
		if n.mode in ["paso", "trote"]:
			var to: Vector2 = e; var w: PackedVector2Array = g.w
			if float(g.f) > 0.0: g.f = float(g.f) - d; if far < 1.9: n.to_mode("quieto"); g.t = 1.2; n.speed = 0.0
			elif w.size() > 1:
				to = w[g.i]
				if p.distance_to(to) < .4: g.i = int(g.i) + int(g.d); if int(g.i) >= w.size() or int(g.i) < 0: g.d = -int(g.d); g.i = clampi(int(g.i) + 2 * int(g.d), 0, w.size() - 1)
			var f := (to - p).normalized(); n.rotation.y = lerp_angle(n.rotation.y, atan2(-f.x, -f.y), minf(1.0, d * 4.0)); n.speed = move_toward(n.speed, float(g.v) * (2.1 if n.mode == "trote" else 1.0), d * 2.0); n.position += Vector3(f.x, 0, f.y) * n.speed * d
		if n.visible: n.step(d)
	_vt -= d
	if _vt <= 0.0:
		_vt = 1.0; var l := faca.stands(); l.sort_custom(func(a: Array, b: Array) -> bool: return Vector2(a[0].x, a[0].z).distance_squared_to(e) < Vector2(b[0].x, b[0].z).distance_squared_to(e)); l = l.slice(0, sellers.size())
		for s in sellers: if not (s.s as Array).is_empty() and not l.any(func(q: Array) -> bool: return q[0] == s.s[0]): s.s = []; s.op.visible = false; s.op.set_process(false)
		for q in l:
			if sellers.any(func(s: Dictionary) -> bool: return not (s.s as Array).is_empty() and s.s[0] == q[0]): continue
			for s in sellers: if (s.s as Array).is_empty(): s.s = q; var o: NxHuman = s.op; o.position = (q[0] as Vector3) + Basis(Vector3.UP, q[1]) * Vector3(-1.02, 0, .12); o.rotation.y = float(q[1]) + PI; o.visible = true; o.set_process(true); break

## Puesto a la mano del jugador: [vendedor, tipo] o vacío.
func shop(p: Vector3) -> Array:
	for s in sellers: if not (s.s as Array).is_empty() and (s.s[0] as Vector3).distance_to(p) < 2.1: return [s.op, s.s[2]]
	return []

func _cull(o: NxHuman) -> void:
	var far := o.global_position.distance_to(get_viewport().get_camera_3d().global_position) > 90.0 if get_viewport().get_camera_3d() else false; o.visible = not far; o.set_process(not far); o.tree.active = not far
