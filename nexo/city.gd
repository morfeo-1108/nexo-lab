class_name NxCity
extends Node3D
## Generador procedural de las cinco ciudades. Una semilla por ciudad: siempre sale la misma.

const PITCH := 62.0
const BLOCK := 48.0
const CITIES := {
	"bogota": {"name": "Bogotá", "seed": 47, "h": [12.0, 46.0], "styles": [["fac_brick", .62], ["fac_slab", .24], ["fac_glass", .14]], "lit": .42, "hor": "655c55", "top": "141d29", "fog": "33404a", "dens": .0034, "vol": .012, "rain": true, "lamp": "ffb066"},
	"medellin": {"name": "Medellín", "seed": 1675, "h": [9.0, 42.0], "styles": [["fac_brick", .74], ["fac_slab", .18], ["fac_glass", .08]], "lit": .5, "hor": "6e5a4a", "top": "141d2e", "fog": "3b4148", "dens": .0022, "vol": .008, "rain": false, "lamp": "ffc182"},
	"cartagena": {"name": "Cartagena", "seed": 1533, "h": [7.0, 13.0], "styles": [["fac_colonial", .86], ["fac_slab", .14]], "lit": .46, "hor": "4d5364", "top": "101828", "fog": "35454c", "dens": .0020, "vol": .009, "rain": false, "lamp": "ffbf73"},
	"panama": {"name": "Ciudad de Panamá", "seed": 1519, "h": [48.0, 190.0], "styles": [["fac_glass", .84], ["fac_slab", .16]], "lit": .55, "hor": "476276", "top": "0f1a2a", "fog": "2e4656", "dens": .0020, "vol": .007, "rain": true, "lamp": "cfe4ff"},
	"barranca": {"name": "Barrancabermeja", "seed": 1536, "h": [6.0, 14.0], "styles": [["fac_plant", .66], ["fac_slab", .34]], "lit": .36, "hor": "6a5648", "top": "181a1e", "fog": "484846", "dens": .0030, "vol": .012, "rain": false, "lamp": "ff9b4a"}}

var id := "bogota"
var spec: Dictionary
var rng := RandomNumberGenerator.new()
var ground: ShaderMaterial
var geos: Dictionary = {}
var lamp_nodes: Array = [] ## [Light3D, distrito]
var cabins: Array[Node3D] = []
var flare: Node3D
var gate: NxCloth
var colliders := false
var _light_base: Dictionary = {}
var _t := 0.0
var _ck := "base"
var footprints: Array[Rect2] = [] ## plantas de edificios para el mapa
var signal_mats: Array[StandardMaterial3D] = []
var _power := Vector4(-1, -1, -1, -1)

func _init(city_id := "bogota", with_colliders := false) -> void: id = city_id; spec = CITIES[city_id]; name = "City_" + city_id; colliders = with_colliders

## Cada malla se agrupa por material y sector (`_ck`). Los sectores «d…» son detalle y se ocultan a distancia (LOD).
func geo(k: String) -> NxGeo:
	var q := k + "@" + _ck
	if not geos.has(q): geos[q] = NxGeo.new()
	return geos[q]

static func sector(z: float) -> int: return clampi(int(floor(z / PITCH)), -10, 3)

static func district(p: Vector3) -> int: return (0 if p.x < 0.0 else 1) + (0 if p.z > -150.0 else 2)

static var _plans: Dictionary = {}

## Plantas de los edificios (x, z) para mapas, sin construir geometría visible.
static func plan(cid: String) -> Array:
	if not _plans.has(cid): var c := NxCity.new(cid); c.rng.seed = int(c.spec.seed); c._blocks(); _plans[cid] = c.footprints.duplicate(); c.free()
	return _plans[cid]

func _ready() -> void:
	rng.seed = int(spec.seed); _ground(); _blocks(); _street(); _furniture(); _ck = "hito"; call("_land_" + id); _commit()

func _ground() -> void:
	var m := MeshInstance3D.new(); m.name = "ReflectiveGround"; var p := PlaneMesh.new(); p.size = Vector2(1400, 1400); m.mesh = p; m.layers = NxPlanarReflector.GROUND_LAYER; m.position = Vector3(0, 0, -200)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground = NxMats.ground("asphalt", 8.0, .55 if spec.rain else .32); ground.set_shader_parameter("rain", 1.0 if spec.rain else 0.0); ground.set_shader_parameter("lanes", true)
	if id == "cartagena": ground.set_shader_parameter("water_rect", Vector4(74, -900, 900, 600))
	if id == "panama": ground.set_shader_parameter("water_rect", Vector4(74, -900, 900, 600))
	m.material_override = ground; add_child(m)
	if colliders: _collide(Vector3(0, -.5, -200), Vector3(1400, 1, 1400))

func _collide(c: Vector3, s: Vector3, yaw := 0.0) -> void:
	if not colliders: return
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = s; cs.shape = bx; b.position = c; b.rotation.y = yaw; b.add_child(cs); add_child(b)

func _style() -> String:
	var r := rng.randf(); var a := 0.0
	for s in spec.styles:
		a += s[1]
		if r <= a: return s[0]
	return spec.styles[0][0]

func _in_water(x: float) -> bool: return id in ["cartagena", "panama"] and x > 66.0

func _blocks() -> void:
	var cols := 4 if id != "cartagena" else 3
	for side in [-1, 1]:
		for cx in cols:
			var x0 := 12.0 + cx * PITCH
			for cz in range(-9, 3):
				var z0 := cz * PITCH
				var center := Vector3(side * (x0 + BLOCK * .5), 0, z0 + BLOCK * .5)
				if _in_water(center.x): continue
				if id == "barranca" and side == 1: continue
				_ck = "%d_%d_%d" % [side, cx, cz]
				# acera
				_collide(Vector3(center.x - side * 1.6, .08, center.z), Vector3(BLOCK + 6.4, .16, BLOCK + 4))
				geo("walk").box(Vector3(center.x - side * 1.6, .08, center.z), Vector3(BLOCK + 6.4, .16, BLOCK + 4), Color.WHITE, 4.0)
				_block(center, side, cx, cz)

func _block(c: Vector3, side: int, cx: int, cz: int) -> void:
	var lots := 1 if (id == "panama" and rng.randf() < .7) else rng.randi_range(2, 4); var z := c.z - BLOCK * .5
	for i in lots:
		var w := BLOCK / lots - (0.0 if id != "panama" else 5.0); var dep := BLOCK * rng.randf_range(.55, .98); var hr: Array = spec.h
		var h: float = lerpf(hr[0], hr[1], pow(rng.randf(), 1.7 if id != "panama" else 1.0)); h = maxf(3.0, roundf(h / 3.0) * 3.0)
		if id == "bogota" and cx == 0 and h > 30.0: h *= .7
		if id == "bogota" and cx == 0 and cz == -1 and side == -1: h = 18.0
		var p := Vector3(c.x - side * (BLOCK - dep) * .5, 0, z + BLOCK / lots * (i + .5)); _building(p, Vector3(dep, h, w), _style(), side, cx)
		z += 0.0

