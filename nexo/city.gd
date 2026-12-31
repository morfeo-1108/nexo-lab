class_name NxCity
extends Node3D
## Seis ciudades. La semilla fija el trazado; los edificios se componen con módulos reales de 3 m (muro, ventana, puerta, cornisa, remate).

const PITCH := 62.0
const BLOCK := 48.0
const APT := "city/modular_urban_apartments_facade"
const FAC := "city/modular_factory_facade"
static var WORLD: Dictionary = _load_world()
static var CITIES: Dictionary = _cities()
static var _plans: Dictionary = {}

var id := "bogota"
var spec: Dictionary
var hw := 8.0 ## media calzada
var fx := 12.0 ## línea de fachada
var rng := RandomNumberGenerator.new()
var kit := NxKit.new()
var ground: ShaderMaterial
var geos: Dictionary = {}
var lamp_nodes: Array = [] ## [Light3D, distrito]
var cabins: Array[Node3D] = []
var gate: NxCloth
var colliders := false
var lots: Dictionary = {}
var footprints: Array[Rect2] = [] ## plantas para el mapa
var signal_mats: Array[StandardMaterial3D] = []
var buoys: Array[Node3D] = []
var trains: Array[Node3D] = [] ## solo si existe vehicles/metro_train.glb
var _light_base: Dictionary = {}
var _t := 0.0
var crosses: Array = [] ## z de los cruces de la avenida; vacío = retícula regular
var _ck := "base"
var _power := Vector4(-1, -1, -1, -1)
var mask := Vector4.ONE ## sectores apagados por el jugador
var _powered: Array[MeshInstance3D] = []

static func _load_world() -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string("res://data/world_regions.json"))

static func _cities() -> Dictionary:
	var d: Dictionary = {}
	for r in WORLD.regions: var s: Dictionary = (r.spec as Dictionary).duplicate(true); s["name"] = r.name; s["lots"] = r.lots; s["base_at"] = r.base_at; s["base"] = r.base; d[r.id] = s
	return d

static func region(cid: String) -> Dictionary:
	for r in WORLD.regions: if r.id == cid: return r
	return {}

## La ciudad correcta para cada id: Facatativá usa su plano real.
static func make(cid: String, col := false) -> NxCity: return NxFaca.new(cid, col) if cid == "facatativa" else NxCity.new(cid, col)

func _init(city_id := "bogota", with_colliders := false) -> void:
	id = city_id; spec = CITIES[city_id]; name = "City_" + city_id; colliders = with_colliders; hw = spec.hw; fx = hw + 4.0
	for l in spec.lots: lots["%d_%d" % [int(l[0]), int(l[1])]] = l[2]

## Punto del mundo a partir de [lado, metros desde el borde de la avenida, z].
func at(p: Array, y := .16) -> Vector3: return Vector3(float(p[0]) * (hw + float(p[1])), y, float(p[2]))

static func at_city(cid: String, p: Array, y := .16) -> Vector3: return Vector3(float(p[0]) * (float(CITIES[cid].hw) + float(p[1])), y, float(p[2]))

## Cada malla se agrupa por material y sector (`_ck`). Los sectores «d…» son detalle y se ocultan a distancia (LOD).
func geo(k: String) -> NxGeo:
	var q := k + "@" + _ck
	if not geos.has(q): geos[q] = NxGeo.new()
	return geos[q]

static func sector(z: float) -> int: return clampi(int(floor(z / PITCH)), -10, 3)

static func district(p: Vector3) -> int: return (0 if p.x < 0.0 else 1) + (0 if p.z > -150.0 else 2)

func _water() -> bool: return bool(spec.get("water", false))

func _wx() -> float: return hw + 34.0 ## orilla del mar

# --- trazado (determinista, sin geometría) -----------------------------------
## Devuelve cada edificio: {side, cx, cz, x0..: rect, bays, floors, style, end}
static func layout(cid: String) -> Array:
	if _plans.has(cid): return _plans[cid]
	var s: Dictionary = CITIES[cid]; var r := RandomNumberGenerator.new(); r.seed = int(s.seed); var out: Array = []; var f: float = float(s.hw) + 4.0; var lt: Dictionary = {}; var cols := 3 if s.photo.is_empty() else 4
	for l in s.lots: lt["%d_%d" % [int(l[0]), int(l[1])]] = l[2]
	for side in [-1, 1]:
		for cx in cols:
			for cz in range(-9, 3):
				if side == 1 and s.get("water", false): continue
				var key := "%d_%d" % [side, cz]
				if cx == 0 and lt.has(key): continue
				var x0: float = f + cx * PITCH; var z0 := cz * PITCH; var hr: Array = s.h
				if cx == 0:
					var left := 16; var z := z0
					while left > 0:
						var b := mini(left, r.randi_range(3, 6)); if left - b in [1, 2]: b = left
						var fl := maxi(2, roundi(lerpf(hr[0], hr[1], pow(r.randf(), 1.6)) / 3.0)); var dp := r.randi_range(4, 6); if cid == "bogota" and side == -1 and cz == -1 and z <= -38.0 and z + b * 3.0 >= -38.0: fl = 6
						out.append({"side": side, "cx": 0, "cz": cz, "r": Rect2(x0 if side > 0 else -x0 - dp * 3.0, z, dp * 3.0, b * 3.0), "bays": b, "deep": dp, "fl": fl, "style": _pick(s, r), "tint": r.randi(), "e0": left == 16, "e1": left == b}); z += b * 3.0; left -= b
				else:
					for row in 2:
						var left := 16; var x := x0
						while left > 0:
							var b := mini(left, r.randi_range(4, 8)); if left - b in [1, 2, 3]: b = left
							var h: float = lerpf(hr[0], hr[1], pow(r.randf(), 1.3)) * (1.0 + (.35 * cx if not s.photo.is_empty() else 0.0)); var dp := 5; var w := b * 3.0
							out.append({"side": side, "cx": cx, "cz": cz, "r": Rect2(x if side > 0 else -x - w, z0 if row == 0 else z0 + BLOCK - dp * 3.0, w, dp * 3.0), "bays": b, "deep": dp, "fl": maxi(2, roundi(h / 3.0)), "style": _pick(s, r), "tint": r.randi(), "row": row, "e0": false, "e1": false}); x += w; left -= b
	_plans[cid] = out; return out

static func _pick(s: Dictionary, r: RandomNumberGenerator) -> String:
	var q := r.randf(); var a := 0.0
	for k in s.kit:
		a += float(k[1])
		if q <= a: return k[0]
	return s.kit[0][0]

## Plantas de los edificios (x, z) para los mapas.
static func plan(cid: String) -> Array: return NxFaca.rects() if cid == "facatativa" else layout(cid).map(func(b: Dictionary) -> Rect2: return b.r)

# --- construcción -------------------------------------------------------------
func _ready() -> void:
	rng.seed = int(spec.seed) + 7; _ground(); _walks(); for b in layout(id): _building(b)
	_street(); _furniture()
	for l in spec.lots: _lot(int(l[0]), int(l[1]), str(l[2]))
	_ck = "hito"; if has_method("_land_" + id): call("_land_" + id)
	_casa(); kit.commit(self); _commit()

func _ground() -> void:
	var m := MeshInstance3D.new(); m.name = "ReflectiveGround"; var p := PlaneMesh.new(); p.size = Vector2(1400, 1400); m.mesh = p; m.layers = NxPlanarReflector.GROUND_LAYER; m.position = Vector3(0, 0, -200); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground = NxMats.ground(("stone/" if str(spec.ground).begins_with("cobble") else "asphalt/") + str(spec.ground), 3.0 if id == "cartagena" else 7.0, .55 if spec.rain else .32); ground.set_shader_parameter("rain", 1.0 if spec.rain else 0.0); ground.set_shader_parameter("lanes", id != "cartagena"); ground.set_shader_parameter("hw", hw); _set_cross(); ground.set_shader_parameter("paint", Color("c9a23c") if id in ["facatativa", "medellin"] else Color("cfcabb"))
	if hw > 11.0: ground.set_shader_parameter("median", 1.6)
	if _water(): ground.set_shader_parameter("water_rect", Vector4(_wx(), -900, 900, 600))
	m.material_override = ground; add_child(m); _collide(Vector3(0, -.5, -200), Vector3(1400, 1, 1400))
	if _water() and colliders: _collide(Vector3(_wx() + 1.0, 2, -500 + 118), Vector3(1, 4, 584)); _collide(Vector3(_wx() + 1.0, 2, 160), Vector3(1, 4, 480))

func _set_cross() -> void:
	if crosses.is_empty(): return
	var a := PackedFloat32Array(); for q in crosses: a.append(q)
	ground.set_shader_parameter("ncross", a.size()); while a.size() < 8: a.append(9e5)
	ground.set_shader_parameter("crosses", a)

func _collide(c: Vector3, s: Vector3, yaw := 0.0) -> void:
	if not colliders: return
	var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = s; cs.shape = bx; b.position = c; b.rotation.y = yaw; b.add_child(cs); add_child(b)

func _walks() -> void:
	var cols := 3 if spec.photo.is_empty() else 4
	for side in [-1, 1]:
		for cx in cols:
			for cz in range(-9, 3):
				if side == 1 and _water() and cx > 0: continue
				_ck = "%d_w_%d" % [side, int(floor(cz / 2.0))]; var kind := str(lots.get("%d_%d" % [side, cz], "")) if cx == 0 else ""; var w := BLOCK + 6.4; var x: float = side * (fx + cx * PITCH + BLOCK * .5 - 1.6); if side == 1 and _water(): w = 34.8; x = hw - .8 + w * .5
				var c := Vector3(x, .08, cz * PITCH + BLOCK * .5); _collide(c, Vector3(w, .16, BLOCK + 4)); var d := BLOCK + 4.0
				if kind in ["", "nave", "plaza", "aduana", "muralla", "muelle"] or cx > 0: geo("walk").box(c, Vector3(w, .16, d), Color.WHITE, 4.0)
				else: geo("walk").box(Vector3(side * (hw + 1.6), .08, c.z), Vector3(4.8, .16, d), Color.WHITE, 4.0); geo("sand" if kind == "playa" else ("yard" if kind in ["parqueo", "patio", "estacion"] else "grass")).box(Vector3(c.x + side * 2.4, .078, c.z), Vector3(w - 4.8, .16, d), Color.WHITE, 4.0)
				geo("curb").box(Vector3(side * (hw - .86 + cx * PITCH), .085, c.z), Vector3(.16, .19, d + .1), Color.WHITE, 2.0)

func _wallmat(b: Dictionary) -> Material:
	var w: String = spec.walls[int(b.tint) % spec.walls.size()]; if w == "brick": return null
	var cat := "plaster" if w.contains("plaster") and not w.contains("brick") or w.contains("stucco") else ("concrete" if w.begins_with("concrete") else "brick"); return NxMats.real(cat + "/" + w, 2.6, Color.WHITE, .75 if spec.rain else 1.0, true)

func _building(b: Dictionary) -> void:
	var r: Rect2 = b.r; var h: float = b.fl * 3.0; var side: int = b.side; _ck = "%d_%d_%d" % [side, b.cx, b.cz] if b.cx == 0 else "%d_b_%d" % [side, int(floor(b.cz / 3.0))]; var c := Vector3(r.get_center().x, 0, r.get_center().y); var tint := Color(str(spec.tints[(int(b.tint) / 7) % spec.tints.size()])); tint = tint * lerpf(.86, 1.06, float(int(b.tint) % 101) / 100.0); tint.a = 1.0
	_collide(c + Vector3(0, h * .5, 0), Vector3(r.size.x, h, r.size.y)); _occlude(c + Vector3(0, h * .5, 0), Vector3(r.size.x, h, r.size.y)); var wm := _wallmat(b); var st: String = b.style
	if b.cx > 0 and not spec.photo.is_empty(): # fondo: volumen con fachada fotográfica y remates
		var k: String = spec.photo[int(b.tint) % spec.photo.size()]; geo("ph_" + k).box(c + Vector3(0, h * .5, 0), Vector3(r.size.x, h, r.size.y), Color(float(int(b.tint) % 97) / 97.0, (district(c) + .5) / 4.0, rng.randf(), 1), 1.0); _roof(c, r, h, false); return
	var far: bool = b.cx > 0; var core := geo("core_%d" % (wm.get_instance_id() if wm else 0)); if wm: _wm[wm.get_instance_id()] = wm
	var ins := .42; var cc := c; var cs := Vector3(r.size.x, h, r.size.y)
	if far: cs.z -= ins; cc.z += ins * .5 * (1.0 if b.row == 0 else -1.0)
	else:
		cs.x -= ins; cc.x += side * ins * .5
		if b.e0: cs.z -= ins; cc.z += ins * .5
		if b.e1: cs.z -= ins; cc.z -= ins * .5
	core.box(cc + Vector3(0, h * .5, 0), cs, tint, 2.6)
	if far: # fila hacia la calle transversal
		var nz := Vector3(0, 0, -1) if b.row == 0 else Vector3(0, 0, 1); var rt := Vector3.UP.cross(nz); _front(Vector3(c.x, 0, r.position.y if b.row == 0 else r.end.y) + rt * r.size.x * .5, nz, b.bays, b.fl, st, tint, wm, b, false)
	else:
		var n := Vector3(-side, 0, 0); var rt := Vector3.UP.cross(n); _front(Vector3(r.position.x if side > 0 else r.end.x, 0, c.z) + rt * r.size.y * .5, n, b.bays, b.fl, st, tint, wm, b, true)
		if b.e0: _front(Vector3(c.x, 0, r.position.y) + Vector3.UP.cross(Vector3(0, 0, -1)) * r.size.x * .5, Vector3(0, 0, -1), b.deep, b.fl, st, tint, wm, b, false)
		if b.e1: _front(Vector3(c.x, 0, r.end.y) + Vector3.UP.cross(Vector3(0, 0, 1)) * r.size.x * .5, Vector3(0, 0, 1), b.deep, b.fl, st, tint, wm, b, false)
		geo("roofmetal").box(Vector3(side * (fx + 32.0), 2.6 + float(int(b.tint) % 3), c.z), Vector3(30, .2, r.size.y), Color.WHITE, 2.0); core.box(Vector3(side * (fx + 32.0), 1.3 + float(int(b.tint) % 3) * .5, c.z), Vector3(28, 2.6 + float(int(b.tint) % 3), r.size.y), tint, 2.6)
	_roof(c, r, h, st == "col" or (st == "plain" and spec.colonial > 0.0 and int(b.tint) % 3 != 0), side if not far else 0)

