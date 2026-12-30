class_name NxStreet
extends RefCounted
## Vida de la calle: casco, caja de domicilio, sombrilla, frutas, termos, vitrina, remiendos y huecos. Las bolsas, canastas, carritos y sillas son modelos reales (Poly Haven).

const NONE := Color(0, 0, 0, 0)
const KIND := ["Tintos", "Frutas", "Comidas", "Chaza"]
const SELL := [["un tinto", 1500], ["una porción de mango", 3500], ["una empanada", 2500], ["una chocolatina", 2000]]

static func _pl(c: Color, r := .4, m := 0.0, two := false) -> StandardMaterial3D: var s := StandardMaterial3D.new(); s.albedo_color = c; s.vertex_color_use_as_albedo = true; s.vertex_color_is_srgb = true; s.roughness = r; s.metallic = m; s.cull_mode = BaseMaterial3D.CULL_DISABLED if two else BaseMaterial3D.CULL_BACK; return s

## Perfil de revolución con `n` lados; cada punto es (radio, altura).
static func _lathe(g: NxGeo, c: Vector3, pr: Array, col: Color, n := 18) -> void: g.loft(pr.map(func(p: Vector2) -> Array: return range(n).map(func(i: int) -> Vector3: return c + Vector3(cos(TAU * i / n) * p.x, p.y, sin(TAU * i / n) * p.x))), col)