func _building(p: Vector3, s: Vector3, style: String, side: int, cx: int) -> void:
	var col := Color(rng.randf(), (district(p) + .5) / 4.0, rng.randf(), 1); var g := geo(style); var top := s.y
	if style == "fac_colonial": col.b = rng.randf_range(.3, 1.0)
	g.box(Vector3(p.x, s.y * .5, p.z), s, col, 24.0, 0.0, false, 3.0); _collide(Vector3(p.x, s.y * .5, p.z), s)
	var cr := geo("concrete")
	if s.y > 24.0 and rng.randf() < .55 and id != "medellin": # retranqueo
		var s2 := Vector3(s.x * .66, s.y * rng.randf_range(.25, .55), s.z * .7); g.box(Vector3(p.x, s.y + s2.y * .5, p.z), s2, col, 24.0, 0.0, false, 3.0); top = s.y + s2.y
		cr.box(Vector3(p.x, top + .4, p.z), Vector3(s2.x + .4, .8, s2.z + .4), Color.WHITE, 4.0)
	cr.box(Vector3(p.x, s.y + .35, p.z), Vector3(s.x + .5, .7, s.z + .5), Color.WHITE, 4.0)
	if style == "fac_colonial": # teja a dos aguas y zócalo
		var r := geo("tile"); var hx := s.x * .5 + .7; var y := s.y + .7; var rz := s.z * .5 + .1
		r.quad(Vector3(p.x, y + 2.6, p.z - rz), Vector3(p.x, y + 2.6, p.z + rz), Vector3(p.x - hx, y, p.z + rz), Vector3(p.x - hx, y, p.z - rz), Vector2.ZERO, Vector2(s.z / 3, 3)); r.quad(Vector3(p.x, y + 2.6, p.z + rz), Vector3(p.x, y + 2.6, p.z - rz), Vector3(p.x + hx, y, p.z - rz), Vector3(p.x + hx, y, p.z + rz), Vector2.ZERO, Vector2(s.z / 3, 3))
	else:
		var me := geo("metal")
		for k in rng.randi_range(1, 4): me.box(Vector3(p.x + rng.randf_range(-.35, .35) * s.x * .6, top + 1.2, p.z + rng.randf_range(-.35, .35) * s.z * .6), Vector3(rng.randf_range(1.2, 3), rng.randf_range(1, 2.2), rng.randf_range(1.2, 3)), Color.WHITE, 2.0)
		if rng.randf() < .4 and id in ["bogota", "medellin"]: me.tube(Vector3(p.x + 2, top, p.z), Vector3(p.x + 2, top + 2.6, p.z), 1.1, 1.0, 10)
		if top > 40.0 or rng.randf() < .12: me.tube(Vector3(p.x, top, p.z), Vector3(p.x, top + rng.randf_range(5, 11), p.z), .12, .04, 5); geo("red").box(Vector3(p.x, top + 5, p.z), Vector3(.35, .35, .35))
	footprints.append(Rect2(p.x - s.x * .5, p.z - s.z * .5, s.x, s.z)); _occlude(Vector3(p.x, s.y * .5, p.z), s)
	if cx == 0 and p.z > -330 and s.y < 80: var keep := _ck; _ck = "d%d_%d" % [side, sector(p.z)]; _relief(p, s, style, side); _ck = keep
	if cx == 0: _storefront(p, s, side)

func _storefront(p: Vector3, s: Vector3, side: int) -> void:
	var fx := p.x - side * (s.x * .5); var n := int(s.z / 5.0)
	for i in n:
		var z := p.z - s.z * .5 + (i + .5) * s.z / n
		if id == "bogota" and side == -1 and absf(z + 38.0) < 5.5: continue
		var on := rng.randf() < .4; var x := fx - side * .06
		if on:
			var hw := s.z / n * .39; var u := float(rng.randi() % 4) * .25; var a := Vector3(x, 2.95, z - side * hw); var b := Vector3(x, 2.95, z + side * hw); var dn := Vector3(0, 2.6, 0)
			geo("shop_%d" % district(p)).quad(b, a, a - dn, b - dn, Vector2(u, 0), Vector2(u + .25, 1))
		else: geo("metal").box(Vector3(x, 1.65, z), Vector3(.12, 2.5, s.z / n * .78), Color.WHITE, 2.0)
		geo("concrete").box(Vector3(fx - side * .5, 3.25, z), Vector3(1.1, .16, s.z / n * .92), Color.WHITE, 4.0)
		if on and rng.randf() < .55: _sign(Vector3(fx - side * .2, 3.75, z), side)

const SIGNS := {"bogota": ["DROGUERÍA", "TINTO", "PARQUEADERO", "PANADERÍA", "LLAMADAS", "CIGARRERÍA"], "medellin": ["TIENDA", "LEGUMBRERÍA", "ESTADERO", "CAFÉ", "MOTOS"], "cartagena": ["POSADA", "JUGOS", "BODEGA 9", "HELADOS"], "panama": ["BANCA", "TORRE 47", "CAMBIO", "LOBBY"], "barranca": ["TURNO B", "CASINO", "PORTERÍA 3", "TALLER"]}

func _sign(p: Vector3, side: int) -> void:
	var l := Label3D.new(); var pool: Array = SIGNS[id]; l.text = pool[rng.randi() % pool.size()]; l.font = load("res://fonts/Sora.woff2"); l.font_size = 96; l.pixel_size = .0062
	var c: Color = [Color("ff6a4d"), Color("55e9df"), Color("ffd08a"), Color("ff9fc4"), Color("9fd8ff")][rng.randi() % 5]; l.modulate = c * 1.9; l.modulate.a = 1; l.outline_size = 0; l.shaded = false; l.position = p; l.rotation.y = -side * PI * .5; l.alpha_cut = Label3D.ALPHA_CUT_DISCARD; l.set_meta("district", district(p)); l.add_to_group("nx_sign"); l.set_meta("c", l.modulate); add_child(l)