var _wm: Dictionary = {}

const WIN := {"apt": ["centered_small_02", "centered_large_02", "centered_double_02", "centered_large_03", "centered_small_03", "centered_double_03"], "fac": ["centered_large_01", "centered_medium_02", "centered_large_03", "centered_double_02", "centered_medium_01", "tall_large_01"], "plain": ["centered_small_03", "centered_large_03", "centered_double_03", "centered_small_02"], "col": ["centered_small_01", "centered_small_01", "centered_large_01"]}

## Compone una fachada. `o` = esquina inferior derecha vista desde la calle; `n` = normal exterior.
func _front(o: Vector3, n: Vector3, bays: int, fl: int, st: String, tint: Color, wm: Material, b: Dictionary, street: bool) -> void:
	var rt := Vector3.UP.cross(n); var bs := Basis(rt, Vector3.UP, n); var path := FAC if st == "fac" else APT; var pool: Array = WIN[st]; var sd := int(b.tint); var w1: String = pool[sd % pool.size()]; var w2: String = pool[(sd / 11) % pool.size()]; var dist := (district(o) + .5) / 4.0; var ck := _ck; var fr := rng.randf()
	var put := func(p: String, node: String, x: Vector3, c: Color, u := Color(0, 0, 0, 0), m: Material = null, far := 0.0) -> void: kit.put(p, node, Transform3D(bs, x), ck, c, u, m, far, false)
	for j in fl:
		var skip := false
		for i in bays:
			if skip: skip = false; continue
			var p := o - rt * 3.0 * i + Vector3.UP * 3.0 * j; var u := Color(1.0 if rng.randf() < float(spec.lit) else 0.0, rng.randf(), .5 if st == "fac" and sd % 2 else 0.0, dist)
			if j == 0:
				var q := rng.randf()
				if street and b.side == int(spec.base_at[0]) and absf(p.z + rt.z * -1.5 - float(spec.base_at[2])) < (5.2 if id == "bogota" else 1.6): put.call(path, "wall_standard_standard_01", p, tint, u, wm); continue
				if i == bays / 2 or not street and q < .12: # portería
					var dn: String = "door_centered_small_01"; put.call(path, "wall_" + dn, p, tint, u, wm); put.call(path, dn, p, Color.WHITE, Color(.6, u.g, 0, dist)); continue
				if street and q < .30: # vitrina encendida
					var sh := "centered_large_01"; put.call(APT, "wall_window_" + sh, p, tint, u, wm); put.call(APT, "window_" + sh, p, Color.WHITE, Color(1.0 if rng.randf() < .72 else .0, u.g, 1.0, dist)); _awning(p, bs); continue
				if street and q < .72: # persiana metálica
					put.call(path, "wall_standard_standard_01", p, tint, u, wm); var g := rng.randf() < .45; var s2 := "_graffiti" if g else ""; var kind := rng.randi() % 3
					if kind == 0: kit.put("city/rollershutter_door", "rollershutter_door" + s2, Transform3D(bs, p - rt * 1.5 + n * .01), ck)
					elif kind == 1: kit.put("city/rollershutter_window_01", "rollershutter_window_01" + s2, Transform3D(bs.scaled_local(Vector3(1, 1.28, 1)), p - rt * 1.5 + n * .01), ck)
					else: kit.put("city/rollershutter_window_02", "rollershutter_window_02" + s2, Transform3D(bs.scaled_local(Vector3(1.3, 1.5, 1)), p - rt * 1.5 + n * .01), ck)
					if rng.randf() < .4: _sign(p - rt * 1.5 + n * .12 + Vector3(0, 2.72, 0), n)
					if rng.randf() < .35: kit.put("city/industrial_wall_lamp", "", Transform3D(bs, p - rt * .25 + n * .02 + Vector3(0, 2.35, 0)), ck, Color.WHITE, Color(0, 0, 0, 0), null, 70.0)
					continue
				put.call(path, "wall_standard_standard_01", p, tint, u, wm)
				if street and rng.randf() < .4: kit.put("city/power_box_01", NxKit.names("city/power_box_01")[0], Transform3D(bs, p - rt * 1.2 + n * .12 + Vector3(0, 1.25, 0)), ck, Color.WHITE, Color(0, 0, 0, 0), null, 60.0)
				continue
			var w: String = w1 if (i + sd) % 3 else w2
			if not street and (i * 7 + sd) % 5 == 0: put.call(path, "wall_standard_standard_01", p, tint, u, wm); continue
			var wn := w; if st == "fac" and w == "tall_large_01": put.call(path, "wall_window_tall_large_01", p, tint, u, wm); put.call(path, "window_tall_large_01", p, Color.WHITE, u); continue
			put.call(path, "wall_window_" + wn, p, tint, u, wm); put.call(path, "window_" + wn, p, Color.WHITE, u)
			if st == "col" and street: _balcony(p, bs, i)
			elif street and st == "plain" and fr < .35 and i % 2 == 0: kit.put("city/modular_fire_escape", "modular_fire_escape_platform_railing", Transform3D(bs, p - rt * 1.05 + n * .3 + Vector3(0, .98, 0)), ck, Color.WHITE, Color(0, 0, 0, 0), null, 120.0)
			elif street and rng.randf() < (.16 if spec.temp > 18 else .05): kit.put("city/exterior_aircon_unit", "exterior_aircon_unit" if rng.randf() < .5 else "exterior_aircon_unit_rusted", Transform3D(bs, p - rt * 1.5 + n * .24 + Vector3(0, -.62, 0)), ck, Color.WHITE, Color(0, 0, 0, 0), null, 110.0)
	# cornisas, zócalo, pilastras y remate
	var trim := Color.WHITE if st != "plain" else tint.lightened(.3); var top := Vector3.UP * 3.0 * fl
	for i in bays:
		var p := o - rt * 3.0 * i
		if st == "fac": put.call(FAC, "cornice01_standard_standard_01", p + Vector3.UP * 2.95, trim); put.call(FAC, "crown_standard_standard_01", p + top - Vector3.UP * .1, trim); for j in range(2, fl): put.call(FAC, "cornice03_standard_standard_01", p + Vector3.UP * (3.0 * j - .02), trim)
		elif st == "apt": put.call(APT, "cornice_standard_standard_01", p + Vector3.UP * 2.95, trim); put.call(APT, "crown_standard_standard_01", p + top - Vector3.UP * .35, trim)
		elif st == "plain": for j in range(1, fl): put.call(APT, "cornice_standard_standard_01", p + Vector3.UP * (3.0 * j - .1), trim)
	if st in ["apt", "fac"]:
		for e in [0, bays]: for j in fl: put.call(path, "wall_pier_standard_01", o - rt * (3.0 * e + (.15 if e == 0 else -.15)) + Vector3.UP * 3.0 * j, tint, Color(0, 0, 0, 0), wm)

func _awning(p: Vector3, bs: Basis) -> void:
	var c: Color = [Color("8c2f24"), Color("1f5a4a"), Color("d8a03a"), Color("2b4a7a"), Color("cfc7b4")][rng.randi() % 5]; var a := p + bs * Vector3(-2.75, 2.62, .05); var b := p + bs * Vector3(-.25, 2.62, .05); var d := bs * Vector3(0, -.38, 1.05); var g := geo("cloth"); g.quad(a, b, b + d, a + d, Vector2.ZERO, Vector2(2, 1), c); g.quad(b, a, a + d, b + d, Vector2.ZERO, Vector2(2, 1), c * .6); var f := bs * Vector3(0, -.2, 0); g.quad(a + d, b + d, b + d + f, a + d + f, Vector2.ZERO, Vector2(2, .2), c); g.quad(b + d, a + d, a + d + f, b + d + f, Vector2.ZERO, Vector2(2, .2), c * .6)
	for q in [a, b]: geo("steel").tube(q + Vector3(0, -.5, 0), q + d, .012, .012, 5)
	if rng.randf() < .7: _sign(p + bs * Vector3(-1.5, 2.83, .1), bs.z)

## Balcón colonial de madera: losa, canecillos, barandal torneado, pies derechos y tejadillo.
func _balcony(p: Vector3, bs: Basis, i: int) -> void:
	var g := geo("wood"); var yaw := bs.get_euler().y; var len_ := 3.0
	var f := func(x: float, y: float, z: float) -> Vector3: return p + bs * Vector3(x, y, z)
	g.box(f.call(-1.5, -.06, .5), Vector3(len_, .09, 1.05), Color.WHITE, 1.0, yaw, true)
	for x in [-2.7, -1.5, -.3]: g.box(f.call(x, -.19, .42), Vector3(.11, .17, .84), Color.WHITE, 1.0, yaw, true)
	for y in [.12, .98]: g.box(f.call(-1.5, y, .97), Vector3(len_, .07, .08), Color.WHITE, 1.0, yaw, true)
	for k in 15: var x := -2.9 + k * .2; g.tube(f.call(x, .14, .97), f.call(x, .5, .97), .018, .034, 7); g.tube(f.call(x, .5, .97), f.call(x, .96, .97), .034, .018, 7)
	for x in [-2.96, -1.5]: g.box(f.call(x, 1.2, .97), Vector3(.1, 2.45, .1), Color.WHITE, 1.0, yaw)
	g.box(f.call(-1.5, 2.42, .97), Vector3(len_, .1, .1), Color.WHITE, 1.0, yaw, true); geo("tile").quad(f.call(-3.0, 2.86, .02), f.call(0, 2.86, .02), f.call(0, 2.5, 1.2), f.call(-3.0, 2.5, 1.2), Vector2.ZERO, Vector2(2, .8)); g.quad(f.call(0, 2.80, .02), f.call(-3.0, 2.80, .02), f.call(-3.0, 2.44, 1.2), f.call(0, 2.44, 1.2), Vector2.ZERO, Vector2(3, 1))
	if i % 2 == 0: kit.put("city/potted_plant_02", NxKit.names("city/potted_plant_02")[0], Transform3D(bs, f.call(-2.5, 0, .7)), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 60.0)

func _roof(c: Vector3, r: Rect2, h: float, tiled: bool, side := 0) -> void:
	if tiled:
		var hx := r.size.x * .5 + .6; var hz := r.size.y * .5 + .05; var g := geo("tile"); var y := h + .02; var ap := 1.9; var along_z := side != 0
		if along_z:
			g.quad(Vector3(c.x, y + ap, c.z - hz), Vector3(c.x, y + ap, c.z + hz), Vector3(c.x - hx, y, c.z + hz), Vector3(c.x - hx, y, c.z - hz), Vector2.ZERO, Vector2(r.size.y / 2.0, hx / 2.0)); g.quad(Vector3(c.x, y + ap, c.z + hz), Vector3(c.x, y + ap, c.z - hz), Vector3(c.x + hx, y, c.z - hz), Vector3(c.x + hx, y, c.z + hz), Vector2.ZERO, Vector2(r.size.y / 2.0, hx / 2.0))
			for s in [-1, 1]: geo("plasterw").quad(Vector3(c.x - s * hx * .95, y, c.z + s * hz), Vector3(c.x, y + ap, c.z + s * hz), Vector3(c.x, y + ap, c.z + s * hz), Vector3(c.x + s * hx * .95, y, c.z + s * hz), Vector2.ZERO, Vector2(3, 1)); geo("wood").box(Vector3(c.x + s * (hx - .06), y - .05, c.z), Vector3(.1, .12, r.size.y), Color.WHITE, 1.0, 0, true)
		else:
			var hx2 := r.size.x * .5; var hz2 := r.size.y * .5 + .6; g.quad(Vector3(c.x - hx2, y + ap, c.z), Vector3(c.x + hx2, y + ap, c.z), Vector3(c.x + hx2, y, c.z - hz2), Vector3(c.x - hx2, y, c.z - hz2), Vector2.ZERO, Vector2(hx2, hz2 * .5)); g.quad(Vector3(c.x + hx2, y + ap, c.z), Vector3(c.x - hx2, y + ap, c.z), Vector3(c.x - hx2, y, c.z + hz2), Vector3(c.x + hx2, y, c.z + hz2), Vector2.ZERO, Vector2(hx2, hz2 * .5))
		return
	geo("concrete").box(Vector3(c.x, h + .12, c.z), Vector3(r.size.x - .5, .24, r.size.y - .5), Color.WHITE, 4.0)
	for s in [-1, 1]: geo("concrete").box(Vector3(c.x + s * (r.size.x * .5 - .3), h + .35, c.z), Vector3(.2, .7, r.size.y - .3), Color.WHITE, 4.0); geo("concrete").box(Vector3(c.x, h + .35, c.z + s * (r.size.y * .5 - .3)), Vector3(r.size.x - .3, .7, .2), Color.WHITE, 4.0)
	for k in rng.randi_range(1, 3): kit.put("city/exterior_aircon_unit", "exterior_aircon_unit_rusted", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.3), Vector3(c.x + rng.randf_range(-.3, .3) * r.size.x, h + .62, c.z + rng.randf_range(-.3, .3) * r.size.y)), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 140.0)
	if rng.randf() < .55: var q := Vector3(c.x + rng.randf_range(-.25, .25) * r.size.x, h + .24, c.z + rng.randf_range(-.25, .25) * r.size.y); var tk := geo("tank"); tk.loft([NxCity._disc(0, .82), NxCity._disc(.12, .88), NxCity._disc(1.0, .9), NxCity._disc(1.35, .84), NxCity._disc(1.6, .55), NxCity._disc(1.66, .22), NxCity._disc(1.78, .2)], Color.WHITE, Transform3D(Basis.IDENTITY, q))
	if h > 34.0: geo("steel").tube(Vector3(c.x, h, c.z), Vector3(c.x, h + 8, c.z), .1, .04, 6); geo("red").box(Vector3(c.x, h + 8, c.z), Vector3(.3, .3, .3))

