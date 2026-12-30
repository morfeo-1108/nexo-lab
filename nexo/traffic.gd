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
var path: Curve2D ## circuito por las calles del centro (solo Facatativá)
var walks: Array = [] ## recorridos peatonales

func _init(c: NxCity, p: Node3D) -> void: city = c; player = p; name = "Traffic"

func _ready() -> void:
	if city.crosses.is_empty(): for k in range(-6, 3): stops.append(k * NxCity.PITCH - 7.0)
	else: stops = city.crosses; z0 = -428.0; z1 = 243.0
	rng.seed = 11 + int(city.spec.seed); var n: int = [6, 10, 14][Story.quality]; var wide := city.hw > 11.0
	if city.id == "cartagena": n = 3
	for i in n:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false; var dir := -1 if i % 2 == 0 else 1; var lane := (4.0 + (i / 2 % 2) * 3.4) if wide else city.hw * .34; b.position = Vector3(lane if dir < 0 else -lane, 0, lerpf(z0, z1, (i + rng.randf() * .5) / n)); b.rotation.y = 0.0 if dir < 0 else PI; add_child(b); add_car(b, dir, "city_bus" if i % 5 == 4 and city.hw > 7.0 and NxKit.has("vehicles/city_bus") else NxCar.MODELS[rng.randi() % 5], rng.randf_range(8.5, 13.0) * (.6 if city.id == "cartagena" else 1.0))
	var m: int = [6, 11, 18][Story.quality]; var cast := ["male_adult_01", "female_adult_01", "male_adult_08", "female_adult_05", "male_adult_12", "female_adult_08", "male_adult_14", "female_adult_09", "male_adult_04", "female_adult_13"]
	for i in m:
		var side := -1 if rng.randf() < .5 else 1; var o := NxHuman.new(cast[i % cast.size()]); o.umbrella = city.spec.rain and rng.randf() < .6; add_child(o); var dir := -1 if rng.randf() < .5 else 1
		var x := side * (city.hw + rng.randf_range(2.6, 3.4)); o.position = Vector3(x, .16, rng.randf_range(-150, 80)); o.rotation.y = 0.0 if dir < 0 else PI; o.scale = Vector3.ONE * rng.randf_range(.96, 1.03); var v := rng.randf_range(1.1, 1.5); o.speed = v; peds.append({"op": o, "dir": dir, "v": v, "x": x})

	if city is NxFaca: _town(city as NxFaca, m, cast)

## Carros por el circuito real de un solo sentido y peatones por andenes y plaza.
func _town(f: NxFaca, m: int, cast: Array) -> void:
	path = Curve2D.new(); path.bake_interval = .5; var v := f.loop; var n := v.size(); var R := 6.5
	for i in n + 1:
		var a := v[(i + n - 1) % n]; var b := v[i % n]; var c := v[(i + 1) % n]; var d0 := (b - a).normalized(); var d1 := (c - b).normalized(); var r := minf(R, minf(a.distance_to(b), b.distance_to(c)) * .4); if i < n: path.add_point(b - d0 * r, Vector2.ZERO, d0 * r * .55); path.add_point(b + d1 * r, -d1 * r * .55, Vector2.ZERO)
		else: path.add_point(b - d0 * r)
	var L := path.get_baked_length(); var k: int = [4, 7, 10][Story.quality]
	for i in k:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false; add_child(b); var c := add_car(b, 1, NxCar.MODELS[rng.randi() % 5], rng.randf_range(5.5, 7.5)); c["s"] = L * (i + rng.randf() * .4) / k; _on_path(c)
	for r in f.road_net:
		if str(r.n) in ["Carrera 5", "Calle 7 Sur", "Calle 8"]: continue
		var p: PackedVector2Array = r.p
		for i in p.size() - 1:
			var a := p[i]; var c := p[i + 1]; if a.x < 5.0: a = c + (a - c).normalized() * maxf(4.0, a.distance_to(c) - 17.0)
			if c.x < 5.0: c = a + (c - a).normalized() * maxf(4.0, a.distance_to(c) - 17.0)
			if a.distance_to(c) < 45.0: continue
			var t := (c - a).normalized(); for s in [-1, 1]: var o: Vector2 = Vector2(-t.y, t.x) * s * (float(r.w) + 1.0); walks.append(PackedVector2Array([a + t * 7.0 + o, c - t * 7.0 + o]))
	var near: Array = walks.filter(func(w: PackedVector2Array) -> bool: return ((w[0] + w[1]) * .5).distance_to(Vector2(120, -110)) < 150.0) + f.strolls + f.strolls
	for i in m + 6:
		var o := NxHuman.new(cast[(i * 3 + 1) % cast.size()]); add_child(o); o.scale = Vector3.ONE * rng.randf_range(.96, 1.03); var w: PackedVector2Array = near[(i * 7) % near.size()]; var sp := rng.randf_range(1.0, 1.4); var q := rng.randi() % (w.size() - 1); var p := w[q].lerp(w[q + 1], rng.randf()); o.position = Vector3(p.x, .18, p.y); peds.append({"op": o, "dir": 1, "v": sp, "x": p.x, "w": w, "i": q + 1, "d": 1})

func _on_path(c: Dictionary) -> void:
	var L := path.get_baked_length(); c.s = fposmod(float(c.s), L); var p := path.sample_baked(c.s); var q := path.sample_baked(fposmod(float(c.s) + 1.6, L)); var b := path.sample_baked(fposmod(float(c.s) - 1.4, L)); var n: Node3D = c.node; var d := (q - b).normalized(); n.position = Vector3(p.x, 0, p.y); n.rotation.y = atan2(-d.x, -d.y)