func _street() -> void:
	var lamp := Color(str(spec.lamp)); var me := geo("metal"); var k := 0
	for z in range(-540, 110, 26):
		_ck = "c%d" % sector(z)
		for side in [-1, 1]:
			if (k + (0 if side < 0 else 1)) % 2 == 0 or id == "barranca" and side == 1: continue
			var x: float = side * 9.3; me.tube(Vector3(x, 0, z), Vector3(x, 7.6, z), .10, .07, 8); me.tube(Vector3(x, 7.55, z), Vector3(x - side * 2.4, 7.95, z), .055, .05, 6); me.box(Vector3(x - side * 2.6, 7.93, z), Vector3(.95, .13, .34)); geo("lamp_%d" % district(Vector3(x, 0, z))).box(Vector3(x - side * 2.6, 7.84, z), Vector3(.8, .06, .26))
			if z > -190 and z < 90: _lamp_light(Vector3(x - side * 2.6, 7.75, z), lamp)
		k += 1
	if id in ["bogota", "medellin", "barranca"]: # tendido eléctrico
		var wood := geo("metal")
		for z in range(-300, 110, 34):
			_ck = "c%d" % sector(z)
			wood.tube(Vector3(-10.9, 0, z), Vector3(-10.9, 9.6, z), .15, .11, 7); wood.box(Vector3(-10.9, 9.1, z), Vector3(1.9, .12, .12)); wood.tube(Vector3(-10.5, 7.6, z), Vector3(-10.5, 8.5, z), .24, .24, 9)
			for q in 6:
				var ox := -11.7 + q * .33; var y := 9.2 - (q % 3) * .45; var a := Vector3(ox, y, z); var sag := .5 + rng.randf() * .55
				for u in 6:
					var f0 := u / 6.0; var f1 := (u + 1) / 6.0; geo("wire").tube(a + Vector3(0, -sag * 4 * f0 * (1 - f0), 34 * f0), a + Vector3(0, -sag * 4 * f1 * (1 - f1), 34 * f1), .016, .016, 3)
	for i in 26: # carros estacionados
		var side: int = -1 if rng.randf() < .5 else 1; var z := rng.randf_range(-330, 60)
		if id == "bogota" and absf(z + 38) < 9 or absf(fposmod(z + 7.0, PITCH) - 0.0) < 12.0 : continue
		if side == 1 and z > -48 and z < -4: continue # espacio del carro del jugador
		_ck = "c%d" % sector(z); _car(Vector3(side * 6.25, 0, z), PI if side < 0 else 0.0, rng.randf() < .2); _collide(Vector3(side * 6.25, .7, z), Vector3(1.8, 1.4, 4.3))

static func _ring(z: float, hw: float, y0: float, y1: float, tuck := 1.0, k := 3.4) -> Array:
	var r: Array = []; var cy := (y0 + y1) * .5; var hh := (y1 - y0) * .5
	for i in 20: var q := TAU * (i + .5) / 20; var c := cos(q); var s := sin(q); var y := signf(s) * pow(absf(s), 2.0 / k) * hh; r.append(Vector3(signf(c) * pow(absf(c), 2.0 / k) * hw * lerpf(1.0, tuck, maxf(0.0, y / hh)), cy + y, z))
	return r

func _car(p: Vector3, yaw: float, on: bool) -> void:
	car_geo(geo, Transform3D(Basis(Vector3.UP, yaw), p), "car%d" % rng.randi_range(0, 3), rng.randf_range(0, .12), on, true)

## Carrocería por secciones. `geo_of` entrega la malla de cada material; sirve para carros estacionados, tráfico y el conducible.
static func car_geo(geo_of: Callable, x: Transform3D, paint: String, h: float, on: bool, wheels: bool) -> void:
	var one := Color.WHITE; var g: NxGeo = geo_of.call(paint); var yaw := x.basis.get_euler().y
	g.loft([_ring(-2.16, .02, .50, .56), _ring(-2.15, .62, .36, .66), _ring(-2.05, .80, .27, .74), _ring(-1.7, .87, .22, .82), _ring(-.95, .89, .20, .93, .93), _ring(-.2, .90, .20, .96, .92), _ring(.8, .90, .20, .97, .92), _ring(1.55, .88, .22, .98, .92), _ring(1.98, .82, .28, .94, .92), _ring(2.12, .70, .38, .84), _ring(2.14, .02, .55, .62)], one, x)
	geo_of.call("glass").loft([_ring(-.98, .70, .86, .93, .96), _ring(-.45, .75, .86, 1.24 + h, .84), _ring(-.12, .76, .86, 1.37 + h, .80), _ring(.7, .76, .86, 1.38 + h, .80), _ring(1.25, .74, .86, 1.22 + h, .84), _ring(1.72, .70, .88, .97, .96)], one, x)
	g.loft([_ring(-.30, .60, 1.25 + h, 1.325 + h), _ring(-.10, .63, 1.27 + h, 1.392 + h), _ring(.30, .64, 1.28 + h, 1.405 + h), _ring(.72, .63, 1.27 + h, 1.398 + h), _ring(.98, .60, 1.22 + h, 1.32 + h)], one, x)
	for sx in [-1, 1]:
		g.tube(x * Vector3(sx * .585, 1.33 + h, .2), x * Vector3(sx * .70, .92, .22), .035, .04, 6); g.tube(x * Vector3(sx * .86, .98, -.62), x * Vector3(sx * 1.0, 1.0, -.6), .06, .05, 8)
		for sz in ([-1.32, 1.32] if wheels else []): geo_of.call("tire").tube(x * Vector3(sx * .915, .33, sz), x * Vector3(sx * .68, .33, sz), .34, .34, 20); geo_of.call("tire").tube(x * Vector3(sx * .918, .33, sz), x * Vector3(sx * .916, .33, sz), .34, .02, 20); geo_of.call("rim").tube(x * Vector3(sx * .925, .33, sz), x * Vector3(sx * .92, .33, sz), .04, .22, 14)
		geo_of.call("red" if on else "lens").box(x * Vector3(sx * .64, .74, 2.085), Vector3(.30, .11, .07), one, 1.0, yaw); geo_of.call("white" if on else "lens").box(x * Vector3(sx * .62, .62, -2.09), Vector3(.28, .11, .10), one, 1.0, yaw)
	geo_of.call("plate").box(x * Vector3(0, .5, 2.145), Vector3(.42, .13, .02), one, 1.0, yaw); geo_of.call("tire").box(x * Vector3(0, .36, -2.12), Vector3(1.0, .16, .06), one, 1.0, yaw)

