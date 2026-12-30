class_name NxGeo
extends RefCounted
## Geometría procedural: acumula primitivas en una sola malla por material (ArrayMesh vía SurfaceTool).

var st: SurfaceTool
var count := 0

func _init() -> void:
	st = SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)

func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, uv0: Vector2, uv1: Vector2, col := Color.WHITE) -> void:
	# a,b,c,d en sentido horario visto desde fuera (a=sup-izq, b=sup-der, c=inf-der, d=inf-izq)
	var n := (d - a).cross(b - a).normalized(); var t := (b - a).normalized()
	var vs := [a, b, c, a, c, d]
	var us := [uv0, Vector2(uv1.x, uv0.y), uv1, uv0, uv1, Vector2(uv0.x, uv1.y)]
	for i in 6:
		st.set_normal(n); st.set_tangent(Plane(t, 1.0)); st.set_uv(us[i]); st.set_color(col); st.add_vertex(vs[i])
	count += 2

## Caja orientada en Y. uvm = metros por unidad UV; los muros se ajustan a vanos completos.
func box(c: Vector3, s: Vector3, col := Color.WHITE, uvm := 24.0, yaw := 0.0, bottom := false, snap := 0.0) -> void:
	var b := Basis(Vector3.UP, yaw); var h := s * 0.5
	var p := func(x: float, y: float, z: float) -> Vector3: return c + b * Vector3(x * h.x, y * h.y, z * h.z)
	var ux := s.x / uvm; var uz := s.z / uvm; var uy := s.y / uvm
	if snap > 0.0: ux = maxf(1.0, roundf(s.x / snap)) * snap / uvm; uz = maxf(1.0, roundf(s.z / snap)) * snap / uvm; uy = maxf(1.0, roundf(s.y / snap)) * snap / uvm
	quad(p.call(-1, 1, 1), p.call(1, 1, 1), p.call(1, -1, 1), p.call(-1, -1, 1), Vector2.ZERO, Vector2(ux, uy), col)
	quad(p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, -1, -1), p.call(1, -1, -1), Vector2.ZERO, Vector2(ux, uy), col)
	quad(p.call(1, 1, 1), p.call(1, 1, -1), p.call(1, -1, -1), p.call(1, -1, 1), Vector2.ZERO, Vector2(uz, uy), col)
	quad(p.call(-1, 1, -1), p.call(-1, 1, 1), p.call(-1, -1, 1), p.call(-1, -1, -1), Vector2.ZERO, Vector2(uz, uy), col)
	quad(p.call(-1, 1, -1), p.call(1, 1, -1), p.call(1, 1, 1), p.call(-1, 1, 1), Vector2.ZERO, Vector2(ux, uz), col)
	if bottom: quad(p.call(-1, -1, 1), p.call(1, -1, 1), p.call(1, -1, -1), p.call(-1, -1, -1), Vector2.ZERO, Vector2(ux, uz), col)

## Tubo entre dos puntos (radio variable).
func tube(a: Vector3, b: Vector3, r0: float, r1 := -1.0, seg := 8, col := Color.WHITE, uvm := 2.0) -> void:
	if r1 < 0.0: r1 = r0
	var d := (b - a); var l := d.length()
	if l < 0.0001: return
	d /= l; var u := d.cross(Vector3.RIGHT if absf(d.x) < 0.9 else Vector3.FORWARD).normalized(); var v := d.cross(u)
	for i in seg:
		var q0 := TAU * i / seg; var q1 := TAU * (i + 1) / seg
		var n0 := u * cos(q0) + v * sin(q0); var n1 := u * cos(q1) + v * sin(q1)
		var pts := [b + n0 * r1, b + n1 * r1, a + n1 * r0, b + n0 * r1, a + n1 * r0, a + n0 * r0]
		var ns := [n0, n1, n1, n0, n1, n0]
		var us := [Vector2(float(i) / seg, l / uvm), Vector2(float(i + 1) / seg, l / uvm), Vector2(float(i + 1) / seg, 0), Vector2(float(i) / seg, l / uvm), Vector2(float(i + 1) / seg, 0), Vector2(float(i) / seg, 0)]
		# orden según el lado visible
		var flip: bool = (pts[1] - pts[0]).cross(pts[2] - pts[0]).dot(n0 + n1) > 0.0
		for k in ([0, 2, 1, 3, 5, 4] if flip else [0, 1, 2, 3, 4, 5]):
			st.set_normal(ns[k]); st.set_tangent(Plane(d, 1.0)); st.set_uv(us[k]); st.set_color(col); st.add_vertex(pts[k])
	count += seg * 2

func sphere(c: Vector3, r: float, seg := 16, rings := 10, col := Color.WHITE, y_min := -1.0) -> void:
	for j in rings:
		var a0 := lerpf(asin(y_min), PI * 0.5, float(j) / rings); var a1 := lerpf(asin(y_min), PI * 0.5, float(j + 1) / rings)
		for i in seg:
			var q0 := TAU * i / seg; var q1 := TAU * (i + 1) / seg
			var f := func(a: float, q: float) -> Vector3: return Vector3(cos(a) * cos(q), sin(a), cos(a) * sin(q))
			var n := [f.call(a1, q0), f.call(a1, q1), f.call(a0, q1), f.call(a1, q0), f.call(a0, q1), f.call(a0, q0)]
			for k in 6:
				st.set_normal(n[k]); st.set_tangent(Plane(Vector3(-n[k].z, 0, n[k].x + 0.0001).normalized(), 1.0)); st.set_uv(Vector2(float(i) / seg, float(j) / rings) * 4.0); st.set_color(col); st.add_vertex(c + n[k] * r)
	count += seg * rings * 2

func commit(parent: Node3D, mat: Material, node_name: String, shadow := true, layers := 1) -> MeshInstance3D:
	var mi := MeshInstance3D.new(); mi.name = node_name
	if count > 0: mi.mesh = st.commit()
	mi.material_override = mat; mi.layers = layers
	if not shadow: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi); return mi

## Superficie suave por secciones: cada sección es un anillo de puntos.
func loft(rings: Array, col := Color.WHITE, xf := Transform3D.IDENTITY) -> void:
	var m: int = rings[0].size(); var nr := rings.size(); var p := PackedVector3Array(); var n := PackedVector3Array(); n.resize(m * nr)
	for r in rings: for v in r: p.append(xf * (v as Vector3))
	var mid := Vector3.ZERO
	for v in p: mid += v
	mid /= p.size(); var quads: Array = []
	for j in nr - 1:
		for i in m: var a := j * m + i; var b := j * m + (i + 1) % m; quads.append([a, b, b + m, a + m])
	for q in quads:
		var f := (p[q[1]] - p[q[0]]).cross(p[q[3]] - p[q[0]]) + (p[q[3]] - p[q[2]]).cross(p[q[1]] - p[q[2]])
		if f.dot((p[q[0]] + p[q[2]]) * .5 - mid) < 0.0: f = -f
		for k in 4: n[q[k]] += f
	for q in quads:
		var fl: bool = (p[q[1]] - p[q[0]]).cross(p[q[2]] - p[q[0]]).dot(n[q[0]] + n[q[2]]) > 0.0
		for k in ([0, 2, 1, 0, 3, 2] if fl else [0, 1, 2, 0, 2, 3]): var v: Vector3 = p[q[k]]; st.set_normal(n[q[k]].normalized()); st.set_tangent(Plane(xf.basis.z.normalized(), 1.0)); st.set_uv(Vector2(v.x + v.z, v.y)); st.set_color(col); st.add_vertex(v)
	count += quads.size() * 2
