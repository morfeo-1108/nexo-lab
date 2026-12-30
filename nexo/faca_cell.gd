class_name NxFacaCell
extends NxFaca
## Un sector de 96 m de Facatativá con todo su detalle. Se arma en un hilo de trabajo y se añade ya terminado.

static var _mc: Dictionary = {}
var key: Vector2i
var paths: Array = [] ## recorridos de andén
var puestos: Array = [] ## ventas ambulantes [posición, giro, tipo]
var _tri_c := PackedVector3Array() ## colisión: una sola malla por sector
var _parked: Array = []

const STYLE := ["int", "com", "res", "rep", "taller", "lite", "pub", "nave"]
const WALL := ["w_plaster", "w_stucco", "w_brick", "w_dirty"]
const KEYS := ["w_plaster", "w_stucco", "w_brick", "w_dirty", "roofc", "zinc", "tile", "wood", "soffit", "fascia", "steel", "plate", "tankk", "curb", "concrete", "whitepaint", "wire", "ballast", "rail", "paint", "dark", "grass", "walk", "yard", "patio", "water", "floor", "iron_", "white", "cloth"]

func _init(k: Vector2i, col := false) -> void: super("facatativa", col); key = k; name = "S_%d_%d" % [k.x, k.y]

func _ready() -> void: pass

func _process(_d: float) -> void: pass

func _exit_tree() -> void: pass

func set_power(v: Vector4) -> void: _city_power(v)

## Todo lo que los hilos van a leer se carga antes en el hilo principal.
static func warm(c: NxFaca) -> void:
	if not _mc.is_empty(): return
	for k in KEYS: if k != "iron_": _mc[k] = c._base_mat(k)
	NxMats.glass(); NxMats.glow(Color(str(c.spec.lamp)), 9.0); load("res://fonts/Sora.woff2"); load("res://shaders/shaft.gdshader")
	for p in ["city/modular_chainlink_fence", "vehicles/car_hatchback", "vehicles/car_sedan", "vehicles/car_suv", "vehicles/car_pickup", "vehicles/car_minivan"] + c.spec.trees.map(func(t: String) -> String: return ("colonial_port/" if t.begins_with("pachira") else ("rural_faca/" if t.begins_with("island") else "city/")) + t) + ["city/trashbag", "city/plastic_crate_02", "city/wooden_crate_01", "city/cardboard_box_01", "city/metal_trash_can", "office/tool_cart", "office/metal_stool_02", "office/plastic_monobloc_chair_01", "office/steel_frame_shelves_01", "street/moto_trabajo", "street/moto_barrio", "street/moto_trail", "street/compacto", "street/taxi_base", "street/camion_reparto"]: NxKit.lib(p)
	NxStreet.warm(); NxCar.street()
	var L: Dictionary = NxKit._src["co"]; var pg := NxGeo.new(); var ps := NxGeo.new(); pg.tube(Vector3.ZERO, Vector3(0, 8.8, 0), .16, .11, 10) # poste de concreto con cruceta
	ps.box(Vector3(0, 7.9, 0), Vector3(1.7, .09, .09), Color.WHITE, 1.0, 0, true); for e in [-.75, -.25, .25, .75]: ps.tube(Vector3(e, 7.94, 0), Vector3(e, 8.1, 0), .04, .03, 6)
	ps.box(Vector3(.17, 6.6, 0), Vector3(.05, .9, .10), Color.WHITE, 1.0, 0, true); L["post"] = _mesh([[_mc.concrete, pg], [_mc.steel, ps]])
	var tr := NxGeo.new(); tr.tube(Vector3(.42, 6.1, 0), Vector3(.42, 7.1, 0), .25, .25, 14); tr.tube(Vector3(.42, 7.1, 0), Vector3(.42, 7.16, 0), .25, .05, 14); tr.tube(Vector3(.42, 6.04, 0), Vector3(.42, 6.1, 0), .05, .25, 14); L["trafo"] = _mesh([[_mc.steel, tr]])
	var am := NxGeo.new(); am.tube(Vector3(.1, 7.3, 0), Vector3(1.6, 7.95, 0), .035, .03, 6); am.loft([_ring(-.36, .09, 0, .07), _ring(-.28, .14, -.02, .09), _ring(.2, .14, -.02, .10), _ring(.36, .05, .02, .08)], Color.WHITE, Transform3D(Basis(Vector3.UP, PI * .5), Vector3(1.95, 7.95, 0))); L["arm"] = _mesh([[_mc.steel, am]])
	var mh := NxGeo.new(); var N := 24
	for i in N: # tapa de alcantarilla: aro, disco rehundido y grafilado
		var a := TAU * i / N; var b := TAU * (i + 1) / N; var A := Vector3(cos(a), 0, sin(a)); var B := Vector3(cos(b), 0, sin(b)); mh.quad(A * .34, B * .34, B * .39 , A * .39, Vector2.ZERO, Vector2.ONE, Color(.55, .55, .55)); mh.quad(Vector3(0, -.004, 0), Vector3(0, -.004, 0), B * .335 - Vector3(0, .004, 0), A * .335 - Vector3(0, .004, 0), Vector2.ZERO, Vector2.ONE, Color(.36, .35, .34))
	for i in 9: var o := (i - 4) * .066; var h := sqrt(maxf(0.0, .10 - o * o)); mh.box(Vector3(0, .001, o), Vector3(h * 2.0, .008, .02), Color(.46, .45, .44)); mh.box(Vector3(o, .001, 0), Vector3(.02, .008, h * 2.0), Color(.46, .45, .44))
	var im := StandardMaterial3D.new(); im.vertex_color_use_as_albedo = true; im.metallic = .7; im.roughness = .55; im.cull_mode = BaseMaterial3D.CULL_DISABLED; L["tapa"] = _mesh([[im, mh]])

