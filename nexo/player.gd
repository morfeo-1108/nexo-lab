class_name NxPlayer
extends CharacterBody3D
## Protagonista jugable: caminar, trotar, sprint, agacharse, saltar, escalones, tercera y primera persona.

var human: NxHuman
var arm: SpringArm3D
var cam: Camera3D
var attr: CameraAttributesPractical
var yaw := 0.0
var pitch := -.10
var first := false
var locked := false ## sin control (interacción, menú, vehículo)
var crouched := false
var focus: Variant = null ## {pos, look, fov}: cámara contextual
var shape: CapsuleShape3D
var steps: AudioStreamPlayer3D
var _sp := 0.0
var _vy := 0.0
var _last := 0.0
var _vis := 0.0
var _coy := 0.0
var _w := 0.0
var _fpos := Vector3.ZERO
var _flook := Vector3.FORWARD
var _bob := 0.0
var boost := 0.0

func _ready() -> void:
	var cs := CollisionShape3D.new(); shape = CapsuleShape3D.new(); shape.radius = .28; shape.height = 1.78; cs.shape = shape; cs.name = "Shape"; cs.position.y = .90; add_child(cs); floor_snap_length = .28; collision_layer = 2; collision_mask = 1 | 4
	human = NxHuman.new("male_adult_07", true); add_child(human); human.mod.foot_ik = true; human.mod.exclude = [get_rid()]
	arm = SpringArm3D.new(); arm.top_level = true; arm.margin = .12; var sp := SphereShape3D.new(); sp.radius = .14; arm.shape = sp; arm.add_excluded_object(get_rid()); add_child(arm); cam = Camera3D.new(); cam.top_level = true; cam.near = .06; cam.far = 1400; cam.fov = 55; attr = CameraAttributesPractical.new(); attr.dof_blur_amount = .035; cam.attributes = attr; add_child(cam); cam.current = true
	steps = AudioStreamPlayer3D.new(); steps.stream = load("res://audio/step.ogg"); steps.volume_db = -10; steps.unit_size = 3; add_child(steps); _face_lights(); _camera(1.0)

## Relleno y contraluz de personaje: solo iluminan la capa 9 (humanos), no el escenario.
func _face_lights() -> void:
	for q in [["Fill", Vector3(-.55, .35, -.2), Color("ffe6d0"), .34, 4.5], ["Rim", Vector3(.9, .9, -4.2), Color("a9cfe8"), .75, 5.0]]: var l := OmniLight3D.new(); l.name = q[0]; l.position = q[1]; l.light_color = q[2]; l.light_energy = q[3]; l.omni_range = q[4]; l.light_cull_mask = 256; l.light_volumetric_fog_energy = 0.0; l.light_specular = .4; cam.add_child(l)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED: yaw -= e.relative.x * .0026 * Story.sens; pitch = clampf(pitch - e.relative.y * .0021 * Story.sens, -1.1, .75)
	elif e is InputEventMouseButton and e.pressed and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: Story.cam_dist = maxf(1.4, Story.cam_dist - .25)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN: Story.cam_dist = minf(5.5, Story.cam_dist + .25)
	if locked: return
	if e.is_action_pressed("nx_view"): first = not first; human.first_person(first)
	elif e.is_action_pressed("nx_crouch"): crouched = not crouched
	elif e.is_action_pressed("nx_jump") and _coy > 0.0:
		if crouched: crouched = false
		else: _vy = 4.1; _coy = 0.0

