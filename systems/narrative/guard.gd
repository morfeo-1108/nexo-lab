class_name NxGuard
extends CharacterBody3D
## Vigilante: ronda por puntos, cono de visión con línea de vista real, sospecha, persecución y captura.

signal caught
enum {PATROL, LOOK, CHASE, SEARCH, ERRAND, RETREAT}
const RANGE := 15.0
const HALF := .70 ## rad
var path: Array[Vector3] = []
var human: NxHuman
var state := PATROL
var sense := 0.0 ## 0..1
var target: NxPlayer
var lamp: SpotLight3D
var _i := 0
var _wait := 0.0
var _last := Vector3.ZERO
var _t := 0.0
var _er: Array = []
var _ei := 0
var _et := 0.0
var _stuck := 0.0
static var _said := -99.0

func _init(p: Array[Vector3], pl: NxPlayer, model := "male_adult_01") -> void: path = p; target = pl; name = "Guard"; human = NxHuman.new(model); position = p[0]; collision_layer = 4; collision_mask = 1

func _ready() -> void:
	var cs := CollisionShape3D.new(); var c := CapsuleShape3D.new(); c.radius = .28; c.height = 1.76; cs.shape = c; cs.position.y = .9; add_child(cs); add_child(human); add_to_group("nx_guard")
	lamp = SpotLight3D.new(); lamp.light_color = Color("fff0d0"); lamp.light_energy = 7.0; lamp.spot_range = RANGE; lamp.spot_angle = rad_to_deg(HALF) * .72; lamp.spot_attenuation = .7; lamp.shadow_enabled = true; lamp.light_volumetric_fog_energy = 3.5; lamp.position = Vector3(.24, 1.25, -.3); lamp.rotation.x = -.14; human.add_child(lamp)

## Sale a atender algo por una ruta, espera allá y regresa a su ronda.
func errand(pts: Array, secs: float) -> void: _er = pts; _ei = 0; _et = secs; _stuck = 0.0; state = ERRAND; sense = 0.0

## Desiste de la persecución y vuelve a su puesto.
func retreat() -> void: state = RETREAT; sense = 0.0; _wait = 14.0

func _say(id: String) -> void:
	var n := Time.get_ticks_msec() / 1000.0; if n - _said > 5.0 and target and target.is_inside_tree() and global_position.distance_to(target.global_position) < 40.0: _said = n; NxVoz.play(self, id, true, self)

func sees() -> float: # 0 si no ve; si ve, ritmo de detección
	if target == null or not target.is_inside_tree() or state == RETREAT: return 0.0
	if state == ERRAND and global_position.distance_to(target.global_position) > 5.0: return 0.0
	var h := target.human.crouch; var to := target.global_position + Vector3(0, 1.5 - .6 * h, 0) - (global_position + Vector3(0, 1.6, 0)); var d := to.length(); var r := RANGE * lerpf(1.0, .58, h) * (1.25 if state == CHASE else 1.0)
	if d < 1.6: return 3.0
	if d > r or absf(angle_difference(human.rotation.y, atan2(-to.x, -to.z))) > (HALF if state != CHASE else 1.3): return .55 if d < 5.0 and target.human.speed > 3.4 else 0.0
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.6, 0), target.global_position + Vector3(0, 1.5 - .6 * h, 0), 1); q.exclude = [get_rid(), target.get_rid()]; if not get_world_3d().direct_space_state.intersect_ray(q).is_empty(): return 0.0
	return lerpf(1.9, .55, d / r)

func _go(p: Vector3, v: float, d: float) -> bool:
	var to := p - global_position; to.y = 0
	if to.length() < .45: human.speed = 0.0; velocity = Vector3(0, -3, 0); move_and_slide(); return true
	var dir := to.normalized(); human.rotation.y = lerp_angle(human.rotation.y, atan2(-dir.x, -dir.z), minf(d * 6.0, 1.0)); velocity = dir * v + Vector3(0, -3, 0); move_and_slide(); human.speed = Vector2(velocity.x, velocity.z).length(); return false

func _physics_process(d: float) -> void:
	_t += d; var s := sees(); sense = clampf(sense + (s * d * .95 if s > 0.0 else -d * .28), 0.0, 1.0)
	if s > 0.0: _last = target.global_position
	match state:
		PATROL:
			if sense > .35: state = LOOK; _say("g1"); _wait = 1.6; human.speed = 0.0
			elif _wait > 0.0: _wait -= d; human.speed = 0.0; human.look_yaw = sin(_t * 1.6) * .7
			elif _go(path[_i], 1.25, d): _i = (_i + 1) % path.size(); _wait = 1.8
		LOOK:
			var v := _last - global_position; human.rotation.y = lerp_angle(human.rotation.y, atan2(-v.x, -v.z), minf(d * 4, 1)); _wait -= d; human.speed = 0.0
			if sense >= 1.0: state = CHASE; _say("g2")
			elif _wait <= 0.0:
				if sense > .2 and v.length() > 2.0: _go(_last, 1.5, d)
				else: state = PATROL; _say("g3")
		CHASE:
			_go(_last, 4.3, d)
			if global_position.distance_to(target.global_position) < 1.35 and not target.locked: caught.emit(); state = SEARCH; _wait = 3.0
			elif sense <= .05: state = SEARCH; _wait = 5.0
		SEARCH:
			_wait -= d; human.speed = 0.0; human.rotation.y += sin(_t * .9) * d * 1.2
			if sense > .5: state = CHASE
			elif _wait <= 0.0: state = PATROL
		ERRAND:
			_et -= d; _stuck += d
			if sense >= 1.0: state = CHASE; _say("g2")
			elif _et > 0.0:
				if _ei < _er.size(): if _go((_er[_ei] as Vector3) + Vector3(0, 0, (get_instance_id() % 3) * .7), 2.3, d) or _stuck > 16.0: _ei += 1; _stuck = 0.0
				if _ei >= _er.size(): human.speed = 0.0; _ei = _er.size()
			else:
				if _ei >= _er.size(): _ei = _er.size() - 1; _stuck = 0.0
				if _ei < 0: state = PATROL
				elif _go(_er[_ei], 1.5, d) or _stuck > 22.0: _ei -= 1; _stuck = 0.0
		RETREAT:
			_wait -= d; if _go(path[0], 2.0, d) or _wait <= 0.0: state = PATROL
	lamp.light_color = Color("ff6a4a") if state == CHASE else (Color("ffd27a") if sense > .3 else Color("fff0d0"))
