class_name NxFaca
extends NxCity
## Facatativá real: manzanas, vías y plantas de OpenStreetMap (data/facatativa.json). Las fachadas se componen con piezas colombianas propias.

const GH := 3.3 ## altura del primer piso
const UH := 2.75 ## altura de los demás
const HOLE := {"shutter": [2.4, 0.0, 2.5], "shop": [2.4, 0.0, 2.5], "door": [1.0, 0.0, 2.15], "win": [1.6, 1.0, 2.2], "wins": [1.1, 1.1, 2.1], "winl": [2.2, .95, 2.25], "dw": [1.6, 0.0, 2.7], "wc": [1.1, .55, 2.4], "wb": [1.2, 0.02, 2.3]}
const SHOPS := ["DROGUERÍA", "PANADERÍA", "MISCELÁNEA", "CALZADO", "CELULARES", "FRUTAS Y VERDURAS", "CARNES", "PELUQUERÍA", "PAPELERÍA", "COMIDAS RÁPIDAS", "CAFETERÍA", "VARIEDADES", "FERRETERÍA", "ÓPTICA", "ROPA", "REPUESTOS", "ASADERO", "HELADERÍA", "JOYERÍA", "TELAS", "SUPERMERCADO", "VETERINARIA", "FLORISTERÍA", "RESTAURANTE"]
const PAINTS := ["f1ead8", "e9d9b6", "d9e2dc", "efc9a4", "c9d6e2", "f4f1ea", "e3b98a", "d8cfc0", "b9cfc0", "efe0c4"]
const FASCIA := ["b3261e", "1d4f91", "e0a21a", "1f7a45", "f2f0ea", "d4581f", "5b2a86", "0f6f78", "202427", "c21f5b"]
static var D: Dictionary = {}
var blocks: Array = []
var town: Array = [] ## polígonos de edificios
var road_net: Array = []
var loop: PackedVector2Array = []
var strolls: Array = [] ## recorridos de peatones

static func data() -> Dictionary:
	if D.is_empty():
		D = JSON.parse_string(FileAccess.get_file_as_string("res://data/facatativa.json"))
		for b in D.buildings: b["v"] = pv(b.p)
		D["bv"] = D.blocks.map(func(q: Array) -> PackedVector2Array: return pv(q))
	return D

static func pv(a: Array) -> PackedVector2Array:
	var r := PackedVector2Array(); for q in a: r.append(Vector2(q[0], q[1]))
	return r

static func rects() -> Array: return data().buildings.map(func(b: Dictionary) -> Rect2: return bounds(b.v))

static func bounds(v: PackedVector2Array) -> Rect2:
	var r := Rect2(v[0], Vector2.ZERO); for q in v: r = r.expand(q)
	return r

static var _nav: AStar2D
static var _seg: Array = []

## Ruta más corta por las vías reales y las calles peatonales.
static func route(a: Vector2, b: Vector2) -> PackedVector2Array:
	if _nav == null:
		var d := data(); _nav = AStar2D.new(); var lines: Array = d.roads.map(func(r: Dictionary) -> PackedVector2Array: return pv(r.p)) + d.peds.map(func(q: Array) -> PackedVector2Array: return pv(q)); var av := PackedVector2Array([Vector2(0, -430)]); var zs: Array = d.crosses.duplicate(); zs.append(-71.0); zs.sort(); for z in zs: av.append(Vector2(0, z))
		av.append(Vector2(0, 245)); lines.append(av); lines.append(PackedVector2Array([Vector2(0, -71), pv(d.peds[0])[0]]))
		var id := func(p: Vector2) -> int:
			for k in _nav.get_point_ids(): if _nav.get_point_position(k).distance_to(p) < 5.0: return k
			var n := _nav.get_point_count(); _nav.add_point(n, p); return n
		for l in lines: for i in l.size() - 1: var x: int = id.call(l[i]); var y: int = id.call(l[i + 1]); if x != y: _nav.connect_points(x, y); _seg.append([x, y])
	var near := func(p: Vector2) -> Array:
		var best: Array = []; var bd := INF
		for s in _seg: var q := Geometry2D.get_closest_point_to_segment(p, _nav.get_point_position(s[0]), _nav.get_point_position(s[1])); if q.distance_to(p) < bd: bd = q.distance_to(p); best = [q, s[0], s[1]]
		return best
	var A: Array = near.call(a); var B: Array = near.call(b); if [A[1], A[2]] == [B[1], B[2]]: return PackedVector2Array([a, A[0], B[0], b])
	var bl := INF; var bp := PackedVector2Array()
	for i in [1, 2]:
		for j in [1, 2]:
			var p := _nav.get_point_path(A[i], B[j]); if p.is_empty(): continue
			var full := PackedVector2Array([a, A[0]]) + p + PackedVector2Array([B[0], b]); var l := 0.0; for k in full.size() - 1: l += full[k].distance_to(full[k + 1])
			if l < bl: bl = l; bp = full
	return bp if not bp.is_empty() else PackedVector2Array([a, b])

func in_block(p: Vector2) -> bool:
	for b in blocks: if Geometry2D.is_point_in_polygon(p, b): return true
	return false

func in_house(p: Vector2, m := .0) -> bool:
	for b in town:
		if Geometry2D.is_point_in_polygon(p, b): return true
		if m > 0.0: for i in b.size(): if Geometry2D.get_closest_point_to_segment(p, b[i], b[(i + 1) % b.size()]).distance_to(p) < m: return true
	return false

func _ready() -> void:
	var d := data(); rng.seed = 1600; blocks = d.bv; town = d.buildings.map(func(b: Dictionary) -> PackedVector2Array: return b.v); crosses = d.crosses.map(func(q: float) -> float: return q)
	for r in d.roads: road_net.append({"n": r.n, "w": r.w, "p": pv(r.p)})
	loop = pv(d.loops[0]); _parts(); _ground(); _blocks(d); var i := 0
	for b in d.buildings: _house_co(b, i); i += 1
	for w in d.walls: _muro(Vector3(w[0], .16, w[1]), Vector3(w[2], .16, w[3]))
	_avenue(); _posts(); _plates(); _parking(); _plaza_real(pv(d.park)); _cathedral(pv(d.church)); _rail(); _relay_co()
	_ck = "hito"; _slope("Sabana1", 1, 330, 900, 95.0, 40.0, "tropical_ground/leafy_grass", 220, 1.4); _slope("Sabana-1", -1, 120, 700, 80.0, 38.0, "tropical_ground/leafy_grass", 300, 1.5); _ends()
	_casa(); kit.commit(self); _commit()

# --- utilidades de malla ----------------------------------------------------------
func _poly(k: String, v: PackedVector2Array, y: float, col := Color.WHITE) -> void:
	var g := geo(k); var ix := Geometry2D.triangulate_polygon(v)
	for t in range(0, ix.size(), 3):
		var a := v[ix[t]]; var b := v[ix[t + 1]]; var c := v[ix[t + 2]]; if (b - a).cross(c - a) < 0.0: var s := b; b = c; c = s
		for q in [a, b, c]: g.st.set_normal(Vector3.UP); g.st.set_tangent(Plane(Vector3.RIGHT, 1.0)); g.st.set_uv(q * .25); g.st.set_color(col); g.st.add_vertex(Vector3(q.x, y, q.y))
		g.count += 1