static func warm() -> void:
	if NxKit._src.has("st"): return
	var L: Dictionary = {}; NxKit._src["st"] = L; var plastic := _pl(Color.WHITE, .38); var steel := _pl(Color(.75, .77, .78), .32, .85); var cloth := _pl(Color.WHITE, .85, 0.0, true); var skin := _pl(Color.WHITE, .5); L["casco"] = _helmet(); L["caja"] = _box(plastic)
	# remiendo: parche irregular de asfalto nuevo; hueco: normales de cuenco sobre el plano para que la luz lo hunda
	var r := RandomNumberGenerator.new(); r.seed = 7; var tar := (NxMats.real("asphalt/asphalt_02", 1.7, Color("a3a19d"), .95, true) as StandardMaterial3D).duplicate() as StandardMaterial3D; tar.render_priority = 1; var gr := (NxMats.real("asphalt/worn_asphalt", .8, Color("d8d2c8"), 1.0, true) as StandardMaterial3D).duplicate() as StandardMaterial3D
	for v in 3:
		var g := NxGeo.new(); var N := 28; var rim: Array = []; var ax := r.randf_range(.75, 1.0); var az := r.randf_range(.5, .9)
		for i in N: var a := TAU * i / N; var k := pow(pow(absf(cos(a)), 6.0) + pow(absf(sin(a)), 6.0), -1.0 / 6.0) * r.randf_range(.95, 1.04); rim.append(Vector3(cos(a) * k * ax, 0, sin(a) * k * az))
		for i in N: _tri(g, Vector3.ZERO, rim[i], rim[(i + 1) % N], Color.WHITE, Color.WHITE, Color(.72, .72, .72), 0.0)
		L["parche%d" % v] = [g.st.commit(), Transform3D.IDENTITY]; (L["parche%d" % v][0] as ArrayMesh).surface_set_material(0, tar)
		var h := NxGeo.new(); var rs: Array = []
		for j in 5: rs.append(range(N).map(func(i: int) -> Vector3: var a := TAU * i / N; var k: float = (1.0 + .16 * sin(a * 3 + v) + .09 * sin(a * 7 + v * 2) + .05 * sin(a * 13)) * [1.0, .88, .7, .42, .0][j]; return Vector3(cos(a) * k, 0, sin(a) * k * .74)))
		var sl := [0.0, .95, .8, .25, 0.0]; var cl := [Color(.62, .61, .6), Color(.5, .47, .44), Color(.4, .36, .32), Color(.27, .24, .21), Color(.22, .2, .18)]
		for j in 4: for i in N: var q := (i + 1) % N; _tri2(h, [rs[j][i], rs[j][q], rs[j + 1][q]], [sl[j], sl[j], sl[j + 1]], [cl[j], cl[j], cl[j + 1]]); _tri2(h, [rs[j][i], rs[j + 1][q], rs[j + 1][i]], [sl[j], sl[j + 1], sl[j + 1]], [cl[j], cl[j + 1], cl[j + 1]])
		L["hueco%d" % v] = [h.st.commit(), Transform3D.IDENTITY]; (L["hueco%d" % v][0] as ArrayMesh).surface_set_material(0, gr)
	# sombrilla de ocho gajos con faldón y varillas
	for v in 3:
		var c := NxGeo.new(); var s := NxGeo.new(); var pal: Array = [[Color("c2271f"), Color("f2ede2")], [Color("1f6f43"), Color("f0c22e")], [Color("20508f"), Color("e9e6df")]][v]; s.tube(Vector3.ZERO, Vector3(0, 2.42, 0), .019, .017, 10); _lathe(s, Vector3.ZERO, [Vector2(.0, .0), Vector2(.2, .0), Vector2(.2, .05), Vector2(.05, .1), Vector2(.03, .22)], Color.WHITE)
		for i in 8:
			var a := TAU * i / 8; var b := TAU * (i + 1) / 8; var A := Vector3(cos(a), 0, sin(a)); var B := Vector3(cos(b), 0, sin(b)); var prA := Vector3(0, 2.4, 0); var prB := prA; s.tube(Vector3(0, 1.95, 0), A * .62 + Vector3(0, 2.22, 0), .005, .005, 4)
			for j in range(1, 6): var f := j / 5.0; var y := 2.4 - .36 * pow(f, 1.45); var nA := A * 1.12 * f + Vector3(0, y, 0); var nB := B * 1.12 * f + Vector3(0, y, 0); c.quad(prB, prA, nA, nB, Vector2.ZERO, Vector2.ONE, pal[i % 2]); prA = nA; prB = nB
			for j in 4: var u0 := j / 4.0; var u1 := (j + 1) / 4.0; var p0 := prB.lerp(prA, u0); var p1 := prB.lerp(prA, u1); var d0 := .1 + .05 * sin(u0 * PI); var d1 := .1 + .05 * sin(u1 * PI); c.quad(p0, p1, p1 - Vector3(0, d1, 0), p0 - Vector3(0, d0, 0), Vector2.ZERO, Vector2.ONE, pal[i % 2])
		L["sombrilla%d" % v] = _mesh([[cloth, c], [steel, s]])
	# frutas a granel en montón: mango, naranja, aguacate, banano, mandarina, papaya
	var FR := [[Color("d98a1e"), Color("c4501f"), .052, 1.35], [Color("ee8a12"), Color("f29a1c"), .043, 1.0], [Color("2f4a1c"), Color("22381a"), .05, 1.45], [Color("e9c22c"), Color("d8b426"), .03, 4.4], [Color("e8781a"), Color("db6614"), .035, .85], [Color("d7a033"), Color("8aa13a"), .075, 1.9]]
	for v in FR.size():
		var g := NxGeo.new(); var f: Array = FR[v]; var rr: float = f[2]; var sx := .2; var sz := .155; var y := .1
		for lv in 3:
			var x := -sx + rr
			while x < sx - rr * .5:
				var z := -sz + rr
				while z < sz - rr * .5:
					var c := Vector3(x + r.randf_range(-.3, .3) * rr, .15 + y * lv * .75 + r.randf_range(-.2, .2) * rr, z + r.randf_range(-.3, .3) * rr); var col: Color = (f[0] as Color).lerp(f[1], r.randf()); var bs := Basis(Vector3.UP, r.randf() * TAU if float(f[3]) < 3.0 else r.randf_range(-.25, .25)) * Basis(Vector3.RIGHT, r.randf_range(-.3, .3)); var ln := rr * float(f[3]); var rg: Array = []
					for j in 6: var t := j / 5.0; var w := sqrt(maxf(.02, 1.0 - pow(t * 2.0 - 1.0, 2.0))) * rr * (1.0 - .16 * t); var bend := (.35 * rr * 4.0 * t * (1.0 - t)) if float(f[3]) > 3.0 else 0.0; rg.append(range(8).map(func(i: int) -> Vector3: return c + bs * Vector3(cos(TAU * i / 8) * w, sin(TAU * i / 8) * w + bend, lerpf(-ln, ln, t) * (.98 if float(f[3]) > 1.0 else 1.0))))
					g.loft(rg, col); z += maxf(rr * 2.05, ln * 1.9)
				x += rr * 2.05
			sx -= rr * .7; sz -= rr * .7
		L["fruta%d" % v] = _mesh([[skin, g]])
	# termos, vasos y azúcar del puesto de tintos
	var tb := NxGeo.new(); var ts := NxGeo.new(); var tc := [Color("a82420"), Color("22508c"), Color("1f6a44"), Color("33383c")]
	for i in 4:
		var c := Vector3(-.36 + i * .2, 0, -.06 + (i % 2) * .05); _lathe(tb, c, [Vector2(.0, .0), Vector2(.07, .0), Vector2(.075, .015), Vector2(.075, .26), Vector2(.06, .3), Vector2(.045, .32)], tc[i]); _lathe(ts, c, [Vector2(.047, .315), Vector2(.05, .33), Vector2(.05, .385), Vector2(.043, .4), Vector2(.0, .402)], Color.WHITE, 16)
		for j in 6: var a := -PI * .5 + PI * j / 6.0; var b := -PI * .5 + PI * (j + 1) / 6.0; tb.tube(c + Vector3(0, .17 + sin(a) * .09, -.07 - cos(a) * .045), c + Vector3(0, .17 + sin(b) * .09, -.07 - cos(b) * .045), .009, .009, 6, Color("1a1c1e"))
	for i in 3: var c := Vector3(.12 + i * .085, 0, .17); for j in 9: _lathe(tb, c + Vector3(0, j * .012, 0), [Vector2(.024, .0), Vector2(.034, .072), Vector2(.036, .074), Vector2(.033, .07)], Color("f1ece1"), 12)
	L["termos"] = _mesh([[plastic, tb], [steel, ts]])
	# vitrina de fritos: marco de acero, vidrio, bandejas, empanadas y arepas
	var fs := NxGeo.new(); var ff := NxGeo.new(); var fg := NxGeo.new(); var W := .5; var D := .24; var H := .42
	for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: fs.tube(Vector3(q[0] * W, 0, q[1] * D), Vector3(q[0] * W, H, q[1] * D), .009, .009, 6)
	for y in [.0, .2, H]: for q in [[-1, -1, 1, -1], [1, -1, 1, 1], [1, 1, -1, 1], [-1, 1, -1, -1]]: fs.tube(Vector3(q[0] * W, y, q[1] * D), Vector3(q[2] * W, y, q[3] * D), .009, .009, 6)
	for y in [.012, .205]: fs.loft([NxCity._ring(-D, W, y, y + .012), NxCity._ring(D, W, y, y + .012)])
	fs.loft([NxCity._ring(-D - .01, W + .01, H, H + .02), NxCity._ring(D + .01, W + .01, H, H + .02)])
	for lv in 2:
		for i in 8:
			for j in 3:
				var c := Vector3(-.42 + i * .12, .04 + lv * .195, -.14 + j * .14); var bs := Basis(Vector3.UP, r.randf_range(-.25, .25)); var col := Color("d29a3c").lerp(Color("b97a26"), r.randf())
				if lv == 0: ff.loft(range(7).map(func(k: int) -> Array: var t := k / 6.0; var a := PI * t; return range(8).map(func(e: int) -> Vector3: var b := TAU * e / 8; return c + bs * (Vector3(cos(a), 0, 0) * .052 + Vector3(0, sin(b) * .017 * maxf(.15, sin(a)), (cos(b) * .5 + .5) * .042 * sin(a))))), col)
				else: _lathe(ff, c, [Vector2(.0, -.008), Vector2(.04, -.008), Vector2(.05, .0), Vector2(.04, .009), Vector2(.0, .01)], Color("ecd9a4").lerp(Color("c79a55"), r.randf() * .7), 14)
	for q in [[Vector3(-W, H, D), Vector3(W, H, D), Vector3(W, 0, D), Vector3(-W, 0, D)], [Vector3(W, H, D), Vector3(W, H, -D), Vector3(W, 0, -D), Vector3(W, 0, D)], [Vector3(-W, H, -D), Vector3(-W, H, D), Vector3(-W, 0, D), Vector3(-W, 0, -D)]]: fg.quad(q[0], q[1], q[2], q[3], Vector2.ZERO, Vector2.ONE)
	var gl := StandardMaterial3D.new(); gl.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; gl.albedo_color = Color(.8, .9, .92, .13); gl.roughness = .03; gl.metallic_specular = .9; gl.cull_mode = BaseMaterial3D.CULL_DISABLED; L["vitrina"] = _mesh([[steel, fs], [skin, ff], [gl, fg]])
	# paquetes de la chaza: bolsas infladas y cajas de dulces por repisa
	var pk := NxGeo.new(); var pc := ["e0b21c", "c62a22", "1f64a8", "e97a1b", "2c8a4a", "f0ece2", "7a2f86", "d84a7a"]
	for i in 11:
		var x := -.45 + i * .09; var col := Color(pc[i % 8]); var hh := .15 + .03 * (i % 3); var rg: Array = []
		for k in 6: var t := k / 5.0; var w := .04 * (1.0 if k in [0, 5] else .93); var dp := .003 + .024 * sin(t * PI); rg.append(range(10).map(func(e: int) -> Vector3: var b := TAU * e / 10; return Vector3(x + cos(b) * w, t * hh, .1 + sin(b) * dp - t * .02)))
		pk.loft(rg, col)
	L["paquetes"] = _mesh([[_pl(Color.WHITE, .24), pk]])