static func _disc(y: float, r: float) -> Array: return range(20).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 20.0) * r, y, sin(TAU * i / 20.0) * r))

const SIGNS := {"facatativa": ["TALLER", "TIENDA", "PANADERÍA", "FERRETERÍA", "DROGUERÍA", "PAPELERÍA", "ASADERO", "REPUESTOS"], "bogota": ["DROGUERÍA", "TINTO", "PARQUEADERO", "PANADERÍA", "LLAMADAS", "CIGARRERÍA", "FOTOCOPIAS"], "medellin": ["TIENDA", "LEGUMBRERÍA", "ESTADERO", "CAFÉ", "MOTOS", "AREPAS"], "cali": ["CHOLADO", "FRUTERÍA", "SALSA", "TALLER", "JUGOS", "PANDEBONO"], "cartagena": ["POSADA", "JUGOS", "BODEGA 9", "HELADOS", "ARTESANÍAS"], "santa_marta": ["HOTEL", "MARISCOS", "BUCEO", "TIENDA", "HELADOS"]}

func _sign(p: Vector3, n: Vector3) -> void:
	var pool: Array = SIGNS[id]; var t: String = pool[rng.randi() % pool.size()]; var l := Label3D.new(); l.text = t; l.font = load("res://fonts/Sora.woff2"); l.font_size = 88; l.pixel_size = .0036; var c: Color = [Color("ff6a4d"), Color("ffd08a"), Color("f6f1e4"), Color("9fd8ff"), Color("b8f0a0")][rng.randi() % 5]; l.modulate = c * 1.7; l.modulate.a = 1; l.outline_size = 0; l.shaded = false; l.position = p + n * .075; l.basis = Basis(Vector3.UP.cross(n), Vector3.UP, n); l.alpha_cut = Label3D.ALPHA_CUT_DISCARD; l.set_meta("district", district(p)); l.add_to_group("nx_sign"); l.set_meta("c", l.modulate); l.visibility_range_end = 120.0; add_child(l)
	var w := t.length() * .235 + .35; geo("signbox").box(p + n * .02, Vector3(w if absf(n.z) > .5 else .09, .42, w if absf(n.x) > .5 else .09), [Color("22282b"), Color("5a1d18"), Color("173a34"), Color("1c2f4c")][rng.randi() % 4], 1.0, 0, true)

# --- calle ----------------------------------------------------------------------
func _street() -> void:
	var lamp := Color(str(spec.lamp)); var k := 0; var old := id in ["cartagena", "santa_marta"]
	for z in range(-540, 110, 13 if old else 26):
		_ck = "c%d" % sector(z)
		for side in [-1, 1]:
			if (k + (0 if side < 0 else 1)) % 2 == 0: continue
			var x: float = side * (hw + 1.3)
			if fposmod(z + 7.0, PITCH) < 7.5 or fposmod(z + 7.0, PITCH) > PITCH - 5.0: continue
			if old: kit.put("city/street_lamp_01", "", Transform3D(Basis(Vector3.UP, side * PI * .5).scaled(Vector3.ONE * 1.12), Vector3(x, .16, z)), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 230.0)
			if old and z > -240 and z < 90: _lamp_light(Vector3(x, 3.95, z), lamp, 5.0)
			if not old:
				var me := geo("steel"); me.tube(Vector3(x, .1, z), Vector3(x, .55, z), .16, .13, 10); me.tube(Vector3(x, .55, z), Vector3(x, 7.6, z), .10, .065, 10); me.tube(Vector3(x, 7.55, z), Vector3(x - side * 1.3, 8.0, z), .05, .045, 8); me.tube(Vector3(x - side * 1.3, 8.0, z), Vector3(x - side * 2.5, 8.08, z), .045, .04, 8)
				var hd := Transform3D(Basis(Vector3.UP, side * PI * .5), Vector3(x - side * 2.9, 8.0, z)); me.loft([_ring(-.5, .10, 0, .07), _ring(-.42, .17, -.02, .10), _ring(.1, .18, -.02, .12), _ring(.42, .10, 0, .12), _ring(.5, .05, .02, .10)], Color.WHITE, hd); geo("lamp_%d" % district(Vector3(x, 0, z))).box(Vector3(x - side * 2.85, 7.975, z), Vector3(.62, .015, .24), Color.WHITE, 1.0, 0, true); if z > -200 and z < 90: _lamp_light(Vector3(x - side * 2.85, 7.9, z), lamp, 9.0)
		k += 1
	if id in ["facatativa", "bogota", "medellin", "cali"]: _wires()
	if hw > 11.0: # separador central con palmas
		for cz in range(-9, 3): _ck = "c%d" % cz; geo("curb").box(Vector3(0, .1, cz * PITCH + BLOCK * .5), Vector3(3.0, .2, BLOCK), Color.WHITE, 2.0); geo("grass").box(Vector3(0, .13, cz * PITCH + BLOCK * .5), Vector3(2.7, .2, BLOCK - .3), Color.WHITE, 2.0); _collide(Vector3(0, .1, cz * PITCH + BLOCK * .5), Vector3(3, .2, BLOCK)); for q in 4: _palm(Vector3(0, .2, cz * PITCH + 6.0 + q * 12.0), rng.randf_range(7.5, 10.5))
	var cars := ["car_hatchback", "car_sedan", "car_suv", "car_pickup", "car_minivan", "car_hatchback", "car_sedan"]
	for i in (24 if id != "cartagena" else 7):
		var side: int = -1 if rng.randf() < .5 else 1; var z := rng.randf_range(-330, 60); if absf(fposmod(z + 7.0, PITCH)) < 12.5 or fposmod(z + 7.0, PITCH) > PITCH - 6.0 or absf(z - float(spec.base_at[2])) < 6.0 or absf(z + 16.0) < 9.0: continue
		_ck = "c%d" % sector(z); parked(Vector3(side * (hw - 1.85), 0, z), PI if side < 0 else 0.0, cars[rng.randi() % cars.size()])

static func paint(r: RandomNumberGenerator) -> Color: return [Color("c9ccce"), Color("e8e9e6"), Color("23282c"), Color("6b1a17"), Color("1d3550"), Color("7d8488"), Color("3a4a3d"), Color("a8a18f"), Color("f0ede4")][r.randi() % 9]

func parked(p: Vector3, yaw: float, model: String) -> void:
	var x := Transform3D(Basis(Vector3.UP, yaw), p); var l := NxKit.lib("vehicles/" + model); var c := paint(rng)
	for n in l: kit.put("vehicles/" + model, n, x * Transform3D(Basis.IDENTITY, (l[n][1] as Transform3D).origin), _ck, c, Color(0, 0, 0, 0), null, 210.0)
	_collide(p + Vector3(0, .75, 0), Vector3(1.85, 1.5, 4.6), yaw)

func _wires() -> void: # postes con transformador y tendido con catenaria
	var x := -(hw + 2.2); var pz: Array = []
	for z in range(-320, 110, 31):
		var zz: float = z; if fposmod(zz + 7.0, PITCH) < 6.0: zz += 7.0
		pz.append(zz); _ck = "c%d" % sector(zz); var pre := "preset_0%d" % (1 + (pz.size() % 3)); kit.group("city/modular_electricity_poles", pre + "_", pre + "_pole", Transform3D(Basis(Vector3.UP, 0.0).scaled(Vector3(1.25, 1.35, 1.25)), Vector3(x, .1, zz)), _ck, 170.0)
	for i in pz.size() - 1:
		_ck = "c%d" % sector(pz[i])
		for q in 7:
			var ox := x - .62 + q * .2; var y := 8.05 - (q % 3) * .75; var sag := .35 + rng.randf() * .5; var a := Vector3(ox, y, pz[i]); var b := Vector3(ox, y, pz[i + 1])
			for u in 7: var f0 := u / 7.0; var f1 := (u + 1) / 7.0; geo("wire").tube(a.lerp(b, f0) - Vector3(0, sag * 4 * f0 * (1 - f0), 0), a.lerp(b, f1) - Vector3(0, sag * 4 * f1 * (1 - f1), 0), .014, .014, 3)
		if i % 2 == 0: var a := Vector3(x, 7.2, pz[i]); var b := Vector3(-(fx + .1), 5.2, pz[i] + 6.0); for u in 6: var f0 := u / 6.0; var f1 := (u + 1) / 6.0; geo("wire").tube(a.lerp(b, f0) - Vector3(0, .6 * 4 * f0 * (1 - f0) * .5, 0), a.lerp(b, f1) - Vector3(0, .6 * 4 * f1 * (1 - f1) * .5, 0), .012, .012, 3)

func _tree(p: Vector3, h: float) -> void:
	var t: String = spec.trees[rng.randi() % spec.trees.size()]; var g := Color.WHITE * rng.randf_range(.75, 1.05); g.a = 1
	if t == "pachira_aquatica_01":
		var v: String = ["a", "c", "d"][rng.randi() % 3]; var s := h / 1.75; var x := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * s), p); for q in ["bark", "leaves"]: kit.put("colonial_port/" + t, "pachira_aquatica_01_%s_%s" % [q, v], x, _ck, g if q == "leaves" else Color.WHITE, Color(0, 0, 0, 0), null, 200.0)
	else: kit.put(("rural_faca/" if t.begins_with("island") else "city/") + t, "", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * h / 4.6), p), _ck, g, Color(0, 0, 0, 0), null, 260.0)

static var _palm_mesh: Array = []

## Palma: estípite con corteza real y hojas pinnadas foliolo a foliolo.
func _palm(p: Vector3, h: float) -> void:
	if NxKit.has("colonial_port/palm"): var s := NxKit.fitted("colonial_port/palm", h, true); s.position = p; s.rotation.y = rng.randf() * TAU; add_child(s); _collide(p + Vector3(0, 1.5, 0), Vector3(.4, 3, .4)); return
	if _palm_mesh.is_empty(): _palm_mesh = _make_palm()
	var x := Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(1.0, h / 9.0, 1.0)), p)
	for i in 2:
		var k := "palm%d||%s|0|260" % [i, _ck]
		if not kit.inst.has(k): kit.inst[k] = {"m": _palm_mesh[i], "b": Basis.IDENTITY, "mat": null, "far": 260.0, "sh": true, "x": [], "c": [], "u": []}
		kit.inst[k].x.append(x); kit.inst[k].c.append(Color.WHITE * rng.randf_range(.8, 1.05)); kit.inst[k].u.append(Color(0, 0, 0, 0))
	_collide(p + Vector3(0, 1.5, 0), Vector3(.4, 3, .4))

static func _make_palm() -> Array:
	var r := RandomNumberGenerator.new(); r.seed = 9; var t := NxGeo.new(); var l := NxGeo.new(); var pts: Array = []
	for i in 13: var f := i / 12.0; pts.append(Vector3(.55 * f * f, 9.0 * f, .15 * sin(f * 2.0)))
	for i in 12: t.tube(pts[i], pts[i + 1], lerpf(.21, .12, i / 12.0) * (1.18 if i == 0 else 1.0) * (1.05 if i % 2 else 1.0), lerpf(.21, .12, (i + 1) / 12.0), 12, Color.WHITE, 1.2)
	var top: Vector3 = pts[12]
	for k in 17:
		var a := TAU * k / 17.0 + r.randf() * .25; var up := r.randf_range(.15, 1.15); var len_ := r.randf_range(2.6, 3.3); var dir := Vector3(cos(a), 0, sin(a)); var sd := Vector3(-sin(a), 0, cos(a)); var prev := top; var N := 34
		for i in N:
			var f := (i + 1.0) / N; var c := top + dir * len_ * f * (1.0 - .18 * f) + Vector3(0, up * len_ * .55 * sin(f * 1.9) - 1.55 * f * f * (1.6 - up), 0); t.tube(prev, c, .022 * (1.1 - f), .022 * (1.05 - f), 4); var tan_ := (c - prev).normalized(); prev = c; var L := (.62 * sin(clampf(f * 3.0 + .25, 0, PI)) + .18) * r.randf_range(.85, 1.1)
			if i <= 1: continue
			for s in [-1, 1]: var o: Vector3 = (sd * s * .86 + tan_ * .55 + Vector3(0, -.42 - .3 * f, 0)).normalized(); var e: Vector3 = c + o * L; var w := tan_ * .05; var g := Color(.20, .30, .09) * r.randf_range(.65, 1.15); g.a = 1; l.quad(c - w, c + w, e + w * .25, e - w * .25, Vector2.ZERO, Vector2.ONE, g)
	var lm := StandardMaterial3D.new(); lm.vertex_color_use_as_albedo = true; lm.cull_mode = BaseMaterial3D.CULL_DISABLED; lm.roughness = .42; lm.backlight_enabled = true; lm.backlight = Color(.12, .18, .05); var a0 := t.st.commit(); a0.surface_set_material(0, NxMats.real("wood/weathered_brown_planks", .8, Color("a89a86"), 1.0, false, false)); var a1 := l.st.commit(); a1.surface_set_material(0, lm); return [a0, a1]

func _bench(p: Vector3, yaw: float) -> void:
	var x := Transform3D(Basis(Vector3.UP, yaw), p); var s := "city/modular_street_seating"
	for q in [["seat", Vector3(0, .45, 0)], ["seat_back", Vector3(0, .82, 0)], ["back_support_l", Vector3(-.8, .45, 0)], ["back_support_r", Vector3(.8, .45, 0)], ["legs_single", Vector3(-.85, 0, 0)], ["legs_single", Vector3(.78, 0, 0)], ["arm_rest_01", Vector3(-.9, .46, 0)], ["arm_rest_01", Vector3(.9, .46, 0)]]: kit.put(s, q[0], x * Transform3D(Basis.IDENTITY, q[1]), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 90.0)
	_collide(p + Vector3(0, .3, 0), Vector3(1.9, .6, .6), yaw)

