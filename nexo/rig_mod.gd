class_name NxRigMod
extends SkeletonModifier3D
## Capa procedural sobre la captura de movimiento: agachado, IK de pies, IK de manos, mirada y amortiguación al caer.

var crouch := 0.0
var land := 0.0
var lean := 0.0
var foot_ik := false
var exclude: Array[RID] = []
var look_target := Vector3.INF ## punto global que sigue la cabeza
var look_yaw := 0.0
var hands: Array = [null, null] ## Transform3D global objetivo o null [izq, der]
var hand_w := 0.0
var _look := Vector2.ZERO
var _fh := [0.0, 0.0]
var _drop := 0.0
var _hw := 0.0
var hand_now: Array = [Vector3.ZERO, Vector3.ZERO] ## posición global de cada mano ya resuelta
var _hm: Array = [Transform3D.IDENTITY, Transform3D.IDENTITY]
var _id: Dictionary = {}

func _b(n: String) -> int:
	if not _id.has(n): _id[n] = get_skeleton().find_bone("Bip01" if n == "" else "Bip01 " + n)
	return _id[n]

func _rot(sk: Skeleton3D, b: int, r: Basis) -> void: var g := sk.get_bone_global_pose(b); g.basis = r * g.basis; sk.set_bone_global_pose(b, g)

## Dos huesos: dobla la articulación en su plano actual y orienta la cadena al objetivo (espacio del esqueleto).
func _solve(sk: Skeleton3D, a: int, b: int, c: int, target: Vector3, hint: Vector3, keep := true) -> void:
	var A := sk.get_bone_global_pose(a).origin; var B := sk.get_bone_global_pose(b).origin; var ce := sk.get_bone_global_pose(c); var C := ce.origin; var la := A.distance_to(B); var lb := B.distance_to(C); var d := clampf(A.distance_to(target), absf(la - lb) + .01, la + lb - .002)
	var u := (A - B).normalized(); var v := (C - B).normalized(); var ax := u.cross(v)
	if ax.length() < .08: ax = hint
	ax = ax.normalized(); var cur := u.signed_angle_to(v, ax); var want := acos(clampf((la * la + lb * lb - d * d) / (2.0 * la * lb), -1, 1)); _rot(sk, b, Basis(ax, want - cur)); C = sk.get_bone_global_pose(c).origin
	var f := (C - A).normalized(); var t := (target - A).normalized(); var r := f.cross(t)
	if r.length() > .00001: _rot(sk, a, Basis(r.normalized(), f.angle_to(t)))
	if keep: var g := sk.get_bone_global_pose(c); g.basis = ce.basis; sk.set_bone_global_pose(c, g)

func _process_modification_with_delta(dt: float) -> void:
	var sk := get_skeleton()
	if sk == null: return
	land = move_toward(land, 0.0, dt * 1.6); var L := sk.get_bone_global_pose(_b("L Foot")).origin; var R := sk.get_bone_global_pose(_b("R Foot")).origin; var feet := [L, R]; var lo := 0.0
	if foot_ik:
		var sp := sk.get_world_3d().direct_space_state; var gt := sk.global_transform
		for i in 2:
			var w := gt * (feet[i] as Vector3); var q := PhysicsRayQueryParameters3D.create(Vector3(w.x, gt.origin.y + .5, w.z), Vector3(w.x, gt.origin.y - .45, w.z)); q.exclude = exclude; var r := sp.intersect_ray(q); var h := 0.0
			if not r.is_empty(): h = clampf(r.position.y - gt.origin.y, -.35, .4)
			_fh[i] = lerpf(_fh[i], h, minf(dt * 14.0, 1)); lo = minf(lo, _fh[i])
	else: _fh = [move_toward(_fh[0], 0, dt), move_toward(_fh[1], 0, dt)]
	_drop = lerpf(_drop, lo, minf(dt * 12.0, 1)); var sink := crouch * .30 + land * .22 - _drop
	if sink > .003 or absf(_fh[0]) > .003 or absf(_fh[1]) > .003:
		var g := sk.get_bone_global_pose(_b("")); g.origin.y -= sink; g.origin.z -= crouch * .06; sk.set_bone_global_pose(_b(""), g); var i := 0
		for s in ["L", "R"]: _solve(sk, _b(s + " Thigh"), _b(s + " Calf"), _b(s + " Foot"), feet[i] + Vector3(0, _fh[i], 0), Vector3.RIGHT); i += 1
	var ln := crouch * .42 + land * .25 + lean
	if ln > .003: for n in ["Spine", "Spine1", "Spine2"]: _rot(sk, _b(n), Basis(Vector3.RIGHT, ln / 3.0))
	var want := Vector2(look_yaw, 0)
	if look_target.is_finite():
		var h := sk.global_transform.affine_inverse() * look_target - sk.get_bone_global_pose(_b("Head")).origin; var yw := atan2(h.x, h.z)
		if absf(yw) < 1.75: want = Vector2(clampf(yw, -1.15, 1.15), clampf(atan2(h.y - .08, Vector2(h.x, h.z).length()), -.5, .5))
	_look = _look.lerp(want, minf(dt * 5.0, 1))
	if ln > .01 or _look.length() > .005: for q in [["Neck", .4], ["Head", .6]]: _rot(sk, _b(q[0]), Basis(Vector3.UP, _look.x * q[1]) * Basis(Vector3.RIGHT, -(_look.y + ln * .8) * q[1]))
	_hw = move_toward(_hw, hand_w, dt * 2.6)
	if _hw > .01:
		var inv := sk.global_transform.affine_inverse(); var i := 0; var e := _hw * _hw * (3.0 - 2.0 * _hw)
		for s in ["L", "R"]:
			if hands[i] != null: _hm[i] = hands[i]
			var h := _b(s + " Hand"); var cur := sk.get_bone_global_pose(h); var t: Transform3D = inv * (_hm[i] as Transform3D); _solve(sk, _b(s + " UpperArm"), _b(s + " Forearm"), h, cur.origin.lerp(t.origin, e), Vector3(0, 0, 1), true); hand_now[i] = sk.global_transform * sk.get_bone_global_pose(h).origin; i += 1
