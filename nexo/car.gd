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
var rider: NxHuman
var _lamp: ShaderMaterial
var _box: MeshInstance3D

func _init(m := "car_sedan", c := Color("8d9699"), lights := true) -> void: model = m; color = c; name = "Car"; _build(lights)

static var ST: Dictionary = {}
static func street() -> Dictionary:
	if ST.is_empty(): ST = JSON.parse_string(FileAccess.get_file_as_string("res://data/street.json"))
	return ST

func sp() -> Dictionary: return SPEC[model] if SPEC.has(model) else street().get(model, BUS)

func two() -> bool: return street().has(model) and float(street()[model].track) == 0.0

func _build(lights: bool) -> void:
	if model == "city_bus": add_child(NxKit.fitted("vehicles/city_bus", 11.8)); return
	var sm := street().has(model); var l := NxKit.lib(("street/" if sm else "vehicles/") + model); body = MeshInstance3D.new(); body.name = "Body"; body.mesh = l["Body"][0]; body.transform = l["Body"][1]; add_child(body)
	for i in body.mesh.get_surface_count():
		var m := body.mesh.surface_get_material(i) as StandardMaterial3D; if m == null: continue
		match String(m.resource_name):
			"paint": var p := m.duplicate() as StandardMaterial3D; p.vertex_color_use_as_albedo = sm; p.albedo_color = color; body.set_surface_override_material(i, p)
			"redlens": _red = m.duplicate() as StandardMaterial3D; _red.albedo_color = Color("5a0c08"); _red.emission_enabled = true; _red.emission = Color("ff2a18"); _red.emission_energy_multiplier = 0.0; body.set_surface_override_material(i, _red)
			"white": var pl := m.duplicate() as StandardMaterial3D; pl.albedo_color = Color("e3b62c"); pl.roughness = .45; body.set_surface_override_material(i, pl)
			"clearlens": _lens = ShaderMaterial.new(); _lens.shader = preload("res://shaders/lens.gdshader"); body.set_surface_override_material(i, _lens)
	if l.has("Trim"):
		var tr := MeshInstance3D.new(); tr.name = "Trim"; tr.mesh = l["Trim"][0]; add_child(tr)
		for i in tr.mesh.get_surface_count(): if String(tr.mesh.surface_get_material(i).resource_name) == "lights": _lamp = ShaderMaterial.new(); _lamp.shader = preload("res://shaders/lens_street.gdshader"); tr.set_surface_override_material(i, _lamp)
	for n in ["Wheel_FL", "Wheel_FR", "Wheel_RL", "Wheel_RR", "Wheel_F", "Wheel_R"]:
		if not l.has(n): continue
		var h := Node3D.new(); h.name = n; h.position = (l[n][1] as Transform3D).origin; add_child(h); var w := MeshInstance3D.new(); w.mesh = l[n][0]; w.name = "Spin"; h.add_child(w); wheels.append(h)
	var S := sp(); var L := float(S.len); var hood := float(S.get("hood", float(S.get("h", 1.0)) * (.72 if two() else .3))); var lx := .62 if not sm else (0.0 if two() else float(S.w) * .34)
	if lights and model != "bicicleta": for s in ([1] if two() else [-1, 1]): var q := SpotLight3D.new(); q.position = Vector3(s * lx, hood + .02, float(S.get("mid", 0.0)) - L * .5 - .05); q.rotation.x = -.07; q.light_color = Color("ffeccb"); q.light_energy = 6.0; q.spot_range = 28; q.spot_angle = 27; q.light_volumetric_fog_energy = 1.4; q.distance_fade_enabled = true; q.distance_fade_begin = 70; q.distance_fade_length = 25; q.visible = false; add_child(q); lamps.append(q)

func set_lights(on: bool, braking := false) -> void:
	for q in lamps: q.visible = on
	if _lamp: _lamp.set_shader_parameter("on", 1.0 if on else 0.0); _lamp.set_shader_parameter("braking", 1.0 if braking else 0.0)
	if _lens: _lens.set_shader_parameter("on", 1.0 if on else 0.0)
	if _red: _red.emission_energy_multiplier = 7.0 if braking else (1.4 if on else 0.0)

## Giro por velocidad (m/s) y dirección (rad) de las delanteras.
func roll(v: float, steer: float, d: float) -> void:
	spin -= v * d / float(sp().r)
	for i in wheels.size(): (wheels[i].get_node("Spin") as Node3D).rotation.x = spin; if i < (1 if wheels.size() == 2 else 2): wheels[i].rotation.y = steer
	if two(): rotation.z = lerpf(rotation.z, clampf(steer * absf(v) * .16, -.5, .5), minf(d * 4.0, 1.0)); if rider and model == "bicicleta": rider.mod.pedal += v * d / float(sp().r) * .42

## Conductor de moto o bicicleta, con casco o sin él.
func seat_rider(cast: String, helmet := Color(0, 0, 0, 0)) -> NxHuman:
	rider = NxHuman.new(cast); add_child(rider); rider.ride(sp().mount, .165 if model == "bicicleta" else 0.0, helmet); return rider

## Caja de domicilios sobre la parrilla.
func box(on: bool, c := Color("e8641b")) -> void:
	if _box: _box.visible = on; return
	if not on: return
	NxStreet.warm(); _box = MeshInstance3D.new(); _box.mesh = NxKit._src["st"]["caja"][0]; var m := (_box.mesh as ArrayMesh).surface_get_material(0).duplicate() as StandardMaterial3D; m.albedo_color = c; _box.set_surface_override_material(0, m); var g: Array = sp().mount.parrilla; _box.position = Vector3(0, float(g[0]) + .01, float(g[1])); add_child(_box)
