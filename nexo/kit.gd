class_name NxKit
extends RefCounted
## Biblioteca de piezas reales (assets/props): acumula instancias por malla, material y sector y las dibuja con MultiMesh.

const ROOT := "res://assets/props/"
static var _src: Dictionary = {} ## modelo -> {nodo: [Mesh, Transform3D]}
static var _fixed: Dictionary = {}
static var bulbs: Array[StandardMaterial3D] = []
var inst: Dictionary = {}
var tris := 0

static func lib(path: String) -> Dictionary:
	if _src.has(path): return _src[path]
	var d: Dictionary = {}; var ps := load(ROOT + path + ".glb") as PackedScene
	if ps == null: push_error("Falta el recurso " + path); _src[path] = d; return d
	var n := ps.instantiate() as Node3D
	for q in n.find_children("*", "MeshInstance3D", true, false):
		var m := q as MeshInstance3D; var x := Transform3D.IDENTITY; var p: Node = m
		while p is Node3D: x = (p as Node3D).transform * x; p = p.get_parent()
		for i in m.mesh.get_surface_count(): m.mesh.surface_set_material(i, _fix(m.mesh.surface_get_material(i)))
		d[String(m.name).strip_edges()] = [m.mesh, x]
	n.free(); _src[path] = d; return d

static func has(path: String) -> bool: return ResourceLoader.exists(ROOT + path + ".glb")

## Modelo completo ajustado a un largo dado (eje mayor en Z) y apoyado en y = 0. Para piezas opcionales de MISSING_ASSETS.md.
static func fitted(path: String, length: float, upright := false) -> Node3D:
	var r := Node3D.new(); var n := node(path); var bb: AABB = n.get_meta("aabb"); var big := bb.size.y if upright else maxf(bb.size.x, bb.size.z); var s := length / maxf(big, .001); if not upright and bb.size.x > bb.size.z: n.rotation.y = PI * .5
	n.scale = Vector3.ONE * s; var c := Basis(Vector3.UP, n.rotation.y) * (Vector3(bb.get_center().x, bb.position.y, bb.get_center().z) * s); n.position = -c; r.add_child(n); return r

static func names(path: String) -> Array: return lib(path).keys()

static func mesh(path: String, node := "") -> Mesh:
	var l := lib(path); if l.is_empty(): return null
	return l[node if node != "" else l.keys()[0]][0]

## Ajusta materiales importados: vidrio con interior, ladrillo teñible por instancia, bombillas controladas por la red.
static func _fix(m: Material) -> Material:
	if m == null: return m
	var k := String(m.resource_name)
	if _fixed.has(k): return _fixed[k]
	var r: Material = m
	if k.contains("facade") and k.contains("glass"): r = NxMats.glass()
	elif k == "modular_chainlink_fence_wire": var w := ShaderMaterial.new(); w.shader = load("res://shaders/wire.gdshader"); r = w
	elif m is StandardMaterial3D:
		var s := m as StandardMaterial3D; s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if k.contains("facade") and (k.ends_with("brick") or k.contains("plaster") or k.contains("trim")): s.vertex_color_use_as_albedo = true
		elif k == "paint": s = car_paint(); r = s
		elif k.begins_with("glass"): s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(.03, .05, .06, .55); s.roughness = .04; s.metallic = .0; s.metallic_specular = .9
		elif k in ["clearlens"]: s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; s.albedo_color = Color(.9, .95, 1, .28); s.roughness = .05
		elif k.begins_with("street_"): s.vertex_color_use_as_albedo = true
		elif k == "chrome": s.metallic = 1.0; s.roughness = .14; s.albedo_color = Color(.78, .8, .82)
		elif k.begins_with("rubber"): s.albedo_color = Color(.022, .022, .024); s.roughness = .82; s.metallic = 0.0
		elif k.begins_with("black"): s.albedo_color = Color(.02, .02, .022); s.roughness = .45
		elif k.begins_with("steel"): s.metallic = .9; s.roughness = .32; s.albedo_color = Color(.55, .57, .6)
		elif k.contains("bulb") or k.ends_with("_light"): s.emission_enabled = true; s.emission = Color("ffc98a"); s.emission_energy_multiplier = 0.0; bulbs.append(s)
		elif k.contains("lea") or k.contains("branch"): s.cull_mode = BaseMaterial3D.CULL_DISABLED; s.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if s.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED else s.transparency; s.alpha_scissor_threshold = .35; s.backlight_enabled = true; s.backlight = Color(.10, .14, .05); s.vertex_color_use_as_albedo = true
	_fixed[k] = r; return r