## Relieve de la primera línea: antepechos, dinteles, losas y equipos, alineados con los vanos del mapa.
func _relief(p: Vector3, s: Vector3, style: String, side: int) -> void:
	var win: Array = {"fac_brick": [26, 102, 30, 96], "fac_glass": [3, 125, 3, 112], "fac_slab": [8, 120, 34, 92], "fac_colonial": [38, 90, 26, 108], "fac_plant": [20, 108, 50, 72]}[style]; var fx := p.x - side * s.x * .5; var nz := maxi(1, roundi(s.z / 3.0)); var ny := maxi(1, roundi(s.y / 3.0)); var wz := s.z / nz; var g := geo("concrete"); var me := geo("metal")
	for j in ny:
		var y := s.y - j * 3.0
		if style in ["fac_slab", "fac_glass", "fac_brick"]: g.box(Vector3(fx - side * .06, y - 2.94, p.z), Vector3(.22 if style != "fac_brick" else .14, .14, s.z + .04), Color.WHITE, 4.0, 0, true)
		if j >= ny - 1: continue
		for i in nz:
			var c0: float = (win[0] + win[1]) / 256.0; var u := c0 if side > 0 else 1.0 - c0; var z := p.z - s.z * .5 + (i + u) * wz; var ww: float = (win[1] - win[0]) / 128.0 * wz; var yt: float = y - win[2] / 128.0 * 3.0; var yb: float = y - win[3] / 128.0 * 3.0
			if style == "fac_glass": me.box(Vector3(fx - side * .07, y - 1.5, p.z - s.z * .5 + i * wz), Vector3(.16, 3.0, .07), Color.WHITE, 2.0); continue
			g.box(Vector3(fx - side * .09, yb - .05, z), Vector3(.24, .09, ww + .16), Color.WHITE, 4.0, 0, true); g.box(Vector3(fx - side * .05, yt + .06, z), Vector3(.14, .12, ww + .12), Color.WHITE, 4.0, 0, true)
			for e in [-1, 1]: g.box(Vector3(fx - side * .035, (yt + yb) * .5, z + e * (ww * .5 + .03)), Vector3(.1, yt - yb, .07), Color.WHITE, 4.0)
			if style == "fac_colonial": # balcón volado de madera
				g.box(Vector3(fx - side * .45, yb - .08, z), Vector3(.95, .1, ww + .6), Color.WHITE, 4.0, 0, true); me.box(Vector3(fx - side * .9, yb + .92, z), Vector3(.06, .06, ww + .6), Color.WHITE, 2.0)
				for k in 9: me.box(Vector3(fx - side * .9, yb + .45, z + (k / 8.0 - .5) * (ww + .55)), Vector3(.035, .9, .035), Color.WHITE, 2.0)
			elif rng.randf() < .11: me.box(Vector3(fx - side * .3, yb - .42, z), Vector3(.42, .5, .78), Color.WHITE, 2.0, 0, true); me.tube(Vector3(fx - side * .52, yb - .42, z), Vector3(fx - side * .515, yb - .42, z), .2, .2, 12)
	if style != "fac_glass": me.tube(Vector3(fx - side * .1, .2, p.z - s.z * .5 + .3), Vector3(fx - side * .1, s.y, p.z - s.z * .5 + .3), .06, .06, 6)

func _tree(p: Vector3, h: float) -> void:
	var tr := geo("bark"); var lf := geo("leaf"); tr.tube(p, p + Vector3(.1, h * .5, .05), .13, .09, 8)
	for i in 5:
		var a := rng.randf() * TAU; var e := p + Vector3(cos(a) * h * .22, h * rng.randf_range(.62, .85), sin(a) * h * .22); tr.tube(p + Vector3(.1, h * .47, .05), e, .06, .025, 5)
		for k in 95:
			var o := Vector3(rng.randfn(), rng.randfn() * .7, rng.randfn()) * h * .105; var c := e + o; var ax := Vector3(rng.randf_range(-1, 1), rng.randf_range(-.6, .6), rng.randf_range(-1, 1)).normalized(); var up := ax.cross(Vector3(rng.randf(), 1, rng.randf())).normalized(); var w := rng.randf_range(.09, .2)
			lf.quad(c - ax * w + up * w * .5, c + ax * w + up * w * .5, c + ax * w - up * w * .5, c - ax * w - up * w * .5, Vector2.ZERO, Vector2.ONE, Color(1, 1, 1) * rng.randf_range(.5, 1.0))

## Mobiliario: árboles, bolardos, canecas, tapas, semáforos y bordillo.
func _furniture() -> void:
	var me := geo("metal"); var cr := geo("concrete")
	for z in range(-300, 100, 13):
		for side in [-1, 1]:
			_ck = "d%d_%d" % [side, sector(z)]
			if id == "barranca" and side == 1: continue
			var zz: float = z + rng.randf_range(-2, 2); var cross := fposmod(zz + 7.0, PITCH) ; if cross < 9.0 or cross > PITCH - 4.0: continue
			if id == "bogota" and side == -1 and absf(zz + 38) < 7: continue
			var r := rng.randf(); var x: float = side * 9.9
			if r < .42 and id != "panama": cr.box(Vector3(x, .2, zz), Vector3(1.1, .12, 1.1), Color.WHITE, 4.0); _tree(Vector3(x, .15, zz), rng.randf_range(4.2, 6.2))
			elif r < .62: me.tube(Vector3(x, .15, zz), Vector3(x, 1.05, zz), .24, .28, 14); me.tube(Vector3(x, 1.05, zz), Vector3(x, 1.1, zz), .30, .30, 14)
			elif r < .86: for k in 4: me.tube(Vector3(side * 8.55, .1, zz + k * 1.3), Vector3(side * 8.55, .92, zz + k * 1.3), .06, .06, 10); me.sphere(Vector3(side * 8.55, .94, zz + k * 1.3), .075, 10, 5)
			else: geo("bag").sphere(Vector3(x, .38, zz), .34, 12, 8); geo("bag").sphere(Vector3(x + .4, .34, zz + .35), .28, 12, 8); geo("bag").sphere(Vector3(x - .1, .32, zz + .6), .26, 12, 8)
	for cz in range(-5, 2):
		var z := cz * PITCH - 7.0; _ck = "c%d" % sector(z)
		for side in [-1, 1]:
			if id == "barranca" and side == 1: continue
			var pz: float = z + side * 9.0; me.tube(Vector3(side * 8.7, 0, pz), Vector3(side * 8.7, 5.6, pz), .09, .07, 8); me.tube(Vector3(side * 8.7, 5.4, pz), Vector3(side * 4.6, 5.7, pz), .06, .05, 6); geo("lens").box(Vector3(side * 4.8, 5.25, pz), Vector3(.34, .95, .26)); geo("tl_%d" % district(Vector3(side, 0, pz))).box(Vector3(side * 4.8, 5.54, pz + side * .14), Vector3(.2, .2, .03)); geo("tl_%d" % district(Vector3(side, 0, pz))).box(Vector3(side * 4.8, 5.54, pz - side * .14), Vector3(.2, .2, .03))

