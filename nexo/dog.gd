class_name NxDog
extends MeshInstance3D
## Perro criollo de calle: seis ciclos reales horneados (paso, trote, quieto, sentado, echado, olfatear). Malla CC BY 4.0, ver LICENSES.md.

const COATS := [Color(1, 1, 1, 0), Color(.55, .36, .18, .82), Color(.045, .04, .035, .9), Color(.72, .62, .46, .85), Color(.36, .2, .1, .85), Color(.6, .57, .52, .8)]
static var _m: ArrayMesh
static var _mt: ShaderMaterial
static var cyc: Dictionary = {}
var mode := "quieto"
var speed := 0.0
var _p := 0.0
var _q := 0.0
var _old := "quieto"
var _k := 1.0

static func _load() -> void:
	if _m: return
	var f := FileAccess.open("res://data/dog.bin", FileAccess.READ); var n := f.get_32(); var h: Dictionary = JSON.parse_string(f.get_buffer(n).get_string_from_utf8()); var raw := f.get_buffer(f.get_length() - 4 - n).decompress(int(h.raw), FileAccess.COMPRESSION_DEFLATE); var V := int(h.v); var I := int(h.i); var F := int(h.frames); cyc = h.cycles
	var uf := raw.slice(0, V * 8).to_float32_array(); var ix := raw.slice(V * 8, V * 8 + I * 4).to_int32_array(); var fl := raw.slice(V * 8 + I * 4).to_float32_array(); var im := PackedFloat32Array(); im.resize(V * F * 2 * 3)
	for k in F:
		for i in V * 3: im[k * V * 3 + i] = fl[k * V * 6 + i]; im[(F + k) * V * 3 + i] = fl[k * V * 6 + V * 3 + i]
	var tex := ImageTexture.create_from_image(Image.create_from_data(V, F * 2, false, Image.FORMAT_RGBF, im.to_byte_array())); var ps := PackedVector3Array(); var ns := PackedVector3Array(); var u1 := PackedVector2Array(); var u2 := PackedVector2Array(); var q0 := int(cyc.quieto[0])
	for i in V: var o := (q0 * V + i) * 3; ps.append(Vector3(im[o], im[o + 1], im[o + 2])); o = ((F + q0) * V + i) * 3; ns.append(Vector3(im[o], im[o + 1], im[o + 2])); u1.append(Vector2(uf[i * 2], uf[i * 2 + 1])); u2.append(Vector2(i, 0))
	for t in range(0, I, 3): var s := ix[t + 1]; ix[t + 1] = ix[t + 2]; ix[t + 2] = s # Godot: caras en sentido horario
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = ps; a[Mesh.ARRAY_NORMAL] = ns; a[Mesh.ARRAY_TEX_UV] = u1; a[Mesh.ARRAY_TEX_UV2] = u2; a[Mesh.ARRAY_INDEX] = ix; _m = ArrayMesh.new(); _m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a); _m.custom_aabb = AABB(Vector3(-.4, -.1, -.8), Vector3(.8, 1.1, 1.6))
	_mt = ShaderMaterial.new(); _mt.shader = load("res://shaders/dog.gdshader"); _mt.set_shader_parameter("vat", tex); _mt.set_shader_parameter("fur", load("res://assets/props/street/perro.png")); _mt.set_shader_parameter("frames", F)

func _init(coat := 0, size := 1.0) -> void: _load(); name = "Perro"; mesh = _m; material_override = _mt; scale = Vector3.ONE * size; set_instance_shader_parameter("coat", COATS[coat % COATS.size()])

func _ready() -> void: add_child(NxHuman.contact(Vector3(.5, .4, 1.15)))

func to_mode(m: String) -> void: if m != mode: _old = mode; _q = _p; mode = m; _p = 0.0; _k = 0.0

func _fr(m: String, p: float, w: float) -> Vector4: var c: Array = cyc[m]; var n := int(c[1]); var f := fposmod(p, 1.0) * n; return Vector4(float(c[0]) + float(int(f) % n), float(c[0]) + float((int(f) + 1) % n), f - floorf(f), w)

func step(d: float) -> void:
	var c: Array = cyc[mode]; _p += d * (speed / float(c[2]) / scale.x if float(c[2]) > 0.0 else 1.0 / 2.6); _q += d * .5; _k = minf(1.0, _k + d * 3.5); set_instance_shader_parameter("fa", _fr(_old, _q, 0.0)); set_instance_shader_parameter("fb", _fr(mode, _p, smoothstep(0.0, 1.0, _k)))