func _mat(k: String) -> Material: return _mc[k] if _mc.has(k) else super(k)

func build() -> void:
	var e: Array = CT.cells["%d_%d" % [key.x, key.y]]; var f := FileAccess.open("res://data/faca/cells.bin", FileAccess.READ); f.seek(int(e[0])); var w: Dictionary = JSON.parse_string(f.get_buffer(int(e[1])).decompress(int(e[2]), FileAccess.COMPRESSION_DEFLATE).get_string_from_utf8()); rng.seed = hash(key); var i := 0
	for b in w.get("b", []): _lote(b, i); i += 1
	_ck = "d"; for q in w.get("k", []): _kerb(q)
	for p in w.get("p", []): _post(p)
	for m in w.get("m", []): kit.put("co", "tapa", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(m[0] * .01, .013 if int(m[2]) == 1 else .178, m[1] * .01)), "d", Color.WHITE, Color(0, 0, 0, 0), null, 70.0, false)
	for q in w.get("w", []): _wall(Vector3(q[0] * .01, .14, q[1] * .01), Vector3(q[2] * .01, .14, q[3] * .01))
	for q in w.get("f", []): _ck = "m"; _fence2(Vector3(q[0] * .01, .14, q[1] * .01), Vector3(q[2] * .01, .14, q[3] * .01))
	_ck = "t"; for t in w.get("t", []): _tree(Vector3(t[0] * .01, .12, t[1] * .01), t[2] * .1); _pole_c(Vector3(t[0] * .01, .1, t[1] * .01), .22)
	for n in w.get("n", []): _plate(n)
	_ck = "v"
	for c in w.get("c", []):
		var md: String = ["car_hatchback", "car_sedan", "car_suv", "car_pickup", "car_minivan", "compacto", "compacto", "motos", "motos", "motos", "camion_reparto"][rng.randi() % 11]; var o := Vector3(c[0] * .01, 0, c[1] * .01)
		if md == "motos": # tres en batería donde cabía un carro
			for n in 3: var m: String = ["moto_trabajo", "moto_barrio", "moto_trail"][rng.randi() % 3]; parked(o + Basis(Vector3.UP, c[2]) * Vector3(0, 0, -1.5 + n * 1.35), float(c[2]) + PI * .5 * (1.0 if rng.randf() < .5 else -1.0) + rng.randf_range(-.18, .18), m)
		else: parked(o, c[2], md)
	_ck = "d"; for q in w.get("d", []): var a := Vector3(q[0] * .01, .014, q[1] * .01); var b := Vector3(q[2] * .01, .014, q[3] * .01); var t := (b - a).normalized(); var s := Vector3(-t.z, 0, t.x) * .065; geo("whitepaint").quad(a - s, b - s, b + s, a + s, Vector2.ZERO, Vector2.ONE, Color("c9a23c"))
	for q in w.get("h", []): # remiendos (1) y huecos (0) de la calzada
		var s := float(q[2]) * .01; var hole := int(q[4]) == 0; kit.put("st", ("hueco%d" if hole else "parche%d") % (absi(int(q[0])) % 3), Transform3D(Basis(Vector3.UP, -float(q[3])).scaled_local(Vector3(s * (.62 if hole else 1.25), 1, s * (.62 if hole else .8))), Vector3(q[0] * .01, .011 if hole else .008, q[1] * .01)), "d", Color.WHITE, NxStreet.NONE, null, 85.0, false)
	for q in w.get("g", []): # la basura sale al poste la noche de recolección
		for n in rng.randi_range(2, 5): var a := rng.randf() * TAU; var s := rng.randf_range(.75, 1.15); kit.put("city/trashbag", "trashbag", Transform3D(Basis(Vector3.UP, a).scaled(Vector3(s, s * rng.randf_range(.8, 1.1), s)), Vector3(q[0] * .01 + cos(a) * .3, .15, q[1] * .01 + sin(a) * .3)), "v", Color.WHITE, NxStreet.NONE, null, 95.0)
	for q in w.get("v", []): var p := Vector3(q[0] * .01, .16, q[1] * .01); puestos.append([p, float(q[2]), int(q[3])]); NxStreet.stand(self, p, q[2], int(q[3]), rng); _pole_c(p, .7)
	for r in w.get("r", []): _track(r)
	for a in w.get("a", []): var v := PackedVector2Array(); for k in range(0, a.size(), 2): v.append(Vector2(a[k] * .01, a[k + 1] * .01)); paths.append(v)
	kit.commit(self); _commit()
	if colliders and _tri_c.size() > 0: var bd := _body("Muros"); var sh := ConcavePolygonShape3D.new(); sh.backface_collision = true; sh.set_faces(_tri_c); var c := CollisionShape3D.new(); c.shape = sh; bd.add_child(c)