func _lamp_light(p: Vector3, c: Color) -> void:
	var l := SpotLight3D.new(); l.position = p; l.rotation.x = -PI * .5; l.light_color = c; l.light_energy = 9.0; l.spot_range = 17.0; l.spot_angle = 58.0; l.spot_attenuation = .8; l.spot_angle_attenuation = 1.1; l.shadow_enabled = true; l.shadow_bias = .05; l.distance_fade_shadow = 46.0; l.light_volumetric_fog_energy = 2.4; l.light_specular = .8
	l.distance_fade_enabled = true; l.distance_fade_begin = 90; l.distance_fade_length = 40; add_child(l); _reg(l, district(p))
	var cone := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .3; cm.bottom_radius = 5.2; cm.height = 7.6; cm.radial_segments = 28; cm.cap_top = false; cm.cap_bottom = false; cone.mesh = cm; cone.position = p + Vector3(0, -3.8, 0); var m := ShaderMaterial.new(); m.shader = load("res://shaders/shaft.gdshader"); m.set_shader_parameter("tint", c); m.set_shader_parameter("gain", .055); cone.material_override = m; cone.layers = 4; cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cone.set_meta("district", district(p)); cone.add_to_group("nx_shaft"); add_child(cone)

func _reg(l: Light3D, d: int) -> void: lamp_nodes.append([l, d]); _light_base[l] = l.light_energy

## Corte eléctrico por distritos: 1 = con energía, 0 = a oscuras.
func set_power(v: Vector4) -> void:
	if v.is_equal_approx(_power): return
	_power = v; RenderingServer.global_shader_parameter_set("nx_power", v)
	for e in lamp_nodes: (e[0] as Light3D).light_energy = _light_base[e[0]] * v[e[1]]; (e[0] as Light3D).visible = v[e[1]] > .01
	for n in _powered: var d: int = n.get_meta("d"); n.visible = v[d] > .02; (n.material_override as StandardMaterial3D).emission_energy_multiplier = n.get_meta("e") * v[d]
	for s in get_children():
		if s.is_in_group("nx_sign"): s.modulate = Color(s.get_meta("c") * v[s.get_meta("district")], 1.0); s.visible = v[s.get_meta("district")] > .02
		elif s.is_in_group("nx_shaft"): (s as GeometryInstance3D).set_instance_shader_parameter("power", v[s.get_meta("district")])

func _hill(cfg: Callable, name_: String, mat: Material, nx := 60, nz := 90) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz + 1:
		for i in nx + 1: var v: Vector3 = cfg.call(float(i) / nx, float(j) / nz); st.set_uv(Vector2(v.x, v.z) * .05); st.add_vertex(v)
	for j in nz:
		for i in nx: var a := j * (nx + 1) + i; st.add_index(a); st.add_index(a + 1); st.add_index(a + nx + 1); st.add_index(a + 1); st.add_index(a + nx + 2); st.add_index(a + nx + 1)
	st.generate_normals(); st.generate_tangents(); var m := MeshInstance3D.new(); m.mesh = st.commit(); var mm := mat.duplicate(); mm.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = mm; m.name = name_; add_child(m)

func _noise(f: float, s := 1) -> FastNoiseLite:
	var n := FastNoiseLite.new(); n.seed = int(spec.seed) + s; n.frequency = f; n.fractal_octaves = 4; return n

func _land_bogota() -> void: # cerros orientales y capilla en la cima
	var n := _noise(.006); var f := func(u: float, v: float) -> Vector3:
		var x := lerpf(270, 620, u); var z := lerpf(-760, 260, v); var ridge := sin(clampf(u * 1.5, 0, 1) * PI * .5); return Vector3(x, ridge * (125 + 70 * n.get_noise_2d(z, x * .3)) + 12 * n.get_noise_2d(x * 3, z * 3) - 4, z)
	_hill(f, "Cerros", NxMats.pbr("asphalt", 30.0, Color("4a5a44"), 1.0))
	var p: Vector3 = f.call(.66, .42); geo("concrete").box(p + Vector3(0, 6, 0), Vector3(12, 14, 20), Color.WHITE, 4.0); geo("concrete").box(p + Vector3(0, 14, -8), Vector3(6, 20, 6), Color.WHITE, 4.0); geo("white").box(p + Vector3(-6.2, 8, 0), Vector3(.3, 7, 12)); geo("white").box(p + Vector3(-3.2, 17, -8), Vector3(.3, 7, 3))
	# entrada del cuartel: portal de obra tapado con polisombra
	var gx := -12.0; var gz := -38.0; var cr := geo("concrete"); var me := geo("metal")
	cr.box(Vector3(gx + .2, 5.0, gz), Vector3(1.8, 1.0, 9.6), Color.WHITE, 4.0)
	for s in [-1, 1]: cr.box(Vector3(gx + .2, 2.4, gz + s * 4.2), Vector3(1.8, 4.8, 1.2), Color.WHITE, 4.0)
	geo("void").box(Vector3(gx + .02, 2.3, gz), Vector3(.1, 4.5, 7.2)); geo("cyan").box(Vector3(gx + .14, 4.25, gz), Vector3(.08, .09, 5.4)); geo("cyan").box(Vector3(gx + .14, .22, gz), Vector3(.08, .05, 5.4))
	for s in [-1, 1]: geo("cyan").box(Vector3(gx + .14, 2.2, gz + s * 2.7), Vector3(.08, 4.0, .05))
	me.box(Vector3(gx + .1, 2.1, gz), Vector3(.1, 3.7, 3.0), Color.WHITE, 2.0)
	for s in [-1, 0, 1]: me.tube(Vector3(gx + 1.9, 0, gz + s * 3.4), Vector3(gx + 1.9, 5.3, gz + s * 3.4), .045, .045, 6)
	me.tube(Vector3(gx + 1.9, 4.9, gz - 3.8), Vector3(gx + 1.9, 4.9, gz + 3.8), .045, .045, 6)
	var li := OmniLight3D.new(); li.name = "GateLight"; li.position = Vector3(gx + 1.2, 3.2, gz); li.light_color = Color("55e9df"); li.light_energy = 5.0; li.omni_range = 11.0; li.light_volumetric_fog_energy = 3.0; li.shadow_enabled = true; add_child(li)
	var an := Node3D.new(); an.name = "GateAnchor"; an.position = Vector3(gx + 1.95, 4.88, gz); add_child(an)
	gate = NxCloth.new(); gate.name = "GateCloth"; add_child(gate); var mat := NxMats.pbr("fabric", .8, Color("1f6a58"), .8, false).duplicate() as StandardMaterial3D; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.backlight_enabled = true; mat.backlight = Color("1d5a50"); mat.normal_scale = .35
	gate.wind = Vector3(3.0, .1, .7); gate.gust = 1.1; gate.iterations = 5
	gate.setup(an, Vector3(0, 0, 3.4), Vector3(0, 0, -6.8), Vector3(0, -4.5, 0), 21, 15, func(i: int, j: int) -> bool: return j == 0 and i % 2 == 0 or (j == 14 and i in [0, 20]) or (j == 7 and i in [0, 20]), mat)
	if colliders: _collide(Vector3(gx + .2, 2.5, gz), Vector3(1.0, 5, 9))

