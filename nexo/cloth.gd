class_name NxCloth
extends MeshInstance3D
## Tela por integración de Verlet: restricciones estructurales, de corte y de flexión; viento, gravedad y cápsulas de colisión.

var cols: int
var rows: int
var size: Vector2
var wind := Vector3(1.2, 0, 0.6)
var gust := 1.0
var damping := 0.985
var iterations := 4
var anchor: Node3D ## nodo que arrastra los puntos fijos
var anchor_local: PackedVector3Array = []
var capsules: Array = [] ## [Node3D/Callable a, b, radio] en espacio global
var pos: PackedVector3Array = []
var prev: PackedVector3Array = []
var pinned: PackedByteArray = []
var _ca: PackedInt32Array = []
var _cb: PackedInt32Array = []
var _cl: PackedFloat32Array = []
var _uv: PackedVector2Array = []
var _idx: PackedInt32Array = []
var _acc := 0.0
var _t := 0.0

## origin/right/down definen el rectángulo en espacio local del ancla.
func setup(anchor_node: Node3D, origin: Vector3, right: Vector3, down: Vector3, c: int, r: int, pin: Callable, mat: Material) -> void:
	anchor = anchor_node; cols = c; rows = r; size = Vector2(right.length(), down.length()); top_level = true; material_override = mat
	mesh = ArrayMesh.new(); custom_aabb = AABB(Vector3(-900, -20, -900), Vector3(5000, 400, 1800))
	for j in r:
		for i in c:
			var l := origin + right * (float(i) / (c - 1)) + down * (float(j) / (r - 1))
			anchor_local.append(l); pinned.append(1 if pin.call(i, j) else 0); _uv.append(Vector2(float(i) / (c - 1) * size.x, float(j) / (r - 1) * size.y))
	for j in r:
		for i in c:
			var k := j * c + i
			if i + 1 < c: _link(k, k + 1)
			if j + 1 < r: _link(k, k + c)
			if i + 1 < c and j + 1 < r: _link(k, k + c + 1); _link(k + 1, k + c)
			if i + 2 < c: _link(k, k + 2)
			if j + 2 < r: _link(k, k + 2 * c)
			if i + 1 < c and j + 1 < r: _idx.append_array([k, k + 1, k + c + 1, k, k + c + 1, k + c])
	reset()

func _link(a: int, b: int) -> void:
	_ca.append(a); _cb.append(b); _cl.append(anchor_local[a].distance_to(anchor_local[b]))

func reset() -> void:
	pos.clear(); prev.clear(); var t := anchor.global_transform
	for l in anchor_local: pos.append(t * l); prev.append(t * l)
	_build()

func _process(delta: float) -> void:
	if not is_visible_in_tree(): return
	if (anchor.global_transform * anchor_local[0]).distance_to(pos[0]) > .6: reset() # teletransporte: no arrastrar la tela
	_acc = minf(_acc + delta, 0.05)
	while _acc >= 1.0 / 60.0: _step(1.0 / 60.0); _acc -= 1.0 / 60.0
	_build()

func _step(dt: float) -> void:
	_t += dt; var t := anchor.global_transform; var n := pos.size(); var g := Vector3(0, -9.8, 0) * dt * dt
	var caps: Array = []
	for c in capsules: caps.append([(c[0] as Callable).call(), (c[1] as Callable).call(), c[2]])
	for i in n:
		if pinned[i] == 1: pos[i] = t * anchor_local[i]; prev[i] = pos[i]; continue
		var p := pos[i]; var w := gust * (0.55 + 0.45 * sin(_t * 1.7 + p.z * 0.8 + p.x * 0.5) + 0.35 * sin(_t * 4.3 + p.y * 2.1 + p.x))
		var v := (p - prev[i]) * damping; prev[i] = p; pos[i] = p + v + g + wind * w * dt * dt * 6.0
	for it in iterations:
		for k in _ca.size():
			var a := _ca[k]; var b := _cb[k]; var pa := pos[a]; var pb := pos[b]; var d := pb - pa; var l := d.length()
			if l < 0.00001: continue
			var wa := 1 - pinned[a]; var wb := 1 - pinned[b]
			if wa + wb == 0: continue
			var e := d * ((l - _cl[k]) / l / (wa + wb)); pos[a] = pa + e * wa; pos[b] = pb - e * wb
	for c in caps:
		var ca: Vector3 = c[0]; var ab: Vector3 = c[1] - ca; var ll := maxf(ab.length_squared(), 0.0001); var r: float = c[2]
		for i in n:
			if pinned[i] == 1: continue
			var q := ca + ab * clampf((pos[i] - ca).dot(ab) / ll, 0.0, 1.0); var d := pos[i] - q; var dl := d.length()
			if dl < r and dl > 0.0001: pos[i] = q + d * (r / dl)

func _build() -> void:
	var nr := PackedVector3Array(); nr.resize(pos.size()); var tg := PackedFloat32Array(); tg.resize(pos.size() * 4)
	for j in rows:
		for i in cols:
			var k := j * cols + i
			var dx := pos[j * cols + mini(i + 1, cols - 1)] - pos[j * cols + maxi(i - 1, 0)]; var dy := pos[mini(j + 1, rows - 1) * cols + i] - pos[maxi(j - 1, 0) * cols + i]
			nr[k] = dy.cross(dx).normalized(); dx = dx.normalized(); tg[k * 4] = dx.x; tg[k * 4 + 1] = dx.y; tg[k * 4 + 2] = dx.z; tg[k * 4 + 3] = 1.0
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = pos; a[Mesh.ARRAY_NORMAL] = nr; a[Mesh.ARRAY_TANGENT] = tg; a[Mesh.ARRAY_TEX_UV] = _uv; a[Mesh.ARRAY_INDEX] = _idx
	var am := mesh as ArrayMesh; am.clear_surfaces(); am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	global_transform = Transform3D.IDENTITY

func max_stretch() -> float:
	var m := 0.0
	for k in _ca.size(): m = maxf(m, pos[_ca[k]].distance_to(pos[_cb[k]]) / _cl[k])
	return m
