class_name NxCar
extends Node3D
## Carrocería real con cabina visible, cuatro ruedas independientes, faros, frenos e intermitentes propios de cada carro.

const SPEC := {"car_hatchback": {"r": .33, "track": .77, "wf": -1.23, "wr": 1.35, "seat": Vector3(-.36, -.30, -.10), "len": 4.26, "hood": .72}, "car_sedan": {"r": .34, "track": .81, "wf": -1.40, "wr": 1.40, "seat": Vector3(-.38, -.32, -.10), "len": 4.84, "hood": .70}, "car_suv": {"r": .38, "track": .84, "wf": -1.38, "wr": 1.51, "seat": Vector3(-.40, -.10, -.10), "len": 4.76, "hood": .82}, "car_pickup": {"r": .40, "track": .88, "wf": -1.81, "wr": 1.78, "seat": Vector3(-.42, -.02, -.35), "len": 5.69, "hood": .86}, "car_minivan": {"r": .40, "track": .91, "wf": -1.53, "wr": 1.53, "seat": Vector3(-.44, .10, -.75), "len": 5.13, "hood": .84}}
const BUS := {"r": .48, "track": 1.1, "wf": -3.4, "wr": 3.4, "seat": Vector3.ZERO, "len": 11.8, "hood": .8}
const MODELS := ["car_hatchback", "car_sedan", "car_suv", "car_pickup", "car_minivan"]
var model := "car_sedan"
var color := Color("8d9699")
var wheels: Array[Node3D] = [] ## FL, FR, RL, RR
var body: MeshInstance3D
var lamps: Array[SpotLight3D] = []
var _red: StandardMaterial3D
var _lens: ShaderMaterial
var spin := 0.0

func _init(m := "car_sedan", c := Color("8d9699"), lights := true) -> void: model = m; color = c; name = "Car"; _build(lights)

func sp() -> Dictionary: return SPEC.get(model, BUS)

func _build(lights: bool) -> void:
	if model == "city_bus": add_child(NxKit.fitted("vehicles/city_bus", 11.8)); return
	var l := NxKit.lib("vehicles/" + model); body = MeshInstance3D.new(); body.name = "Body"; body.mesh = l["Body"][0]; body.transform = l["Body"][1]; add_child(body)
	for i in body.mesh.get_surface_count():
		var m := body.mesh.surface_get_material(i) as StandardMaterial3D; if m == null: continue
		match String(m.resource_name):
			"paint": var p := m.duplicate() as StandardMaterial3D; p.vertex_color_use_as_albedo = false; p.albedo_color = color; body.set_surface_override_material(i, p)
			"redlens": _red = m.duplicate() as StandardMaterial3D; _red.albedo_color = Color("5a0c08"); _red.emission_enabled = true; _red.emission = Color("ff2a18"); _red.emission_energy_multiplier = 0.0; body.set_surface_override_material(i, _red)
			"white": var pl := m.duplicate() as StandardMaterial3D; pl.albedo_color = Color("e3b62c"); pl.roughness = .45; body.set_surface_override_material(i, pl)
			"clearlens": _lens = ShaderMaterial.new(); _lens.shader = preload("res://shaders/lens.gdshader"); body.set_surface_override_material(i, _lens)
	for n in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR"]:
		var h := Node3D.new(); h.name = n; h.position = (l[n][1] as Transform3D).origin; add_child(h); var w := MeshInstance3D.new(); w.mesh = l[n][0]; w.name = "Spin"; h.add_child(w); wheels.append(h)
	if lights: for s in [-1, 1]: var q := SpotLight3D.new(); q.position = Vector3(s * .62, float(SPEC[model].hood) + .02, -float(SPEC[model].len) * .5 - .05); q.rotation.x = -.07; q.light_color = Color("ffeccb"); q.light_energy = 6.0; q.spot_range = 28; q.spot_angle = 27; q.light_volumetric_fog_energy = 1.4; q.distance_fade_enabled = true; q.distance_fade_begin = 70; q.distance_fade_length = 25; q.visible = false; add_child(q); lamps.append(q)

func set_lights(on: bool, braking := false) -> void:
	for q in lamps: q.visible = on
	if _lens: _lens.set_shader_parameter("on", 1.0 if on else 0.0)
	if _red: _red.emission_energy_multiplier = 7.0 if braking else (1.4 if on else 0.0)

## Giro por velocidad (m/s) y dirección (rad) de las delanteras.
func roll(v: float, steer: float, d: float) -> void:
	spin -= v * d / float(sp().r)
	for i in wheels.size(): (wheels[i].get_node("Spin") as Node3D).rotation.x = spin; if i < 2: wheels[i].rotation.y = steer