## Mobiliario de andén, repartido por ciudad.
func _furniture() -> void:
	var tr := {"facatativa": .22, "bogota": .30, "medellin": .42, "cali": .46, "cartagena": .12, "santa_marta": .28}[id] as float
	for z in range(-318, 100, 7):
		for side in [-1, 1]:
			var zz: float = z + rng.randf_range(-1.6, 1.6); var cr := fposmod(zz + 7.0, PITCH); if cr < 9.0 or cr > PITCH - 4.5: continue
			if absf(zz - float(spec.base_at[2])) < 5.0 and side == int(spec.base_at[0]): continue
			_ck = "d%d_%d" % [side, sector(z)]; var r := rng.randf(); var x: float = side * (hw + 1.5); var yaw: float = -side * PI * .5; var P := func(m: String, n: String, off: Vector3, s := 1.0, far := 85.0) -> void: kit.put(m, n, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), Vector3(x, .16, zz) + off), _ck, Color.WHITE, Color(0, 0, 0, 0), null, far)
			if r < tr:
				if spec.palms and rng.randf() < .55: _palm(Vector3(x, .14, zz), rng.randf_range(6.0, 9.0))
				else: geo("dirt").box(Vector3(x, .165, zz), Vector3(1.1, .02, 1.1), Color.WHITE, 2.0); _tree(Vector3(x, .15, zz), rng.randf_range(3.4, 5.4)); _collide(Vector3(x, 1.2, zz), Vector3(.3, 2.4, .3))
			elif r < tr + .10: P.call("city/metal_trash_can", "metal_trash_can" if NxKit.lib("city/metal_trash_can").has("metal_trash_can") else NxKit.names("city/metal_trash_can")[0], Vector3.ZERO); _collide(Vector3(x, .6, zz), Vector3(.5, .9, .5))
			elif r < tr + .20: for k in rng.randi_range(2, 5): P.call("city/trashbag", "", Vector3(rng.randf_range(-.4, .4), 0, rng.randf_range(-.8, .8)), rng.randf_range(.8, 1.15), 60.0)
			elif r < tr + .27: P.call("city/utility_box_0%d" % rng.randi_range(1, 2), "", Vector3(side * 1.6, 0, 0)); _collide(Vector3(x + side * 1.6, .7, zz), Vector3(.45, 1.12, .9))
			elif r < tr + .33: _bench(Vector3(x + side * .9, .16, zz), yaw)
			elif r < tr + .37 and id != "cartagena": P.call("city/fire_hydrant", NxKit.names("city/fire_hydrant")[0], Vector3(-side * .5, 0, 0)) 
			elif r < tr + .44: P.call("city/planter_box_03", "", Vector3(side * .3, 0, 0)); P.call("city/potted_plant_02", NxKit.names("city/potted_plant_02")[0], Vector3(side * .3, .55, 0)); _collide(Vector3(x + side * .3, .5, zz), Vector3(.7, .9, .9))
			elif r < tr + .52: for k in 4: var b := Vector3(side * (hw + .98), .1, zz + k * 1.2); geo("steel").tube(b, b + Vector3(0, .82, 0), .055, .05, 10); geo("steel").sphere(b + Vector3(0, .84, 0), .062, 10, 5)
			elif r < tr + .56: P.call("city/cardboard_box_01", "", Vector3(side * 1.7, 0, 0), 1.0, 50.0); P.call("city/plastic_crate_02", "", Vector3(side * 1.5, 0, .7), 1.0, 50.0)
	for cz in range(-5, 2):
		var z := cz * PITCH - 7.0; _ck = "c%d" % sector(z); kit.put("city/water_manhole_cover", NxKit.names("city/water_manhole_cover")[0], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * 1.1), Vector3(rng.randf_range(-2, 2), .005, z + rng.randf_range(-14, 20))), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 60.0)
		if id == "cartagena": continue
		_signals(z)

func _signals(z: float) -> void:
	for side in [-1, 1]:
		var pz: float = z + side * 9.0; var x: float = side * (hw + .95); var me := geo("steel"); me.tube(Vector3(x, 0, pz), Vector3(x, .4, pz), .13, .11, 10); me.tube(Vector3(x, .4, pz), Vector3(x, 5.6, pz), .09, .07, 10); me.tube(Vector3(x, 5.4, pz), Vector3(side * (hw - 3.4), 5.7, pz), .06, .05, 8)
		for hx in [side * (hw - 3.2), x - side * .28]: # cabeza con viseras
			var hy := 5.25 if absf(hx) < hw else 2.9; var tb := geo("lens"); tb.box(Vector3(hx, hy, pz), Vector3(.32, .92, .22), Color.WHITE, 1.0, 0, true)
			for q in 3: for f in [-1, 1]: tb.tube(Vector3(hx, hy + .29 - q * .29, pz + f * .10), Vector3(hx, hy + .29 - q * .29, pz + f * .24), .118, .118, 12)
			for f in [-1, 1]: geo("tl_%d" % district(Vector3(side, 0, pz))).tube(Vector3(hx, hy + .29, pz + f * .11), Vector3(hx, hy + .29, pz + f * .125), .10, .10, 14)

func _lamp_light(p: Vector3, c: Color, tall := 9.0) -> void:
	var hi := tall > 7.0
	if hi:
		var l := SpotLight3D.new(); l.position = p; l.rotation.x = -PI * .5; l.light_color = c; l.light_energy = 9.0; l.spot_range = 17.0; l.spot_angle = 58.0; l.spot_attenuation = .8; l.spot_angle_attenuation = 1.1; l.shadow_enabled = true; l.shadow_bias = .05; l.distance_fade_shadow = 46.0; l.light_volumetric_fog_energy = 2.4; l.light_specular = .8; l.distance_fade_enabled = true; l.distance_fade_begin = 90; l.distance_fade_length = 40; add_child(l); _reg(l, district(p))
		var cone := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = .3; cm.bottom_radius = 5.2; cm.height = 7.6; cm.radial_segments = 28; cm.cap_top = false; cm.cap_bottom = false; cone.mesh = cm; cone.position = p + Vector3(0, -3.8, 0); var m := ShaderMaterial.new(); m.shader = load("res://shaders/shaft.gdshader"); m.set_shader_parameter("tint", c); m.set_shader_parameter("gain", .055); cone.material_override = m; cone.layers = 4; cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; cone.set_meta("district", district(p)); cone.add_to_group("nx_shaft"); add_child(cone)
	else:
		var o := OmniLight3D.new(); o.position = p; o.light_color = c; o.light_energy = 2.6; o.omni_range = 9.5; o.omni_attenuation = 1.1; o.shadow_enabled = Story.quality == 2; o.light_volumetric_fog_energy = 1.6; o.distance_fade_enabled = true; o.distance_fade_begin = 70; o.distance_fade_length = 30; add_child(o); _reg(o, district(p))

# --- lotes ------------------------------------------------------------------------
func _lot(side: int, cz: int, kind: String) -> void:
	_ck = "%d_0_%d" % [side, cz]; var z0 := cz * PITCH; var c := Vector3(side * (fx + BLOCK * .5), .16, z0 + BLOCK * .5); call("_lot_" + kind, side, z0, c)

func _fence(a: Vector3, b: Vector3) -> void: # malla eslabonada real, tramos de 1,95 m
	var d := b - a; var n := maxi(1, roundi(d.length() / 1.95)); var yaw := atan2(-d.z, d.x); var s := d.length() / (n * 1.95); var bs := Basis(Vector3.UP, yaw)
	for i in n: var p := a + d * (i + 1.0) / n; kit.put("city/modular_chainlink_fence", "modular_chainlink_fence_double", Transform3D(bs.scaled_local(Vector3(s, 1, 1)), p), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 180.0); kit.put("city/modular_chainlink_fence", "modular_chainlink_fence_post", Transform3D(bs, p), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 180.0)
	_collide((a + b) * .5 + Vector3(0, 1.3, 0), Vector3(d.length(), 2.6, .12), yaw)

func _flood(p: Vector3, yaw: float, e := 6.0) -> void:
	kit.group("city/flood_lights", "flood_lights_standing_double_a_", "flood_lights_standing_double_a_stand", Transform3D(Basis(Vector3.UP, yaw), p), _ck, 90.0); var l := SpotLight3D.new(); l.position = p + Vector3(0, 1.75, 0); l.rotation = Vector3(-.18, yaw + PI, 0); l.light_color = Color("fff1d6"); l.light_energy = e; l.spot_range = 24; l.spot_angle = 48; l.shadow_enabled = true; l.light_specular = .3; l.light_volumetric_fog_energy = 2.0; add_child(l); _reg(l, district(p))

func _wall_run(a: Vector3, n: Vector3, bays: int, fl: int, st: String, tint: Color, wall: String, lit := .5) -> void: # paño suelto para lotes
	var b := {"tint": rng.randi(), "side": 1, "cx": 0}; var wm: Material = null if wall == "" else NxMats.real(wall, 2.6, Color.WHITE, 1.0, true); var keep: float = spec.lit; spec.lit = lit; _front(a, n, bays, fl, st, tint, wm, b, false); spec.lit = keep

## Casa pequeña de cuatro caras con cubierta: caseta, aduana, estación, iglesia.
func _house(c: Vector3, bx: int, bz: int, fl: int, st: String, tint: Color, wall: String, tiled := true) -> void:
	var w := bx * 3.0; var d := bz * 3.0; var h := fl * 3.0; _wall_run(c + Vector3(w * .5, 0, d * .5), Vector3(0, 0, 1), bx, fl, st, tint, wall); _wall_run(c + Vector3(-w * .5, 0, -d * .5), Vector3(0, 0, -1), bx, fl, st, tint, wall); _wall_run(c + Vector3(w * .5, 0, -d * .5), Vector3(1, 0, 0), bz, fl, st, tint, wall); _wall_run(c + Vector3(-w * .5, 0, d * .5), Vector3(-1, 0, 0), bz, fl, st, tint, wall)
	geo("dark").box(c + Vector3(0, h * .5, 0), Vector3(w - .9, h, d - .9)); _collide(c + Vector3(0, h * .5, 0), Vector3(w, h, d)); _roof(c, Rect2(c.x - w * .5, c.z - d * .5, w, d), c.y + h, tiled, 1); footprints.append(Rect2(c.x - w * .5, c.z - d * .5, w, d))