## Paño vertical entre x0-x1 (hacia la derecha del observador) e y0-y1.
func _pane(g: NxGeo, o: Vector3, rt: Vector3, x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
	if x1 - x0 < .01 or y1 - y0 < .01: return
	var u := Vector3.UP; g.quad(o + rt * x0 + u * y1, o + rt * x1 + u * y1, o + rt * x1 + u * y0, o + rt * x0 + u * y0, Vector2(x0, -y1), Vector2(x1, -y0), col)

func _box(k: String, o: Vector3, rt: Vector3, n: Vector3, c: Vector3, s: Vector3, col := Color.WHITE, bottom := true) -> void: geo(k).box(o + rt * c.x + Vector3.UP * c.y + n * c.z, s, col, 1.0, atan2(-rt.z, rt.x), bottom)

func _prism(v: PackedVector2Array, y0: float, y1: float, body: StaticBody3D) -> void:
	for q in Geometry2D.decompose_polygon_in_convex(v):
		var pts := PackedVector3Array(); for p in q: pts.append(Vector3(p.x, y0, p.y)); pts.append(Vector3(p.x, y1, p.y))
		var s := ConvexPolygonShape3D.new(); s.points = pts; var c := CollisionShape3D.new(); c.shape = s; body.add_child(c)

func _body(nm: String) -> StaticBody3D: var b := StaticBody3D.new(); b.name = nm; add_child(b); return b

# --- piezas ------------------------------------------------------------------------
static func _mesh(parts: Array) -> Array:
	var m := ArrayMesh.new()
	for p in parts: (p[1] as NxGeo).st.commit(m); m.surface_set_material(m.get_surface_count() - 1, p[0])
	return [m, Transform3D.IDENTITY]

static func _parts() -> void:
	if NxKit._src.has("co"): return
	var alum := StandardMaterial3D.new(); alum.albedo_color = Color("b9bec0"); alum.metallic = .55; alum.roughness = .42
	var iron := StandardMaterial3D.new(); iron.vertex_color_use_as_albedo = true; iron.roughness = .5; iron.metallic = .1
	var wood := NxMats.real("wood/weathered_brown_planks", 1.4, Color("8a5a38"), .8, true); var stone := NxMats.real("concrete/concrete_wall_008", 2.0, Color("dcd8cf"), .9); var shut := NxMats.real("metal/painted_metal_shutter", 2.6, Color(1.5, 1.5, 1.5), .9, true); var glass := NxMats.glass(); var L: Dictionary = {}
	for e in [["win", 1.6, 1.0, 2.2], ["wins", 1.1, 1.1, 2.1], ["winl", 2.2, .95, 2.25]]: # ventana corrediza de aluminio con alfajía
		var w: float = e[1]; var y0: float = e[2]; var y1: float = e[3]; var a := NxGeo.new(); var s := NxGeo.new(); var g := NxGeo.new(); var c := (y0 + y1) * .5; var h := y1 - y0
		for q in [-1, 1]: a.box(Vector3(-1.5 + q * (w * .5 - .025), c, -.08), Vector3(.05, h, .09), Color.WHITE, 1.0, 0, true); a.box(Vector3(-1.5, c + q * (h * .5 - .025), -.08), Vector3(w, .05, .09), Color.WHITE, 1.0, 0, true)
		a.box(Vector3(-1.5, c, -.065), Vector3(.055, h, .05), Color.WHITE, 1.0, 0, true); if w > 2.0: for q in [-1, 1]: a.box(Vector3(-1.5 + q * w * .25, c, -.09), Vector3(.03, h, .03), Color.WHITE, 1.0, 0, true)
		s.box(Vector3(-1.5, y0 - .05, .0), Vector3(w + .16, .09, .26), Color.WHITE, 1.0, 0, true)
		g.quad(Vector3(-1.5 - w * .5, y1, -.10), Vector3(-1.5 + w * .5, y1, -.10), Vector3(-1.5 + w * .5, y0, -.10), Vector3(-1.5 - w * .5, y0, -.10), Vector2.ZERO, Vector2.ONE); L[e[0]] = _mesh([[alum, a], [stone, s], [glass, g]])
		var r := NxGeo.new(); var k := int(w / .13)
		for i in k + 1: r.tube(Vector3(-1.5 - w * .5 + i * w / k, y0 - .02, .035), Vector3(-1.5 - w * .5 + i * w / k, y1 + .02, .035), .0085, .0085, 5)
		for y in [y0 + .1, c, y1 - .1]: r.box(Vector3(-1.5, y, .035), Vector3(w + .06, .028, .012), Color.WHITE, 1.0, 0, true)
		for i in range(0, k, 2): r.sphere(Vector3(-1.5 - w * .5 + (i + .5) * w / k, c, .035), .026, 6, 4)
		L["reja_" + str(e[0])] = _mesh([[iron, r]])
	var sh := NxGeo.new(); var sr := NxGeo.new(); sh.quad(Vector3(-2.7, 2.5, -.12), Vector3(-.3, 2.5, -.12), Vector3(-.3, 0, -.12), Vector3(-2.7, 0, -.12), Vector2.ZERO, Vector2.ONE)
	for q in [-2.67, -.33]: sr.box(Vector3(q, 1.25, -.06), Vector3(.07, 2.5, .12), Color.WHITE, 1.0, 0, true)
	sr.box(Vector3(-1.5, .06, -.09), Vector3(2.34, .1, .06), Color.WHITE, 1.0, 0, true); for q in [-2.1, -.9]: sr.box(Vector3(q, .16, -.05), Vector3(.12, .09, .05), Color.WHITE, 1.0, 0, true)
	L["shutter"] = _mesh([[shut, sh], [alum, sr]])
	var sg := NxGeo.new(); var sf := NxGeo.new(); var roll := NxGeo.new(); sg.quad(Vector3(-2.7, 2.5, -.30), Vector3(-.3, 2.5, -.30), Vector3(-.3, 0, -.30), Vector3(-2.7, 0, -.30), Vector2.ZERO, Vector2.ONE)
	for q in [-2.67, -1.9, -1.1, -.33]: sf.box(Vector3(q, 1.25, -.26), Vector3(.05, 2.5, .06), Color.WHITE, 1.0, 0, true)
	for y in [.05, 2.1, 2.46]: sf.box(Vector3(-1.5, y, -.26), Vector3(2.34, .06, .06), Color.WHITE, 1.0, 0, true)
	roll.quad(Vector3(-2.7, 2.5, -.12), Vector3(-.3, 2.5, -.12), Vector3(-.3, 2.24, -.12), Vector3(-2.7, 2.24, -.12), Vector2.ZERO, Vector2.ONE); L["shop"] = _mesh([[glass, sg], [alum, sf], [shut, roll]])
	var dm := NxGeo.new(); dm.box(Vector3(-1.5, 1.07, -.09), Vector3(1.0, 2.15, .05), Color.WHITE, 1.0, 0, true); for y in [.5, 1.05]: dm.box(Vector3(-1.5, y, -.055), Vector3(.74, .42, .03), Color(.86, .86, .86), 1.0, 0, true)
	for i in 6: dm.box(Vector3(-1.82 + i * .13, 1.66, -.05), Vector3(.016, .56, .02), Color(.75, .75, .75), 1.0, 0, true)
	for q in [-1, 1]: dm.box(Vector3(-1.5 + q * .48, 1.07, -.05), Vector3(.05, 2.15, .08), Color(.8, .8, .8), 1.0, 0, true)
	dm.sphere(Vector3(-1.12, 1.02, -.02), .035, 8, 5, Color(.5, .5, .45)); L["door"] = _mesh([[iron, dm]])
	for e in [["dw", 1.6, 0.0, 2.7], ["wc", 1.1, .55, 2.4], ["wb", 1.2, .02, 2.3]]: # carpintería colonial: marco, dos hojas con tableros y vidrio
		var w: float = e[1]; var y0: float = e[2]; var y1: float = e[3]; var h := y1 - y0; var wd := NxGeo.new(); var st := NxGeo.new(); var g := NxGeo.new(); var door: bool = e[0] == "dw"
		for q in [-1, 1]:
			st.box(Vector3(-1.5 + q * (w * .5 + .07), (y0 + y1) * .5, .02), Vector3(.14, h + .1, .1), Color.WHITE, 1.0, 0, true); wd.box(Vector3(-1.5 + q * (w * .5 - .04), (y0 + y1) * .5, -.07), Vector3(.08, h, .12), Color.WHITE, 1.0, 0, true); var cx: float = -1.5 + q * w * .25
			for x in [cx - w * .2, cx + w * .2]: wd.box(Vector3(x, (y0 + y1) * .5, -.09), Vector3(.07, h, .05), Color.WHITE, 1.0, 0, true)
			for f in [0.02, .36, .98]: wd.box(Vector3(cx, y0 + h * f, -.09), Vector3(w * .44, .08, .05), Color.WHITE, 1.0, 0, true)
			wd.box(Vector3(cx, y0 + h * (.5 if door else .19), -.105), Vector3(w * .38, h * (.96 if door else .32), .03), Color(.82, .82, .82), 1.0, 0, true)
			if door: for f in [.18, .5, .82]: wd.box(Vector3(cx, y0 + h * f, -.075), Vector3(w * .28, h * .2, .03), Color(.92, .92, .92), 1.0, 0, true)
			else: wd.box(Vector3(cx, y0 + h * .67, -.085), Vector3(.03, h * .6, .03), Color.WHITE, 1.0, 0, true); wd.box(Vector3(cx, y0 + h * .67, -.085), Vector3(w * .4, .03, .03), Color.WHITE, 1.0, 0, true)
		st.box(Vector3(-1.5, y1 + .09, .03), Vector3(w + .4, .16, .14), Color.WHITE, 1.0, 0, true); if y0 > .1: st.box(Vector3(-1.5, y0 - .06, .04), Vector3(w + .36, .1, .2), Color.WHITE, 1.0, 0, true)
		var arr: Array = [[wood, wd], [stone, st]]; if not door: g.quad(Vector3(-1.5 - w * .5, y1, -.11), Vector3(-1.5 + w * .5, y1, -.11), Vector3(-1.5 + w * .5, y0 + h * .36, -.11), Vector3(-1.5 - w * .5, y0 + h * .36, -.11), Vector2.ZERO, Vector2.ONE); arr.append([glass, g])
		L[e[0]] = _mesh(arr)
	var bw := NxGeo.new(); var bt := NxGeo.new() # balcón de madera de la plaza
	bw.box(Vector3(-1.5, -.05, .48), Vector3(3.0, .08, .98), Color.WHITE, 1.0, 0, true); for x in [-2.8, -1.5, -.2]: bw.box(Vector3(x, -.17, .4), Vector3(.1, .15, .8), Color.WHITE, 1.0, 0, true); bw.box(Vector3(x, 1.2, .92), Vector3(.09, 2.4, .09), Color.WHITE, 1.0, 0, true)
	for y in [.1, .95]: bw.box(Vector3(-1.5, y, .92), Vector3(3.0, .07, .07), Color.WHITE, 1.0, 0, true)
	for i in 17: var x := -2.9 + i * .175; bw.tube(Vector3(x, .13, .92), Vector3(x, .5, .92), .016, .03, 6); bw.tube(Vector3(x, .5, .92), Vector3(x, .92, .92), .03, .016, 6)
	bw.box(Vector3(-1.5, 2.36, .92), Vector3(3.0, .1, .1), Color.WHITE, 1.0, 0, true); L["balw"] = _mesh([[wood, bw]])
	var bc := NxGeo.new(); var bi := NxGeo.new(); bc.box(Vector3(-1.5, -.07, .42), Vector3(2.6, .14, .84), Color.WHITE, 1.0, 0, true)
	for i in 21: bi.tube(Vector3(-2.76 + i * .126, 0, .8), Vector3(-2.76 + i * .126, .95, .8), .009, .009, 5)
	for q in [-2.76, -.24]: for i in 5: bi.tube(Vector3(q, 0, .1 + i * .15), Vector3(q, .95, .1 + i * .15), .009, .009, 5)
	bi.box(Vector3(-1.5, .97, .8), Vector3(2.58, .05, .05), Color.WHITE, 1.0, 0, true); for q in [-2.76, -.24]: bi.box(Vector3(q, .97, .42), Vector3(.05, .05, .78), Color.WHITE, 1.0, 0, true)
	L["balc"] = _mesh([[stone, bc], [iron, bi]])
	var sl := NxGeo.new(); sl.box(Vector3(0, .07, 0), Vector3(2.5, .14, .24)); L["sleeper"] = _mesh([[wood, sl]]); NxKit._src["co"] = L

func _mat(k: String) -> Material:
	match k:
		"w_plaster": return NxMats.real("plaster/painted_plaster_wall", 3.2, Color(1.08, 1.08, 1.08), .95, true)
		"w_stucco": return NxMats.real("plaster/white_stucco", 2.8, Color(1.1, 1.08, 1.02), .95, true)
		"w_brick": return NxMats.real("brick/brick_wall_006", 2.7, Color(1.0, .97, .92), .95, true)
		"w_dirty": return NxMats.real("plaster/plastered_wall_02", 3.4, Color.WHITE, .95, true)
		"roofc": var q := NxMats.real("concrete/concrete_wall_003", 5.0, Color("8d8a84"), 1.0).duplicate() as StandardMaterial3D; q.roughness_texture = null; q.roughness = 1.0; q.metallic_specular = .1; return q
		"zinc": return NxMats.real("metal/corrugated_iron_02", 2.2, Color("b4b6b4"), .9, true)
		"ashlar": return NxMats.real("stone/large_sandstone_blocks_01", 2.6, Color(1.25, 1.12, 1.02), .95, true)
		"trimstone": return NxMats.real("concrete/concrete_wall_008", 2.6, Color(1.26, 1.1, 1.0), .95, true)
		"plaza": return NxMats.real("sidewalk/concrete_pavers_02", 3.2, Color(1.02, 1.04, 1.08), .9)
		"soffit": return NxMats.real("concrete/concrete_wall_003", 3.0, Color("b9b6ae"), .95, true)
		"rail": return NxMats.real("metal/rusty_metal_02", 1.2, Color("8d7a6c"), .6)
		"ballast": return NxMats.real("tropical_ground/brown_mud_leaves_01", 1.3, Color("9b968f"), 1.0)
		"paint": var p := _flat(Color("cfcabb"), .7); return p
		"plate": return _flat(Color("0f6b3a"), .5)
		"bronze": var b := StandardMaterial3D.new(); b.albedo_color = Color("4a3b26"); b.metallic = .85; b.roughness = .42; return b
		"tankk": return _flat(Color.WHITE, .42)
		"fascia": return _flat(Color.WHITE, .38)
	return super(k)

# --- suelo ---------------------------------------------------------------------------
func _blocks(d: Dictionary) -> void:
	var body := _body("Andenes") if colliders else null; var i := 0
	for v in blocks:
		var west: bool = bounds(v).get_center().x < 0.0; _ck = "b%d" % i; i += 1; _poly("grass" if west else "walk", v, .16)
		if body: _prism(v, 0.0, .16, body)
		if not west: for q in Geometry2D.offset_polygon(v, -7.0): _poly("grass", q, .164)
		for q in v.size(): var a: Vector2 = v[q]; var b: Vector2 = v[(q + 1) % v.size()]; var c := (a + b) * .5; var l := a.distance_to(b); if l > .05: geo("curb").box(Vector3(c.x, .09, c.y), Vector3(l + .04, .19, .16), Color.WHITE, 2.0, atan2(-(b.y - a.y), b.x - a.x))
		if west: var r := bounds(v); geo("walk").box(Vector3(-hw - 1.7, .1, r.get_center().y), Vector3(3.2, .17, r.size.y - 1.0), Color.WHITE, 3.0)
	_ck = "pea"
	for q in d.peds: # calles peatonales en adoquín
		var a := Vector3(q[0][0], .165, q[0][1]); var b := Vector3(q[1][0], .165, q[1][1]); var y := a - b; geo("plaza").box((a + b) * .5, Vector3(y.length(), .03, 6.6), Color.WHITE, 3.0, atan2(-y.z, y.x)); var t := y.normalized(); var s := Vector3(-t.z, 0, t.x)
		for k in range(4, int(y.length()) - 3, 9): var p := b + t * k; if k % 2 == 0: _bench(p + s * 2.3, atan2(t.x, t.z) + PI * .5)
		for e in [a - t * 1.0, b + t * 1.0]: for k in 4: var p: Vector3 = e + s * (-2.7 + k * 1.8); geo("steel").tube(p, p + Vector3(0, .8, 0), .06, .055, 10); geo("steel").sphere(p + Vector3(0, .82, 0), .065, 10, 5); _collide(p + Vector3(0, .4, 0), Vector3(.13, .8, .13))

func _ends() -> void:
	for q in [Rect2(292, -1100, 900, 2000), Rect2(11.2, -1100, 280.8, 668), Rect2(11.2, 246, 280.8, 654), Rect2(-1000, -1100, 938, 2000), Rect2(-62, -1100, 50.8, 668), Rect2(-62, 246, 50.8, 654)]: _poly("grass", PackedVector2Array([q.position, Vector2(q.end.x, q.position.y), q.end, Vector2(q.position.x, q.end.y)]), .09)
	for q in [[Vector3(115, 4, -434), Vector3(420, 9, 1)], [Vector3(115, 4, 248), Vector3(420, 9, 1)], [Vector3(294, 4, -90), Vector3(1, 9, 700)], [Vector3(-64, 4, -90), Vector3(1, 9, 700)]]: _collide(q[0], q[1])

# --- edificios -------------------------------------------------------------------------
func _h(f: int) -> float: return GH + UH * (f - 1)

func _house_co(b: Dictionary, idx: int) -> void:
	var v: PackedVector2Array = b.v; var r := bounds(v); var c2 := r.get_center(); _ck = "h%d_%d" % [int(c2.x / 70.0), int(floor(c2.y / 70.0))]; var f := int(b.f); var st: String = b.s; var h := _h(f); var y := .16; var rr := rng
	var rep := st == "rep"; var wk: String = "w_stucco" if rep else (["w_plaster", "w_plaster", "w_brick", "w_brick", "w_dirty"][rr.randi() % 5] if st != "taller" else "w_plaster"); var tint := Color("f6f1e4") if rep else Color(str(PAINTS[rr.randi() % PAINTS.size()])); if wk == "w_brick": tint = Color.WHITE * rr.randf_range(.82, 1.05)
	tint.a = 1.0; if st == "taller": tint = Color("e8cf9a")
	if colliders and st != "": var bd := _body("Casa%d" % idx); _prism(v, 0, h + .3, bd)
	if h > 5.0: _occlude(Vector3(c2.x, h * .5, c2.y), Vector3(r.size.x * .6, h - .6, r.size.y * .6))
	footprints.append(r); var front := -1; var gk := "w_brick" if not rep else "w_stucco"
	for i in v.size():
		var a := v[i]; var c := v[(i + 1) % v.size()]; var L := a.distance_to(c); if L < .05: continue
		var t := (c - a) / L; var n := Vector3(t.y, 0, -t.x); var rt := Vector3(-t.x, 0, -t.y); var o := Vector3(c.x, y, c.y); var e := int(b.e[i])
		if e == 2 and L > 2.0: _face(o, rt, n, L, f, st, wk, tint, b, front < 0); front = i if front < 0 else front
		else: _pane(geo(gk), o, rt, 0, L, 0, h, tint if rep else Color.WHITE * .92)
		if e == 1 and st != "int" and L > 4.0: for j in f: var p := o + rt * (L * .5 + 1.5) + Vector3.UP * (0.0 if j == 0 else GH + UH * (j - 1)); _put("wins", p + n * .13, rt, n)
	# cubierta
	var tiled := rep or (f <= 2 and st in ["com", "int"] and v.size() == 4 and rr.randf() < .5)
	if v.size() == 4 and tiled: _gable(v, maxi(front, 0), y + h, "tile" if rep or rr.randf() < .35 else "zinc", gk, tint if rep else Color.WHITE * .92)
	else:
		_poly("roofc", v, y + h + .02); var ph := .75 if f > 1 else .5
		for i in v.size():
			var a := v[i]; var c := v[(i + 1) % v.size()]; var L := a.distance_to(c); if L < .3: continue
			var t := (c - a) / L; var n := Vector3(t.y, 0, -t.x); var m := (a + c) * .5; geo(wk).box(Vector3(m.x, y + h + ph * .5, m.y) - n * .08, Vector3(L, ph, .16), tint, 1.0, atan2(-t.y, t.x)); geo("soffit").box(Vector3(m.x, y + h + ph + .03, m.y) - n * .08, Vector3(L + .06, .06, .24), Color.WHITE, 1.0, atan2(-t.y, t.x))
		var q := _inside(v)
		if q.x < INF:
			var g := geo("tankk"); var bl := rr.randf() < .5; g.loft([_disc(.5, .78), _disc(.6, .85), _disc(1.5, .88), _disc(1.8, .8), _disc(2.05, .5), _disc(2.1, .2), _disc(2.2, .18)], Color("10161a") if bl else Color("23507a"), Transform3D(Basis.IDENTITY, Vector3(q.x, y + h, q.y))); geo("soffit").box(Vector3(q.x, y + h + .25, q.y), Vector3(1.9, .5, 1.9))
			if rr.randf() < .5: for k in 5: var w := v[k % v.size()].lerp(q, .12); geo("rail").tube(Vector3(w.x + k * .1, y + h, w.y), Vector3(w.x + k * .1, y + h + 1.5, w.y), .012, .012, 4) # varillas de espera
	if str(b.n) != "" and front >= 0 and st != "taller":
		var a := v[front]; var c := v[(front + 1) % v.size()]; var t := (c - a).normalized(); var n := Vector3(t.y, 0, -t.x); var m := (a + c) * .5; _label(str(b.n), Vector3(m.x, y + GH - .28, m.y) + n * .10, n, .0052, Color("2b2118"), false)
		if str(b.n).begins_with("ALCALD"): for k in 3: _flag(Vector3(m.x, y + h * .62, m.y) + n * .2 + Vector3(-t.x, 0, -t.y) * (k - 1) * 2.4, n, k)

func _inside(v: PackedVector2Array) -> Vector2:
	for k in 12: var r := bounds(v); var p := r.position + r.size * Vector2(rng.randf_range(.2, .8), rng.randf_range(.2, .8)); if Geometry2D.is_point_in_polygon(p, v) and Geometry2D.is_point_in_polygon(p + Vector2(1, 1), v) and Geometry2D.is_point_in_polygon(p - Vector2(1, 1), v): return p
	return Vector2(INF, INF)

func _put(part: String, p: Vector3, rt: Vector3, n: Vector3, col := Color.WHITE, kind := 0.0, lit := -1.0, far := 0.0) -> void: kit.put("co", part, Transform3D(Basis(rt, Vector3.UP, n), p), _ck, col, Color((1.0 if rng.randf() < float(spec.lit) else 0.0) if lit < 0.0 else lit, rng.randf(), kind, (district(p) + .5) / 4.0), null, far)

## Fachada a la calle. `o` = esquina inferior izquierda vista desde la calle.
func _face(o: Vector3, rt: Vector3, n: Vector3, L: float, f: int, st: String, wk: String, tint: Color, b: Dictionary, main: bool) -> void:
	var rep := st == "rep"; var bays := maxi(1, roundi(L / (3.2 if rep else 3.0))); var bw := L / bays; var ov := .6 if st == "com" and f > 1 and rng.randf() < .4 else 0.0; var top := geo(wk); var gk := wk if rng.randf() < .55 or rep else "w_plaster"; var gt := tint if gk == wk else Color(str(PAINTS[rng.randi() % PAINTS.size()])); var low := geo(gk)
	var iron := Color("e9ebea") if rng.randf() < .45 else Color("15181a"); var wood: Color = [Color(1, 1, 1), Color(.55, .8, .62), Color(.62, .5, .42), Color(.5, .68, .85)][int(b.f + b.p.size() + int(L)) % 4] if rep else Color.WHITE; var wp: String = ["win", "winl", "wins"][rng.randi() % 3]; var fas := Color.BLACK; var open_left := 0; var alc: bool = str(b.n).begins_with("ALCALD")
	for j in f:
		var y0 := 0.0 if j == 0 else GH + UH * (j - 1); var fh := GH if j == 0 else UH; var oo := o + n * (ov if j > 0 else 0.0) + Vector3.UP * y0; var g := low if j == 0 else top; var col := gt if j == 0 else tint
		for i in bays:
			var x0 := i * bw; var cx := x0 + bw * .5; var part := ""; var q := rng.randf()
			if st == "taller": part = "" if j == 0 else "winl"
			elif rep:
				if j == 0: part = "dw" if (i == bays / 2 or i % 4 == 1) else "wc"
				else: part = "wb"
			elif j == 0:
				if bw < 2.55: part = "door" if q < .5 else "wins"
				else: part = "shutter" if q < .56 else ("shop" if q < .74 else ("door" if q < .87 else "win"))
			else: part = wp if (i * 5 + int(L * 10.0)) % 6 != 0 else ""
			if part != "" and float(HOLE[part][0]) > bw - .15: part = "wins" if bw > 1.4 and j > 0 else ("door" if j == 0 and bw > 1.2 else "")
			if part == "": _pane(g, oo, rt, x0, x0 + bw, 0, fh, col)
			else:
				var H: Array = HOLE[part]; var hx0 := cx - float(H[0]) * .5; var hx1 := cx + float(H[0]) * .5; var y1: float = H[2]; var yb: float = H[1]
				_pane(g, oo, rt, x0, hx0, 0, fh, col); _pane(g, oo, rt, hx1, x0 + bw, 0, fh, col); _pane(g, oo, rt, hx0, hx1, 0, yb, col); _pane(g, oo, rt, hx0, hx1, y1, fh, col)
				var u := Vector3.UP; var dp := n * -(.32 if part == "shop" else .16); var A := oo + rt * hx0; var B := oo + rt * hx1 # derrames
				g.quad(A + u * y1 , A + u * y1 + dp, A + u * yb + dp, A + u * yb, Vector2.ZERO, Vector2.ONE, col); g.quad(B + u * y1 + dp, B + u * y1, B + u * yb, B + u * yb + dp, Vector2.ZERO, Vector2.ONE, col); g.quad(A + u * y1 + dp, A + u * y1, B + u * y1, B + u * y1 + dp, Vector2.ZERO, Vector2.ONE, col); if yb > .1: g.quad(A + u * yb, A + u * yb + dp, B + u * yb + dp, B + u * yb, Vector2.ZERO, Vector2.ONE, col)
				var p := oo + rt * (cx + 1.5); var sc := Color(str(["9aa3a8", "7f8c93", "5e7f9a", "8a4038", "3f6b55", "b9b4a6"][rng.randi() % 6])) * 1.15; sc.a = 1.0
				var cc := wood if part in ["dw", "wc", "wb"] else (sc if part == "shutter" else (Color(str(["5a2f22", "39434a", "7d5a3a", "e4e4de", "2f4a3c"][rng.randi() % 5])) if part == "door" else Color.WHITE))
				_put(part, p, rt, n, cc, 1.0 if part == "shop" else 0.0, (1.0 if rng.randf() < .8 else 0.0) if part == "shop" else -1.0)
				if j == 0 and part in ["win", "wins", "winl"]: _put("reja_" + part, p, rt, n, iron, 0.0, 0.0, 90.0)
				if rep and j > 0: _put("balw", p + n * .02, rt, n, wood, 0.0, 0.0)
				elif st == "com" and j > 0 and ov == 0.0 and part == "winl" and (i + j) % 3 == 0 and bw > 2.6: _put("balc", p, rt, n, iron, 0.0, 0.0, 140.0)
				if part in ["shutter", "shop"]: # aviso del local
					if fas == Color.BLACK or rng.randf() < .6: fas = Color(str(FASCIA[rng.randi() % FASCIA.size()]))
					_box("fascia", oo, rt, n, Vector3(cx, 2.88, .07), Vector3(bw - .1, .58, .12), fas); _box("steel", oo, rt, n, Vector3(cx, 2.58, .09), Vector3(bw - .06, .03, .16)); var tx: String = SHOPS[rng.randi() % SHOPS.size()]; var dark := fas.get_luminance() > .45; _label(tx, oo + rt * cx + Vector3.UP * 2.88 + n * .14, n, minf(.0040, (bw - .5) / (tx.length() * 62.0)), Color("1a1c1e") if dark else Color("f8f4e8"), part == "shop")
					if part == "shop": var l := OmniLight3D.new(); l.position = p - rt * 1.5 + n * 1.1 + Vector3.UP * 2.2; l.light_color = Color("fff0d2"); l.light_energy = 1.5; l.omni_range = 5.5; l.shadow_enabled = false; l.distance_fade_enabled = true; l.distance_fade_begin = 45; l.distance_fade_length = 15; add_child(l); _reg(l, district(p))
		if j > 0: # losa a la vista y voladizo
			_box("soffit", oo, rt, n, Vector3(L * .5, -.06, -.02 - ov * .5 if ov > 0.0 else .0), Vector3(L, .22, .12 + ov), Color.WHITE if not rep else Color("f2ecdc"))
			if ov > 0.0:
				for s in [0.0, L]:
					var a := oo + rt * float(s); var bk := a - n * ov; var u := Vector3.UP * fh; var e0 := bk if s == 0.0 else a; var e1 := a if s == 0.0 else bk; g.quad(e0 + u, e1 + u, e1, e0, Vector2.ZERO, Vector2.ONE, col)
		if ov > 0.0 and j == f - 1: _box("soffit", oo, rt, n, Vector3(L * .5, fh + .04, -ov * .5), Vector3(L, .1, ov + .1))
	if rep: _box("w_stucco", o, rt, n, Vector3(L * .5, .42, .03), Vector3(L, .84, .07), Color(.42, .30, .24) if not alc else Color(.35, .45, .38)); _box("w_stucco", o, rt, n, Vector3(L * .5, _h(f) - .12, .08), Vector3(L + .1, .2, .22), Color("fbf7ec"))
	elif rng.randf() < .4: _box("w_plaster", o, rt, n, Vector3(L * .5, .3, .012), Vector3(L, .6, .03), Color(str(["7a2f26", "2f4b66", "4a4f52", "8a6a3a"][rng.randi() % 4])))
	if main and st == "com" and rng.randf() < .5: _box("steel", o, rt, n, Vector3(L * rng.randf_range(.1, .9), 1.55, .06), Vector3(.34, .5, .14)) # contador de energía

func _label(tx: String, p: Vector3, n: Vector3, px: float, c: Color, lit: bool) -> void:
	var l := Label3D.new(); l.text = tx; l.font = load("res://fonts/Sora.woff2"); l.font_size = 88; l.pixel_size = px; l.modulate = c * (1.8 if lit else 1.0); l.modulate.a = 1.0; l.outline_size = 0; l.shaded = not lit; l.position = p; l.basis = Basis(Vector3.UP.cross(n), Vector3.UP, n); l.alpha_cut = Label3D.ALPHA_CUT_DISCARD; l.visibility_range_end = 95.0
	if lit: l.set_meta("district", district(p)); l.set_meta("c", l.modulate); l.add_to_group("nx_sign")
	add_child(l)

## Triángulo vertical visible por ambos lados (hastiales).
func _tri(g: NxGeo, a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	for q in [[a, b, c], [a, c, b]]:
		var n: Vector3 = (q[2] - q[0]).cross(q[1] - q[0]).normalized()
		for v in q: g.st.set_normal(n); g.st.set_tangent(Plane((b - a).normalized(), 1.0)); g.st.set_uv(Vector2(v.x + v.z, v.y)); g.st.set_color(col); g.st.add_vertex(v)
		g.count += 1

func _gable(v: PackedVector2Array, i: int, y: float, k: String, gk: String, gc: Color) -> void:
	var a := v[i]; var b := v[(i + 1) % 4]; var c := v[(i + 2) % 4]; var d := v[(i + 3) % 4]
	if b.distance_to(c) > 20.0: var t := a; a = b; b = c; c = d; d = t
	var m0 := (b + c) * .5; var m1 := (a + d) * .5; var half := maxf(1.0, b.distance_to(c) * .5); var ap := minf(half * .36, 3.4); var ex := 1.0 + .55 / half; var g := geo(k); var along := (m1 - m0).normalized() * .12
	var W := func(p: Vector2, yy: float) -> Vector3: return Vector3(p.x, yy, p.y)
	for s in [[a, b, m0, m1], [c, d, m1, m0]]:
		var e0: Vector2 = s[3] + (s[0] - s[3]) * ex; var e1: Vector2 = s[2] + (s[1] - s[2]) * ex; var sg := 1.0 if s[3] == m1 else -1.0; var r0: Vector2 = s[3] + along * sg; var r1: Vector2 = s[2] - along * sg; e0 += along * sg; e1 -= along * sg; var dy := ap * (ex - 1.0)
		var A: Vector3 = W.call(r1, y + ap); var B: Vector3 = W.call(r0, y + ap); var C: Vector3 = W.call(e0, y - dy); var E: Vector3 = W.call(e1, y - dy)
		if (B - A).cross(E - A).y > 0.0: g.quad(B, A, E, C, Vector2.ZERO, Vector2(r0.distance_to(r1) * .5, half * .5)); geo("wood").quad(A - Vector3(0, .08, 0), B - Vector3(0, .08, 0), C - Vector3(0, .08, 0), E - Vector3(0, .08, 0), Vector2.ZERO, Vector2(4, 2))
		else: g.quad(A, B, C, E, Vector2.ZERO, Vector2(r0.distance_to(r1) * .5, half * .5)); geo("wood").quad(B - Vector3(0, .08, 0), A - Vector3(0, .08, 0), E - Vector3(0, .08, 0), C - Vector3(0, .08, 0), Vector2.ZERO, Vector2(4, 2))
		var q := (e0 + e1) * .5; var td := (e1 - e0); geo("wood").box(Vector3(q.x, y - dy - .05, q.y), Vector3(td.length(), .13, .05), Color.WHITE, 1.0, atan2(-td.y, td.x), true)
	for s in [[b, m0, c], [d, m1, a]]: var A: Vector3 = W.call(s[0], y); var B: Vector3 = W.call(s[1], y + ap); var C: Vector3 = W.call(s[2], y); _tri(geo(gk), A, B, C, gc)
	geo(k).tube(W.call(m0, y + ap + .02), W.call(m1, y + ap + .02), .13, .13, 8)

func _muro(a: Vector3, b: Vector3) -> void:
	var d := b - a; var L := d.length(); var yaw := atan2(-d.z, d.x); var c := (a + b) * .5; _ck = "h%d_%d" % [int(c.x / 70.0), int(floor(c.z / 70.0))]; var k: String = ["w_brick", "w_dirty", "w_plaster"][rng.randi() % 3]; var tn := Color(str(PAINTS[rng.randi() % PAINTS.size()])) if k == "w_plaster" else Color.WHITE
	geo(k).box(c + Vector3(0, 1.25, 0), Vector3(L, 2.5, .16), tn, 1.0, yaw); geo("soffit").box(c + Vector3(0, 2.54, 0), Vector3(L + .06, .08, .28), Color.WHITE, 1.0, yaw); _collide(c + Vector3(0, 1.4, 0), Vector3(L, 2.8, .3), yaw)
	for i in int(L / 3.2) + 1: var p := a + d * (float(i) / maxf(1.0, float(int(L / 3.2)))); geo("soffit").box(p + Vector3(0, 1.27, 0), Vector3(.24, 2.54, .24), Color.WHITE, 1.0, yaw)

# --- vías ------------------------------------------------------------------------------
func _avenue() -> void:
	var cuts: Array = crosses.duplicate(); cuts.append(-71.0); cuts.sort(); var z0 := -432.0
	for q in cuts + [255.0]: # separador arborizado entre cruces
		var z1: float = q - 9.0
		if z1 - z0 > 6.0:
			var c := (z0 + z1) * .5; var l := z1 - z0; _ck = "c%d" % sector(c); geo("curb").box(Vector3(0, .1, c), Vector3(3.0, .2, l), Color.WHITE, 2.0); geo("grass").box(Vector3(0, .13, c), Vector3(2.7, .2, l - .3), Color.WHITE, 2.0); _collide(Vector3(0, .1, c), Vector3(3, .2, l))
			for k in range(6, int(l) - 4, 13): _tree(Vector3(0, .2, z0 + k), rng.randf_range(3.6, 5.6))
		z0 = q + 9.0
	for z in crosses: if z > -425.0: _ck = "c%d" % sector(z); _signals(z)
	for z in range(-420, 240, 30):
		_ck = "c%d" % sector(z); if crosses.any(func(q: float) -> bool: return absf(q - z) < 7.0): continue
		_lamp_post(Vector3(-hw - .9, .16, z), Vector3(1, 0, 0)); _lamp_post(Vector3(hw + .7, .16, z + 15.0), Vector3(-1, 0, 0))

func _lamp_post(p: Vector3, d: Vector3, light := true) -> void:
	var me := geo("concrete"); me.tube(p, p + Vector3(0, 8.4, 0), .15, .10, 10); var s := geo("steel"); s.tube(p + Vector3(0, 7.5, 0), p + d * 1.6 + Vector3(0, 8.05, 0), .035, .03, 6); var h := p + d * 1.95 + Vector3(0, 8.05, 0); s.loft([_ring(-.36, .09, 0, .07), _ring(-.28, .14, -.02, .09), _ring(.2, .14, -.02, .10), _ring(.36, .05, .02, .08)], Color.WHITE, Transform3D(Basis(Vector3.UP, atan2(d.x, d.z)), h))
	geo("lamp_%d" % district(p)).box(h + Vector3(0, -.03, 0), Vector3(.2, .015, .2), Color.WHITE, 1.0, 0, true); _collide(p + Vector3(0, 1.5, 0), Vector3(.3, 3, .3)); if light: _lamp_light(h - Vector3(0, .08, 0), Color(str(spec.lamp)), 9.0)

func _posts() -> void: # postes de concreto con tendido enredado, por el costado derecho de cada vía
	for r in road_net:
		var v: PackedVector2Array = r.p; var acc := 9.0; var last := Vector3.INF; var k := 0; var w: float = r.w + .75
		for i in v.size() - 1:
			var a := v[i]; var b := v[i + 1]; var L := a.distance_to(b); var t := (b - a) / L; var s := Vector2(-t.y, t.x)
			while acc < L:
				var q := a + t * acc + s * w; acc += 27.0; if absf(q.x) < hw + 1.2 or q.x < 0.0 or not in_block(q) or in_house(q, .25): continue
				var p := Vector3(q.x, .16, q.y); _ck = "d%d_%d" % [int(q.x / 60.0), int(floor(q.y / 60.0))]; var d3 := Vector3(-s.x, 0, -s.y); var tt := Vector3(t.x, 0, t.y)
				if k % 2 == 0: _lamp_post(p, d3, q.distance_to(Vector2(120, -100)) < 175.0)
				else: geo("concrete").tube(p, p + Vector3(0, 8.8, 0), .16, .11, 10); _collide(p + Vector3(0, 1.5, 0), Vector3(.3, 3, .3))
				geo("steel").box(p + Vector3(0, 7.9, 0), Vector3(1.7, .09, .09), Color.WHITE, 1.0, atan2(-d3.z, d3.x), true); for e in [-.75, -.25, .25, .75]: geo("whitepaint").tube(p + d3 * e + Vector3(0, 7.94, 0), p + d3 * e + Vector3(0, 8.1, 0), .04, .03, 6)
				if k % 3 == 1: geo("steel").tube(p + d3 * .42 + Vector3(0, 6.1, 0), p + d3 * .42 + Vector3(0, 7.1, 0), .25, .25, 14); geo("steel").tube(p + d3 * .42 + Vector3(0, 7.1, 0), p + d3 * .42 + Vector3(0, 7.16, 0), .25, .05, 14)
				if last.is_finite() and last.distance_to(p) < 60.0:
					for c in 8:
						var ox := -.75 + (c % 4) * .5 if c < 4 else .12; var y := 8.1 if c < 4 else 6.7 - (c - 4) * .22; var sag := .35 + rng.randf() * .55; var A := last + d3 * ox + Vector3(0, y, 0); var B := p + d3 * ox + Vector3(0, y, 0)
						for u in 6: var f0 := u / 6.0; var f1 := (u + 1) / 6.0; geo("wire").tube(A.lerp(B, f0) - Vector3(0, sag * 4 * f0 * (1 - f0), 0), A.lerp(B, f1) - Vector3(0, sag * 4 * f1 * (1 - f1), 0), .013, .013, 3)
					for u in 2: var H := p - d3 * 2.2 + tt * (5.0 - u * 11.0) + Vector3(0, 4.6, 0); geo("wire").tube(p + Vector3(0, 6.3, 0), H, .009, .009, 3)
				last = p; k += 1
			acc -= L

func _plates() -> void: # nomenclatura en las esquinas
	_ck = "dplaca"
	for i in road_net.size():
		for j in range(i + 1, road_net.size()):
			var A: Dictionary = road_net[i]; var B: Dictionary = road_net[j]; if A.n == B.n: continue
			for a in A.p.size() - 1:
				for b in B.p.size() - 1:
					var x: Variant = Geometry2D.segment_intersects_segment(A.p[a], A.p[a + 1] + (A.p[a + 1] - A.p[a]).normalized() * .5, B.p[b], B.p[b + 1] + (B.p[b + 1] - B.p[b]).normalized() * .5); if x == null: continue
					var ta: Vector2 = (A.p[a + 1] - A.p[a]).normalized(); var tb: Vector2 = (B.p[b + 1] - B.p[b]).normalized(); var done := 0
					for s in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
						var q: Vector2 = x + ta * s.x * (float(B.w) + 1.3) + tb * s.y * (float(A.w) + 1.3); if done > 1 or not in_block(q) or in_house(q, .2) or q.x < 5.0: continue
						done += 1; var p := Vector3(q.x, .16, q.y); geo("steel").tube(p, p + Vector3(0, 2.75, 0), .035, .035, 8)
						for e in [[ta, A.n, 2.6], [tb, B.n, 2.3]]:
							var t: Vector2 = e[0]; var n := Vector3(-t.y, 0, t.x); geo("plate").box(p + Vector3(0, e[2], 0), Vector3(1.05, .27, .02), Color.WHITE, 1.0, atan2(-t.y, t.x), true); for f in [-1, 1]: _label(str(e[1]).to_upper(), p + Vector3(0, e[2], 0) + n * .014 * f, n * f, .00165, Color("f4f6f2"), false)

func _parking() -> void:
	var cars := ["car_hatchback", "car_sedan", "car_suv", "car_pickup", "car_minivan", "car_hatchback", "car_sedan"]
	for r in road_net:
		var v: PackedVector2Array = r.p; if str(r.n) in ["Calle 7 Sur"]: continue
		for i in v.size() - 1:
			var a := v[i]; var b := v[i + 1]; var L := a.distance_to(b); var t := (b - a) / L; var s := Vector2(t.y, -t.x); var x := 14.0
			while x < L - 14.0:
				var q := a + t * x + s * (float(r.w) - 1.05); x += rng.randf_range(5.6, 13.0); if rng.randf() < .5 or q.x < 26.0 or in_block(q): continue
				var near := false
				for o in road_net: if o != r: for k in o.p.size() - 1: if Geometry2D.get_closest_point_to_segment(q, o.p[k], o.p[k + 1]).distance_to(q) < 9.0: near = true
				if near: continue
				_ck = "c%d" % sector(q.y); parked(Vector3(q.x, 0, q.y), atan2(-t.x, -t.y), cars[rng.randi() % cars.size()])

# --- plaza ------------------------------------------------------------------------------
func _flag(p: Vector3, n: Vector3, k: int) -> void:
	var tip := p + n * 1.9 + Vector3(0, 1.5, 0); geo("steel").tube(p, tip, .025, .018, 6); _flag_cloth(tip, n, k)

func _flag_cloth(tip: Vector3, n: Vector3, k: int) -> void:
	var cs: Array = [[Color("f2c21a"), Color("f2c21a"), Color("1b3f94"), Color("c21f2e")], [Color("2a63b8"), Color("e8b71c"), Color("c21f2e")], [Color("16803c"), Color("c8202c"), Color("16803c")]][k % 3]; var g := geo("cloth"); var w := 1.5; var h := 1.0
	for i in cs.size():
		for u in 6:
			var P := func(uu: float, vv: float) -> Vector3: return tip + n * (.18 * sin(uu * 5.0 + k) * uu) + Vector3(0, -uu * .25 - vv * h, 0) + Vector3.UP.cross(n) * uu * w
			var a: Vector3 = P.call(u / 6.0, float(i) / cs.size()); var b: Vector3 = P.call((u + 1) / 6.0, float(i) / cs.size()); var c: Vector3 = P.call((u + 1) / 6.0, float(i + 1) / cs.size()); var d: Vector3 = P.call(u / 6.0, float(i + 1) / cs.size()); g.quad(a, b, c, d, Vector2.ZERO, Vector2.ONE, cs[i]); g.quad(b, a, d, c, Vector2.ZERO, Vector2.ONE, cs[i] * .7)

func _plaza_real(v: PackedVector2Array) -> void:
	_ck = "plaza"; var r := bounds(v); var c := r.get_center(); var C := Vector3(c.x, .16, c.y); var pt := PackedVector2Array(); for q in v: pt.append(q + (c - q).normalized() * .35)
	_poly("plaza", pt, .175)
	for s in [-1, 1]: # franjas de piedra que cruzan la plaza
		geo("soffit").box(C + Vector3(0, .02, s * 14.0), Vector3(r.size.x - 4, .02, .5), Color("d8d2c4"), 1.0); geo("soffit").box(C + Vector3(s * 16.0, .02, 0), Vector3(.5, .02, r.size.y - 4), Color("d8d2c4"), 1.0)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			for k in 3: # materas largas con árboles, asiento de piedra alrededor
				var p := C + Vector3(sx * (12.0 + k * 11.0), 0, sz * 27.0); geo("trimstone").box(p + Vector3(0, .24, 0), Vector3(7.0, .48, 3.0), Color.WHITE, 1.0); geo("grass").box(p + Vector3(0, .26, 0), Vector3(6.3, .5, 2.3), Color.WHITE, 2.0); _collide(p + Vector3(0, .25, 0), Vector3(7, .5, 3))
				if k == 1: _palm(p + Vector3(0, .4, 0), rng.randf_range(8, 11))
				else: _tree(p + Vector3(0, .4, 0), rng.randf_range(4.8, 6.6))
				_collide(p + Vector3(0, 2, 0), Vector3(.4, 4, .4)); for q in 7: kit.put("city/shrub_02", NxKit.names("city/shrub_02")[q % 4], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.3, .5)), p + Vector3(rng.randf_range(-2.8, 2.8), .48, rng.randf_range(-.9, .9))), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 60.0)
			for k in 2: _bench(C + Vector3(sx * (9.0 + k * 13.0), .02, sz * 15.8), 0.0 if sz > 0 else PI); var lp := C + Vector3(sx * (15.0 + k * 13.0), .02, sz * 20.5); kit.put("city/street_lamp_01", "", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.12), lp), _ck); _lamp_light(lp + Vector3(0, 3.8, 0), Color(str(spec.lamp)), 5.0)
	var g := geo("trimstone") # monumento central: gradas, pedestal con molduras y busto en bronce
	for k in 3: g.box(C + Vector3(0, .1 + k * .18, 0), Vector3(6.4 - k * 1.2, .2, 6.4 - k * 1.2), Color.WHITE, 1.0)
	for q in [[.75, 1.9, .4], [2.05, 1.45, 2.3], [3.3, 1.75, .3], [3.55, 1.5, .22]]: g.box(C + Vector3(0, q[0], 0), Vector3(q[1], q[2], q[1]), Color.WHITE, 1.0)
	var bz := geo("bronze"); bz.loft([_disc(3.64, .22), _disc(3.72, .26), _disc(3.80, .16), _disc(3.90, .15), _disc(3.98, .30), _disc(4.10, .42), _disc(4.24, .46), _disc(4.34, .38), _disc(4.42, .22), _disc(4.47, .12)], Color.WHITE, Transform3D(Basis(Vector3(1.15, 0, 0), Vector3.UP, Vector3(0, 0, .72)), C)); _bust(C + Vector3(0, 4.36, 0)); bz.box(C + Vector3(0, 2.3, -.735), Vector3(.8, .5, .03), Color.WHITE, 1.0); _collide(C + Vector3(0, 1.8, 0), Vector3(1.9, 3.6, 1.9)); _collide(C + Vector3(0, .25, 0), Vector3(5.2, .5, 5.2))
	for k in 3: var p := C + Vector3(30.0, 0, -4.0 + k * 4.0); geo("steel").tube(p, p + Vector3(0, 9.5, 0), .07, .045, 10); geo("trimstone").box(p + Vector3(0, .2, 0), Vector3(.8, .4, .8), Color.WHITE, 1.0); _flag_cloth(p + Vector3(0, 9.3, 0), Vector3(1, 0, 0), k)
	kit.put("city/utility_box_02", "", Transform3D(Basis.IDENTITY, Vector3(113.0, .17, -91.7)), _ck); _collide(Vector3(113.0, .8, -91.7), Vector3(.9, 1.3, .45))
	var ln := PackedVector2Array(); for q in [Vector2(-30, -20), Vector2(28, -21), Vector2(30, 18), Vector2(-29, 20)]: ln.append(c + q)
	strolls.append(ln); strolls.append(PackedVector2Array([c + Vector2(-34, 24), c + Vector2(26, -23), c + Vector2(33, 23)])); strolls.append(PackedVector2Array([Vector2(16, -71.5), Vector2(100, -71.0), c + Vector2(-32, 22), Vector2(100, -72.5)]))