static func _mesh(parts: Array) -> Array: return NxFaca._mesh(parts)

static func _tri(g: NxGeo, a: Vector3, b: Vector3, c: Vector3, ca: Color, _cb: Color, cc: Color, _s: float) -> void:
	for q in [[a, ca], [b, cc], [c, cc]]: g.st.set_normal(Vector3.UP); g.st.set_tangent(Plane(1, 0, 0, 1)); g.st.set_uv(Vector2((q[0] as Vector3).x, (q[0] as Vector3).z)); g.st.set_color(q[1]); g.st.add_vertex(q[0])
	g.count += 1

static func _tri2(g: NxGeo, v: Array, s: Array, c: Array) -> void:
	for i in 3: var p: Vector3 = v[i]; var o := Vector3(p.x, 0, p.z).normalized(); g.st.set_normal((Vector3.UP - o * float(s[i])).normalized()); g.st.set_tangent(Plane(1, 0, 0, 1)); g.st.set_uv(Vector2(p.x, p.z)); g.st.set_color(c[i]); g.st.add_vertex(p)
	g.count += 1

## Casco abierto: calota con visera y espuma; mira hacia -Z, origen en el centro de la cabeza.
static func _helmet() -> Array:
	var g := NxGeo.new(); var v := NxGeo.new(); var e := NxGeo.new(); var N := 28; var rg: Array = []; var inn: Array = []; var S := Vector3(.122, .142, .148)
	for j in 13:
		var t := j / 12.0; var ring: Array = []; var r2: Array = []
		for i in N:
			var a := TAU * i / N; var fr := clampf(-sin(a), 0.0, 1.0); var low := lerpf(-.78, .34, smoothstep(.45, .8, fr)); var th := lerpf(asin(low), PI * .499, t); var p := Vector3(cos(th) * cos(a), sin(th), cos(th) * sin(a)); p.z *= 1.0 + .05 * clampf(sin(a), 0, 1); ring.append(p * S); r2.append(p * S * .9)
		rg.append(ring); inn.append(r2)
	g.loft(rg); e.loft(inn.slice(0, 5), Color("17181a")); var lip: Array = [rg[0], rg[0].map(func(p: Vector3) -> Vector3: return p * 1.03), rg[0].map(func(p: Vector3) -> Vector3: return p * .95 - Vector3(0, .006, 0))]; e.loft(lip, Color("131416"))
	for j in 5: # visera curva
		for i in 12:
			var f := func(u: int, w: int) -> Vector3: var a := -PI * .5 + (u / 12.0 - .5) * 2.1; var th := lerpf(-.62, .42, w / 5.0); return Vector3(cos(th) * cos(a), sin(th), cos(th) * sin(a)) * S * 1.045
			v.quad(f.call(i, j + 1), f.call(i + 1, j + 1), f.call(i + 1, j), f.call(i, j), Vector2.ZERO, Vector2.ONE)
	var sh := NxKit.car_paint(); var vm := StandardMaterial3D.new(); vm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; vm.albedo_color = Color(.02, .025, .03, .72); vm.roughness = .06; vm.metallic_specular = .9; vm.cull_mode = BaseMaterial3D.CULL_DISABLED; return _mesh([[sh, g], [_pl(Color.WHITE, .9, 0.0, true), e], [vm, v]])