func _lot_plaza(side: int, z0: float, c: Vector3) -> void: # parque central con iglesia
	geo("plaza").box(c + Vector3(-side * 1.6, .01, 0), Vector3(BLOCK + 6, .06, BLOCK + 3.8), Color.WHITE, 3.0)
	for q in [Vector3(-10, 0, -13), Vector3(6, 0, -13), Vector3(-10, 0, 13), Vector3(6, 0, 13)]:
		var p := c + Vector3(q.x * side, 0, q.z); geo("grass").box(p + Vector3(0, .12, 0), Vector3(11, .24, 13), Color.WHITE, 2.0); _collide(p + Vector3(0, .12, 0), Vector3(11, .24, 13)); for e in [-1, 1]: geo("curb").box(p + Vector3(0, .15, e * 6.55), Vector3(11.3, .32, .18), Color.WHITE, 2.0); geo("curb").box(p + Vector3(e * 5.55, .15, 0), Vector3(.18, .32, 13), Color.WHITE, 2.0)
		for k in 3:
			var tp := p + Vector3(rng.randf_range(-3.6, 3.6), .22, -4.2 + k * 4.2)
			if spec.palms: _palm(tp, rng.randf_range(7, 11))
			else: _tree(tp, rng.randf_range(5.0, 7.2)); _collide(tp + Vector3(0, 1.2, 0), Vector3(.35, 2.4, .35))
		for k in 26: kit.put("city/shrub_02", NxKit.names("city/shrub_02")[k % 4], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.35, .6)), p + Vector3(rng.randf_range(-5, 5), .2, rng.randf_range(-6, 6))), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 60.0)
	for k in 6: var a := TAU * k / 6.0 + .3; _bench(c + Vector3(-side * 2 + cos(a) * 5.4, .04, sin(a) * 4.6), atan2(cos(a), sin(a)) + PI)
	var f := c + Vector3(-side * 2.0, 0, 0); var g := geo("stone"); g.loft([_disc(0, 2.4), _disc(.42, 2.4), _disc(.46, 2.2), _disc(.46, 2.05)], Color.WHITE, Transform3D(Basis.IDENTITY, f)); g.tube(f + Vector3(0, .1, 0), f + Vector3(0, 1.5, 0), .34, .2, 16); g.loft([_disc(1.45, .22), _disc(1.6, .95), _disc(1.72, 1.02), _disc(1.7, .9)], Color.WHITE, Transform3D(Basis.IDENTITY, f)); geo("pool").tube(f + Vector3(0, .1, 0), f + Vector3(0, .36, 0), 2.0, 2.0, 24); geo("pool").tube(f + Vector3(0, .36, 0), f + Vector3(0, .361, 0), 2.0, .02, 24); _collide(f + Vector3(0, .5, 0), Vector3(3.8, 1.0, 3.8))
	for q in [Vector3(-3, 0, -7), Vector3(-3, 0, 7), Vector3(-17, 0, -4), Vector3(-17, 0, 4), Vector3(11, 0, -6), Vector3(11, 0, 6)]: var p := c + Vector3(q.x * side, .04, q.z); kit.put("city/street_lamp_01", "", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.12), p), _ck); _lamp_light(p + Vector3(0, 3.8, 0), Color(str(spec.lamp)), 5.0)
	# iglesia: nave, dos torres, portón y cubierta de teja
	var ch := Vector3(side * (fx + 40.0), .16, c.z); var n := Vector3(-side, 0, 0); var rt := Vector3.UP.cross(n); var t := Color(str(spec.tints[0])); var wall := "plaster/white_stucco"; var fr := ch + n * 7.5
	_wall_run(fr + rt * 4.5, n, 3, 3, "col", t, wall, .0); geo("core_w").box(ch + Vector3(0, 4.5, 0) - n * .3, Vector3(14.4, 9, 8.9), t, 2.6); _roof(ch, Rect2(ch.x - 7.5, ch.z - 4.5, 15, 9), 9.16, true, 0)
	for e in [-1, 1]:
		var tw: Vector3 = fr + rt * 6.4 * e - n * 1.9; for h in [Vector3(4.0, 11.5, 4.0), Vector3(3.5, 3.4, 3.5)]: geo("core_w").box(tw + Vector3(0, h.y * .5 + (0.0 if h.y > 5 else 11.5), 0), h, t, 2.6)
		for y in [3.2, 6.6, 11.5, 14.9]: geo("plasterw").box(tw + Vector3(0, y, 0), Vector3(4.4 if y < 12 else 3.9, .28, 4.4 if y < 12 else 3.9), Color.WHITE, 2.0, 0, true)
		for q in 4: var dn := Vector3(cos(q * PI * .5), 0, sin(q * PI * .5)); geo("dark").box(tw + dn * 1.74 + Vector3(0, 13.1, 0), Vector3(.06 if absf(dn.x) > .5 else 1.1, 2.0, 1.1 if absf(dn.x) > .5 else .06)); geo("dark").tube(tw + dn * 1.70 + Vector3(0, 14.1, 0), tw + dn * 1.78 + Vector3(0, 14.1, 0), .55, .55, 18); geo("plasterw").tube(tw + dn * 1.72 + Vector3(0, 14.1, 0), tw + dn * 1.80 + Vector3(0, 14.1, 0), .72, .72, 18)
		geo("tile").loft([_disc(0, 2.0), _disc(.5, 1.95), _disc(1.3, 1.5), _disc(1.9, .8), _disc(2.2, .12)], Color.WHITE, Transform3D(Basis.IDENTITY, tw + Vector3(0, 15.0, 0))); geo("steel").tube(tw + Vector3(0, 17.1, 0), tw + Vector3(0, 18.6, 0), .05, .04, 6); geo("steel").tube(tw + Vector3(0, 18.1, 0) - rt * .32, tw + Vector3(0, 18.1, 0) + rt * .32, .04, .04, 6); _collide(tw + Vector3(0, 6, 0), Vector3(4, 12, 4))
	var bs := Basis(rt, Vector3.UP, n); for q in [["large_castle_door_frame", Vector3(0, 0, .12)], ["large_castle_door_left", Vector3(-.98, 1.13, .12)], ["large_castle_door_right", Vector3(.98, 1.13, .12)]]: kit.put("colonial_port/large_castle_door", q[0], Transform3D(bs.scaled(Vector3.ONE * 1.35), fr + bs * (q[1] * 1.35)), _ck)
	_collide(ch + Vector3(0, 4.5, 0), Vector3(15, 9, 9)); footprints.append(Rect2(ch.x - 7.5, ch.z - 4.5, 15, 9)); footprints.append(Rect2(fr.x - 2.5 + side * 2.0, ch.z - 8.4, 5, 16.8)); for s in 3: geo("stone").box(fr + n * (1.2 - s * .4) + Vector3(0, .08 + s * .15, 0), Vector3(2.4 - s * .6, .15, 9.0), Color.WHITE, 2.0)

func _lattice(p: Vector3, h: float, w0: float, w1: float) -> void: # torre de celosía
	var g := geo("steel"); var n := int(h / 2.4)
	for i in n:
		var y0 := h * i / n; var y1 := h * (i + 1) / n; var a := lerpf(w0, w1, float(i) / n); var b := lerpf(w0, w1, float(i + 1) / n)
		for q in 4:
			var c0 := Vector3([1, 1, -1, -1][q], 0, [1, -1, -1, 1][q]); var c1 := Vector3([1, 1, -1, -1][(q + 1) % 4], 0, [1, -1, -1, 1][(q + 1) % 4]); g.tube(p + c0 * a + Vector3(0, y0, 0), p + c0 * b + Vector3(0, y1, 0), .055, .055, 6); g.tube(p + c0 * a + Vector3(0, y0, 0), p + c1 * b + Vector3(0, y1, 0), .026, .026, 5); g.tube(p + c1 * a + Vector3(0, y0, 0), p + c0 * b + Vector3(0, y1, 0), .026, .026, 5); g.tube(p + c0 * b + Vector3(0, y1, 0), p + c1 * b + Vector3(0, y1, 0), .026, .026, 5)
	for i in 3: var y := h * (.72 + i * .11); var a := TAU * i / 3.0; var d := Vector3(cos(a), 0, sin(a)); _dish(p + d * (w1 + .5) + Vector3(0, y, 0), d, .55 + .15 * i)
	for i in 6: var a := TAU * i / 6.0; var d := Vector3(cos(a), 0, sin(a)); g.box(p + d * .85 + Vector3(0, h - .9, 0), Vector3(.24, 1.7, .12), Color.WHITE, 1.0, -a + PI * .5, true)
	geo("red").sphere(p + Vector3(0, h + .3, 0), .14, 10, 6); _collide(p + Vector3(0, 2, 0), Vector3(w0 * 2 + .2, 4, w0 * 2 + .2))

func _dish(p: Vector3, d: Vector3, r: float) -> void:
	var bs := Basis(Vector3.UP.cross(d).normalized(), d, Vector3.UP.cross(d).normalized().cross(d)); var L: Array = []
	for i in 6: var f := i / 5.0; L.append(_disc(.42 * r * f * f, maxf(.02, r * f)))
	geo("whitepaint").loft(L, Color.WHITE, Transform3D(bs, p)); var M: Array = []
	for i in 6: var f := 1.0 - i / 5.0; M.append(_disc(.42 * r * f * f - .03, maxf(.02, r * f)))
	geo("whitepaint").loft(M, Color.WHITE, Transform3D(bs, p)); geo("steel").tube(p - d * .4, p, .05, .04, 8); for k in 3: var a := TAU * k / 3.0; geo("steel").tube(p + bs * Vector3(cos(a) * r * .8, .27 * r, sin(a) * r * .8), p + d * r * .9, .012, .012, 5)
	geo("steel").tube(p + d * r * .82, p + d * r * .98, .05, .04, 8)

func _lot_relay(side: int, z0: float, c: Vector3) -> void: # repetidor cercado
	var x0: float = side * (hw + 4.2); var x1: float = side * (fx + 34.0); var za := z0 + 2.0; var zb := z0 + 46.0; var gz := z0 + 33.5
	_fence(Vector3(x0, .16, za), Vector3(x0, .16, gz - 3.0)); _fence(Vector3(x0, .16, gz + 3.0), Vector3(x0, .16, zb)); _fence(Vector3(x1, .16, za), Vector3(x1, .16, zb)); _fence(Vector3(x0, .16, za), Vector3(x1, .16, za)); _fence(Vector3(x0, .16, zb), Vector3(x1, .16, zb))
	_lattice(Vector3(side * (hw + 30.0), .16, z0 + 13.0), 34.0, 1.5, .45); _house(Vector3(side * (hw + 27.0), .16, z0 + 38.0), 3, 2, 1, "fac", Color.WHITE, "", false); _flood(at([side, 12, z0 + 8]), side * -2.0); _flood(at([side, 30, z0 + 28]), PI * .5 * side)
	kit.put("rural_faca/portable_generator", "", Transform3D(Basis(Vector3.UP, 1.1), at([side, 22, z0 + 25])), _ck); _collide(at([side, 22, z0 + 25], .5), Vector3(.8, .8, 1.0)); for k in 9: kit.put("city/barrel_03", "", Transform3D(Basis(Vector3.UP, k * 1.3), at([side, 14.0 + (k % 3) * .68, z0 + 40.0 + (k / 3) * .68])), _ck)
	_collide(at([side, 14.7, z0 + 40.7], .6), Vector3(2.1, 1.1, 2.1)); for k in 4: kit.put("vehicles/old_tyre", "", Transform3D(Basis(Vector3.UP, k * .7), at([side, 8.5 + (k % 2) * .1, z0 + 4.0], .2 + k * .2)), _ck)
	parked(at([side, 10, z0 + 18], .16), .4, "car_pickup"); _grassy(Vector3(c.x, .16, c.z), Vector2(34, 44), 90); for q in 5: _tree(at([side, 36.0 - (q % 2) * 2.0, z0 + 4.0 + q * 9.5]), rng.randf_range(4.5, 6.5))

func _grassy(c: Vector3, s: Vector2, n: int) -> void: # matas reales dispersas
	var nm := NxKit.names("rural_faca/grass_medium_01")
	for i in n * 6: kit.put("rural_faca/grass_medium_01", nm[i % nm.size()], Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.8, 1.7)), c + Vector3(rng.randf_range(-.5, .5) * s.x, 0, rng.randf_range(-.5, .5) * s.y)), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 55.0, false)

func _lot_patio(side: int, z0: float, _c: Vector3) -> void:
	if id == "cali": _yard(side, z0); return
	# alto del norte: mirador con antena y taller al aire libre
	var x0: float = side * (hw + 4.2); _fence(Vector3(x0, .16, z0 + 2), Vector3(x0, .16, z0 + 46)); _house(Vector3(side * (hw + 24.0), .16, z0 + 36.0), 4, 3, 2, "plain", Color("d9b98f"), "plaster/painted_plaster_wall"); kit.put("vehicles/covered_car", "", Transform3D(Basis(Vector3.UP, .3), at([side, 14, z0 + 14])), _ck); _collide(at([side, 14, z0 + 14], .8), Vector3(1.9, 1.4, 4.2)); _grassy(at([side, 22, z0 + 20]), Vector2(30, 40), 70); for q in 6: _tree(at([side, 10.0 + q * 5.0, z0 + 6.0]), rng.randf_range(5, 7))

func _container(p: Vector3, yaw: float, col: Color) -> void:
	var b := Basis(Vector3.UP, yaw); var s := Vector3(2.44, 2.59, 12.19); var k := geo("container"); k.box(p + Vector3(0, s.y * .5 + .08, 0), s - Vector3(.10, .12, .10), col, 2.4, yaw, true); var g := geo("steelc")
	for x in [-1, 1]:
		for z in [-1, 1]: g.box(p + b * Vector3(x * 1.17, s.y * .5, z * 6.02), Vector3(.13, s.y, .16), col * .8, 1.0, yaw, true)
		for y in [.08, s.y - .05]: g.box(p + b * Vector3(x * 1.18, y, 0), Vector3(.10, .13, 12.1), col * .8, 1.0, yaw, true)
		g.tube(p + b * Vector3(x * .42, .2, 6.13), p + b * Vector3(x * .42, s.y - .15, 6.13), .02, .02, 6); g.tube(p + b * Vector3(x * .82, .2, 6.13), p + b * Vector3(x * .82, s.y - .15, 6.13), .02, .02, 6); g.box(p + b * Vector3(x * .62, 1.1, 6.14), Vector3(.42, .04, .03), Color(.7, .7, .7), 1.0, yaw, true)
	_collide(p + Vector3(0, 1.3, 0), s, yaw)

const BOX := ["b8492e", "2f6f86", "c9a24a", "7a7f82", "2e5b3c", "8a2f2a"]

func _yard(side: int, z0: float) -> void: # patio de contenedores (Cali)
	var x0: float = side * (hw + 4.2); _fence(Vector3(x0, .16, z0 + 2), Vector3(x0, .16, z0 + 17)); _fence(Vector3(x0, .16, z0 + 27), Vector3(x0, .16, z0 + 46)); _fence(at([side, 4.2, z0 + 2]), at([side, 44, z0 + 2])); _fence(at([side, 4.2, z0 + 46]), at([side, 44, z0 + 46]))
	for q in [[14, 29.5, 0], [24, 29.5, 0], [24, 14.5, 1], [34, 33, 0], [34, 14.5, 1], [14, 10, 1]]: _container(at([side, q[0] + 2.4, z0 + q[1] + 6.5]), 0.0, Color(BOX[rng.randi() % 6])); if q[2] == 0: _container(at([side, q[0] + 2.4, z0 + q[1] + 6.5], 2.75), 0.0, Color(BOX[rng.randi() % 6]))
	_flood(at([side, 8, z0 + 8]), PI * .75); _flood(at([side, 39, z0 + 24]), -PI * .5 * side); _flood(at([side, 10, z0 + 43]), PI * .25); _house(at([side, 38, z0 + 8]), 3, 2, 1, "plain", Color("f1c79a"), "concrete/concrete_wall_003", false); parked(at([side, 8, z0 + 38]), .1, "car_minivan"); for k in 8: kit.put("city/wooden_crate_01", NxKit.names("city/wooden_crate_01")[k % 3], Transform3D(Basis(Vector3.UP, k * .4), at([side, 11.0 + (k % 2) * 1.1, z0 + 24.0 + (k / 2) * 1.2])), _ck)

func _lot_parqueo(side: int, z0: float, _c: Vector3) -> void:
	var m := ["car_hatchback", "car_sedan", "car_suv", "car_pickup", "car_hatchback", "car_sedan"]
	for r in 2: for k in 8: if (k * 5 + r * 3) % 7 != 0: parked(at([side, 11.0 + r * 13.0, z0 + 6.0 + k * 4.6]), PI * .5 * side + (PI if (k + r) % 3 == 0 else 0.0), m[(k + r * 2) % 6])
	_fence(at([side, 4.2, z0 + 2]), at([side, 4.2, z0 + 17])); _fence(at([side, 4.2, z0 + 25]), at([side, 4.2, z0 + 46])); _house(at([side, 34, z0 + 24]), 5, 4, 3, "fac", Color.WHITE, "", false); _flood(at([side, 7, z0 + 14]), -PI * .5 * side); _flood(at([side, 20, z0 + 43]), 0.0); for k in 5: kit.put("city/concrete_road_barrier", "", Transform3D(Basis(Vector3.UP, 1.57), at([side, 5.4, z0 + 30.0 + k * 1.7])), _ck)