## Busto: la cabeza de un personaje de la biblioteca, en reposo y fundida en bronce.
func _bust(p: Vector3) -> void:
	var h := NxHuman.new("male_adult_12"); add_child(h); var src := h.head as MeshInstance3D; var bb := src.mesh.get_aabb(); var m := MeshInstance3D.new(); m.name = "Busto"; m.mesh = src.mesh; m.material_override = _mat("bronze"); var s := .62 / maxf(bb.size.x, maxf(bb.size.y, bb.size.z)); m.scale = Vector3.ONE * s; m.set_meta("bb", bb); add_child(m); remove_child(h); h.queue_free()
	var up := bb.size.y >= bb.size.z; if not up: m.rotation.x = -PI * .5
	m.position = p - m.basis * Vector3(bb.get_center().x, bb.position.y if up else bb.get_center().y, bb.get_center().z if up else bb.position.z); print_verbose("busto ", bb)

# --- catedral ----------------------------------------------------------------------------
## Arco de medio punto calado en un paño: columnas de muro por encima de la curva.
func _arch(k: String, o: Vector3, rt: Vector3, n: Vector3, w: float, h: float, aw: float, sp: float, dp: float) -> void:
	var g := geo(k); var x0 := (w - aw) * .5; _pane(g, o, rt, 0, x0, 0, h, Color.WHITE); _pane(g, o, rt, w - x0, w, 0, h, Color.WHITE); var N := 12; var R := aw * .5; var u := Vector3.UP
	for i in N:
		var a0 := PI - PI * i / N; var a1 := PI - PI * (i + 1) / N; var X0 := w * .5 + cos(a0) * R; var X1 := w * .5 + cos(a1) * R; var Y0 := sp + sin(a0) * R; var Y1 := sp + sin(a1) * R
		g.quad(o + rt * X0 + u * h, o + rt * X1 + u * h, o + rt * X1 + u * Y1, o + rt * X0 + u * Y0, Vector2.ZERO, Vector2.ONE); g.quad(o + rt * X0 + u * Y0, o + rt * X1 + u * Y1, o + rt * X1 + u * Y1 - n * dp, o + rt * X0 + u * Y0 - n * dp, Vector2.ZERO, Vector2.ONE)
		var m := o + rt * (w * .5 + cos((a0 + a1) * .5) * (R + .12)) + u * (sp + sin((a0 + a1) * .5) * (R + .12)); geo("trimstone").box(m + n * .05, Vector3(.26, .30, .14), Color.WHITE, 1.0, atan2(-rt.z, rt.x), true)
	for s in [x0, w - x0]:
		var A := o + rt * float(s); var B := A - n * dp; if s != x0: var t := A; A = B; B = t
		g.quad(A + u * sp, B + u * sp, B, A, Vector2.ZERO, Vector2.ONE)