# --- colisión -----------------------------------------------------------------------
func _face_c(a: Vector2, b: Vector2, y0: float, y1: float) -> void:
	if not colliders: return
	var A := Vector3(a.x, y1, a.y); var B := Vector3(b.x, y1, b.y); var C := Vector3(b.x, y0, b.y); var E := Vector3(a.x, y0, a.y); _tri_c.append_array([A, B, C, A, C, E])

func _pole_c(p: Vector3, r: float) -> void:
	for i in 4: var a := TAU * i / 4; var b := TAU * (i + 1) / 4; _face_c(Vector2(p.x + cos(a) * r, p.z + sin(a) * r), Vector2(p.x + cos(b) * r, p.z + sin(b) * r), p.y, p.y + 3.0)

# --- edificios ----------------------------------------------------------------------
func _lote(b: Array, idx: int) -> void:
	var v := PackedVector2Array(); for k in range(0, b[0].size(), 2): v.append(Vector2(b[0][k] * .01, b[0][k + 1] * .01))
	var st: String = STYLE[int(b[2])]; var f := int(b[1]); var h := _h(f) if st != "lite" else 2.55; var y := .16; var wk: String = WALL[int(b[3])]; var tn := int(b[4]); var rf := int(b[5]); var e: String = b[6]; var nm: String = b[7]; var rep := st == "rep"
	var tint := Color("f6f1e4") if rep else (Color(str(PAINTS[tn])) if wk in ["w_plaster", "w_stucco"] else Color.WHITE * (.82 + .02 * tn)); tint.a = 1.0; if st == "taller": tint = Color("e8cf9a")
	var gk := wk if wk != "w_plaster" and wk != "w_stucco" else ("w_stucco" if rep else "w_dirty"); var gt := tint if rep else Color.WHITE * .92; gt.a = 1.0; _ck = "h%d" % (idx % 3 if false else 0); var front := -1; var fl := 0.0; var B := {"f": f, "p": v, "n": nm}
	if h > 9.0: var r := bounds(v); var c := r.get_center(); _occlude(Vector3(c.x, h * .5, c.y), Vector3(r.size.x * .55, h - .6, r.size.y * .55))
	for i in v.size():
		var a := v[i]; var c := v[(i + 1) % v.size()]; var L := a.distance_to(c); if L < .05: continue
		var k := int(e[i]); if k > 0: _face_c(a, c, 0.0, y + h)
		if k == 0: continue
		var t := (c - a) / L; var n := Vector3(t.y, 0, -t.x); var rt := Vector3(-t.x, 0, -t.y); var o := Vector3(c.x, y, c.y)
		if k == 2 and L > 1.5 and st != "lite":
			_face(o, rt, n, L, f, st, wk, tint, B, L > fl)
			if L > fl: fl = L; front = i
		else:
			_pane(geo(gk), o, rt, 0, L, -.1, h, gt)
			if k == 1 and st in ["com", "res", "pub"] and L > 3.4: for j in f: var p := o + rt * (L * .5 + 1.5) + Vector3.UP * (0.0 if j == 0 else GH + UH * (j - 1)); _put("wins", p + n * .13, rt, n, Color.WHITE, 0.0, -1.0, 110.0)
	if st == "lite": _poly("zinc", v, y + h + .02); return
	if rf > 0 and v.size() == 4: _gable(v, maxi(front, 0), y + h, "tile" if rf == 1 else "zinc", gk, gt)
	else:
		_poly("zinc" if rf == 2 else "roofc", v, y + h + .02); var ph := (.75 if f > 1 else .5) if st != "int" else .25
		for i in v.size():
			var a := v[i]; var c := v[(i + 1) % v.size()]; var L := a.distance_to(c); if L < .3: continue
			var t := (c - a) / L; var n := Vector3(t.y, 0, -t.x); var m := (a + c) * .5; geo(gk if st == "int" else wk).box(Vector3(m.x, y + h + ph * .5, m.y) - n * .08, Vector3(L, ph, .16), gt if st == "int" else tint, 1.0, atan2(-t.y, t.x))
			if st != "int": geo("soffit").box(Vector3(m.x, y + h + ph + .03, m.y) - n * .08, Vector3(L + .06, .06, .24), Color.WHITE, 1.0, atan2(-t.y, t.x))
		if rf == 0 and rng.randf() < (.5 if st != "int" else .18):
			var q := _inside(v)
			if q.x < INF: kit.put("co", "tanque", Transform3D(Basis.IDENTITY, Vector3(q.x, y + h, q.y)), "h", Color("10161a") if rng.randf() < .5 else Color("23507a"), Color(0, 0, 0, 0), null, 240.0)
	if nm != "" and front >= 0 and st != "taller":
		var a := v[front]; var c := v[(front + 1) % v.size()]; var t := (c - a).normalized(); var n := Vector3(t.y, 0, -t.x); var m := (a + c) * .5; _label(nm, Vector3(m.x, y + GH - .28, m.y) + n * .10, n, minf(.0052, (fl - .4) / (nm.length() * 60.0)), Color("2b2118"), false)
		if nm.begins_with("ALCALD"): for k in 3: _flag(Vector3(m.x, y + h * .62, m.y) + n * .2 + Vector3(-t.x, 0, -t.y) * (k - 1) * 2.4, n, k)