## Caja térmica de domicilio: cuerpo de tela con esquinas redondas, tapa, ribete y reflectivo.
static func _box(m: Material) -> Array:
	var g := NxGeo.new(); var t := NxGeo.new(); var q := func(y: float, k: float) -> Array: return range(24).map(func(i: int) -> Vector3: var a := TAU * (i + .5) / 24; var c := cos(a); var s := sin(a); return Vector3(signf(c) * pow(absf(c), .28) * .205 * k, y, signf(s) * pow(absf(s), .28) * .205 * k))
	g.loft([q.call(0.0, .9), q.call(.012, .99), q.call(.2, 1.0), q.call(.36, .995)]); g.loft([q.call(.36, 1.02), q.call(.40, 1.02), q.call(.418, .97), q.call(.424, .6), q.call(.425, .02)])
	t.loft([q.call(.355, 1.028), q.call(.368, 1.028)], Color("15171a")); t.loft([q.call(.12, 1.004), q.call(.15, 1.004)], Color("d9dfe2")); return _mesh([[_pl(Color.WHITE, .72), g], [m, t]])

## Puesto completo sobre el andén: `yaw` mira al lado contrario de la calle.
static func stand(c: NxCity, p: Vector3, yaw: float, kind: int, r: RandomNumberGenerator) -> void:
	var k := c.kit; var x := Transform3D(Basis(Vector3.UP, yaw), p)
	var put := func(lb: String, n: String, v: Vector3, a := 0.0, far := 90.0) -> void: k.put(lb, n, x * Transform3D(Basis(Vector3.UP, a), v), "v", Color.WHITE, NONE, null, far)
	put.call("st", "sombrilla%d" % r.randi_range(0, 2), Vector3(-.15, 0, -.28), r.randf(), 160.0)
	match kind:
		0:
			put.call("office/tool_cart", "tool_cart", Vector3(.15, 0, 0)); put.call("st", "termos", Vector3(.15, .955, 0)); put.call("office/metal_stool_02", "metal_stool_02", Vector3(-.85, 0, -.1)); put.call("city/plastic_crate_02", "plastic_crate_02", Vector3(1.05, 0, -.1), .2)
		1:
			for i in 3: put.call("city/wooden_crate_01", "wooden_crate_01", Vector3(-.62 + i * .84, 0, .0)); put.call("city/wooden_crate_01", "wooden_crate_01", Vector3(-.62 + i * .84, .32, -.05), 0.0, 90.0 if i != 1 else .01)
			for i in 6: var y := .63 if (i / 2) != 1 else .31; var v := Vector3(-.84 + (i % 2) * .5 + (i / 2) * .78, y, .0); put.call("city/plastic_crate_02", "plastic_crate_02", v); put.call("st", "fruta%d" % i, v)
		2:
			put.call("office/tool_cart", "tool_cart", Vector3(.1, 0, 0)); put.call("st", "vitrina", Vector3(.1, .955, 0)); for i in 2: put.call("office/plastic_monobloc_chair_01", "plastic_monobloc_chair_01", Vector3(1.25 + i * .72, 0, -.1), r.randf_range(-.4, .4))
			put.call("city/metal_trash_can", "metal_trash_can", Vector3(-1.45, 0, 0), 0.0)
		3:
			var sh := Transform3D(Basis.IDENTITY.scaled(Vector3(.105, .075, .085)), Vector3(.05, 0, 0)); k.put("office/steel_frame_shelves_01", "steel_frame_shelves_01", x * sh, "v", Color.WHITE, NONE, null, 90.0)
			for y in [.42, .82, 1.2]: put.call("st", "paquetes", Vector3(.05, y, .02)); put.call("st", "paquetes", Vector3(.09, y, -.12))
			put.call("office/metal_stool_02", "metal_stool_02", Vector3(-.95, 0, -.05)); put.call("city/cardboard_box_01", "cardboard_box_01", Vector3(.95, 0, -.05), .3)