func _lot_nave(side: int, z0: float, c: Vector3) -> void: # nave industrial con la granja de cómputo
	var x0 := side * (hw + 12.0); var x1: float = side * (hw + 42.0); var n := Vector3(-side, 0, 0); var rt := Vector3.UP.cross(n); var za := z0 + 3.0; var zb := z0 + 45.0; var gz := z0 + 22.0; var L := 42.0
	for i in 14: # frente: ladrillo, ventanal alto y portón abierto en el centro
		var p := Vector3(x0, .16, c.z) + rt * (L * .5 - 3.0 * i); if i in [6, 7]: kit.put(FAC, "wall_standard_standard_01", Transform3D(Basis(rt, Vector3.UP, n), p + Vector3(0, 3, 0)), _ck, Color.WHITE); continue
		for j in 2: var w := "tall_large_01" if j == 1 and i % 2 else ("centered_large_03" if i % 3 == 0 else ""); kit.put(FAC, "wall_standard_standard_01" if w == "" else "wall_window_" + w, Transform3D(Basis(rt, Vector3.UP, n), p + Vector3(0, 3.0 * j, 0)), _ck); if w != "": kit.put(FAC, "window_" + w, Transform3D(Basis(rt, Vector3.UP, n), p + Vector3(0, 3.0 * j, 0)), _ck, Color.WHITE, Color(.7, rng.randf(), .5, .35))
		kit.put(FAC, "crown_standard_standard_01", Transform3D(Basis(rt, Vector3.UP, n), p + Vector3(0, 5.9, 0)), _ck)
	var mx: float = (x0 + x1) * .5; var W := 30.0; for q in [[Vector3(mx, 3.16, za), Vector3(W, 6, .3)], [Vector3(mx, 3.16, zb), Vector3(W, 6, .3)], [Vector3(x1, 3.16, c.z), Vector3(.3, 6, L)]]: geo("core_b").box(q[0], q[1], Color.WHITE, 2.6); _collide(q[0], q[1])
	for s in [-1, 1]: _collide(Vector3(x0, 3.1, gz + s * 12.0 + (2.0 if s > 0 else 0.0)), Vector3(.4, 6, 18.0)); geo("core_b").box(Vector3(x0 + side * .14, 3.16, gz + s * 12.0 + (2.0 if s > 0 else 0.0)), Vector3(.2, 6, 18.0), Color.WHITE, 2.6)
	geo("roofmetal").box(Vector3(mx, 6.3, c.z), Vector3(W + .8, .14, L + .8), Color.WHITE, 2.0, 0, true); for k in 8: geo("steel").box(Vector3(mx, 6.05, za + 2.6 + k * 5.2), Vector3(W, .32, .16), Color.WHITE, 2.0, 0, true); geo("steel").box(Vector3(mx, 5.6, za + 2.6 + k * 5.2), Vector3(W, .08, .16), Color.WHITE, 2.0, 0, true)
	geo("concrete").box(Vector3(mx, 6.21, c.z), Vector3(W, .03, L), Color.WHITE, 4.0); geo("floor").box(Vector3(mx, .17, c.z), Vector3(W, .04, L), Color.WHITE, 4.0); footprints.append(Rect2(minf(x0, x1), za, W, L))
	var cn := NxKit.names("city/wooden_crate_01") # repuestos embalados en el pasillo central: sirven de cobertura
	for q in [[18.0, 15.0], [23.0, 16.2], [27.0, 14.6], [18.6, 29.0], [23.6, 28.2], [27.4, 30.0]]:
		var p := at([side, q[0], z0 + q[1]]); for u in 4: var o := Vector3((u % 2) * 1.15 - .5, .0, (u / 2) * 1.1 - .5); kit.put("city/wooden_crate_01", cn[u % cn.size()], Transform3D(Basis(Vector3.UP, rng.randf_range(-.2, .2)), p + o), _ck)
		_collide(p + Vector3(.05, .5, .05), Vector3(2.2, 1.0, 2.1)); for u in 2: kit.put("city/cardboard_box_01", "", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p + Vector3(-1.5 - u * .5, .0, .4 - u * .9)), _ck)
	for u in 5: kit.put("city/barrel_03", "", Transform3D(Basis(Vector3.UP, u * 1.3), at([side, 39.4 - (u % 2) * .75, z0 + 12.0 + (u / 2) * .8])), _ck)
	for r in 4: # filas de máquinas en estantería real, con luces de estado
		for k in 6:
			var p := at([side, 17.0 + r * 4.6, z0 + 7.0 + k * 1.9 + (0.0 if k < 3 else 21.5)]); if r == 3 and k >= 3: continue
			kit.put("office/steel_frame_shelves_03", "", Transform3D(Basis(Vector3.UP, PI * .5), p), _ck, Color.WHITE, Color(0, 0, 0, 0), null, 70.0); _collide(p + Vector3(0, 1, 0), Vector3(.6, 2, 1.8))
			for u in 4: for v in 3: var q := p + Vector3(0, .22 + u * .46, -.6 + v * .58); geo("plastic").box(q + Vector3(0, .12, 0), Vector3(.46, .24, .5), Color.WHITE, 1.0, 0, true); for e in [-1, 1]: geo("led_%d" % ((u + v + k) % 3)).box(q + Vector3(e * .235, .19, -.16), Vector3(.006, .02, .10)); geo("mesh").box(q + Vector3(e * .234, .10, .04), Vector3(.004, .13, .30))
	for r in 3: for k in 2: var p := Vector3(x0 + side * (5.5 + r * 9.0), 5.4, z0 + 12.0 + k * 22.0); geo("lamp_%d" % district(p)).box(p, Vector3(1.5, .05, .12), Color.WHITE, 1.0, 0, true); geo("steel").box(p + Vector3(0, .06, 0), Vector3(1.6, .08, .26), Color.WHITE, 1.0, 0, true); var l := OmniLight3D.new(); l.position = p - Vector3(0, .4, 0); l.light_color = Color("d6ecff"); l.light_energy = 3.0; l.omni_range = 12; l.light_volumetric_fog_energy = .8; l.light_specular = .3; l.shadow_enabled = k == 0; l.shadow_bias = .12; l.shadow_normal_bias = 4.0; add_child(l); _reg(l, district(p))

func _lot_muralla(_side: int, z0: float, _c: Vector3) -> void: # muralla de piedra hacia el mar
	for k in 4: kit.put("colonial_port/modular_fort_01", "modular_fort_01_wall_thick_straight_0%d" % (1 + k % 2), Transform3D(Basis.IDENTITY, Vector3(hw + 27.0, -3.4, z0 - 7.0 + k * 14.56)), _ck)
	_collide(Vector3(hw + 29.0, 2.5, z0 + 24.0), Vector3(4.2, 5, 62.4)); if int(z0 / PITCH) % 3 == 0: kit.put("colonial_port/modular_fort_01", "modular_fort_01_tower_round", Transform3D(Basis.IDENTITY.scaled(Vector3(.62, .72, .62)), Vector3(hw + 29.0, -1.6, z0 - 7.0)), _ck)
	for k in 3: _palm(Vector3(hw + 12.0 + (k % 2) * 6.0, .14, z0 + 7.0 + k * 15.0), rng.randf_range(7, 11)); _bench(Vector3(hw + 22.0, .16, z0 + 14.0 + k * 13.0), PI)
	for k in 2: kit.put("colonial_port/pachira_aquatica_01", "pachira_aquatica_01_leaves_c", Transform3D(Basis(Vector3.UP, k * 2.0).scaled(Vector3.ONE * 2.0), Vector3(hw + 24.0, .1, z0 + 10.0 + k * 24.0)), _ck); kit.put("city/street_lamp_01", "", Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * 1.12), Vector3(hw + 20.0, .16, z0 + 8.0 + k * 26.0)), _ck); _lamp_light(Vector3(hw + 20.0, 3.95, z0 + 8.0 + k * 26.0), Color(str(spec.lamp)), 5.0)

func _lot_aduana(side: int, z0: float, c: Vector3) -> void:
	_lot_muralla(side, z0, c); _house(at([side, 15.5, z0 + 38.0]), 4, 2, 2, "col", Color("e9c766"), "plaster/white_stucco"); for q in [[9.0, 8.0], [13.0, 8.0], [17.0, 22.0]]: _container(at([side, q[0] + 3.0, z0 + q[1] + 4.0]), 0.0, Color(BOX[rng.randi() % 6]))
	_flood(at([side, 6, z0 + 26]), -PI * .5 * side); _flood(at([side, 20, z0 + 44]), 0.0)

func _lot_playa(_side: int, z0: float, _c: Vector3) -> void: # arena, palmas y rocas
	for k in 5: _palm(Vector3(hw + rng.randf_range(7, 24), .1, z0 + 5.0 + k * 9.5), rng.randf_range(6, 11))
	for k in 5: kit.put("colonial_port/coast_rocks_01", "", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(.35, .9)), Vector3(hw + rng.randf_range(32, 37), -.15, z0 + rng.randf() * 48.0)), _ck)
	for k in 3: var p := Vector3(hw + rng.randf_range(10, 26), .16, z0 + rng.randf() * 44.0); kit.group("city/outdoor_table_chair_set_01", "outdoor", "outdoor_table_chair_set_01_table", Transform3D(Basis(Vector3.UP, rng.randf() * TAU), p), _ck, 80.0)
	for k in 2: _bench(Vector3(hw + 6.0, .16, z0 + 14.0 + k * 20.0), PI)

func _lot_muelle(_side: int, z0: float, _c: Vector3) -> void: # muelle de madera sobre pilotes
	_lot_playa(1, z0 - 4.0, _c); var z := z0 + 36.0; var x := hw + 26.0; var n := 11
	for i in n:
		for w in 2: kit.put("colonial_port/modular_wooden_pier", "modular_wooden_pier_planks", Transform3D(Basis.IDENTITY, Vector3(x + i * 2.42 + .3, .50, z - 2.2 + w * 2.2 + .09)), _ck)
		if i % 2 == 0: kit.put("colonial_port/modular_wooden_pier", "modular_wooden_pier_poles", Transform3D(Basis.IDENTITY.scaled(Vector3(1, 1, 1.4)), Vector3(x + i * 2.42 + .3, -2.62, z - 2.3)), _ck)
	_collide(Vector3(x + n * 1.21, .27, z), Vector3(n * 2.42, .5, 4.4)); _collide(Vector3(x - .7, .16, z), Vector3(1.4, .32, 4.4)); for s in [-1, 1]: _collide(Vector3(x + n * 1.21 + 4.0, 1.4, z + s * 2.25), Vector3(n * 2.42 - 8.0, 2.0, .1)); _collide(Vector3(x + n * 2.42 + .1, 1.4, z), Vector3(.1, 2, 4.4))
	for i in 4: var p := Vector3(x + 2.0 + i * 7.6, .5, z - 2.0 + (i % 2) * 4.0); geo("wood").tube(p, p + Vector3(0, 1.15, 0), .11, .10, 10); kit.put("office/portable_searchlight", "", Transform3D(Basis(Vector3.UP, i * 1.3), p + Vector3(0, 1.15, 0)), _ck); _lamp_light(p + Vector3(0, 1.6, 0), Color("ffd9a0"), 3.0)

func _lot_estacion(side: int, z0: float, _c: Vector3) -> void: # estación costera del cable
	var za := z0 + 4.0; var zb := z0 + 46.0; _fence(at([side, 7.4, za]), at([side, 7.4, z0 + 20.0])); _fence(at([side, 7.4, z0 + 27.0]), at([side, 7.4, zb])); _fence(at([side, 7.4, za]), at([side, 33.0, za])); _fence(at([side, 7.4, zb]), at([side, 33.0, zb]))
	_house(at([side, 28.5, z0 + 33.0]), 3, 3, 1, "fac", Color("dfe6e4"), "concrete/concrete_wall_008", false); _house(at([side, 13.5, z0 + 14.0]), 3, 4, 2, "plain", Color("cfe3e2"), "plaster/blue_plaster_weathered", false); _lattice(at([side, 29.0, z0 + 8.0]), 22.0, 1.1, .4); _flood(at([side, 11, z0 + 42]), PI * .3); _flood(at([side, 25, z0 + 25]), -PI * .4)
	kit.put("rural_faca/portable_generator", "", Transform3D(Basis(Vector3.UP, .4), at([side, 20, z0 + 28])), _ck); for k in 7: kit.put("city/concrete_road_barrier_02", "", Transform3D(Basis(Vector3.UP, 1.57), at([side, 6.4, z0 + 30.0 + k * 1.7])), _ck)

# --- hitos por ciudad ---------------------------------------------------------------
func _forest(f: Callable, n: int, u0 := .02, u1 := .7) -> void: # árboles reales sobre las laderas
	for i in n: var p: Vector3 = f.call(rng.randf_range(u0, u1), rng.randf()); kit.put("city/tree_far", "", Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(2.2, 4.2)), p - Vector3(0, .5, 0)), "hill%d" % (i % 6), Color.WHITE * rng.randf_range(.55, .9), Color(0, 0, 0, 0), null, 0.0, false)

func _slope(nm: String, side: int, d0: float, d1: float, h: float, amp: float, tex: String, trees: int, p := .9) -> Callable:
	var n := _noise(.007, side + 3); var f := func(u: float, v: float) -> Vector3: var z := lerpf(-820, 300, v); var x := lerpf(d0, d1, u); return Vector3(side * x, pow(u, p) * h + amp * n.get_noise_2d(x, z) * minf(u * 4.0, 1.0) - 2.5, z)
	_hill(f, nm, NxMats.real(tex, 26.0, Color("8d9a7c"), 1.0)); _forest(f, trees); return f

