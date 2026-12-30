class_name NxVehicle
extends VehicleBody3D
## Carro conducible: suspensión independiente, dirección, tracción y freno con VehicleBody3D sobre la carrocería real.

var driving := false
var engine_snd: AudioStreamPlayer3D
var city: NxCity
var car: NxCar
var model := "car_hatchback"
var color := Color("8a9396")
var seat := Vector3.ZERO
var ws: Array[VehicleWheel3D] = []
var night := 1.0

func _init(c: NxCity, m := "car_hatchback", col := Color("8a9396")) -> void: city = c; model = m; color = col; name = "Vehicle"

func _ready() -> void:
	if NxCar.street().has(model) and float(NxCar.street()[model].track) == 0.0: _moto(); return
	var sp: Dictionary = NxCar.SPEC[model]; var r: float = sp.r; seat = sp.seat; mass = 1150; center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, .36, 0); car = NxCar.new(model, color); add_child(car); var L: float = sp.len; var tall: float = 1.5 if model in ["car_hatchback", "car_sedan"] else 1.85
	for q in [[Vector3(0, .66, 0), Vector3(1.76, .56, L - .1)], [Vector3(0, tall * .5 + .42, .25), Vector3(1.45, tall - .95, L * .5)]]: var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = q[1]; cs.shape = b; cs.position = q[0]; add_child(cs)
	for i in 4:
		var w := VehicleWheel3D.new(); var fr := i < 2; w.position = Vector3(float(sp.track) * (-1.0 if i % 2 == 0 else 1.0), r + .19, float(sp.wf) if fr else float(sp.wr)); w.wheel_radius = r; w.suspension_travel = .16; w.wheel_rest_length = .18; w.suspension_stiffness = 42; w.damping_compression = 2.6; w.damping_relaxation = 3.6; w.wheel_friction_slip = 2.4; w.wheel_roll_influence = .12; w.use_as_steering = fr; w.use_as_traction = not fr; add_child(w); ws.append(w)
		var h := car.wheels[i]; h.reparent(w, false); h.position = Vector3.ZERO
	engine_snd = AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; engine_snd.stream = s; engine_snd.volume_db = -5; engine_snd.unit_size = 6; add_child(engine_snd); brake = 8

## Moto: cuatro ruedas físicas angostas e invisibles dan estabilidad; la carrocería se inclina en la curva.
func _moto() -> void:
	var sp: Dictionary = NxCar.street()[model]; var r: float = sp.r; mass = 190; center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, .12, .1); angular_damp = 1.6; car = NxCar.new(model, color); add_child(car)
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = Vector3(.5, .8, float(sp.len) - .1); cs.shape = b; cs.position = Vector3(0, .72, 0); add_child(cs)
	for i in 4: var w := VehicleWheel3D.new(); var fr := i < 2; w.position = Vector3(.3 * (-1.0 if i % 2 == 0 else 1.0), r + .15, float(sp.wf) if fr else float(sp.wr)); w.wheel_radius = r; w.suspension_travel = .14; w.wheel_rest_length = .15; w.suspension_stiffness = 48; w.damping_compression = 2.8; w.damping_relaxation = 3.8; w.wheel_friction_slip = 2.6; w.wheel_roll_influence = .02; w.use_as_steering = fr; w.use_as_traction = not fr; add_child(w); ws.append(w)
	engine_snd = AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; engine_snd.stream = s; engine_snd.volume_db = -8; engine_snd.unit_size = 5; add_child(engine_snd); brake = 3

func set_driving(on: bool) -> void:
	driving = on; car.set_lights(on and night > .25)
	if on: engine_snd.play()
	else: engine_snd.stop(); engine_force = 0; steering = 0; brake = 14 if not car.two() else 3

func kmh() -> float: return linear_velocity.length() * 3.6

func _physics_process(d: float) -> void:
	if not driving: return
	var th := Input.get_axis("nx_back", "nx_fwd"); var st := Input.get_axis("nx_right", "nx_left"); var fwd := -linear_velocity.dot(global_basis.z); var lim := lerpf(.55, .12, clampf(absf(fwd) / 28.0, 0, 1)); steering = move_toward(steering, st * lim, d * 1.6)
	var mt := car.two()
	var braking := (th < 0 and fwd > 1.0) or (th > 0 and fwd < -1.0) or Input.is_action_pressed("nx_jump"); brake = (26.0 if not mt else 4.6) if braking else ((2.0 if not mt else .35) if th == 0 else 0.0); engine_force = 0.0 if braking else -th * (2900.0 if not mt else 560.0) * clampf(1.0 - absf(fwd) / (33.0 if th > 0 else (8.0 if not mt else 2.5)), 0, 1);
	if mt: car.roll(fwd, steering, d); apply_torque(global_basis.y.cross(Vector3.UP) * 900.0) # se mantiene en pie
	engine_snd.pitch_scale = .7 + absf(fwd) * .05 + absf(th) * .15; car.set_lights(night > .25, braking)