func _physics_process(d: float) -> void:
	if locked: _sp = move_toward(_sp, 0, d * 9); human.speed = 0.0; velocity = Vector3.ZERO; return
	var v := Input.get_vector("nx_left", "nx_right", "nx_fwd", "nx_back"); var dir := Basis(Vector3.UP, yaw) * Vector3(v.x, 0, v.y); var top := 1.4
	if Input.is_action_pressed("nx_sprint"): top = 5.6
	elif Input.is_action_pressed("nx_run"): top = 3.07
	if boost > 0.0: boost -= d; top *= 1.12 # el tinto
	if crouched: top = minf(top, 1.05)
	var want := dir.length() * top; _sp = move_toward(_sp, want, d * (6.0 if want > _sp else 9.0))
	if dir.length() > .05: human.rotation.y = lerp_angle(human.rotation.y, atan2(-dir.x, -dir.z), minf(d * (9.0 if _sp < 3.5 else 6.0), 1))
	if first: human.rotation.y = lerp_angle(human.rotation.y, yaw, minf(d * 12, 1))
	var on := is_on_floor(); _coy = .12 if on and _vy <= 0.0 else _coy - d; _vy = _vy if _vy > 0.0 else (0.0 if on else _vy); _vy -= 11.5 * d if not on or _vy > 0.0 else 0.0
	var f := (dir.normalized() if first else -human.global_basis.z) * _sp; velocity = Vector3(f.x, _vy if not on or _vy > 0.0 else -.5, f.z)
	if on and _sp > .2: # escalón de hasta 24 cm
		var m := Vector3(f.x, 0, f.z).normalized() * .09
		if test_move(global_transform, m) and not test_move(global_transform.translated(Vector3.UP * .24), m): global_position.y += .19; _vis -= .19
	var pre := _vy; move_and_slide(); if is_on_floor() and pre < -3.0: human.mod.land = clampf(-pre * .14, 0, 1); steps.play(); _vy = 0.0
	for i in get_slide_collision_count(): var c := get_slide_collision(i); var o := c.get_collider(); if o is RigidBody3D: (o as RigidBody3D).apply_impulse(-c.get_normal() * clampf(_sp, .6, 5.0) * .9 * minf(o.mass, 12.0) * d * 14.0, c.get_position() - o.global_position)
	_vis = lerpf(_vis, 0.0, minf(d * 13, 1)); human.position.y = _vis; human.speed = Vector2(velocity.x, velocity.z).length(); human.air = _coy <= -.05; human.crouch = move_toward(human.crouch, 1.0 if crouched else 0.0, d * 3.6); shape.height = lerpf(1.78, 1.25, human.crouch); (get_node("Shape") as CollisionShape3D).position.y = shape.height * .5 + .01
	var s := floorf(human.phase / PI); if s != _last and is_on_floor() and human.speed > .3: steps.pitch_scale = randf_range(.9, 1.1); steps.volume_db = -14 + minf(human.speed, 5.0) * 1.6; steps.play()
	_last = s; if global_position.y < -6: global_position.y = 1.0

func _process(d: float) -> void: _camera(d)

func _camera(d: float) -> void:
	var b := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, pitch); var p: Vector3; var look: Vector3; var fov := 55.0 + clampf(human.speed - 3.0, 0, 3) * 2.4; var h := lerpf(1.56, 1.12, human.crouch)
	if first: p = human.head_pos() + Vector3(0, .09, 0) + Basis(Vector3.UP, human.rotation.y) * Vector3(0, 0, -.10); look = p - b.z; fov += 12
	else:
		arm.spring_length = Story.cam_dist; arm.global_transform = Transform3D(b, global_position + Vector3(0, h + _vis, 0) + Basis(Vector3.UP, yaw) * Vector3(.42, 0, 0)); p = arm.global_position + b.z * arm.get_hit_length(); look = p - b.z
	var w := 1.0 if focus != null else 0.0; _w = move_toward(_w, w, d * 1.5)
	if focus != null: _fpos = focus.pos; _flook = focus.look
	var e := _w * _w * (3.0 - 2.0 * _w); var q := p.lerp(_fpos, e); var t := (p + (look - p) * 3.0).lerp(_flook, e); cam.global_position = q
	if q.distance_to(t) > .05: cam.look_at(t)
	cam.fov = lerpf(cam.fov, lerpf(fov, 42.0, e), minf(d * 6, 1)); attr.dof_blur_far_enabled = _w > .5 and Story.dof and not (get_parent() is NxVehicle); attr.dof_blur_far_distance = q.distance_to(t) + 3.2; attr.dof_blur_far_transition = 4.0; human.mod.look_target = Vector3.INF if focus != null else (cam.global_position - cam.global_basis.z * 14.0)