func _land_facatativa() -> void: # potreros y cerros bajos de la Sabana
	for s in [-1, 1]: _slope("Sabana%d" % s, s, 190, 620, 62.0, 34.0, "tropical_ground/leafy_grass", 260, 1.5)

func _land_bogota() -> void: # cerros orientales y capilla en la cima; entrada del cuartel
	var f := _slope("Cerros", 1, 270, 640, 170.0, 70.0, "tropical_ground/forrest_ground_01", 420, .8); var p: Vector3 = f.call(.72, .42); geo("plasterw").box(p + Vector3(0, 6, 0), Vector3(12, 14, 20), Color.WHITE, 4.0); geo("plasterw").box(p + Vector3(0, 14, -8), Vector3(6, 20, 6), Color.WHITE, 4.0); geo("white").box(p + Vector3(-6.2, 8, 0), Vector3(.3, 7, 12)); geo("white").box(p + Vector3(-3.2, 17, -8), Vector3(.3, 7, 3))
	var gx := -fx; var gz := float(spec.base_at[2]); var cr := geo("concrete"); var me := geo("steel"); _ck = "gate"
	cr.box(Vector3(gx + .2, 5.0, gz), Vector3(1.8, 1.0, 9.6), Color.WHITE, 4.0); for s in [-1, 1]: cr.box(Vector3(gx + .2, 2.4, gz + s * 4.2), Vector3(1.8, 4.8, 1.2), Color.WHITE, 4.0)
	geo("dark").box(Vector3(gx + .02, 2.3, gz), Vector3(.1, 4.5, 7.2)); geo("cyan").box(Vector3(gx + .14, 4.25, gz), Vector3(.08, .09, 5.4)); for s in [-1, 1]: geo("cyan").box(Vector3(gx + .14, 2.2, gz + s * 2.7), Vector3(.08, 4.0, .05))
	kit.put("city/rollershutter_door", "rollershutter_door_graffiti", Transform3D(Basis(Vector3.UP, PI * .5).scaled_local(Vector3(2.4, 1.5, 1)), Vector3(gx + .12, .16, gz)), _ck); for s in [-1, 0, 1]: me.tube(Vector3(gx + 1.9, 0, gz + s * 3.4), Vector3(gx + 1.9, 5.3, gz + s * 3.4), .045, .045, 8)
	me.tube(Vector3(gx + 1.9, 4.9, gz - 3.8), Vector3(gx + 1.9, 4.9, gz + 3.8), .045, .045, 8); var li := OmniLight3D.new(); li.name = "GateLight"; li.position = Vector3(gx + 1.2, 3.2, gz); li.light_color = Color("55e9df"); li.light_energy = 5.0; li.omni_range = 11.0; li.light_volumetric_fog_energy = 3.0; li.shadow_enabled = true; add_child(li)
	var an := Node3D.new(); an.name = "GateAnchor"; an.position = Vector3(gx + 1.95, 4.88, gz); add_child(an); gate = NxCloth.new(); gate.name = "GateCloth"; add_child(gate); var mat := NxMats.pbr("fabric", .8, Color("39564e"), .8, false).duplicate() as StandardMaterial3D; mat.cull_mode = BaseMaterial3D.CULL_DISABLED; mat.backlight_enabled = true; mat.backlight = Color("1d5a50"); mat.normal_scale = .35; gate.wind = Vector3(3.0, .1, .7); gate.gust = 1.1; gate.iterations = 5
	gate.setup(an, Vector3(0, 0, 3.4), Vector3(0, 0, -6.8), Vector3(0, -1.9, 0), 21, 9, func(i: int, j: int) -> bool: return j == 0 and i % 2 == 0 or (j == 8 and i in [0, 20]) or (j == 4 and i in [0, 20]), mat); _collide(Vector3(gx + .2, 2.5, gz), Vector3(1.0, 5, 9))

func _land_medellin() -> void: # laderas con barrios, viaducto y cable aéreo
	for side in [-1, 1]:
		var f := _slope("Ladera%d" % side, side, 262, 660, 205.0, 40.0, "tropical_ground/forrest_ground_01", 200, .85); _ck = "lad%d" % side
		for i in 900: var u := pow(rng.randf(), 1.3) * .8; var p: Vector3 = f.call(u, rng.randf()); var s := Vector3(rng.randf_range(6, 11), rng.randf_range(2, 4) * 3.0, rng.randf_range(6, 11)); geo("ph_Facade018B").box(p + Vector3(0, s.y * .5 - 1.5, 0), s, Color(rng.randf(), (district(p) + .5) / 4, rng.randf()), 1.0, rng.randf_range(-.3, .3)); geo("roofmetal").box(p + Vector3(0, s.y - 1.4, 0), Vector3(s.x + .5, .2, s.z + .5), Color.WHITE, 2.0)
	_ck = "viad"; var vz := -2 * PITCH - 7.0; var cr := geo("concrete") # viaducto sobre la calle transversal
	for x in range(-300, 301, 26):
		if absf(x) < hw + 2.0: continue
		var b := Vector3(x, 0, vz); cr.loft([_disc(0, .95), _disc(7.4, .85), _disc(8.3, 1.4), _disc(8.7, 2.1)], Color.WHITE, Transform3D(Basis.IDENTITY, b)); _collide(b + Vector3(0, 4, 0), Vector3(1.9, 8, 1.9))
	for s in [-1, 1]: cr.box(Vector3(0, 9.15, vz + s * 2.2), Vector3(620, .9, 1.5), Color.WHITE, 4.0, 0, true); cr.box(Vector3(0, 10.2, vz + s * 4.1), Vector3(620, 1.1, .18), Color.WHITE, 4.0, 0, true); for q in 2: geo("steel").box(Vector3(0, 9.98, vz + s * 1.9 + (q - .5) * 1.43), Vector3(620, .14, .07), Color.WHITE, 2.0)
	cr.box(Vector3(0, 9.7, vz), Vector3(620, .32, 8.4), Color.WHITE, 4.0, 0, true); for x in range(-300, 301, 20): geo("steel").tube(Vector3(x, 9.9, vz + 4.0), Vector3(x, 15.2, vz + 4.0), .08, .06, 8); geo("steel").tube(Vector3(x, 15.0, vz + 4.0), Vector3(x, 15.0, vz - 2.6), .04, .04, 6)
	for s in [-1.9, 1.9]: geo("wire").tube(Vector3(-300, 14.6, vz + s), Vector3(300, 14.6, vz + s), .02, .02, 4)
	if NxKit.has("vehicles/metro_train"): for i in 3: var tr := NxKit.fitted("vehicles/metro_train", 21.0); tr.rotation.y = PI * .5; tr.position = Vector3(-40 + i * 21.6, 10.05, vz - 1.9); add_child(tr); trains.append(tr)
	var me := geo("steel"); var pts: Array[Vector3] = []; for i in 9: pts.append(Vector3(hw + 30 + i * 62, 36 + pow(i / 8.0, 1.1) * 190, -194))
	for i in pts.size():
		var p := pts[i]; me.tube(Vector3(p.x, 0, p.z), p + Vector3(0, 2, 0), .95, .5, 14); me.box(p + Vector3(0, 1.5, 0), Vector3(.8, .6, 9)); for s in [-3.6, 3.6]: for q in 5: me.tube(p + Vector3(-1.6 + q * .8, 1.62, s - .1), p + Vector3(-1.6 + q * .8, 1.62, s + .1), .2, .2, 10)
		if i > 0: for s in [-3.6, 3.6]: geo("wire").tube(pts[i - 1] + Vector3(0, 1.8, s), p + Vector3(0, 1.8, s), .05, .05, 5)
	for i in 14: # cabinas: carrocería curva por secciones, vidrio y brazo
		var c := Node3D.new(); var g := NxGeo.new(); var L := func(y0: float, y1: float, w: float, d: float) -> Array: return [_ring(-d, w * .72, y0 + .1, y1 - .12, .9, 5.0), _ring(-d * .86, w * .95, y0, y1, .88, 5.0), _ring(0, w, y0, y1, .88, 5.0), _ring(d * .86, w * .95, y0, y1, .88, 5.0), _ring(d, w * .72, y0 + .1, y1 - .12, .9, 5.0)]
		g.loft(L.call(-4.1, -3.2, 1.0, 1.25)); g.loft(L.call(-2.25, -2.0, .92, 1.15)); for sx in [-1, 1]: for sz in [-1, 1]: g.tube(Vector3(sx * .9, -3.3, sz * 1.0), Vector3(sx * .82, -2.1, sz * .95), .04, .04, 6)
		g.tube(Vector3(0, -2.05, 0), Vector3(0, -.9, .35), .06, .06, 8); g.tube(Vector3(0, -.9, .35), Vector3(0, 0, 0), .06, .06, 8); g.box(Vector3.ZERO, Vector3(.7, .16, .2)); var mt := StandardMaterial3D.new(); mt.albedo_color = Color("d9e1dc"); mt.roughness = .3; mt.clearcoat_enabled = true; g.commit(c, mt, "Cab"); var w := NxGeo.new(); w.loft(L.call(-3.3, -2.15, .9, 1.12)); w.commit(c, _mat("glasscab"), "Win", false); c.set_meta("k", i / 14.0); c.set_meta("pts", pts); add_child(c); cabins.append(c)

func _land_cali() -> void: _slope("Farallones", -1, 300, 700, 210.0, 90.0, "tropical_ground/forrest_ground_01", 320, .8)

func _land_cartagena() -> void: # puerto al otro lado del agua: grúas, contenedores, carguero y cúpula
	var cr := geo("concrete"); cr.box(Vector3(170, .7, -330), Vector3(110, 1.4, 380), Color.WHITE, 4.0); for i in 4: _crane(Vector3(208, 1.4, -200 - i * 74))
	for i in 130: _box_far(Vector3(134 + (i % 5) * 7.0, 1.4 + (i / 50) * 2.6, -165 - (i % 50) / 5 * 15.0), Color(BOX[rng.randi() % 6]))
	for i in 10: var p := Vector3(186, 1.4, -150 - i * 40); geo("steel").tube(p, p + Vector3(0, 19, 0), .3, .18, 8); geo("lamp_%d" % district(p)).box(p + Vector3(0, 19, 0), Vector3(3, .7, .8)); if i < 4: _lamp_flood(p + Vector3(0, 18, 0), Color("ffe0b0"))
	_ship(Vector3(258, 0, -300)); var dome := Vector3(-72, 13, -130); geo("tile").sphere(dome + Vector3(0, 9, 0), 9.5, 28, 12, Color.WHITE, 0.0); geo("plasterw").tube(dome - Vector3(0, 13, 0), dome + Vector3(0, 9, 0), 9.6, 9.6, 28); geo("plasterw").tube(dome + Vector3(0, 18, 0), dome + Vector3(0, 22, 0), 1.8, 1.6, 12)

func _box_far(p: Vector3, c: Color) -> void: geo("container").box(p + Vector3(0, 1.3, 0), Vector3(2.44, 2.59, 12.19), c, 2.4)

func _ship(o: Vector3) -> void:
	if NxKit.has("vehicles/cargo_ship"): var s := NxKit.fitted("vehicles/cargo_ship", 190.0); s.position = o + Vector3(0, -3, 0); add_child(s)
	else: _ship_built(o)

func _ship_built(o: Vector3) -> void: # casco por secciones, superestructura con ventanas, carga y domo satelital
	var hull := geo("hull"); var S: Array = []; for q in [[-98, .4, 13.5, 12.5], [-90, 5.0, 3.0, 12.2], [-78, 10.5, .0, 11.6], [-50, 13.0, -1.0, 11.0], [40, 13.0, -1.0, 11.0], [70, 12.2, .0, 11.4], [80, 9.5, 2.5, 11.6]]: S.append(_ring(q[0], q[1], q[2] if q[0] > -95 else 11.0, q[3], 1.0, 4.0))
	hull.loft(S, Color.WHITE, Transform3D(Basis.IDENTITY, o)); geo("ph_white").box(o + Vector3(0, 21, 60), Vector3(22, 20, 13), Color(.4, .6, 1), 1.0); for y in 6: geo("whitepaint").box(o + Vector3(0, 11.4 + y * 3.3, 60), Vector3(23.4, .3, 14.4), Color.WHITE, 2.0, 0, true)
	geo("whitepaint").box(o + Vector3(0, 32, 57), Vector3(28, 2.4, 7), Color.WHITE, 2.0, 0, true); geo("whitepaint").sphere(o + Vector3(0, 37, 60), 2.4, 20, 12, Color.WHITE, -.5); geo("red").sphere(o + Vector3(0, 41, 60), .4, 8, 5); for i in 75: _box_far(o + Vector3(-9 + (i % 7) * 3.0, 11.0 + (i / 28) * 2.6, -62 + ((i / 7) % 4) * 26.0), Color(BOX[rng.randi() % 6])); if i < 3: _lamp_flood(o + Vector3(0, 30, -60 + i * 45), Color("ffe6c0"))

func _land_santa_marta() -> void: # sierra, morro en la bahía, boyas y barco
	_slope("Sierra", -1, 250, 760, 260.0, 90.0, "tropical_ground/forrest_ground_01", 300, .75); var n := _noise(.02, 9); _hill(func(u: float, v: float) -> Vector3: var a := v * TAU; var r := u * 70.0; return Vector3(330 + cos(a) * r * 1.4, maxf(-1.0, 44.0 * pow(1.0 - u, .8) * (1.0 + .5 * n.get_noise_2d(cos(a) * r * .8, sin(a) * r * .8)) + 16.0 * n.get_noise_2d(cos(a) * r * 2.0, sin(a) * r * 2.0) * (1.0 - u) - 1.0), -210 + sin(a) * r), "Morro", NxMats.real("tropical_ground/forrest_ground_01", 14.0, Color("8a7f68")), 24, 60)
	var fr := Vector3(330, 44, -210); geo("whitepaint").tube(fr, fr + Vector3(0, 13, 0), 1.9, 1.4, 20); geo("white").tube(fr + Vector3(0, 13, 0), fr + Vector3(0, 15, 0), 1.1, 1.1, 16); geo("red").sphere(fr + Vector3(0, 15.4, 0), 1.2, 14, 6, Color.WHITE, 0.0); _ship(Vector3(215, 0, -420))
	for q in [[78.0, -60.0], [86.0, -96.0], [74.0, -130.0]]: var b := NxKit.node("vehicles/ocean_buoy"); b.position = Vector3(hw + q[0], -.2, q[1]); b.scale = Vector3.ONE * 1.6; add_child(b); buoys.append(b); var l := OmniLight3D.new(); l.light_color = Color("ff5a3a"); l.light_energy = 4; l.omni_range = 9; l.position.y = 1.7; b.add_child(l)