# --- calle ----------------------------------------------------------------------------
func _kerb(q: Array) -> void:
	var a := Vector2(q[0], q[1]) * .01; var b := Vector2(q[2], q[3]) * .01; var L := a.distance_to(b); if L < .05: return
	var c := (a + b) * .5; geo("curb").box(Vector3(c.x, .085, c.y), Vector3(L + .05, .19, .16), Color.WHITE, 2.0, atan2(-(b.y - a.y), b.x - a.x))

func _post(p: Array) -> void:
	var o := Vector3(p[0] * .01, .1, p[1] * .01); var d := Vector3(p[2], 0, p[3]); var bs := Basis(d, Vector3.UP, d.cross(Vector3.UP)); _ck = "d"; var c0 := Color(0, 0, 0, 0); kit.put("co", "post", Transform3D(bs, o), "d", Color.WHITE, c0, null, 0.0); _pole_c(o, .2)
	if rng.randf() < .22: kit.put("co", "trafo", Transform3D(bs, o), "d", Color.WHITE, c0, null, 160.0)
	if int(p[4]) == 1:
		kit.put("co", "arm", Transform3D(bs, o), "d", Color.WHITE, c0, null, 170.0); var h := o + d * 1.95 + Vector3(0, 7.95, 0); geo("lamp_%d" % district(o)).box(h + Vector3(0, -.03, 0), Vector3(.2, .015, .2), Color.WHITE, 1.0, 0, true); _lamp_light(h - Vector3(0, .08, 0), Color(str(spec.lamp)), 9.0)
	for l in p[5]: # tendido con catenaria hasta el poste vecino
		var e := Vector3(l[0] * .01, .1, l[1] * .01); var v := e - o; var s := Vector3(-v.z, 0, v.x).normalized(); var g := geo("wire")
		for c in 6:
			var ox := -.7 + c * .45 if c < 4 else .14; var y := 8.0 if c < 4 else 6.6 - (c - 4) * .3; var sag := .3 + rng.randf() * .6; var A := o + s * ox + Vector3(0, y, 0); var B := e + s * ox + Vector3(0, y, 0); var pr := A
			for u in range(1, 6): var f := u / 5.0; var q := A.lerp(B, f) - Vector3(0, sag * 4 * f * (1 - f), 0); g.tube(pr, q, .013, .013, 3); pr = q