func _cathedral(v: PackedVector2Array) -> void:
	_ck = "catedral"; var r := bounds(v); var zf := r.position.y + .3; var W := 29.2; var x1 := r.get_center().x + W * .5; var o := Vector3(x1, .16, zf); var n := Vector3(0, 0, -1); var rt := Vector3(-1, 0, 0); var u := Vector3.UP; var depth := r.size.y - 1.0; var H := 14.2; var g := geo("ashlar")
	var S := func(k: String, c: Vector3, s: Vector3, col := Color.WHITE) -> void: _box(k, o, rt, n, c, s, col)
	# frente: tres portadas abajo, cinco ventanas arriba
	var doors := {W * .5: [3.0, 5.0], W * .5 - 6.2: [2.3, 4.1], W * .5 + 6.2: [2.3, 4.1]}; var xs: Array = doors.keys(); xs.sort(); var x := 0.0
	for c in xs: # nivel bajo
		var w: float = doors[c][0]; var h: float = doors[c][1]; _pane(g, o, rt, x, c - w * .5, 0, 7.6, Color.WHITE); _pane(g, o, rt, c - w * .5, c + w * .5, h, 7.6, Color.WHITE); x = c + w * .5
		for s in [-1, 1]: S.call("ashlar", Vector3(c + s * w * .5, h * .5, -.35), Vector3(.04, h, .7)); S.call("trimstone", Vector3(c + s * (w * .5 + .3), h * .5, .10), Vector3(.5, h, .24)); S.call("trimstone", Vector3(c + s * (w * .5 + .3), h + .1, .14), Vector3(.62, .2, .34)); S.call("trimstone", Vector3(c + s * (w * .5 + .3), .3, .14), Vector3(.62, .6, .34))
		S.call("trimstone", Vector3(c, h + .42, .12), Vector3(w + 1.4, .5, .28)); S.call("trimstone", Vector3(c, h + .75, .2), Vector3(w + 1.8, .16, .46)); S.call("ashlar", Vector3(c, h, -.35), Vector3(w, .04, .7))
		for s in [-1, 1]: S.call("wood", Vector3(c + s * w * .25, h * .5, -.55), Vector3(w * .5 - .03, h, .12), Color(.8, .7, .62)); for q in 5: for e in [-1, 1]: S.call("wood", Vector3(c + s * w * .25 + e * w * .11, h * (.12 + q * .19), -.47), Vector3(w * .17, h * .13, .06), Color(.95, .85, .75))
		_label("", o, n, .001, Color.WHITE, false)
	_pane(g, o, rt, x, W, 0, 7.6, Color.WHITE); x = 0.0
	for i in 5: # nivel alto
		var c := W * .5 + (i - 2) * 5.7; var w := 1.5; _pane(g, o, rt, x, c - w * .5, 7.6, H, Color.WHITE); _pane(g, o, rt, c - w * .5, c + w * .5, 7.6, 8.9, Color.WHITE); _pane(g, o, rt, c - w * .5, c + w * .5, 11.7, H, Color.WHITE); x = c + w * .5
		for s in [-1, 1]: S.call("trimstone", Vector3(c + s * (w * .5 + .16), 10.3, .06), Vector3(.3, 2.9, .2)); S.call("ashlar", Vector3(c + s * w * .5, 10.3, -.2), Vector3(.04, 2.8, .4))
		S.call("trimstone", Vector3(c, 11.88, .1), Vector3(w + .9, .28, .3)); S.call("trimstone", Vector3(c, 8.78, .1), Vector3(w + .8, .22, .3)); S.call("dark", Vector3(c, 10.3, -.36), Vector3(w, 2.8, .04)); 
		for q in [-.25, .25]: S.call("steel", Vector3(c + q * w, 10.3, -.3), Vector3(.04, 2.8, .04))
		for q in 4: S.call("steel", Vector3(c, 9.2 + q * .75, -.3), Vector3(w, .04, .04))
	_pane(g, o, rt, x, W, 7.6, H, Color.WHITE)
	for c in [.55, 5.6, 11.4, W - 11.4, W - 5.6, W - .55]: for q in [[0.0, 7.4], [7.9, H - .2]]: S.call("trimstone", Vector3(c, (q[0] + q[1]) * .5, .12), Vector3(1.0, q[1] - q[0], .26)); S.call("trimstone", Vector3(c, q[1] - .12, .16), Vector3(1.24, .24, .36)); S.call("trimstone", Vector3(c, q[0] + .3, .16), Vector3(1.24, .6, .36))
	for q in [[.45, .9, .10], [7.55, .36, .34], [7.82, .2, .5], [H - .02, .4, .4], [H + .28, .24, .62], [H + .5, .2, .74]]: S.call("trimstone", Vector3(W * .5, q[0], float(q[2]) * .5 - .1), Vector3(W + float(q[2]) * 1.4, q[1], float(q[2]) + .3))
	for i in 60: S.call("trimstone", Vector3(.3 + i * (W - .6) / 59.0, H + .02, .36), Vector3(.2, .18, .2)) # dentículos
	# torres
	for s in [0, 1]:
		var tw := 6.2; var tx := (tw * .5 + .1) if s == 0 else (W - tw * .5 - .1); var tc := o + rt * tx - n * (tw * .5 + .1) + u * (H + .6); _box("ashlar", tc, rt, n, Vector3(0, .7, 0), Vector3(tw, 1.4, tw)); _box("trimstone", tc, rt, n, Vector3(0, 1.5, 0), Vector3(tw + .5, .26, tw + .5)); var bw := tw - .7
		for q in 4:
			var a := q * PI * .5; var nn := Vector3(sin(a), 0, cos(a)); var rr := Vector3.UP.cross(nn); _arch("ashlar", tc + nn * bw * .5 - rr * bw * .5 + u * 1.6, rr, nn, bw, 5.0, 2.0, 2.4, .7)
			for e in [-1, 1]: _box("trimstone", tc, rr, nn, Vector3(e * (bw * .5 - .35), 4.1, bw * .5 + .06), Vector3(.55, 5.0, .2)); _box("trimstone", tc, rr, nn, Vector3(e * (bw * .5 - .35), 6.45, bw * .5 + .1), Vector3(.7, .24, .3))
			_box("trimstone", tc, rr, nn, Vector3(0, 2.15, bw * .5 - .1), Vector3(2.0, .12, .12)); for e in 7: geo("trimstone").tube(tc + nn * (bw * .5 - .1) + rr * (-.84 + e * .28) + u * 1.6, tc + nn * (bw * .5 - .1) + rr * (-.84 + e * .28) + u * 2.1, .06, .05, 8)
			var pc := tc + (nn + rr) * (tw * .5 - .2) + u * 7.0; geo("trimstone").box(pc + u * .3, Vector3(.6, .6, .6), Color.WHITE, 1.0); geo("trimstone").loft([_disc(.6, .1), _disc(.75, .24), _disc(1.0, .28), _disc(1.25, .14), _disc(1.5, .1), _disc(1.75, .02)], Color.WHITE, Transform3D(Basis.IDENTITY, pc))
		_box("dark", tc, rt, n, Vector3(0, 4.0, 0), Vector3(bw - 1.6, 4.6, bw - 1.6)); geo("bronze").loft([_disc(0, .62), _disc(.1, .6), _disc(.5, .42), _disc(.85, .36), _disc(1.05, .2), _disc(1.1, .02)], Color.WHITE, Transform3D(Basis.IDENTITY, tc + n * (bw * .5 - .5) + u * 3.0))
		_box("trimstone", tc, rt, n, Vector3(0, 6.75, 0), Vector3(tw + .35, .3, tw + .35)); _box("trimstone", tc, rt, n, Vector3(0, 7.0, 0), Vector3(tw + .7, .22, tw + .7))
		geo("ashlar").loft([_disc(7.1, 2.35), _disc(7.5, 2.3), _disc(8.1, 2.0), _disc(8.6, 1.45), _disc(8.95, .75), _disc(9.1, .3)], Color.WHITE, Transform3D(Basis.IDENTITY, tc)); geo("steel").tube(tc + u * 9.1, tc + u * 10.7, .05, .04, 6); geo("steel").tube(tc + u * 10.2 - rt * .38, tc + u * 10.2 + rt * .38, .04, .04, 6)
	# remate central mixtilíneo con hornacina
	var prof := [[-4.6, .9], [-3.9, 1.0], [-3.4, 1.7], [-2.9, 1.9], [-2.4, 1.9], [-2.1, 2.9], [-1.5, 3.7], [-.8, 4.2], [0.0, 4.4], [.8, 4.2], [1.5, 3.7], [2.1, 2.9], [2.4, 1.9], [2.9, 1.9], [3.4, 1.7], [3.9, 1.0], [4.6, .9]]; var b := o + rt * W * .5 + u * (H + .6)
	for f in [1, -1]:
		for i in prof.size() - 1:
			var P: Array = prof[i]; var Q: Array = prof[i + 1]; var z := n * (.05 if f > 0 else -.75); var A := b + rt * float(P[0]) + z; var B := b + rt * float(Q[0]) + z
			if f > 0: g.quad(A + u * float(P[1]), B + u * float(Q[1]), B, A, Vector2.ZERO, Vector2.ONE); var m := (A + B) * .5 + u * (float(P[1]) + float(Q[1])) * .5; g.quad(A + u * float(P[1]) - n * .8, B + u * float(Q[1]) - n * .8, B + u * float(Q[1]), A + u * float(P[1]), Vector2.ZERO, Vector2.ONE); geo("trimstone").tube(A + u * float(P[1]) + n * .04, B + u * float(Q[1]) + n * .04, .14, .14, 8); m = m
			else: g.quad(B + u * float(Q[1]), A + u * float(P[1]), A, B, Vector2.ZERO, Vector2.ONE)
	_box("dark", b, rt, n, Vector3(0, 1.6, .07), Vector3(1.0, 1.7, .02)); geo("dark").tube(b + u * 2.45 + n * .06, b + u * 2.45 + n * .09, .5, .5, 20); geo("trimstone").tube(b + u * 2.45 + n * .05, b + u * 2.45 + n * .075, .68, .68, 20); for e in [-1, 1]: _box("trimstone", b, rt, n, Vector3(e * .68, 1.5, .12), Vector3(.26, 1.9, .16)); for q in [[1.4, 2.2], [3.1, 2.0]]: var pc: Vector3 = b + rt * float(e) * float(q[0]) * 1.45 + u * float(q[1]) * .85; geo("trimstone").loft([_disc(0, .1), _disc(.12, .24), _disc(.4, .26), _disc(.62, .12), _disc(.95, .02)], Color.WHITE, Transform3D(Basis.IDENTITY, pc))
	geo("trimstone").loft([_disc(.7, .2), _disc(1.2, .26), _disc(1.6, .22), _disc(1.75, .1), _disc(1.95, .13), _disc(2.1, .02)], Color.WHITE, Transform3D(Basis.IDENTITY, b + n * .22)); geo("steel").tube(b + u * 4.4 - n * .3, b + u * 6.0 - n * .3, .05, .04, 6); geo("steel").tube(b + u * 5.5 - n * .3 - rt * .4, b + u * 5.5 - n * .3 + rt * .4, .04, .04, 6)
	# nave: muros laterales con contrafuertes y cubierta a dos aguas
	for s in [0, 1]:
		var nn := rt * (-1.0 if s == 0 else 1.0); var rr := Vector3.UP.cross(nn); var c := o + (Vector3.ZERO if s == 0 else rt * W) - n * depth * .5; var lo := c - rr * depth * .5; _pane(geo("w_stucco"), lo, rr, 0, depth, 0, 9.0, Color("eadfc6"))
		for i in 7: var q := lo + rr * (6.0 + i * 7.6); _box("ashlar", q, rr, nn, Vector3(0, 3.6, .35), Vector3(1.0, 7.2, .8)); if i < 6: _box("dark", q, rr, nn, Vector3(3.8, 6.2, .02), Vector3(1.5, 2.4, .05)); _box("trimstone", q, rr, nn, Vector3(3.8, 7.5, .06), Vector3(1.9, .2, .16)); _box("trimstone", q, rr, nn, Vector3(3.8, 4.9, .06), Vector3(1.9, .2, .2))
	_pane(geo("w_stucco"), o - n * depth + rt * W, -rt, 0, W, 0, 9.0, Color("eadfc6"))
	var B0 := Vector2(x1, zf + 2.0); _gable(PackedVector2Array([Vector2(x1 - W, zf + 7.0), Vector2(x1, zf + 7.0), Vector2(x1, zf + depth), Vector2(x1 - W, zf + depth)]) if false else PackedVector2Array([Vector2(x1, zf + 7.0), Vector2(x1, zf + depth), Vector2(x1 - W, zf + depth), Vector2(x1 - W, zf + 7.0)]), 0, 9.16, "tile", "w_stucco", Color("eadfc6")); B0 = B0
	for s in 4: _box("trimstone", o, rt, n, Vector3(W * .5, .06 + s * .13, 1.35 - s * .32), Vector3(W * .72 - s * .8, .13, 2.7 - s * .64), Color.WHITE, false)
	if colliders: _collide(o + rt * W * .5 - n * depth * .5 + u * 8, Vector3(W, 16, depth)); _collide(o + rt * W * .5 + n * 1.0 + u * .12, Vector3(W * .7, .24, 2.0))
	_occlude(o + rt * W * .5 - n * depth * .5 + u * 4.5, Vector3(W - 2, 9, depth - 2)); footprints.append(r)
	for s in [-1, 1]: var l := SpotLight3D.new(); l.position = o + rt * (W * .5 + s * 9.0) + n * 9.0 + u * .4; l.look_at_from_position(l.position, o + rt * (W * .5 + s * 5.0) + u * 10.0, Vector3.UP); l.light_color = Color("ffcf94"); l.light_energy = 7.0; l.spot_range = 30.0; l.spot_angle = 46.0; l.shadow_enabled = Story.quality == 2; add_child(l); _reg(l, district(l.position)); geo("steel").box(l.position - u * .15, Vector3(.4, .25, .3))