## Fachada del centro de operaciones de cada ciudad: puerta, lámpara y letrero.
func _casa() -> void:
	if id == "bogota": return
	_ck = "casa"; var s := int(spec.base_at[0]); var p := Vector3(s * fx, .16, float(spec.base_at[2])); var n := Vector3(-s, 0, 0); var rt := Vector3.UP.cross(n); var bs := Basis(rt, Vector3.UP, n)
	if id == "facatativa": kit.put(FAC, "door_garage_centered_01", Transform3D(bs, p + rt * 4.66 + n * .62), _ck); geo("concrete").box(p + n * .1 + Vector3(0, 2.85, 0), Vector3(.7, .3, 3.9), Color.WHITE, 2.0, 0, true); for e in [-1, 1]: geo("concrete").box(p + n * .1 + rt * 1.8 * e + Vector3(0, 1.35, 0), Vector3(.7, 2.7, .3), Color.WHITE, 2.0)
	else: for q in [["large_castle_door_frame", Vector3(0, 0, .1)], ["large_castle_door_left", Vector3(-.73, .83, .1)], ["large_castle_door_right", Vector3(.73, .83, .1)]]: kit.put("colonial_port/large_castle_door", q[0], Transform3D(bs.scaled(Vector3.ONE * .82), p + bs * q[1]), _ck)
	var l := Label3D.new(); l.text = str(spec.base).to_upper(); l.font = load("res://fonts/Sora.woff2"); l.font_size = 88; l.pixel_size = .0032; l.modulate = Color(1.7, 1.45, 1.05); l.outline_size = 0; l.shaded = false; l.position = p + n * .56 + Vector3(0, 3.35, 0); l.basis = bs; l.alpha_cut = Label3D.ALPHA_CUT_DISCARD; add_child(l); geo("signbox").box(p + n * .5 + Vector3(0, 3.35, 0), Vector3(.1, .5, l.text.length() * .21 + .4), Color("16252a"), 1.0, 0, true)
	kit.put("city/industrial_wall_lamp", "", Transform3D(bs, p + n * .15 + rt * 2.1 + Vector3(0, 2.4, 0)), _ck); var o := OmniLight3D.new(); o.position = p + n * 1.4 + Vector3(0, 2.7, 0); o.light_color = Color("ffc98a"); o.light_energy = 2.4; o.omni_range = 7; o.shadow_enabled = true; add_child(o)

# --- luz, energía y materiales ----------------------------------------------------
static func _ring(z: float, hw: float, y0: float, y1: float, tuck := 1.0, k := 3.4) -> Array:
	var r: Array = []; var cy := (y0 + y1) * .5; var hh := (y1 - y0) * .5
	for i in 20: var q := TAU * (i + .5) / 20; var c := cos(q); var s := sin(q); var y := signf(s) * pow(absf(s), 2.0 / k) * hh; r.append(Vector3(signf(c) * pow(absf(c), 2.0 / k) * hw * lerpf(1.0, tuck, maxf(0.0, y / hh)), cy + y, z))
	return r

## Todas las lámparas vivas, para repartir el presupuesto de luces.
func lamps() -> Array: return lamp_nodes

func _reg(l: Light3D, d: int) -> void: lamp_nodes.append([l, d]); _light_base[l] = l.light_energy

## Corte eléctrico por distritos: 1 = con energía, 0 = a oscuras.
func set_power(v: Vector4) -> void:
	v *= mask
	if v.is_equal_approx(_power): return
	_power = v; RenderingServer.global_shader_parameter_set("nx_power", v)
	for e in lamp_nodes: (e[0] as Light3D).light_energy = _light_base[e[0]] * v[e[1]]; (e[0] as Light3D).visible = v[e[1]] > .01
	for n in _powered: var d: int = n.get_meta("d"); n.visible = v[d] > .02; (n.material_override as StandardMaterial3D).emission_energy_multiplier = n.get_meta("e") * v[d]
	for b in NxKit.bulbs: b.emission_energy_multiplier = 9.0 * maxf(maxf(v.x, v.y), maxf(v.z, v.w))
	for s in get_children():
		if s.is_in_group("nx_sign"): s.modulate = Color(s.get_meta("c") * v[s.get_meta("district")], 1.0); s.visible = v[s.get_meta("district")] > .02
		elif s.is_in_group("nx_shaft"): (s as GeometryInstance3D).set_instance_shader_parameter("power", v[s.get_meta("district")])

func _hill(cfg: Callable, name_: String, mat: Material, nx := 60, nz := 90) -> void:
	var st := SurfaceTool.new(); st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nz + 1:
		for i in nx + 1: var v: Vector3 = cfg.call(float(i) / nx, float(j) / nz); st.set_uv(Vector2(v.x, v.z) * .05); st.add_vertex(v)
	for j in nz:
		for i in nx: var a := j * (nx + 1) + i; st.add_index(a); st.add_index(a + 1); st.add_index(a + nx + 1); st.add_index(a + 1); st.add_index(a + nx + 2); st.add_index(a + nx + 1)
	st.generate_normals(); var m := MeshInstance3D.new(); m.mesh = st.commit(); var mm := mat.duplicate(); mm.cull_mode = BaseMaterial3D.CULL_DISABLED; m.material_override = mm; m.name = name_; add_child(m)

func _noise(f: float, s := 1) -> FastNoiseLite:
	var n := FastNoiseLite.new(); n.seed = int(spec.seed) + s; n.frequency = f; n.fractal_octaves = 4; return n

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

func _occlude(c: Vector3, s: Vector3) -> void:
	if s.y < 9.0: return
	var o := OccluderInstance3D.new(); var b := BoxOccluder3D.new(); b.size = s - Vector3(.4, .4, .4); o.occluder = b; o.position = c; add_child(o)

## Semáforos de la avenida: verde o rojo a la vez.
func set_signal(green: bool) -> void:
	for m in signal_mats: m.emission = Color("38f08a") if green else Color("ff3a26")

func _commit() -> void:
	var mats: Dictionary = {}
	for q in geos:
		var g: NxGeo = geos[q]; var k: String = q.get_slice("@", 0); var ck: String = q.get_slice("@", 1); var m: Material; if g.count == 0: continue
		if mats.has(k): m = mats[k]
		else:
			if k.begins_with("ph_"): m = _mat(k) if k == "ph_white" else NxMats.photo(k.substr(3), {"Facade018B": 18.0, "Facade019B": 18.0, "Facade020B": 18.0, "Facade023B": 24.0}.get(k.substr(3), 36.0), minf(1.0, float(spec.lit) + .25))
			elif k.begins_with("core_") and k.substr(5).is_valid_int(): m = _wm.get(int(k.substr(5)), _mat("core_b"))
			elif k.begins_with("lamp_"): m = NxMats.glow(Color(str(spec.lamp)), 9.0).duplicate()
			elif k.begins_with("tl_"): m = NxMats.glow(Color("ff3a26"), 6.0).duplicate(); signal_mats.append(m)
			else: m = _mat(k)
			mats[k] = m
		var tiny: bool = k in ["wire", "red", "white", "cyan", "dark", "plate"] or k.begins_with("lamp_") or k.begins_with("tl_") or k.begins_with("led_"); var mi := g.commit(self, m, q.replace("@", "__"), not tiny)
		if ck.begins_with("d"): mi.visibility_range_end = 190.0; mi.visibility_range_end_margin = 12.0
		elif ck.begins_with("c") and k in ["wire"]: mi.visibility_range_end = 260.0; mi.visibility_range_end_margin = 15.0
		if m is StandardMaterial3D: mi.set_meta("e", (m as StandardMaterial3D).emission_energy_multiplier)
		for pre in ["lamp_", "tl_"]: if k.begins_with(pre): mi.set_meta("d", int(k.get_slice("_", 1))); _powered.append(mi)

func _flat(c: Color, r: float, metal := 0.0) -> StandardMaterial3D: var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = r; m.metallic = metal; m.vertex_color_use_as_albedo = true; return m

func _mat(k: String) -> Material:
	var wet := .62 if spec.rain else .95
	match k:
		"concrete": return NxMats.real("concrete/concrete_wall_008", 3.0, Color("d2d4d2"), wet)
		"curb": return NxMats.real("concrete/concrete_floor_worn_001", 1.6, Color("c4c5c0"), wet)
		"floor": return NxMats.real("concrete/concrete_floor_worn_001", 4.0, Color("c9cccb"), .6)
		"walk": return NxMats.real(("stone/" if str(spec.walk).begins_with("stone") else "sidewalk/") + str(spec.walk), 2.4, Color("b9bcba") * (1.75 if str(spec.walk).begins_with("stone") else 1.25), wet * .85)
		"plaza": return NxMats.real("stone/stone_pavers", 3.0, Color("cfc8ba") * 1.7, wet * .9)
		"stone": return NxMats.real("stone/coral_fort_wall_01", 2.4, Color("dcd3c2"), wet)
		"grass": return NxMats.real("tropical_ground/leafy_grass", 2.6, Color("a9b48c"), 1.0)
		"dirt": return NxMats.real("tropical_ground/brown_mud_leaves_01", 1.6, Color("b7a58e"), 1.0)
		"yard": return NxMats.real("asphalt/worn_asphalt", 4.0, Color(1.7, 1.62, 1.5), wet)
		"sand": return NxMats.real("tropical_ground/coast_sand_01", 3.2, Color("e8d9bd"), 1.0)
		"steel", "metal": return NxMats.real("metal/metal_plate", 1.6, Color("7d8688"), wet)
		"steelc": return NxMats.real("metal/container_side", 2.0, Color.WHITE, .9, true)
		"container": return NxMats.real("metal/container_side", 2.4, Color.WHITE, .9, true)
		"roofmetal": return NxMats.real("metal/corrugated_iron_02", 2.0, Color("b9b4ac"), wet)
		"tile": return NxMats.real("roof/clay_roof_tiles_02", 2.2, Color("e2b79a"), wet)
		"wood": return NxMats.real("wood/weathered_brown_planks", 1.6, Color("9a7a5c"), wet)
		"plasterw", "core_w": return NxMats.real("plaster/white_stucco", 2.6, Color("f1ead9"), wet, k == "core_w")
		"core_b": var m := NxKit.lib(FAC)["wall_standard_standard_01"][0].surface_get_material(0) as StandardMaterial3D; var c := m.duplicate() as StandardMaterial3D; c.uv1_triplanar = true; c.uv1_world_triplanar = true; c.uv1_scale = Vector3.ONE / 3.0; return c
		"cloth": var c := NxMats.pbr("fabric", .8, Color.WHITE, .9, false).duplicate() as StandardMaterial3D; c.vertex_color_use_as_albedo = true; c.backlight_enabled = true; c.backlight = Color(.12, .10, .08); return c
		"crane": return NxMats.real("metal/rusty_metal_02", 3.0, Color("e59a4c"), .9)
		"hull": return NxMats.real("metal/rusty_metal_02", 5.0, Color("7a3a30"), .9)
		"wire": return _flat(Color("0d0f10"), .7)
		"signbox": return _flat(Color.WHITE, .45)
		"whitepaint": return _flat(Color("dfe3e1"), .4)
		"plastic", "tank": return _flat(Color("15181a"), .42)
		"mesh": return _flat(Color("060708"), .9)
		"lens": return _flat(Color("14120f"), .35)
		"pool": var p := StandardMaterial3D.new(); p.albedo_color = Color("0c1c20"); p.roughness = .04; return p
		"glasscab": var g := StandardMaterial3D.new(); g.albedo_color = Color("0a1216"); g.roughness = .05; g.emission_enabled = true; g.emission = Color("ffe2b0"); g.emission_energy_multiplier = .35; return g
		"dark": return _flat(Color("040607"), .9)
		"red": return NxMats.glow(Color("ff3a26"), 5.0)
		"white", "ph_white": return NxMats.glow(Color("fff0d8"), 3.0) if k == "white" else NxMats.photo("Facade021B", 36.0, .8)
		"cyan", "led_0": return NxMats.glow(Color("55e9df"), 6.0)
		"led_1": return NxMats.glow(Color("6cff8a"), 5.0)
		"led_2": return NxMats.glow(Color("ffb040"), 5.0)
	return NxMats.real("concrete/concrete_wall_003", 3.0)

func _process(d: float) -> void:
	_t += d; for i in trains.size(): trains[i].position.x = fposmod(_t * 14.0, 700.0) - 350.0 + i * 21.6
	for b in buoys: b.rotation = Vector3(sin(_t * .9 + b.position.z) * .09, 0, cos(_t * .7 + b.position.x) * .08); b.position.y = -.2 + .12 * sin(_t * .8 + b.position.z)
	for c in cabins: var pts: Array = c.get_meta("pts"); var k := fposmod(float(c.get_meta("k")) + _t * .008, 1.0); var down := k >= .5; var u := (k * 2.0 if not down else 2.0 - k * 2.0) * (pts.size() - 1); var i := mini(int(u), pts.size() - 2); c.position = (pts[i] as Vector3).lerp(pts[i + 1], u - i) + Vector3(0, 1.8, 3.6 if down else -3.6)