func _land_medellin() -> void: # laderas con barrios y cable aéreo
	for side in [-1, 1]:
		var n := _noise(.008, side + 3); var f := func(u: float, v: float) -> Vector3:
			var d := lerpf(262, 640, u); var z := lerpf(-760, 260, v); return Vector3(side * d, pow(u, .85) * 190 + 16 * n.get_noise_2d(d, z) * u * 3 - 2, z)
		_hill(f, "Ladera%d" % side, NxMats.pbr("asphalt", 30.0, Color("4b4a38"), 1.0))
		for i in 900:
			var u := pow(rng.randf(), 1.3) * .8; var p: Vector3 = f.call(u, rng.randf()); var s := Vector3(rng.randf_range(6, 11), rng.randf_range(2, 4) * 3.0, rng.randf_range(6, 11)); geo("fac_brick").box(p + Vector3(0, s.y * .5 - 1.5, 0), s, Color(rng.randf(), (district(p) + .5) / 4, rng.randf()), 24.0, rng.randf_range(-.3, .3), false, 3.0)
	var me := geo("metal"); var pts: Array[Vector3] = []
	for i in 9: pts.append(Vector3(30 + i * 62, 34 + pow(i / 8.0, 1.1) * 190, -118))
	for i in pts.size():
		var p := pts[i]; me.tube(Vector3(p.x, 0, p.z), p + Vector3(0, 2, 0), 1.1, .6, 10); me.box(p + Vector3(0, 1.5, 0), Vector3(1, .7, 9))
		if i > 0:
			for s in [-3.6, 3.6]: geo("wire").tube(pts[i - 1] + Vector3(0, 1.8, s), p + Vector3(0, 1.8, s), .07, .07, 5)
	for i in 14:
		var c := Node3D.new(); var g := NxGeo.new(); g.box(Vector3(0, -2.9, 0), Vector3(2.6, 2.3, 2.2), Color.WHITE, 2.0, 0, true); g.tube(Vector3(0, -1.7, 0), Vector3(0, 0, 0), .06, .06, 5); g.commit(c, NxMats.pbr("metal", 2.0, Color("c9d2d2")), "Cab"); var w := NxGeo.new(); w.box(Vector3(0, -2.75, 0), Vector3(2.65, 1.0, 1.9)); w.box(Vector3(0, -2.75, 0), Vector3(2.2, 1.0, 2.25)); w.commit(c, NxMats.glow(Color("d8f3ff"), 1.6), "Win", false); c.set_meta("k", i / 14.0); c.set_meta("pts", pts); add_child(c); cabins.append(c)

func _land_cartagena() -> void: # muralla, muelle, grúas, contenedores y barco
	var cr := geo("concrete"); cr.box(Vector3(70, 1.0, -300), Vector3(9, 2.0, 1200), Color.WHITE, 4.0)
	for z in range(-500, 100, 5): cr.box(Vector3(73.6, 2.5, z), Vector3(1.4, 1.1, 2.8), Color.WHITE, 4.0)
	_collide(Vector3(70, 1.0, -300), Vector3(9, 2, 1200)); cr.box(Vector3(140, .7, -330), Vector3(90, 1.4, 380), Color.WHITE, 4.0)
	for i in 4: _crane(Vector3(168, 1.4, -200 - i * 74))
	var cols := ["cont_a", "cont_b", "cont_c"]
	for i in 150: geo(cols[rng.randi() % 3]).box(Vector3(108 + (i % 5) * 7.0, 1.4 + 1.3 + (i / 50) * 2.6, -165 - (i % 50) / 5 * 15.0), Vector3(2.5, 2.55, 12.2), Color.WHITE, 2.0)
	for i in 10: var p := Vector3(146, 1.4, -150 - i * 40); geo("metal").tube(p, p + Vector3(0, 19, 0), .3, .18, 7); geo("lamp_%d" % district(p)).box(p + Vector3(0, 19, 0), Vector3(3, .7, .8)); if i < 4: _lamp_flood(p + Vector3(0, 18, 0), Color("ffe0b0"))
	var hull := geo("hull"); var o := Vector3(215, 0, -300) # carguero con domo VSAT
	hull.box(o + Vector3(0, 5, 0), Vector3(26, 10, 150), Color.WHITE, 6.0); hull.quad(o + Vector3(-13, 10, -75), o + Vector3(0, 11, -98), o + Vector3(0, 0, -90), o + Vector3(-13, 0, -75), Vector2.ZERO, Vector2(4, 2)); hull.quad(o + Vector3(0, 11, -98), o + Vector3(13, 10, -75), o + Vector3(13, 0, -75), o + Vector3(0, 0, -90), Vector2.ZERO, Vector2(4, 2)); geo("fac_slab").box(o + Vector3(0, 21, 56), Vector3(22, 22, 16), Color(.4, .6, 1), 24.0, 0, false, 3.0); geo("white").sphere(o + Vector3(0, 35, 56), 2.6, 14, 8, Color.WHITE, -.4)
	for i in 60: geo(cols[rng.randi() % 3]).box(o + Vector3(-9 + (i % 7) * 3.0, 11.3 + (i / 28) * 2.6, -62 + ((i / 7) % 4) * 26.0), Vector3(2.5, 2.55, 12.2), Color.WHITE, 2.0)
	var dome := Vector3(-60, 13, -130); geo("tile").sphere(dome + Vector3(0, 9, 0), 9.5, 24, 10, Color.WHITE, 0.0); cr.tube(dome - Vector3(0, 5, 0), dome + Vector3(0, 9, 0), 9.6, 9.6, 24); cr.tube(dome + Vector3(0, 18, 0), dome + Vector3(0, 22, 0), 1.8, 1.6, 10)

func _crane(o: Vector3) -> void:
	var g := geo("crane")
	for x in [-9, 9]:
		for z in [-9, 9]: g.box(o + Vector3(x, 21, z), Vector3(1.5, 42, 1.5), Color.WHITE, 2.0)
	for y in [12, 30, 42]: g.box(o + Vector3(0, y, -9), Vector3(20, 1.4, 1.2), Color.WHITE, 2.0); g.box(o + Vector3(0, y, 9), Vector3(20, 1.4, 1.2), Color.WHITE, 2.0)
	for x in [-9, 9]: g.box(o + Vector3(x, 42, 0), Vector3(1.4, 1.4, 19), Color.WHITE, 2.0); g.tube(o + Vector3(x, 12, -9), o + Vector3(x, 30, 9), .4, .4, 5)
	for z in [-3, 3]: g.box(o + Vector3(18, 44, z), Vector3(92, 1.8, .8), Color.WHITE, 2.0)
	g.box(o + Vector3(-6, 55, 0), Vector3(1.6, 22, 5), Color.WHITE, 2.0); g.tube(o + Vector3(-6, 66, 0), o + Vector3(58, 45, 0), .3, .3, 5); g.tube(o + Vector3(-6, 66, 0), o + Vector3(-26, 45, 0), .3, .3, 5); g.box(o + Vector3(-18, 47, 0), Vector3(12, 4.5, 7), Color.WHITE, 2.0)
	geo("red").box(o + Vector3(-6, 67, 0), Vector3(.8, .8, .8)); geo("white").box(o + Vector3(30, 42.8, 0), Vector3(6, .4, 4)); geo("red").box(o + Vector3(64, 45.5, 0), Vector3(.8, .8, .8))