static func car_paint() -> StandardMaterial3D:
	var c := StandardMaterial3D.new(); c.resource_name = "paint"; c.vertex_color_use_as_albedo = true; c.vertex_color_is_srgb = true; c.metallic = .45; c.metallic_specular = .6; c.roughness = .3; c.clearcoat_enabled = true; c.clearcoat = 1.0; c.clearcoat_roughness = .05; return c

## Coloca una pieza. `mat` sustituye el material de la malla; `far` es la distancia de ocultación (0 = siempre).
func put(path: String, node: String, x: Transform3D, ck: String, col := Color.WHITE, cus := Color(0, 0, 0, 0), mat: Material = null, far := 0.0, shadow := true) -> void:
	var l := lib(path)
	if node == "": node = l.keys()[0] if not l.is_empty() else ""
	if not l.has(node): push_error("Pieza inexistente %s/%s" % [path, node]); return
	var k := "%s|%s|%s|%s|%d" % [path, node, ck, mat.get_instance_id() if mat else 0, int(far)]
	if not inst.has(k): inst[k] = {"m": l[node][0], "b": (l[node][1] as Transform3D).basis, "mat": mat, "far": far, "sh": shadow, "x": [], "c": [], "u": []}
	var e: Dictionary = inst[k]; e.x.append(x * Transform3D(e.b, Vector3.ZERO)); e.c.append(col); e.u.append(cus)

## Coloca un grupo de nodos que empiezan por `prefix`, conservando su posición relativa al nodo `anchor`.
func group(path: String, prefix: String, anchor: String, x: Transform3D, ck: String, far := 0.0) -> void:
	var l := lib(path); if not l.has(anchor): push_error("Sin ancla " + anchor); return
	var inv := Transform3D(Basis.IDENTITY, -(l[anchor][1] as Transform3D).origin)
	for n in l: if (n as String).begins_with(prefix): var q: Transform3D = inv * (l[n][1] as Transform3D); put(path, n, x * Transform3D(Basis.IDENTITY, q.origin), ck, Color.WHITE, Color(0, 0, 0, 0), null, far)

func commit(parent: Node3D) -> void:
	for k in inst:
		var e: Dictionary = inst[k]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = e.m; mm.instance_count = e.x.size()
		for i in e.x.size(): mm.set_instance_transform(i, e.x[i]); mm.set_instance_color(i, e.c[i]); mm.set_instance_custom_data(i, e.u[i])
		var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; if e.mat: mi.material_override = e.mat
		if e.far > 0.0: mi.visibility_range_end = e.far; mi.visibility_range_end_margin = 10.0
		if not e.sh: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.name = (k as String).get_slice("|", 1).validate_node_name() + "__" + (k as String).get_slice("|", 2); parent.add_child(mi)
		for s in (e.m as Mesh).get_surface_count(): var a := (e.m as ArrayMesh).surface_get_array_index_len(s); tris += int(a / 3.0) * e.x.size()
	inst.clear()

## Instancia suelta (objeto interactivo o de interior), con colisión de caja opcional.
static func node(path: String, node_name := "", solid := false) -> Node3D:
	var r := Node3D.new(); var l := lib(path); var bb := AABB(); var first := true
	for n in l:
		if node_name != "" and n != node_name: continue
		var m := MeshInstance3D.new(); m.mesh = l[n][0]; m.transform = l[n][1] if node_name == "" else Transform3D((l[n][1] as Transform3D).basis, Vector3.ZERO); m.name = n; r.add_child(m); var q: AABB = m.transform * m.mesh.get_aabb(); bb = q if first else bb.merge(q); first = false
	r.set_meta("aabb", bb)
	if solid: var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var s := BoxShape3D.new(); s.size = bb.size.max(Vector3.ONE * .1); c.shape = s; c.position = bb.get_center(); b.add_child(c); r.add_child(b)
	return r