func _wall(a: Vector3, b: Vector3) -> void:
	_ck = "m"; var d := b - a; var L := d.length(); var yaw := atan2(-d.z, d.x); var c := (a + b) * .5; var r := hash(Vector2i(roundi(c.x / 14.0), roundi(c.z / 14.0))); var k: String = ["w_brick", "w_dirty", "w_plaster"][absi(r) % 3]; var tn := Color(str(PAINTS[absi(r / 7) % PAINTS.size()])) if k == "w_plaster" else Color.WHITE
	geo(k).box(c + Vector3(0, 1.2, 0), Vector3(L, 2.4, .15), tn, 1.0, yaw); geo("soffit").box(c + Vector3(0, 2.44, 0), Vector3(L + .05, .08, .26), Color.WHITE, 1.0, yaw); _face_c(Vector2(a.x, a.z), Vector2(b.x, b.z), 0, 2.6)

func _fence2(a: Vector3, b: Vector3) -> void:
	var d := b - a; var n := maxi(1, roundi(d.length() / 1.95)); var s := d.length() / (n * 1.95); var bs := Basis(Vector3.UP, atan2(-d.z, d.x)); var p0 := "city/modular_chainlink_fence"; _face_c(Vector2(a.x, a.z), Vector2(b.x, b.z), 0, 2.6)
	for i in n: var p := a + d * (i + 1.0) / n; kit.put(p0, "modular_chainlink_fence_double", Transform3D(bs.scaled_local(Vector3(s, 1, 1)), p), "m", Color.WHITE, Color(0, 0, 0, 0), null, 150.0); kit.put(p0, "modular_chainlink_fence_post", Transform3D(bs, p), "m", Color.WHITE, Color(0, 0, 0, 0), null, 150.0)

