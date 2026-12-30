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

func _ready() -> void:
	rng.seed = 11 + int(city.spec.seed); var n: int = [6, 10, 14][Story.quality]; var wide := city.hw > 11.0
	if city.id == "cartagena": n = 3
	for i in n:
		var b := AnimatableBody3D.new(); b.sync_to_physics = false; var dir := -1 if i % 2 == 0 else 1; var lane := (4.0 + (i / 2 % 2) * 3.4) if wide else city.hw * .34; b.position = Vector3(lane if dir < 0 else -lane, 0, lerpf(Z0, Z1, (i + rng.randf() * .5) / n)); b.rotation.y = 0.0 if dir < 0 else PI; add_child(b); add_car(b, dir, "city_bus" if i % 5 == 4 and city.hw > 7.0 and NxKit.has("vehicles/city_bus") else NxCar.MODELS[rng.randi() % 5], rng.randf_range(8.5, 13.0) * (.6 if city.id == "cartagena" else 1.0))
	var m: int = [6, 11, 18][Story.quality]; var cast := ["male_adult_01", "female_adult_01", "male_adult_08", "female_adult_05", "male_adult_12", "female_adult_08", "male_adult_14", "female_adult_09", "male_adult_04", "female_adult_13"]
	for i in m:
		var side := -1 if rng.randf() < .5 else 1; var o := NxHuman.new(cast[i % cast.size()]); o.umbrella = city.spec.rain and rng.randf() < .6; add_child(o); var dir := -1 if rng.randf() < .5 else 1
		var x := side * (city.hw + rng.randf_range(2.6, 3.4)); o.position = Vector3(x, .16, rng.randf_range(-150, 80)); o.rotation.y = 0.0 if dir < 0 else PI; o.scale = Vector3.ONE * rng.randf_range(.96, 1.03); var v := rng.randf_range(1.1, 1.5); o.speed = v; peds.append({"op": o, "dir": dir, "v": v, "x": x})

func add_car(b: Node3D, dir: int, model: String, vmax: float) -> Dictionary:
	var v := NxCar.new(model, NxCity.paint(rng)); b.add_child(v); if v.lamps.size() > 1: v.lamps[1].queue_free(); v.lamps.resize(1); v.lamps[0].position.x = 0.0; v.lamps[0].spot_angle = 32
	var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.85, 1.4, float(v.sp().len) - .1); cs.shape = bx; cs.position.y = .85; b.add_child(cs)
	var au := AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; au.stream = s; au.unit_size = 5; au.max_distance = 45; au.volume_db = -6; b.add_child(au); au.play(rng.randf() * 2); var e := {"node": b, "dir": dir, "v": 7.0, "max": vmax, "vis": v, "au": au}; cars.append(e); return e

func signal_green() -> bool: return fmod(t, GREEN + RED) < GREEN

func _physics_process(d: float) -> void:
	t += d; var g := signal_green()
	if g != green or t < d * 1.5: green = g; city.set_signal(g)
	for c in cars:
		var n: Node3D = c.node; var z := n.position.z; var target: float = c.max; var gap := 999.0
		for o in cars: if o != c and o.dir == c.dir and absf(o.node.position.x - n.position.x) < 1.6: var q: float = (o.node.position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 4.6)
		if is_instance_valid(player) and absf(player.global_position.x - n.position.x) < 1.7: var q: float = (player.global_position.z - z) * c.dir; if q > 0.0: gap = minf(gap, q - 3.4)
		if not green: # línea de pare: 11 m antes del eje de cada cruce
			var stop := 999.0
			for k in range(-6, 3): var q: float = ((k * NxCity.PITCH - 7.0 - c.dir * 11.4) - z) * c.dir - 2.2; if q > -.6: stop = minf(stop, q)
			gap = minf(gap, stop)
		target = minf(target, sqrt(maxf(0.0, 2.0 * 3.6 * (gap - .4)))); c.v = move_toward(c.v, target, d * (2.4 if target > c.v else 7.5)); n.position.z += c.v * c.dir * d
		if n.position.z > Z1 or n.position.z < Z0: n.position.z = Z0 if c.dir > 0 else Z1
		(c.vis as NxCar).roll(c.v, 0.0, d); (c.vis as NxCar).set_lights(night > .25, target < c.v - .3); (c.au as AudioStreamPlayer3D).pitch_scale = .7 + float(c.v) * .06
	for p in peds:
		var o: NxHuman = p.op; var v: float = p.v
		if is_instance_valid(player):
			var dv := player.global_position - o.global_position; if dv.length() < 1.2 and dv.z * p.dir > 0.0: v = 0.0; o.look_yaw = lerpf(o.look_yaw, .5, d * 3)
			else: o.look_yaw = lerpf(o.look_yaw, 0.0, d * 3)
		var cz := fposmod(o.position.z + 7.0, NxCity.PITCH); var y := .16 if cz > 7.0 and cz < NxCity.PITCH - 5.0 else 0.0; o.position.y = move_toward(o.position.y, y, d * .9); o.speed = move_toward(o.speed, v, d * 3); o.position.z += o.speed * p.dir * d
		if o.position.z > 90 or o.position.z < -170: o.position.z = -168.0 if p.dir > 0 else 88.0
		var far := o.global_position.distance_to(get_viewport().get_camera_3d().global_position) > 90.0 if get_viewport().get_camera_3d() else false; o.visible = not far; o.set_process(not far); o.tree.active = not far