# --- estación y vía férrea ------------------------------------------------------------------
func _rail() -> void:
	for tr in [-22.0, -26.4]:
		for z in range(-430, 246, 40): _ck = "r%d" % sector(z); geo("ballast").box(Vector3(tr, .1, z + 20.0), Vector3(3.6, .18, 40.0), Color.WHITE, 1.0); for s in [-.5, .5]: geo("rail").box(Vector3(tr + s * .914, .38, z + 20.0), Vector3(.065, .15, 40.0), Color.WHITE, 1.0); geo("rail").box(Vector3(tr + s * .914, .30, z + 20.0), Vector3(.13, .03, 40.0), Color.WHITE, 1.0)
		for i in 940:
			var z := -430.0 + i * .72; if absf(z + 292.2) < 6.0: continue
			_ck = "r%d" % sector(z); kit.put("co", "sleeper", Transform3D(Basis(Vector3.UP, rng.randf_range(-.02, .02)), Vector3(tr, .15, z)), _ck, Color.WHITE * rng.randf_range(.5, .8), Color(0, 0, 0, 0), null, 130.0)
	_ck = "estacion"; geo("yard").box(Vector3(-24.2, .24, -292.2), Vector3(11.0, .19, 11.4), Color.WHITE, 4.0); _ramp(); _collide(Vector3(-24.2, .19, -78), Vector3(8, .4, 420)); _collide(Vector3(-24.2, .19, -362), Vector3(8, .4, 134))
	# andén con cubierta y edificio de la estación
	geo("floor").box(Vector3(-30.6, .55, -2), Vector3(4.2, .8, 92), Color.WHITE, 2.0); _collide(Vector3(-30.6, .55, -2), Vector3(4.2, .8, 92)); geo("paint").box(Vector3(-28.75, .956, -2), Vector3(.12, .012, 92), Color("e3b62c"))
	for i in 12: var p := Vector3(-31.6, .95, -46 + i * 8.0); geo("steel").tube(p, p + Vector3(0, 3.3, 0), .09, .07, 10); geo("steel").tube(p + Vector3(0, 2.5, 0), p + Vector3(1.6, 3.3, 0), .05, .05, 6); geo("steel").tube(p + Vector3(0, 2.5, 0), p + Vector3(-1.2, 3.3, 0), .05, .05, 6); if i % 3 == 1: _bench(p + Vector3(-.6, 0, 3.0), -PI * .5)
	geo("zinc").quad(Vector3(-33.6, 4.35, -50), Vector3(-33.6, 4.35, 46), Vector3(-28.4, 4.75, 46), Vector3(-28.4, 4.75, -50), Vector2.ZERO, Vector2(40, 2)); geo("zinc").quad(Vector3(-33.6, 4.33, 46), Vector3(-33.6, 4.33, -50), Vector3(-28.4, 4.73, -50), Vector3(-28.4, 4.73, 46), Vector2.ZERO, Vector2(40, 2)); geo("steel").box(Vector3(-28.4, 4.68, -2), Vector3(.08, .24, 96), Color.WHITE, 1.0, 0, true)
	_house_co({"v": PackedVector2Array([Vector2(-33.6, -16), Vector2(-33.6, 14), Vector2(-43, 14), Vector2(-43, -16)]) if false else PackedVector2Array([Vector2(-43, -16), Vector2(-33.6, -16), Vector2(-33.6, 14), Vector2(-43, 14)]), "p": [0, 0, 0, 0], "e": [2, 2, 2, 1], "f": 1, "s": "rep", "n": ""}, 9001)
	_ck = "estacion"; _label("ESTACIÓN FACATATIVÁ", Vector3(-33.4, 3.55, -1), Vector3(1, 0, 0), .0045, Color("2b2118"), false)
	for i in 4: var p := Vector3(-30.4, 4.2, -38 + i * 24.0); _lamp_light(p, Color("ffe2b4"), 5.0); geo("lamp_0").box(p + Vector3(0, .15, 0), Vector3(.2, .06, 1.2), Color.WHITE, 1.0, 0, true)
	for i in 46: _tree(Vector3(rng.randf_range(-60, -46), .16, rng.randf_range(-280, 240)), rng.randf_range(4.0, 8.0)) if rng.randf() < .8 else _grassy(Vector3(rng.randf_range(-58, -38), .16, rng.randf_range(-280, 240)), Vector2(8, 10), 14)

