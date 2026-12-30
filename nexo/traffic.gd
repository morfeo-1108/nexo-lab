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

func _init(c: NxCity, p: Node3D) -> void: city = c; player = p; name = "Traffic"

static func car_mesh(paint: String, h := .05, on := true) -> Array:
	var gs: Dictionary = {}; var f := func(k: String) -> NxGeo:
		if not gs.has(k): gs[k] = NxGeo.new()
		return gs[k]
	NxCity.car_geo(f, Transform3D.IDENTITY, paint, h, on, false); return [gs, h]

static func build(parent: Node3D, city_ref: NxCity, paint: String, h: float) -> Array:
	var gs: Dictionary = car_mesh(paint, h)[0]
	for k in gs: (gs[k] as NxGeo).commit(parent, city_ref._mat(k), k)
	var ws: Array = []
	for sx in [-1, 1]: for sz in [-1.32, 1.32]: var w := Node3D.new(); w.position = Vector3(sx * .80, .34, sz); parent.add_child(w); wheel(w, city_ref); ws.append(w)
	return ws

static func wheel(w: Node3D, city_ref: NxCity) -> void:
	var g := NxGeo.new(); g.tube(Vector3(-.115, 0, 0), Vector3(.115, 0, 0), .34, .34, 22); g.tube(Vector3(-.12, 0, 0), Vector3(-.115, 0, 0), .24, .34, 22); g.tube(Vector3(.115, 0, 0), Vector3(.12, 0, 0), .34, .24, 22); g.commit(w, city_ref._mat("tire"), "Tire"); var r := NxGeo.new()
	for s in [-1, 1]:
		for q in 5: var a := q * TAU / 5; r.tube(Vector3(s * .118, 0, 0), Vector3(s * .108, cos(a) * .22, sin(a) * .22), .035, .028, 6)
		r.tube(Vector3(s * .10, 0, 0), Vector3(s * .105, 0, 0), .235, .235, 20)
	r.commit(w, city_ref._mat("rim"), "Rim")

func _ready() -> void:
	rng.seed = 11; var n: int = [6, 10, 14][Story.quality]
	for i in n:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false; var dir := -1 if i % 2 == 0 else 1; b.position = Vector3(2.7 if dir < 0 else -2.7, 0, lerpf(Z0, Z1, (i + rng.randf() * .5) / n)); b.rotation.y = 0.0 if dir < 0 else PI; add_child(b)
		var ws := build(b, city, "car%d" % rng.randi_range(0, 3), rng.randf_range(0, .14)); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.8, 1.3, 4.3); cs.shape = bx; cs.position.y = .78; b.add_child(cs)
		var l := SpotLight3D.new(); l.position = Vector3(0, .66, -2.25); l.rotation.x = -.07; l.light_color = Color("ffeccb"); l.light_energy = 7; l.spot_range = 24; l.spot_angle = 30; l.light_volumetric_fog_energy = 1.4; l.distance_fade_enabled = true; l.distance_fade_begin = 70; l.distance_fade_length = 25; b.add_child(l)
		var au := AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; au.stream = s; au.unit_size = 5; au.max_distance = 45; au.volume_db = -6; b.add_child(au); au.play(rng.randf() * 2); cars.append({"node": b, "dir": dir, "v": 7.0, "max": rng.randf_range(8.5, 13.0), "wheels": ws, "light": l, "au": au})
	var m: int = [6, 11, 18][Story.quality]; var cast := ["male_adult_01", "female_adult_01", "male_adult_08", "female_adult_05", "male_adult_12", "female_adult_08", "male_adult_14", "female_adult_09", "male_adult_04", "female_adult_13"]
	for i in m:
		var side := -1 if rng.randf() < .5 or city.id == "barranca" else 1; var o := NxHuman.new(cast[i % cast.size()]); o.umbrella = city.spec.rain and rng.randf() < .6; add_child(o); var dir := -1 if rng.randf() < .5 else 1
		var x := side * rng.randf_range(10.6, 11.5); o.position = Vector3(x, .16, rng.randf_range(-150, 80)); o.rotation.y = 0.0 if dir < 0 else PI; o.scale = Vector3.ONE * rng.randf_range(.96, 1.03); var v := rng.randf_range(1.1, 1.5); o.speed = v; peds.append({"op": o, "dir": dir, "v": v, "x": x})

func signal_green() -> bool: return fmod(t, GREEN + RED) < GREEN

func _physics_process(d: float) -> void:
	t += d; var g := signal_green()
	if g != green or t < d * 1.5: green = g; city.set_signal(g)
	for c in cars:
		var n: Node3D = c.node; var z := n.position.z; var target: float = c.max; var gap := 999.0
		for o in cars: if o != c and o.dir == c.dir: var q: float = (o.node.position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 4.6)
		if is_instance_valid(player) and absf(player.global_position.x - n.position.x) < 1.7: var q: float = (player.global_position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 3.4)
		if not green: # línea de pare: 11 m antes del eje de cada cruce
			var stop := 999.0
			for k in range(-6, 3): var q: float = ((k * NxCity.PITCH - 7.0 - c.dir * 11.4) - z) * c.dir - 2.2; if q > -.6: stop = minf(stop, q)
			gap = minf(gap, stop)
		target = minf(target, sqrt(maxf(0.0, 2.0 * 3.6 * (gap - .4)))); c.v = move_toward(c.v, target, d * (2.4 if target > c.v else 7.5)); n.position.z += c.v * c.dir * d
		if n.position.z > Z1 or n.position.z < Z0: n.position.z = Z0 if c.dir > 0 else Z1
		for w in c.wheels: w.rotation.x -= c.v * d / .34
		(c.light as SpotLight3D).visible = night > .25; (c.au as AudioStreamPlayer3D).pitch_scale = .7 + float(c.v) * .06
	for p in peds:
		var o: NxHuman = p.op; var v: float = p.v
		if is_instance_valid(player):
			var dv := player.global_position - o.global_position; if dv.length() < 1.2 and dv.z * p.dir > 0.0: v = 0.0; o.look_yaw = lerpf(o.look_yaw, .5, d * 3)
			else: o.look_yaw = lerpf(o.look_yaw, 0.0, d * 3)
		var cz := fposmod(o.position.z + 7.0, NxCity.PITCH); var y := .16 if cz > 7.0 and cz < NxCity.PITCH - 5.0 else 0.0; o.position.y = move_toward(o.position.y, y, d * .9); o.speed = move_toward(o.speed, v, d * 3); o.position.z += o.speed * p.dir * d
		if o.position.z > 90 or o.position.z < -170: o.position.z = -168.0 if p.dir > 0 else 88.0
		var far := o.global_position.distance_to(get_viewport().get_camera_3d().global_position) > 90.0 if get_viewport().get_camera_3d() else false; o.visible = not far; o.set_process(not far); o.tree.active = not far