func _plate(n: Array) -> void: # nomenclatura en las esquinas
	_ck = "dplaca"; var p := Vector3(n[0] * .01, .14, n[1] * .01); geo("steel").tube(p, p + Vector3(0, 2.75, 0), .035, .035, 8)
	for e in [[Vector2(n[2], n[3]), n[4], 2.6], [Vector2(n[5], n[6]), n[7], 2.3]]:
		var t: Vector2 = e[0]; var nn := Vector3(-t.y, 0, t.x); var tx := str(e[1]).to_upper(); geo("plate").box(p + Vector3(0, e[2], 0), Vector3(1.05, .27, .02), Color.WHITE, 1.0, atan2(-t.y, t.x), true); for f in [-1, 1]: _label(tx, p + Vector3(0, e[2], 0) + nn * .014 * f, nn * f, minf(.00165, .98 / (tx.length() * 56.0)), Color("f4f6f2"), false)

func parked(p: Vector3, yaw: float, model: String) -> void:
	var st := NxCar.street().has(model); var moto := model.begins_with("moto"); var lb := ("street/" if st else "vehicles/") + model; var x := Transform3D(Basis(Vector3.UP, yaw) * Basis(Vector3.BACK, -.13 if moto else 0.0), p); var l := NxKit.lib(lb); var c := NxTraffic.tone(model, rng) if st else paint(rng); for n in l: kit.put(lb, n, x * Transform3D(Basis.IDENTITY, (l[n][1] as Transform3D).origin), "v", c if n == "Body" or not st else Color.WHITE, Color(0, 0, 0, 0), null, 100.0 if moto else 150.0)
	var hw := .3 if moto else .92; var hl := .95 if moto else 2.25; var q: Array = [Vector2(-hw, -hl), Vector2(hw, -hl), Vector2(hw, hl), Vector2(-hw, hl)].map(func(k: Vector2) -> Vector2: var w := x * Vector3(k.x, 0, k.y); return Vector2(w.x, w.z)); for i in 4: _face_c(q[i], q[(i + 1) % 4], 0, 1.5)

## Carrilera: balasto, traviesas y rieles; a ras del asfalto en los pasos a nivel.
func _track(r: Array) -> void:
	_ck = "r"; var v := PackedVector2Array(); for k in range(0, r[0].size(), 2): v.append(Vector2(r[0][k] * .01, r[0][k + 1] * .01))
	var acc := 0.0
	for i in v.size() - 1:
		var a := v[i]; var b := v[i + 1]; var L := a.distance_to(b); if L < .1: continue
		var t := (b - a) / L; var yaw := atan2(-t.y, t.x); var n := maxi(1, roundi(L / 2.0)); var st := L / n
		for k in n:
			var d := acc + (k + .5) * st; var m := a + t * (k + .5) * st; var xg := false; for q in r[1]: if d > float(q[0]) - .8 and d < float(q[1]) + .8: xg = true
			var y := .02 if xg else .30; var s := Vector2(-t.y, t.x); for e in [-.5, .5]: var c: Vector2 = m + s * float(e) * .914; geo("rail").box(Vector3(c.x, y, c.y), Vector3(st + .02, .03 if xg else .15, .065), Color.WHITE, 1.0, yaw)
			if not xg: geo("ballast").box(Vector3(m.x, .12, m.y), Vector3(st + .1, .16, 2.9), Color.WHITE, 1.0, yaw)
		var z := fmod(.72 - fmod(acc, .72), .72)
		while z < L:
			var xg := false; for q in r[1]: if acc + z > float(q[0]) - .5 and acc + z < float(q[1]) + .5: xg = true
			if not xg: var m := a + t * z; kit.put("co", "sleeper", Transform3D(Basis(Vector3.UP, yaw + PI * .5 + rng.randf_range(-.02, .02)), Vector3(m.x, .13, m.y)), "r", Color.WHITE * rng.randf_range(.5, .8), Color(0, 0, 0, 0), null, 110.0)
			z += .72
		acc += L