## Paso a nivel de la calle 7: calzada elevada con rampas a ambos lados de la carrilera.
func _ramp() -> void:
	var z0 := -298.0; var z1 := -286.5; var pr: Array = [Vector2(-34.0, 0.0), Vector2(-29.7, .34), Vector2(-18.7, .34), Vector2(-14.4, 0.0)]; var body := _body("PasoNivel") if colliders else null
	for i in 3:
		var a: Vector2 = pr[i]; var b: Vector2 = pr[i + 1]; geo("yard").quad(Vector3(a.x, a.y + .012, z0), Vector3(b.x, b.y + .012, z0), Vector3(b.x, b.y + .012, z1), Vector3(a.x, a.y + .012, z1), Vector2.ZERO, Vector2(2, 2))
		if body: var s := ConvexPolygonShape3D.new(); s.points = _wedge(a, b, z0, z1); var c := CollisionShape3D.new(); c.shape = s; body.add_child(c)
	for k in 4: # cruz de San Andrés
		var x: float = [-31.5, -17.2][k % 2]; var s := -1 if k < 2 else 1; var p := Vector3(x, .1, -291.5 + s * 4.4); geo("steel").tube(p, p + Vector3(0, 2.6, 0), .04, .04, 8)
		for e in [-1, 1]: var d := Vector3(0, .42, .42 * e); geo("whitepaint").tube(p + Vector3(0, 2.3, 0) - d, p + Vector3(0, 2.3, 0) + d, .06, .06, 4)

func _wedge(a: Vector2, b: Vector2, z0: float, z1: float) -> PackedVector3Array:
	var v := PackedVector3Array()
	for z in [z0, z1]: for q in [a, b, Vector2(b.x, -.4), Vector2(a.x, -.4)]: v.append(Vector3(q.x, q.y, z))
	return v

func _relay_co() -> void: # repetidor cercado, al otro lado de la carrilera
	_ck = "relay"; var a := hw; var b := fx; hw += 14.0; fx += 14.0; _lot_relay(-1, -340.0, Vector3(-48, .16, -316)); hw = a; fx = b