func _lamp_flood(p: Vector3, c: Color) -> void:
	var l := OmniLight3D.new(); l.position = p; l.light_color = c; l.light_energy = 7.0; l.omni_range = 46.0; l.light_volumetric_fog_energy = 1.6; add_child(l); _reg(l, district(p))

func _land_panama() -> void: # malecón y torre helicoidal
	geo("concrete").box(Vector3(70, .5, -300), Vector3(9, 1.0, 1200), Color.WHITE, 4.0); _collide(Vector3(70, .5, -300), Vector3(9, 1, 1200))
	for i in 64: var a := i / 63.0; geo("fac_glass").box(Vector3(-98, 1.5 + i * 3.6, -190), Vector3(27 - a * 5, 3.6, 27 - a * 5), Color(.37 + a * .002, .6, .8), 24.0, a * PI * .75, false, 3.0)
	geo("metal").tube(Vector3(-98, 232, -190), Vector3(-98, 262, -190), .5, .1, 6); geo("red").box(Vector3(-98, 262, -190), Vector3(1, 1, 1))
	for z in range(-520, 90, 14): geo("metal").tube(Vector3(73, 1, z), Vector3(73, 4.6, z), .07, .06, 6); geo("cyan").box(Vector3(73, 4.7, z), Vector3(.35, .2, .35))

func _land_barranca() -> void: # refinería y tea
	var me := geo("metal"); var cr := geo("concrete"); cr.box(Vector3(120, .1, -200), Vector3(214, .2, 640), Color.WHITE, 4.0)
	for i in 15: var p := Vector3(rng.randf_range(36, 175), 0, rng.randf_range(-330, 0)); var h := rng.randf_range(24, 62); var r := rng.randf_range(1.6, 3.8); me.tube(p, p + Vector3(0, h, 0), r, r, 16); me.sphere(p + Vector3(0, h, 0), r, 14, 6, Color.WHITE, 0.0); _ladder(p, h, r)
	for i in 6: var p := Vector3(38 + (i % 2) * 30, 9, -30 - i / 2 * 34); me.sphere(p, 8.0, 22, 14); for q in 8: me.tube(p + Vector3(cos(q * TAU / 8) * 7.6, 0, sin(q * TAU / 8) * 7.6), p + Vector3(cos(q * TAU / 8) * 7.6, -9, sin(q * TAU / 8) * 7.6), .28, .28, 6)
	for i in 5: var p := Vector3(130 + (i % 3) * 38, 0, 20 - (i / 3) * 42); cr.tube(p, p + Vector3(0, 13, 0), 15, 15, 30); cr.tube(p + Vector3(0, 13, 0), p + Vector3(0, 14.5, 0), 15, .4, 30)
	for z in range(-330, 40, 15): me.box(Vector3(20, 3.6, z), Vector3(.4, 7.2, .4)); me.box(Vector3(27, 3.6, z), Vector3(.4, 7.2, .4)); me.box(Vector3(23.5, 7.2, z), Vector3(8, .4, .4)); me.box(Vector3(23.5, 5.2, z), Vector3(8, .3, .3))
	for q in 7: me.tube(Vector3(20.6 + q * 1.0, 7.75 if q % 2 else 5.7, -330), Vector3(20.6 + q * 1.0, 7.75 if q % 2 else 5.7, 40), .34 if q % 3 else .5, -1.0, 9)
	for i in 90: var p := Vector3(rng.randf_range(20, 180), rng.randf_range(4, 38), rng.randf_range(-330, 10)); geo("lamp_%d" % district(p)).box(p, Vector3(.5, .35, .5))
	for i in 5: _lamp_flood(Vector3(34 + (i % 2) * 40, 15, 10 - i * 52), Color("ffb36a"))
	var f := Vector3(96, 78, -210); me.tube(Vector3(f.x, 0, f.z), f, 1.3, .8, 12)
	for q in 3: me.tube(Vector3(f.x + cos(q * TAU / 3) * 16, 0, f.z + sin(q * TAU / 3) * 16), f - Vector3(0, 12, 0), .2, .2, 5)
	flare = Node3D.new(); flare.name = "Flare"; flare.position = f; add_child(flare)
	var ps := GPUParticles3D.new(); ps.amount = 90; ps.lifetime = 1.1; ps.preprocess = 1.0; var pm := ParticleProcessMaterial.new(); pm.direction = Vector3(.35, 1, 0); pm.spread = 14; pm.initial_velocity_min = 9; pm.initial_velocity_max = 15; pm.gravity = Vector3(3, 4, 0); pm.scale_min = .7; pm.scale_max = 1.3; var cu := Curve.new(); cu.add_point(Vector2(0, .55)); cu.add_point(Vector2(.3, 1)); cu.add_point(Vector2(1, 0)); var ct := CurveTexture.new(); ct.curve = cu; pm.scale_curve = ct
	var gr := Gradient.new(); gr.set_color(0, Color(1, .86, .5, .8)); gr.set_color(1, Color(1, .2, .03, 0)); var gt := GradientTexture1D.new(); gt.gradient = gr; pm.color_ramp = gt; ps.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(7, 7); var fm := StandardMaterial3D.new(); fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; fm.blend_mode = BaseMaterial3D.BLEND_MODE_ADD; fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; fm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED; fm.vertex_color_use_as_albedo = true
	var rg := Gradient.new(); rg.set_color(0, Color.WHITE); rg.set_color(1, Color(1, 1, 1, 0)); var rt := GradientTexture2D.new(); rt.gradient = rg; rt.fill = GradientTexture2D.FILL_RADIAL; rt.fill_from = Vector2(.5, .5); rt.fill_to = Vector2(.95, .5); fm.albedo_texture = rt; q.material = fm; ps.draw_pass_1 = q; ps.visibility_aabb = AABB(Vector3(-40, -10, -40), Vector3(80, 80, 80)); ps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; flare.add_child(ps)
	var l := OmniLight3D.new(); l.name = "FlareLight"; l.light_color = Color("ff7a2a"); l.light_energy = 26; l.omni_range = 170; l.position.y = 7; l.light_volumetric_fog_energy = 1.5; flare.add_child(l)