func _drive_path(c: Dictionary, d: float) -> void:
	var L := path.get_baked_length(); var n: Node3D = c.node; var gap := 99.0; var target: float = c.max; var fw := -n.global_basis.z
	for o in cars:
		if o == c or not is_instance_valid(o.node): continue
		if o.has("s"): var q := fposmod(float(o.s) - float(c.s), L); if q < 60.0: gap = minf(gap, q - 5.0)
	if is_instance_valid(player): var r := player.global_position - n.position; var ah := r.dot(fw); if ah > 0.0 and ah < 14.0 and absf(r.dot(n.global_basis.x)) < 1.6: gap = minf(gap, ah - 3.4)
	var turn := absf(angle_difference(n.rotation.y, _yaw_at(float(c.s) + 9.0))); target = minf(target, lerpf(target, 2.8, clampf(turn / .9, 0.0, 1.0))); target = minf(target, sqrt(maxf(0.0, 2.0 * 3.4 * (gap - .4))))
	c.v = move_toward(c.v, target, d * (2.0 if target > c.v else 6.5)); c.s = float(c.s) + float(c.v) * d; _on_path(c); (c.vis as NxCar).roll(c.v, clampf(angle_difference(n.rotation.y, _yaw_at(float(c.s) + 3.0)), -.5, .5), d); (c.vis as NxCar).set_lights(night > .25, target < c.v - .3); (c.au as AudioStreamPlayer3D).pitch_scale = .7 + float(c.v) * .06

func _yaw_at(s: float) -> float: var L := path.get_baked_length(); var a := path.sample_baked(fposmod(s, L)); var b := path.sample_baked(fposmod(s + 1.0, L)); var d := b - a; return atan2(-d.x, -d.y)

func _walk_path(p: Dictionary, d: float) -> void:
	var o: NxHuman = p.op; var w: PackedVector2Array = p.w; var g := w[p.i]; var pos := Vector2(o.position.x, o.position.z); var r := g - pos; var v: float = p.v
	if r.length() < .4: p.i = int(p.i) + int(p.d); if int(p.i) >= w.size() or int(p.i) < 0: p.d = -int(p.d); p.i = clampi(int(p.i) + 2 * int(p.d), 0, w.size() - 1)
	var f := r.normalized(); if is_instance_valid(player): var q := player.global_position - o.global_position; if q.length() < 1.2 and Vector2(q.x, q.z).dot(f) > 0.0: v = 0.0
	o.rotation.y = lerp_angle(o.rotation.y, atan2(-f.x, -f.y), minf(1.0, d * 5.0)); o.speed = move_toward(o.speed, v, d * 3.0); o.position += Vector3(f.x, 0, f.y) * o.speed * d

func add_car(b: Node3D, dir: int, model: String, vmax: float) -> Dictionary:
	var v := NxCar.new(model, NxCity.paint(rng)); b.add_child(v); if v.lamps.size() > 1: v.lamps[1].queue_free(); v.lamps.resize(1); v.lamps[0].position.x = 0.0; v.lamps[0].spot_angle = 32
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.85, 1.4, float(v.sp().len) - .1); cs.shape = bx; cs.position.y = .85; b.add_child(cs)
	var au := AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; au.stream = s; au.unit_size = 5; au.max_distance = 45; au.volume_db = -6; b.add_child(au); au.play(rng.randf() * 2); var e := {"node": b, "dir": dir, "v": 7.0, "max": vmax, "vis": v, "au": au}; cars.append(e); return e

func signal_green() -> bool: return fmod(t, GREEN + RED) < GREEN

func _physics_process(d: float) -> void:
	t += d; var g := signal_green()
	if g != green or t < d * 1.5: green = g; city.set_signal(g)
	for c in cars:
		if c.has("s"): _drive_path(c, d); continue
		var n: Node3D = c.node; var z := n.position.z; var target: float = c.max; var gap := 999.0
		for o in cars: if o != c and o.dir == c.dir and absf(o.node.position.x - n.position.x) < 1.6: var q: float = (o.node.position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 4.6)
		if is_instance_valid(player) and absf(player.global_position.x - n.position.x) < 1.7: var q: float = (player.global_position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 3.4)
		if not green: # línea de pare: 11 m antes del eje de cada cruce
			var stop := 999.0
			for k in stops: var q: float = ((k - c.dir * 11.4) - z) * c.dir - 2.2; if q > -.6: stop = minf(stop, q)
			gap = minf(gap, stop)
		target = minf(target, sqrt(maxf(0.0, 2.0 * 3.6 * (gap - .4)))); c.v = move_toward(c.v, target, d * (2.4 if target > c.v else 7.5)); n.position.z += c.v * c.dir * d
		if n.position.z > z1 or n.position.z < z0: n.position.z = z0 if c.dir > 0 else z1
		(c.vis as NxCar).roll(c.v, 0.0, d); (c.vis as NxCar).set_lights(night > .25, target < c.v - .3); (c.au as AudioStreamPlayer3D).pitch_scale = .7 + float(c.v) * .06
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

func _cull(o: NxHuman) -> void:
	var far := o.global_position.distance_to(get_viewport().get_camera_3d().global_position) > 90.0 if get_viewport().get_camera_3d() else false; o.visible = not far; o.set_process(not far); o.tree.active = not far
