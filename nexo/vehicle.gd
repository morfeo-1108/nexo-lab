class_name NxVehicle
extends VehicleBody3D
## Carro conducible: suspensión, dirección, tracción y freno con VehicleBody3D.

var driving := false
var engine_snd: AudioStreamPlayer3D
var city: NxCity

func _init(c: NxCity) -> void: city = c; name = "Vehicle"

func _ready() -> void:
	mass = 1150; center_of_mass_mode = RigidBody3D.CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, .38, 0); var vis := Node3D.new(); add_child(vis); vis.position.y = -.02; var gs: Dictionary = NxTraffic.car_mesh("car1", .04)[0]
	for k in gs: (gs[k] as NxGeo).commit(vis, city._mat(k), k)
	for q in [[Vector3(0, .62, 0), Vector3(1.76, .56, 4.2)], [Vector3(0, 1.12, .3), Vector3(1.4, .5, 2.2)]]: var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = q[1]; cs.shape = b; cs.position = q[0]; add_child(cs)
	for sx in [-1, 1]:
		for sz in [-1.32, 1.32]:
			var w := VehicleWheel3D.new(); w.position = Vector3(sx * .80, .52, sz); w.wheel_radius = .34; w.suspension_travel = .16; w.wheel_rest_length = .18; w.suspension_stiffness = 42; w.damping_compression = 2.6; w.damping_relaxation = 3.6; w.wheel_friction_slip = 2.4; w.wheel_roll_influence = .12; w.use_as_steering = sz < 0; w.use_as_traction = sz > 0; add_child(w); NxTraffic.wheel(w, city)
	for s in [-1, 1]: var l := SpotLight3D.new(); l.position = Vector3(s * .6, .66, -2.25); l.rotation.x = -.06; l.light_color = Color("ffeccb"); l.light_energy = 6; l.spot_range = 30; l.spot_angle = 27; l.visible = false; l.add_to_group("nx_head"); add_child(l)
	engine_snd = AudioStreamPlayer3D.new(); var s: AudioStreamOggVorbis = load("res://audio/engine.ogg"); s.loop = true; engine_snd.stream = s; engine_snd.volume_db = -5; engine_snd.unit_size = 6; add_child(engine_snd); brake = 8

func set_driving(on: bool) -> void:
	driving = on
	for l in get_children(): if l.is_in_group("nx_head"): l.visible = on
	if on: engine_snd.play()
	else: engine_snd.stop(); engine_force = 0; steering = 0; brake = 14

func kmh() -> float: return linear_velocity.length() * 3.6

func _physics_process(d: float) -> void:
	if not driving: return
	var th := Input.get_axis("nx_back", "nx_fwd"); var st := Input.get_axis("nx_right", "nx_left"); var fwd := -linear_velocity.dot(global_basis.z); var lim := lerpf(.55, .12, clampf(absf(fwd) / 28.0, 0, 1)); steering = move_toward(steering, st * lim, d * 1.6)
	var braking := (th < 0 and fwd > 1.0) or (th > 0 and fwd < -1.0) or Input.is_action_pressed("nx_jump"); brake = 26.0 if braking else (2.0 if th == 0 else 0.0); engine_force = 0.0 if braking else -th * 2900.0 * clampf(1.0 - absf(fwd) / (33.0 if th > 0 else 8.0), 0, 1); engine_snd.pitch_scale = .7 + absf(fwd) * .05 + absf(th) * .15