func _ladder(p: Vector3, h: float, r: float) -> void:
	for y in range(8, int(h), 9): geo("metal").tube(p + Vector3(0, y, 0), p + Vector3(0, y + .25, 0), r + 1.0, r + 1.0, 14); geo("lamp_%d" % district(p)).box(p + Vector3(-r - .8, y + 1.0, 0), Vector3(.3, .3, .3))

var _powered: Array[MeshInstance3D] = []

func _commit() -> void:
	var mats: Dictionary = {}
	for q in geos:
		var g: NxGeo = geos[q]; var k: String = q.get_slice("@", 0); var ck: String = q.get_slice("@", 1); var m: Material
		if mats.has(k): m = mats[k]
		else:
			if k.begins_with("fac_"): m = NxMats.facade(k, spec.lit, 2.6)
			elif k.begins_with("lamp_"): m = NxMats.glow(Color(str(spec.lamp)), 9.0).duplicate()
			elif k.begins_with("shop_"): m = _shop_mat()
			elif k.begins_with("tl_"): m = NxMats.glow(Color("ff3a26"), 6.0).duplicate(); signal_mats.append(m)
			else: m = _mat(k)
			mats[k] = m
		var tiny: bool = k in ["wire", "red", "white", "cyan", "void", "plate"] or k.begins_with("lamp_") or k.begins_with("tl_"); var mi := g.commit(self, m, q.replace("@", "__"), not tiny)
		if ck.begins_with("d"): mi.visibility_range_end = 190.0; mi.visibility_range_end_margin = 12.0
		elif ck.begins_with("c") and k in ["car0", "car1", "car2", "car3", "rim", "tire", "plate", "lens", "wire"]: mi.visibility_range_end = 260.0; mi.visibility_range_end_margin = 15.0
		if m is StandardMaterial3D: mi.set_meta("e", (m as StandardMaterial3D).emission_energy_multiplier)
		for pre in ["lamp_", "shop_", "tl_"]: if k.begins_with(pre): mi.set_meta("d", int(k.get_slice("_", 1))); _powered.append(mi)

func _occlude(c: Vector3, s: Vector3) -> void:
	if s.y < 9.0: return
	var o := OccluderInstance3D.new(); var b := BoxOccluder3D.new(); b.size = s - Vector3(.4, .4, .4); o.occluder = b; o.position = c; add_child(o)

## Semáforos de la avenida: verde o rojo a la vez.
func set_signal(green: bool) -> void:
	for m in signal_mats: m.emission = Color("38f08a") if green else Color("ff3a26")

func _shop_mat() -> StandardMaterial3D: # vitrina: mapa emisivo sobre vidrio
	var m := StandardMaterial3D.new(); m.albedo_color = Color("0a0d0f"); m.roughness = .12; m.emission_enabled = true; m.emission = Color.BLACK; m.emission_operator = BaseMaterial3D.EMISSION_OP_ADD; m.emission_texture = NxMats.tex("shop_e"); m.emission_energy_multiplier = 1.5; m.cull_mode = BaseMaterial3D.CULL_DISABLED; return m

func _mat(k: String) -> Material:
	var wet := .6 if spec.rain else .9
	match k:
		"concrete": return NxMats.pbr("concrete", 4.0, Color("a9adad"), wet)
		"walk": return NxMats.pbr("concrete", 3.0, Color("7f8486"), wet * .75)
		"metal": return NxMats.pbr("metal", 2.0, Color("9aa3a5"), wet)
		"wire", "tire": return NxMats.pbr("metal", 2.0, Color("15181a"), 1.0)
		"tile": return NxMats.pbr("concrete", 1.2, Color("a05a38"), wet)
		"crane": return NxMats.pbr("metal", 3.0, Color("d98a3c"), .9)
		"hull": return NxMats.pbr("metal", 6.0, Color("5e2b22"), .9)
		"cont_a": return NxMats.pbr("metal", 2.5, Color("b8492e"), .9)
		"cont_b": return NxMats.pbr("metal", 2.5, Color("2f7f86"), .9)
		"cont_c": return NxMats.pbr("metal", 2.5, Color("c9a24a"), .9)
		"car0", "car1", "car2", "car3":
			var c := StandardMaterial3D.new(); c.albedo_color = [Color("39454d"), Color("8d9699"), Color("5a1c18"), Color("16272c")][int(k.right(1))]; c.metallic = .55; c.roughness = .28; c.clearcoat_enabled = true; c.clearcoat = 1.0; c.clearcoat_roughness = .08; return c
		"rim": return NxMats.pbr("metal", 1.0, Color("e2e8ea"), .5)
		"plate":
			var pl := StandardMaterial3D.new(); pl.albedo_color = Color("d8b13a"); pl.roughness = .5; return pl
		"lens":
			var le := StandardMaterial3D.new(); le.albedo_color = Color("1a1210"); le.roughness = .12; return le
		"bag":
			var bg := StandardMaterial3D.new(); bg.albedo_color = Color("0b0d0f"); bg.roughness = .22; return bg
		"bark": return NxMats.pbr("asphalt", 1.0, Color("a58a70"), wet)
		"leaf":
			var lf := StandardMaterial3D.new(); lf.albedo_color = Color("2f4a26"); lf.vertex_color_use_as_albedo = true; lf.roughness = .45; lf.cull_mode = BaseMaterial3D.CULL_DISABLED; lf.backlight_enabled = true; lf.backlight = Color("1d3012"); return lf
		"glass":
			var g := StandardMaterial3D.new(); g.albedo_color = Color("05080a"); g.roughness = .06; return g
		"void":
			var v := StandardMaterial3D.new(); v.albedo_color = Color("030506"); return v
		"red": return NxMats.glow(Color("ff3a26"), 5.0)
		"white": return NxMats.glow(Color("fff0d8"), 3.0)
		"cyan": return NxMats.glow(Color("55e9df"), 6.0)
	return NxMats.pbr("concrete", 4.0)

func _process(d: float) -> void:
	_t += d
	for c in cabins:
		var pts: Array = c.get_meta("pts"); var k := fposmod(float(c.get_meta("k")) + _t * .008, 1.0); var down := k >= .5; var u := (k * 2.0 if not down else 2.0 - k * 2.0) * (pts.size() - 1); var i := mini(int(u), pts.size() - 2); c.position = (pts[i] as Vector3).lerp(pts[i + 1], u - i) + Vector3(0, 1.8, 3.6 if down else -3.6)
	if flare: (flare.get_node("FlareLight") as OmniLight3D).light_energy = 26.0 + 5.0 * sin(_t * 11.0) + 4.0 * sin(_t * 23.7)
