class_name NxGadget
extends Control
## Aparatos reales sobre la mesa, sin marcas: analizador de red, bolsa de Faraday con equipo de extracción, lector de tarjetas y portátil con cable de consola.
## Cada uno es un modelo 3D con su pantalla viva. Se usa con el ratón o con flechas y E. Los datos son ficticios.

signal closed(ok: bool)
const CAM := {"analizador": [Vector3(0, 5.0, 3.35), Vector3(0, .05, .10)], "faraday": [Vector3(0, 5.2, 3.5), Vector3(-.08, .05, .22)], "lector": [Vector3(0, 5.7, 3.7), Vector3(-.05, .05, .24)], "consola": [Vector3(0, 7.0, 4.0), Vector3(-.12, .1, -.62)]} ## cámara y punto al que mira
const PX := Vector2i(1280, 800)
const CY := Color("55e9df")
const AM := Color("f2b76b")
const TX := Color("e8f0f0")
const DM := Color("8aa0a6")
const RD := Color("ff7a66")
const HEAD := {"analizador": "Analizador de red portátil", "faraday": "Bolsa de Faraday y equipo de extracción", "lector": "Lector de tarjetas de proximidad", "consola": "Portátil de mantenimiento con cable de consola"}
## Tráfico de cada camión: destino, qué lleva, cada cuánto, tamaño y si está en la lista de la cooperativa.
const OK_LIST := ["tablero.cooperativa", "hora.red", "mapas.ruta"]
const NET := [
	[["tablero.cooperativa", "temperatura", "60 s", "180 B"], ["198.51.100.8", "radio en línea", "seguido", "1,2 MB"], ["hora.red", "reloj", "1 h", "90 B"], ["203.0.113.47", "cifrado", "60 s", "180 B"], ["mapas.ruta", "ubicación", "5 min", "2 kB"]],
	[["203.0.113.47", "cifrado", "60 s", "180 B"], ["tablero.cooperativa", "temperatura", "60 s", "180 B"], ["mapas.ruta", "ubicación", "5 min", "2 kB"], ["192.0.2.66", "actualización", "24 h", "48 MB"], ["hora.red", "reloj", "1 h", "90 B"]],
	[["hora.red", "reloj", "1 h", "90 B"], ["mapas.ruta", "ubicación", "5 min", "2 kB"], ["198.51.100.21", "publicidad", "10 min", "300 kB"], ["tablero.cooperativa", "temperatura", "60 s", "180 B"], ["203.0.113.47", "cifrado", "60 s", "180 B"]]]
const CARDS := [["RECTORÍA", "0102"], ["COORDINACIÓN", "0147"], ["SECRETARÍA", "0119"], ["VIGILANCIA", "0133"], ["", "0147"]]
const LOG := [["22:58:14", "Portería", "0133"], ["23:20:40", "Sala de profesores", "0119"], ["23:36:05", "Portería", "0119"], ["23:41:08", "Salida del patio", "0147"], ["23:41:20", "Secretaría", "0147"], ["23:52:31", "Portería", "0133"]]
const PINS := [["P1", "3,30 V", "fijo"], ["P2", "0,00 V", "fijo"], ["P3", "0,4 V", "quieto"], ["P4", "3,1 V", "cambia"]]
const DEED := [["Matrícula", "156-20418", "156-20418"], ["Dirección", "Calle 6 # 3-41", "Cl. 6 N.º 3-41, casa 2"], ["Vendedor", "Rosa Inés Pardo", "R. I. Pardo Gil"], ["Comprador", "Familia Quintero", "Inversiones del Valle"], ["Hora", "17:42", "17:49"], ["Clave de quien imprimió", "SEC-01", "SEC-01"]]

var kind := ""
var arg := 0
var title := ""
var phase := 0
var marks: Array = []
var vp: SubViewport
var cam: Camera3D
var scr: SubViewport
var pad: Control
var bench: Node3D
var _t := 0.0
var _msg := ""
var _msg_t := 0.0
var _end := -1.0
var _sel := 0
var _hits: Array = [] ## [Rect2, id] que se pueden tocar en las pantallas
var _new: Array = []
var _phys: Array = [] ## {id, node, box, label}
var _scr: Array = [] ## [Node3D, tamaño, región]
var _f: Font
var _b: Font
var _m: Font
var _lamp: Array = []
var _prog := 0.0
var _last := -1
var _speed := -1
var _bag: Node3D
var _phone: Node3D
var _card: Array = []
var _wires: Array = []
var _shake := 0.0
var _beep: AudioStreamPlayer

func _init(k: String, a := 0, t := "") -> void: kind = k; arg = a; title = t if t != "" else HEAD[k]

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _f = load("res://fonts/Figtree.woff2"); _b = load("res://fonts/Sora.woff2"); _m = load("res://fonts/jetbrains-mono-latin-700-normal.woff2")
	scr = SubViewport.new(); scr.size = PX; scr.disable_3d = true; scr.render_target_update_mode = SubViewport.UPDATE_ALWAYS; add_child(scr); pad = Control.new(); pad.size = PX; scr.add_child(pad); pad.draw.connect(_paint)
	var box := SubViewportContainer.new(); box.set_anchors_preset(Control.PRESET_FULL_RECT); box.stretch = true; box.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(box); vp = SubViewport.new(); vp.own_world_3d = true; vp.msaa_3d = Viewport.MSAA_DISABLED if "sin_msaa" in OS.get_cmdline_user_args() else Viewport.MSAA_4X; vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA; vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; box.add_child(vp)
	_beep = AudioStreamPlayer.new(); _beep.stream = load("res://audio/key.ogg"); _beep.volume_db = -9; add_child(_beep); _stage(); call("_make_" + kind); var over := Control.new(); over.set_anchors_preset(Control.PRESET_FULL_RECT); over.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(over); over.draw.connect(_hud.bind(over)); over.name = "Hud"

# --- mesa, luz y cámara ------------------------------------------------------------------
func _stage() -> void:
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("06090b"); var sky := Sky.new(); var pm := ProceduralSkyMaterial.new(); pm.sky_top_color = Color("8fa3ad"); pm.sky_horizon_color = Color("3b464b"); pm.ground_bottom_color = Color("15100b"); pm.ground_horizon_color = Color("3b3026"); sky.sky_material = pm; e.sky = sky; e.reflected_light_source = Environment.REFLECTION_SOURCE_SKY; e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("9fb0b8"); e.ambient_light_energy = .34; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.tonemap_white = 4.0; e.glow_enabled = true; e.glow_intensity = .35; e.ssao_enabled = NxEnv.forward(); e.ssao_radius = .5; e.ssao_intensity = 2.0
	var we := WorldEnvironment.new(); we.environment = e; vp.add_child(we); cam = Camera3D.new(); cam.fov = 38; vp.add_child(cam); cam.look_at_from_position(CAM[kind][0], CAM[kind][1]); cam.current = true; bench = Node3D.new(); vp.add_child(bench)
	var fl := MeshInstance3D.new(); var q := PlaneMesh.new(); q.size = Vector2(16, 12); fl.mesh = q; var fm := (NxMats.real({"analizador": "metal/metal_plate", "consola": "wood/weathered_brown_planks", "lector": "wood/weathered_brown_planks", "faraday": "wood/weathered_brown_planks"}[kind], 5.5, {"analizador": Color("8d9599"), "consola": Color("8a6a4c"), "lector": Color("a07c58"), "faraday": Color("6f5846")}[kind], 1.0) as StandardMaterial3D).duplicate() as StandardMaterial3D; fm.metallic_specular = .12; fm.metallic *= .3; fl.material_override = fm; vp.add_child(fl)
	for l in [[Vector3(-2.6, 5.2, -2.4), Color("ffd9ac"), 5.6, true], [Vector3(3.4, 4.6, 2.2), Color("a9c9e0"), 1.9, false]]: var s := SpotLight3D.new(); s.position = l[0]; s.light_color = l[1]; s.light_energy = l[2]; s.spot_range = 12; s.spot_angle = 48; s.spot_attenuation = .8; s.shadow_enabled = l[3]; s.shadow_blur = 1.6; s.light_specular = .03; s.light_size = .25; vp.add_child(s); s.look_at_from_position(l[0], Vector3.ZERO)

# --- piezas ------------------------------------------------------------------------------
static func ring(w: float, d: float, r: float, y: float) -> Array:
	var o: Array = []; r = minf(r, minf(w, d) * .5 - .0005)
	for c in 4:
		var q := Vector2([1, -1, -1, 1][c] * (w * .5 - r), [1, 1, -1, -1][c] * (d * .5 - r))
		for i in 7: var a := PI * .5 * (c + i / 6.0); o.append(Vector3(q.x + cos(a) * r, y, q.y + sin(a) * r))
	return o

## Carcasa de bordes redondeados, cerrada arriba y abajo.
static func shell(g: NxGeo, w: float, d: float, r: float, y0: float, y1: float, bv: float, col := Color.WHITE, at := Vector3.ZERO) -> void:
	var rg: Array = [ring(.002, .002, .001, y0), ring(w - bv * 2, d - bv * 2, r - bv, y0), ring(w - bv * 2, d - bv * 2, r - bv, y0)]
	for i in 5: var a := PI * .5 * i / 4.0; rg.append(ring(w - bv * 2 + sin(a) * bv * 2, d - bv * 2 + sin(a) * bv * 2, maxf(.002, r - bv + sin(a) * bv), y0 + bv - cos(a) * bv))
	for i in 5: var a := PI * .5 * i / 4.0; rg.append(ring(w - bv * 2 + cos(a) * bv * 2, d - bv * 2 + cos(a) * bv * 2, maxf(.002, r - bv + cos(a) * bv), y1 - bv + sin(a) * bv))
	rg.append(ring(w - bv * 2, d - bv * 2, r - bv, y1)); rg.append(ring(.002, .002, .001, y1)); g.loft(rg, col, Transform3D(Basis.IDENTITY, at))

## Cable flexible por varios puntos.
static func hose(g: NxGeo, pts: Array, r: float, col: Color) -> void:
	var c := Curve3D.new(); c.bake_interval = .05
	for i in pts.size(): var tg: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)) * .22; c.add_point(pts[i], -tg, tg)
	var b := c.get_baked_points(); var pr: Array = []
	for i in b.size():
		var t := (b[mini(i + 1, b.size() - 1)] - b[maxi(i - 1, 0)]).normalized(); var u := t.cross(Vector3.UP if absf(t.y) < .9 else Vector3.RIGHT).normalized(); var v := t.cross(u); var rg := range(9).map(func(k: int) -> Vector3: return b[i] + (u * cos(TAU * k / 9) + v * sin(TAU * k / 9)) * r)
		if not pr.is_empty(): g.loft([pr, rg], col)
		pr = rg

static func pl(c := Color.WHITE, r := .5, m := 0.0) -> StandardMaterial3D: return NxStreet._pl(c, r, m)

func _node(p: Vector3, tilt := 0.0, yaw := 0.0) -> Node3D: var n := Node3D.new(); n.position = p; n.rotation = Vector3(tilt, yaw, 0); bench.add_child(n); return n

## Pantalla viva: región del lienzo 2D sobre un plano que mira hacia arriba.
func _screen(n: Node3D, p: Vector3, size_: Vector2, reg: Rect2, lit := true) -> MeshInstance3D:
	var g := NxGeo.new(); var h := size_ * .5; g.quad(Vector3(-h.x, 0, -h.y), Vector3(h.x, 0, -h.y), Vector3(h.x, 0, h.y), Vector3(-h.x, 0, h.y), reg.position / Vector2(PX), reg.end / Vector2(PX)); var m := StandardMaterial3D.new(); m.roughness = .12 if lit else .85; m.cull_mode = BaseMaterial3D.CULL_DISABLED
	if lit: m.albedo_color = Color(.01, .01, .012); m.emission_enabled = true; m.emission_texture = scr.get_texture(); m.emission_energy_multiplier = 1.15; m.metallic_specular = .12
	else: m.albedo_texture = scr.get_texture()
	var mi := g.commit(n, m, "Pantalla"); mi.position = p; _scr.append([mi, size_, reg]); return mi

func _label(n: Node3D, t: String, p: Vector3, s := .0024, c := Color("20262a"), bold := true) -> Label3D: var l := Label3D.new(); l.text = t; l.font = _b if bold else _f; l.font_size = 64; l.pixel_size = s; l.modulate = c; l.shaded = true; l.outline_size = 0; l.double_sided = false; l.rotation.x = -PI * .5; l.position = p; n.add_child(l); return l

func _led(n: Node3D, p: Vector3, c: Color) -> StandardMaterial3D: var g := NxGeo.new(); NxStreet._lathe(g, Vector3.ZERO, [Vector2(.026, 0), Vector2(.026, .012), Vector2(.018, .022), Vector2(.0, .026)], Color.WHITE, 12); var m := StandardMaterial3D.new(); m.albedo_color = c.darkened(.5); m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = .1; g.commit(n, m, "Led").position = p; return m

func _hot(id: String, n: Node3D, b: AABB, label: String) -> void: _phys.append({"id": id, "node": n, "box": b, "label": label})

func _key(g: NxGeo, p: Vector3, w := .26, d := .15, c := Color("2b3135")) -> void: shell(g, w, d, .045, 0.0, .06, .02, c, p)

# --- analizador ----------------------------------------------------------------------------
func _make_analizador() -> void:
	var n := _node(Vector3(-.35, .12, .12), .16); var g := NxGeo.new(); var k := NxGeo.new(); shell(g, 4.1, 2.75, .34, 0, .42, .09, Color("d08a1e")); shell(g, 3.86, 2.51, .26, .40, .47, .03, Color("24292d")) # funda de goma y tapa
	for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: shell(g, .62, .62, .22, -.03, .50, .1, Color("1b1f22"), Vector3(q[0] * 1.83, 0, q[1] * 1.15))
	shell(k, 2.86, 1.86, .06, .465, .485, .008, Color("0b0d0f"), Vector3(-.36, 0, -.14)); _screen(n, Vector3(-.36, .49, -.14), Vector2(2.72, 1.70), Rect2(0, 0, 1280, 800))
	for i in 4: _key(k, Vector3(-1.38 + i * .68, .47, 1.0), .5, .17)
	for i in 3: for j in 3: _key(k, Vector3(1.24 + i * .23, .47, .22 + j * .2), .18, .14, Color("394247"))
	NxStreet._lathe(k, Vector3(1.47, .47, -.42), [Vector2(.0, 0), Vector2(.34, 0), Vector2(.34, .04), Vector2(.31, .06), Vector2(.14, .06), Vector2(.13, .045), Vector2(.0, .045)], Color("394247"), 32); NxStreet._lathe(k, Vector3(1.47, .47, -.42), [Vector2(.12, .04), Vector2(.12, .085), Vector2(.1, .1), Vector2(.0, .1)], Color("d08a1e"), 24)
	g.commit(n, pl(Color.WHITE, .62), "Funda"); k.commit(n, pl(Color.WHITE, .42), "Teclas"); _label(n, "ANALIZADOR", Vector3(1.22, .474, -.86), .00095, Color("d5dcde")); for i in 3: _lamp.append(_led(n, Vector3(1.26 + i * .21, .475, -1.06), [Color("5cff8a"), Color("ffb84d"), Color("5cc8ff")][i]))
	# caja del termo del camión y cable de red
	var m := _node(Vector3(2.75, 0, -1.35), 0, -.18); var b := NxGeo.new(); shell(b, 1.25, .95, .1, 0, .42, .04, Color("cfd4d3")); shell(b, .42, .3, .03, .41, .46, .015, Color("20262a"), Vector3(-.3, 0, .2)); b.commit(m, pl(Color.WHITE, .45), "Termo"); var a := NxGeo.new(); NxStreet._lathe(a, Vector3(.45, .4, -.3), [Vector2(.07, 0), Vector2(.07, .1), Vector2(.035, .16), Vector2(.03, 1.1), Vector2(.0, 1.12)], Color("16191b"), 14); a.commit(m, pl(Color.WHITE, .5), "Antena"); _label(m, "TERMO %d" % (arg + 1), Vector3(-.08, .425, -.26), .0016); _lamp.append(_led(m, Vector3(.42, .42, .2), Color("ff5a4a")))
	var c := NxGeo.new(); hose(c, [Vector3(-.2, .42, -1.32), Vector3(.0, .62, -1.75), Vector3(.8, .1, -1.95), Vector3(1.5, .1, -1.7), Vector3(2.0, .34, -1.25), Vector3(2.42, .52, -1.12)], .042, Color("2b6fae")); c.commit(bench, pl(Color.WHITE, .5), "Cable")
	for q in [[Vector3(-.2, .3, -1.28), 0.0], [Vector3(2.45, .47, -1.12), 1.3]]: var h := NxGeo.new(); shell(h, .17, .3, .03, 0, .13, .02, Color(.8, .88, .92)); var hn := h.commit(bench, pl(Color(.85, .92, .96), .15), "Conector"); hn.position = q[0]; hn.rotation.y = q[1]

func _paint_analizador() -> void:
	_bg("TERMO %d   /   %d paquetes" % [arg + 1, 1840 + int(_t * 37.0)]); var net: Array = NET[arg]; _s(Vector2(40, 128), "Destino", 22, DM); _s(Vector2(430, 128), "Qué lleva", 22, DM); _s(Vector2(650, 128), "Cada", 22, DM); _s(Vector2(770, 128), "Tamaño", 22, DM)
	for i in net.size():
		var r: Array = net[i]; var q := Rect2(24, 144 + i * 74, 850, 66); var on := i in marks; var hot := _btn(q, "r%d" % i); pad.draw_rect(q, Color(AM, .22) if on else (Color(CY, .16) if hot else Color(1, 1, 1, .035)))
		if on: pad.draw_rect(Rect2(q.position, Vector2(7, q.size.y)), AM)
		_s(q.position + Vector2(22, 44), r[0], 29, AM if on else TX, _m); _s(q.position + Vector2(406, 43), r[1], 25, TX); _s(q.position + Vector2(626, 43), r[2], 25, TX); _s(q.position + Vector2(746, 43), r[3], 25, TX, null, 100)
		if fmod(_t * (1.0 + i * .37), 2.2) < .16: pad.draw_circle(q.position + Vector2(836, 33), 6, CY)
	pad.draw_rect(Rect2(898, 96, 358, 418), Color(1, 1, 1, .04)); _s(Vector2(918, 132), "Lista de la cooperativa", 23, DM); for i in 3: _s(Vector2(918, 170 + i * 34), OK_LIST[i], 24, TX, _m)
	if arg > 0: _s(Vector2(918, 306), "Fuera de lista, antes", 23, DM)
	for j in arg:
		var u: Array = NET[j].filter(func(r: Array) -> bool: return r[0] not in OK_LIST).map(func(r: Array) -> String: return r[0]); _s(Vector2(918, 344 + j * 84), "Camión %d" % (j + 1), 21, AM); for k in u.size(): _s(Vector2(1030, 344 + j * 84 + k * 32), u[k], 23, TX, _m)
	for i in 80: var v := absf(sin(i * .7 + _t * 3.0)) * (.35 + .65 * absf(sin(i * .19 - _t))); pad.draw_rect(Rect2(26 + i * 10.6, 610 - v * 60, 7, v * 60), Color(CY, .35))
	_big(Rect2(898, 540, 358, 84), "ok", "Confirmar"); _say_bar()

# --- bolsa de Faraday y extracción -----------------------------------------------------------
func _make_faraday() -> void:
	_phone = _node(Vector3(-2.05, .02, .95), 0, .06); var g := NxGeo.new(); shell(g, .98, 2.0, .16, 0, .11, .04, Color("1d2226")); shell(g, .24, .5, .1, -.01, .02, .008, Color("0c0e10"), Vector3(.28, 0, -.68)); g.commit(_phone, pl(Color.WHITE, .28), "Celular"); _screen(_phone, Vector3(0, .112, 0), Vector2(.88, 1.84), Rect2(0, 0, 383, 800)); _hot("celular", _phone, AABB(Vector3(-.5, 0, -1), Vector3(1, .2, 2)), "Celular de Wilson")
	# bolsa: tejido metálico, ventana y solapa
	_bag = _node(Vector3(-2.1, .012, -1.12), 0, -.05); var f := SurfaceTool.new(); f.begin(Mesh.PRIMITIVE_TRIANGLES); var N := 40; var M := 56; var W := 1.72; var D := 2.5; var hh := func(i: int, j: int) -> Vector3: var x := (float(i) / N - .5) * W; var z := (float(j) / M - .5) * D; var ed := minf(minf(i, N - i) / 5.0, minf(j, M - j) / 6.0); return Vector3(x, .02 + .055 * smoothstep(0, 1, ed) + .010 * sin(x * 5.0 + z * 2.1) + .006 * sin(z * 9.0 - x * 6.0) + .003 * sin(x * 21.0 + z * 13.0), z)
	for j in M + 1: for i in N + 1: f.set_smooth_group(0); f.set_uv(Vector2(i, j) * .045); f.set_color(Color("9aa1a7") if absf(float(j) / M - .06) > .035 else Color("2a2e31")); f.add_vertex(hh.call(i, j))
	for j in M: for i in N: var a0 := j * (N + 1) + i; for v in [a0, a0 + 1, a0 + N + 1, a0 + 1, a0 + N + 2, a0 + N + 1]: f.add_index(v)
	f.generate_normals(); var fm := MeshInstance3D.new(); fm.name = "Tejido"; fm.mesh = f.commit(); fm.material_override = _weave(); _bag.add_child(fm)
	var e := NxGeo.new(); hose(e, [Vector3(-W * .5, .02, -D * .5), Vector3(-W * .5, .02, D * .5)], .018, Color("2a2e31")); hose(e, [Vector3(W * .5, .02, -D * .5), Vector3(W * .5, .02, D * .5)], .018, Color("2a2e31")); e.commit(_bag, pl(Color.WHITE, .8), "Ribete"); _label(_bag, "SIN SEÑAL", Vector3(0, .11, .98), .0028, Color("1c2226")); _hot("bolsa", _bag, AABB(Vector3(-W * .5, 0, -D * .5), Vector3(W, .25, D)), "Bolsa de Faraday")
	# equipo de extracción: tableta reforzada
	var t := _node(Vector3(1.25, .1, -.1), .13); var a := NxGeo.new(); var c := NxGeo.new(); shell(a, 4.0, 2.72, .22, 0, .30, .07, Color("3a4246")); for q in [[-1, -1], [1, -1], [1, 1], [-1, 1]]: shell(a, .56, .56, .2, -.02, .36, .08, Color("14181a"), Vector3(q[0] * 1.82, 0, q[1] * 1.18))
	shell(c, 3.44, 2.2, .06, .295, .312, .006, Color("07090a")); a.commit(t, pl(Color.WHITE, .6), "Tableta"); c.commit(t, pl(Color.WHITE, .3), "Marco"); _screen(t, Vector3(0, .318, 0), Vector2(3.32, 2.08), Rect2(400, 0, 880, 552)); _lamp.append(_led(t, Vector3(1.8, .31, 0), Color("5cff8a")))
	var w := NxGeo.new(); hose(w, [Vector3(-.72, .22, .75), Vector3(-1.0, .16, 1.0), Vector3(-1.12, .05, 1.45), Vector3(-.8, .05, 1.75), Vector3(-.3, .05, 1.78)], .036, Color("15181a")); shell(w, .3, .17, .03, 0, .1, .02, Color("d9dee0"), Vector3(-.12, .0, 1.78)); _wires.append(w.commit(bench, pl(Color.WHITE, .5), "Cable")); _hot("cable", bench, AABB(Vector3(-1.2, 0, 1.4), Vector3(1.4, .25, .55)), "Cable de datos con filtro")

func _weave() -> StandardMaterial3D:
	var m := pl(Color.WHITE, .5, .35); var im := Image.create(32, 32, false, Image.FORMAT_RGB8)
	for x in 32: for y in 32: var v := .78 + .22 * (sin((x + y) * PI / 4.0) * .5 + .5) * (1.0 if (x / 4 + y / 4) % 2 == 0 else .82); im.set_pixel(x, y, Color(v, v, v))
	var tx: Texture2D; im.generate_mipmaps(); tx = ImageTexture.create_from_image(im); m.albedo_texture = tx; m.uv1_scale = Vector3(5, 5, 1); m.cull_mode = BaseMaterial3D.CULL_DISABLED; return m

const HASH := "9f 3a c1 07 5e d2 88 41"
const COPIES := ["9f 3a c1 07 5e d2 38 41", "9f 3a c1 07 5e d2 88 41", "9f 3a c7 01 5e d2 88 41"]
const EVENTS := [["22:40:18", "Llamada perdida", ""], ["02:10:00", "Copia automática de fotos", ""], ["03:11:52", "Pantalla abierta", "huella del dueño"], ["03:12:07", "Audio 0417 enviado", "grupo del pueblo"], ["07:30:44", "Audio 0417 recibido", "de una vecina"]]

func _paint_faraday() -> void:
	# celular
	pad.draw_rect(Rect2(0, 0, 383, 800), Color("0a1418")); _s(Vector2(30, 48), "03:47" if phase == 0 else "03:5%d" % mini(9, phase), 26, TX, _m); var bars := 4 if phase == 0 else 0
	for i in 4: pad.draw_rect(Rect2(268 + i * 20, 48 - 8 * (i + 1), 14, 8 * (i + 1)), Color(TX, .95) if i < bars else Color(TX, .18))
	_s(Vector2(30, 150), "Emisora", 40, TX, _b); _s(Vector2(30, 196), "41 mensajes nuevos" if phase == 0 else "Sin servicio", 25, CY if phase == 0 else AM)
	if phase == 0: for i in 4: var y := 260 + i * 104; pad.draw_rect(Rect2(24, y, 335, 88), Color(1, 1, 1, .07)); _s(Vector2(44, y + 36), ["Vecina del 4", "Tienda la 8", "Primo", "Desconocido"][i], 23, TX, _b); _s(Vector2(44, y + 68), ["¿Ese es usted?", "Se oye todo", "Jajaja, qué pena", "Bórrelo ya"][i], 22, DM)
	# tableta
	var o := Vector2(400, 0); pad.draw_rect(Rect2(o, Vector2(880, 552)), Color("0b1417")); _s(o + Vector2(28, 46), "Copia forense", 30, TX, _b); _s(o + Vector2(420, 45), ["Sin equipo conectado", "Equipo aislado", "Copiando", "Verificar huella", "Registro del sistema"][mini(phase, 4)], 24, CY if phase > 0 else DM, null, 430, HORIZONTAL_ALIGNMENT_RIGHT); pad.draw_line(o + Vector2(28, 64), o + Vector2(852, 64), Color(1, 1, 1, .14), 2)
	match phase:
		0: for i in 5: _s(o + Vector2(40, 124 + i * 52), ["1  Aislar el teléfono", "2  Conectar", "3  Copiar", "4  Verificar que la copia sea idéntica", "5  Leer el registro"][i], 28, AM if i == 0 else DM)
		1:
			if not marks.has("cable"): for i in 5: _s(o + Vector2(40, 124 + i * 52), ["1  Aislado", "2  Conectar con el cable filtrado", "3  Copiar", "4  Verificar que la copia sea idéntica", "5  Leer el registro"][i], 28, AM if i == 1 else (CY if i == 0 else DM))
			else:
				_s(o + Vector2(28, 118), "¿Qué se copia?", 26, DM); for i in 2: var q := Rect2(o + Vector2(28, 142 + i * 128), Vector2(824, 112)); var h := _btn(q, "c%d" % i); pad.draw_rect(q, Color(CY, .18) if h else Color(1, 1, 1, .05)); _s(q.position + Vector2(24, 46), ["Solo lo visible", "Todo el sistema"][i], 30, TX, _b); _s(q.position + Vector2(24, 84), ["Audios, fotos y mensajes. Cuatro minutos.", "También el registro de qué hizo el teléfono y cuándo. Cuarenta minutos."][i], 23, DM)
		2: _s(o + Vector2(28, 220), "%d %%" % int(_prog * 100), 74, TX, _m); pad.draw_rect(Rect2(o + Vector2(28, 262), Vector2(824, 16)), Color(1, 1, 1, .1)); pad.draw_rect(Rect2(o + Vector2(28, 262), Vector2(824 * _prog, 16)), CY); _s(o + Vector2(28, 330), "El original se abre solo para leer. No se escribe nada en él.", 24, DM)
		3:
			_s(o + Vector2(28, 112), "Huella del original", 23, DM); _s(o + Vector2(28, 152), HASH, 34, TX, _m); _s(o + Vector2(28, 206), "¿Cuál copia es idéntica?", 25, AM); for i in 3: var q := Rect2(o + Vector2(28, 226 + i * 92), Vector2(824, 78)); var h := _btn(q, "h%d" % i); pad.draw_rect(q, Color(CY, .18) if h else Color(1, 1, 1, .05)); _s(q.position + Vector2(22, 50), "Copia %d" % (i + 1), 25, DM); _s(q.position + Vector2(190, 51), COPIES[i], 34, TX, _m)
		4:
			_s(o + Vector2(28, 104), "¿En qué momento salió el audio?", 25, AM); for i in EVENTS.size(): var q := Rect2(o + Vector2(28, 122 + i * 82), Vector2(824, 72)); var h := _btn(q, "e%d" % i); pad.draw_rect(q, Color(AM, .25) if i in marks else (Color(CY, .18) if h else Color(1, 1, 1, .05))); _s(q.position + Vector2(20, 46), EVENTS[i][0], 27, CY, _m); _s(q.position + Vector2(200, 46), EVENTS[i][1], 27, TX); _s(q.position + Vector2(540, 46), EVENTS[i][2], 23, DM, null, 264, HORIZONTAL_ALIGNMENT_RIGHT)

# --- lector de tarjetas -----------------------------------------------------------------------
func _make_lector() -> void:
	var n := _node(Vector3(-2.6, .1, -.12), .1, .1); var g := NxGeo.new(); var k := NxGeo.new(); shell(g, 1.75, 3.5, .36, 0, .4, .1, Color("20282c")); shell(g, 1.5, 1.15, .28, .39, .45, .025, Color("2f3a3f"), Vector3(0, 0, -1.0)); g.commit(n, pl(Color.WHITE, .5), "Lector")
	for i in 4: NxStreet._lathe(k, Vector3(0, .45, -1.0), [Vector2(.12 + i * .1, 0), Vector2(.12 + i * .1, .006), Vector2(.135 + i * .1, .006), Vector2(.135 + i * .1, 0)], Color("55bdb6"), 40)
	shell(k, 1.42, 1.02, .05, .395, .412, .006, Color("0a0c0d"), Vector3(0, 0, .22)); _screen(n, Vector3(0, .418, .22), Vector2(1.34, .94), Rect2(0, 0, 560, 393)); for i in 3: _key(k, Vector3(-.46 + i * .46, .4, 1.06), .36, .2, Color("465157")); _key(k, Vector3(0, .4, 1.4), .8, .2, Color("c8781c")); k.commit(n, pl(Color.WHITE, .45), "Botones"); _lamp.append(_led(n, Vector3(.7, .41, -.36), Color("5cff8a")))
	for i in 5:
		var c := _node(Vector3(-1.22 + i * 1.08, .012, 1.3 + .06 * (i % 2)), 0, [.05, -.09, .07, -.04, .13][i]); var s := NxGeo.new(); shell(s, .98, .64, .06, 0, .022, .006, Color("f3f1ea") if i < 4 else Color("d9dcdb")); if i < 4: shell(s, .98, .15, .05, .018, .0235, .001, [Color("8c2f39"), Color("2f5d8c"), Color("3d7a4a"), Color("5b5146")][i], Vector3(0, 0, -.24))
		shell(s, .16, .04, .018, .02, .0245, .001, Color("5a6266"), Vector3(0, 0, -.27) if i == 4 else Vector3(0, 0, -.255)); s.commit(c, pl(Color.WHITE, .3), "Tarjeta"); _label(c, CARDS[i][0] if i < 4 else "sin marcar", Vector3(0, .026, .03), .00165, Color("20262a") if i < 4 else Color("6d777b"), i < 4); if i < 4: var ph := NxGeo.new(); shell(ph, .5, .07, .02, .02, .0235, .001, Color("c3c9c8"), Vector3(0, 0, .2)); ph.commit(c, pl(Color.WHITE, .4), "Linea")
		_hot("t%d" % i, c, AABB(Vector3(-.52, 0, -.36), Vector3(1.04, .1, .72)), "Tarjeta: " + (CARDS[i][0].capitalize() if i < 4 else "sin marcar, estaba detrás de la puerta")); _card.append(c)
	var p := _node(Vector3(1.05, .004, -.72), 0, -.02); var pg := NxGeo.new(); shell(pg, 4.15, 2.92, .02, 0, .008, .002, Color("f1eee4")); pg.commit(p, pl(Color.WHITE, .9), "Hoja"); _screen(p, Vector3(0, .012, 0), Vector2(4.05, 2.81), Rect2(576, 0, 704, 489), false)

func _paint_lector() -> void:
	pad.draw_rect(Rect2(0, 0, 560, 393), Color("061512")); _s(Vector2(26, 44), "Leídas %d de 5" % marks.filter(func(x: Variant) -> bool: return x is String).size(), 25, DM)
	if _last >= 0: _s(Vector2(26, 100), CARDS[_last][0] if CARDS[_last][0] != "" else "SIN MARCAR", 32, TX, _b); _s(Vector2(26, 172), "N.º " + CARDS[_last][1], 58, CY, _m)
	else: _s(Vector2(26, 130), "Acerca una tarjeta", 38, TX, _b)
	var y := 226.0
	for i in 5: if ("t%d" % i) in marks: _s(Vector2(26 + (i % 2) * 268, y + (i / 2) * 44), "%s  %s" % [CARDS[i][1], (CARDS[i][0] if CARDS[i][0] != "" else "sin marcar").to_lower()], 22, AM if CARDS[i][1] == "0147" else TX, null, 262)
	var o := Vector2(576, 0); var ink := Color("22282c"); pad.draw_rect(Rect2(o, Vector2(704, 489)), Color("f1eee4")); _s(o + Vector2(28, 44), "Registro de puertas, martes en la noche", 27, ink, _b); for i in 3: _s(o + Vector2([28, 210, 560][i], 84), ["Hora", "Puerta", "Tarjeta"][i], 21, Color("6a7478"))
	for i in LOG.size():
		var q := Rect2(o + Vector2(16, 96 + i * 62), Vector2(672, 56)); var h := phase == 1 and _btn(q, "l%d" % i); pad.draw_line(q.position + Vector2(8, 58), q.position + Vector2(664, 58), Color(ink, .25), 1.5); pad.draw_rect(q, Color(AM, .5) if i in marks else (Color("2c8f8a", .22) if h else Color(0, 0, 0, 0)))
		_s(q.position + Vector2(12, 39), LOG[i][0], 28, ink, _m); _s(q.position + Vector2(194, 39), LOG[i][1], 28, ink); _s(q.position + Vector2(544, 39), LOG[i][2], 28, ink, _m)

# --- consola ------------------------------------------------------------------------------------
func _make_consola() -> void:
	# portátil reforzado
	var n := _node(Vector3(.35, 0, -.55)); var g := NxGeo.new(); var k := NxGeo.new(); shell(g, 4.3, 1.7, .14, 0, .2, .05, Color("4a5357"), Vector3(0, 0, .55)); g.commit(n, pl(Color.WHITE, .5), "Base"); for r in 4: for i in 13 - (r % 2): _key(k, Vector3(-1.72 + i * .287 + (r % 2) * .14, .19, .0 + r * .26), .24, .21, Color("1b1f22"))
	_key(k, Vector3(0, .19, 1.06), 1.6, .2, Color("1b1f22")); k.commit(n, pl(Color.WHITE, .6), "Teclado"); var lid := Node3D.new(); lid.position = Vector3(0, .2, -.3); lid.rotation.x = .62; n.add_child(lid); var l := NxGeo.new(); shell(l, 4.3, 2.72, .14, -.1, 0, .04, Color("4a5357"), Vector3(0, 0, -1.36)); shell(l, 4.02, 2.5, .06, -.01, .012, .004, Color("08090a"), Vector3(0, 0, -1.36)); l.commit(lid, pl(Color.WHITE, .5), "Tapa"); _screen(lid, Vector3(0, .016, -1.36), Vector2(3.86, 2.41), Rect2(0, 0, 1280, 800))
	# tarjeta de la impresora con cuatro pines y adaptador
	var c := _node(Vector3(1.55, 0, 1.42), 0, -.06); var b := NxGeo.new(); shell(b, 2.6, 1.05, .05, .04, .085, .01, Color("1f5a3a")); var ch := NxGeo.new()
	for q in [[-.75, .05, .5, .5], [-.1, .2, .28, .34], [.42, .34, .34, .2], [.95, .18, .3, .44]]: shell(ch, q[2], q[3], .02, .085, .15, .012, Color("15181a"), Vector3(q[0], 0, q[1]))
	for i in 12: shell(ch, .07, .035, .008, .085, .11, .006, Color("b9a27a"), Vector3(-1.1 + i * .19, 0, .42))
	b.commit(c, pl(Color.WHITE, .35), "Placa"); ch.commit(c, pl(Color.WHITE, .5), "Chips"); _label(c, "IMPRESORA", Vector3(-.75, .152, .05), .0011, Color("9aa4a6"))
	var pn := NxGeo.new(); for i in 4: var x := -.18 + i * .36; shell(pn, .2, .2, .02, .08, .15, .012, Color("16191b"), Vector3(x, 0, -.38)); NxStreet._lathe(pn, Vector3(x, .14, -.38), [Vector2(.022, 0), Vector2(.022, .2), Vector2(.012, .23), Vector2(0, .235)], Color("d8b458"), 10); _hot("p%d" % i, c, AABB(Vector3(x - .17, 0, -.56), Vector3(.34, .5, .36)), "Pin %s" % PINS[i][0]); _label(c, PINS[i][0], Vector3(x, .09, -.17), .0016, Color("e6efe9"))
	pn.commit(c, pl(Color.WHITE, .4, .1), "Pines"); var ad := NxGeo.new(); shell(ad, .95, .42, .07, 0, .2, .04, Color("1d63a0"), Vector3(-1.75, 0, 1.5)); shell(ad, .24, .22, .02, .03, .15, .01, Color("c9ced0"), Vector3(-2.32, 0, 1.5)); hose(ad, [Vector3(-2.42, .09, 1.5), Vector3(-2.8, .05, 1.35), Vector3(-2.65, .05, .75), Vector3(-1.83, .1, .45)], .035, Color("15181a")); ad.commit(bench, pl(Color.WHITE, .4), "Adaptador"); var ld := _node(Vector3(-1.95, .19, 1.42)); _lamp.append(_led(ld, Vector3.ZERO, Color("5cff8a")))

const WIRE := [["Negro, tierra", Color("23272a"), 1], ["Amarillo, escucha", Color("e0b21c"), 3], ["Verde, habla", Color("2f9e55"), 2]]

func _wire(i: int, pin: int) -> void: var g := NxGeo.new(); var c := bench.to_local((_phys[pin].node as Node3D).to_global(Vector3(-.18 + pin * .36, .36, -.38))); hose(g, [Vector3(-1.28, .1, 1.4 + i * .1), Vector3(-.7, .05, 1.45 + i * .12), Vector3(.2, .3 + .06 * i, 1.0 + i * .08), c + Vector3(-.12, .24, .02), c], .026, WIRE[i][1]); shell(g, .1, .1, .02, 0, .2, .012, WIRE[i][1], c - Vector3(0, .16, 0)); g.commit(bench, pl(Color.WHITE, .5), "Hilo%d" % i)

func _paint_consola() -> void:
	_bg("Consola de la impresora")
	if phase < 3:
		_s(Vector2(40, 146), "Conecta: " + WIRE[phase][0], 38, TX, _b); _s(Vector2(40, 192), ["La tierra es el pin que no tiene tensión.", "Escucha en el pin que cambia: por ahí habla la impresora.", "Habla por el pin que queda quieto y casi en cero."][phase], 27, DM)
		for i in 4: var x := 40 + i * 304; var used := marks.has(i); pad.draw_rect(Rect2(x, 230, 288, 230), Color(1, 1, 1, .05)); _s(Vector2(x + 22, 282), PINS[i][0], 32, AM, _m); var v: String = PINS[i][1] if i != 3 else "%s V" % ("%.2f" % (1.65 + 1.65 * signf(sin(_t * 9.0) + sin(_t * 23.0)))).replace(".", ","); _s(Vector2(x + 22, 356), v, 46, TX, _m); _s(Vector2(x + 22, 406), "conectado" if used else PINS[i][2], 25, CY if used else DM)
		_s(Vector2(40, 520), "Lectura del multímetro en cada pin de la placa.", 24, DM)
	elif phase == 3:
		_s(Vector2(40, 140), "¿A qué velocidad habla?", 32, TX, _b); for i in 3: _big(Rect2(40 + i * 250, 168, 230, 84), "v%d" % i, ["9600", "57600", "115200"][i], _speed == i)
		pad.draw_rect(Rect2(40, 280, 1200, 330), Color("03080a")); var seedy := "▒¿#%&/·×÷§¬|¦"
		for r in 6:
			var t := ""
			for c in 44: t += seedy[(r * 7 + c * 5 + int(_t * 6.0) + maxi(_speed, 0) * 3) % seedy.length()]
			_s(Vector2(62, 330 + r * 48), t if _speed >= 0 else ("sin lectura" if r == 0 else ""), 27, Color("7fd6a8"), _m)
	else:
		for j in 2: _s(Vector2(350 + j * 450, 134), ["Trabajo 0091", "Trabajo 0092"][j], 27, AM, _m)
		_s(Vector2(40, 134), "Cola guardada", 25, DM)
		for i in DEED.size(): var q := Rect2(24, 152 + i * 74, 1232, 66); var h := _btn(q, "d%d" % i); pad.draw_rect(q, Color(AM, .24) if i in marks else (Color(CY, .16) if h else Color(1, 1, 1, .035))); _s(q.position + Vector2(18, 43), DEED[i][0], 25, DM, null, 300); for j in 2: _s(q.position + Vector2(326 + j * 450, 44), DEED[i][1 + j], 29, TX, null, 430)
	_say_bar()

# --- dibujo común ---------------------------------------------------------------------------------
func _s(p: Vector2, t: String, z: int, c: Color, fn: Font = null, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void: pad.draw_string(fn if fn else _f, p, t, al, w, z, c)

func _bg(t: String) -> void: pad.draw_rect(Rect2(Vector2.ZERO, PX), Color("08181d")); pad.draw_rect(Rect2(0, 0, 1280, 76), Color("0d2a31")); _s(Vector2(32, 50), t, 30, TX, _b); _s(Vector2(980, 49), Time.get_time_string_from_system(), 26, DM, _m, 268, HORIZONTAL_ALIGNMENT_RIGHT)

func _say_bar() -> void: pad.draw_rect(Rect2(0, 640, 1280, 160), Color("0d2a31")); pad.draw_multiline_string(_f, Vector2(32, 690), _msg if _msg_t > 0.0 else goal_text(), HORIZONTAL_ALIGNMENT_LEFT, 1216, 31, 3, AM if _msg_t > 0.0 else TX)

func _btn(r: Rect2, id: String) -> bool: _new.append([r, id]); return _cur() == id

func _big(r: Rect2, id: String, t: String, on := false) -> void: var h := _btn(r, id); pad.draw_rect(r, Color(CY, .32 if h or on else .14)); pad.draw_rect(r, Color(CY, .9 if h else .4), false, 2.0); _s(r.position + Vector2(0, r.size.y * .5 + 11), t, 30, TX, _b, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)

func _paint() -> void: _new = []; call("_paint_" + kind); _hits = _new

func goal_text() -> String:
	match kind:
		"analizador":
			if phase == 1: return "Una de esas direcciones salió en los tres camiones. Señálala."
			return "El aparato escucha con quién habla el termo. Marca los destinos que no estén en la lista de la cooperativa y confirma."
		"faraday": return ["Primero, aísla el teléfono: mételo en la bolsa.", "Ahora conéctalo con el cable." if not marks.has("cable") else "Escoge qué copiar.", "Copiando. El original no se toca.", "Una copia sirve si su huella es idéntica a la del original.", "Busca el momento en que el audio salió del teléfono."][mini(phase, 4)]
		"lector": return "Acerca las cinco tarjetas al lector, una por una." if phase == 0 else "Una misma tarjeta no puede abrir dos puertas en doce segundos. Marca esos dos registros."
	return "Toca el pin que corresponde a cada hilo." if phase < 3 else ("Prueba velocidades hasta que el texto se pueda leer." if phase == 3 else ("Dos escrituras. ¿Qué dato prueba que es la misma casa?" if marks.is_empty() else "¿Y qué dato dice quién las imprimió?"))

func _tip(c: Control, W: float, H: float) -> void:
	var t := _msg if _msg_t > 0.0 else goal_text(); var tw := minf(900.0, _f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x + 48); var r := Rect2(W * .5 - tw * .5, H - 104, tw, 50); c.draw_rect(r, Color(.01, .03, .04, .86)); c.draw_string(_f, r.position + Vector2(0, 32), t, HORIZONTAL_ALIGNMENT_CENTER, tw, 21, AM if _msg_t > 0.0 else Color("f3f7f7"))

func _hud(c: Control) -> void:
	var W := c.size.x; var H := c.size.y; var tw := 300.0 if kind == "consola" else W * .6
	c.draw_multiline_string_outline(_b, Vector2(44, 62), title, HORIZONTAL_ALIGNMENT_LEFT, tw, 26, 3, 6, Color(0, 0, 0, .8)); c.draw_multiline_string(_b, Vector2(44, 62), title, HORIZONTAL_ALIGNMENT_LEFT, tw, 26, 3, Color("f3f7f7"))
	if title != HEAD[kind]: var y := 58.0 + _b.get_multiline_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, tw, 26, 3).y; c.draw_multiline_string_outline(_f, Vector2(44, y), HEAD[kind], HORIZONTAL_ALIGNMENT_LEFT, tw, 17, 3, 5, Color(0, 0, 0, .8)); c.draw_multiline_string(_f, Vector2(44, y), HEAD[kind], HORIZONTAL_ALIGNMENT_LEFT, tw, 17, 3, Color("c3d1d4"))
	if kind in ["faraday", "lector"]: _tip(c, W, H) # los otros dos lo dicen en su propia pantalla
	var t0 := "Clic o flechas y E: usar    Esc: dejarlo para después"
	c.draw_string_outline(_f, Vector2(0, H - 24), t0, HORIZONTAL_ALIGNMENT_CENTER, W, 16, 5, Color(0, 0, 0, .8)); c.draw_string(_f, Vector2(0, H - 24), t0, HORIZONTAL_ALIGNMENT_CENTER, W, 16, Color("c3d1d4"))
	for h in _phys:
		if h.id != _cur(): continue
		var n: Node3D = h.node; var b: AABB = h.box; var mn := Vector2.INF; var mx := -Vector2.INF
		for i in 8: var p := cam.unproject_position(n.to_global(b.get_endpoint(i))) * (c.size / Vector2(vp.size)); mn = mn.min(p); mx = mx.max(p)
		var k := 16.0; for q in [[mn, 1, 1], [Vector2(mx.x, mn.y), -1, 1], [mx, -1, -1], [Vector2(mn.x, mx.y), 1, -1]]: c.draw_polyline(PackedVector2Array([q[0] + Vector2(q[1] * k, 0), q[0], q[0] + Vector2(0, q[2] * k)]), CY, 2.5, true)
		var ps := Vector2(mn.x, maxf(118.0, mn.y - 10)); c.draw_string_outline(_f, ps, h.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 6, Color(0, 0, 0, .85)); c.draw_string(_f, ps, h.label, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

# --- interacción -------------------------------------------------------------------------------------
## Todo lo que se puede tocar ahora: piezas físicas útiles y botones de pantalla.
func _ids() -> Array:
	var a: Array = []
	for h in _phys: if _useful(h.id): a.append(h.id)
	for h in _hits: a.append(h[1])
	return a

func _useful(id: String) -> bool:
	match kind:
		"faraday": return (phase == 0 and id in ["bolsa", "cable"]) or (phase == 1 and id == "cable" and not marks.has("cable"))
		"lector": return phase == 0
		"consola": return phase < 3
	return false

func _cur() -> String: var a := _ids(); return "" if a.is_empty() else str(a[posmod(_sel, a.size())])

func _pick(m: Vector2) -> String:
	if size.x < 2: return ""
	var p := m * Vector2(vp.size) / size; var o := cam.project_ray_origin(p); var d := cam.project_ray_normal(p)
	for s in _scr:
		var n: Node3D = s[0]; var iv := n.global_transform.affine_inverse(); var lo := iv * o; var ld := iv.basis * d
		if absf(ld.y) < .0001: continue
		var t := -lo.y / ld.y; var h := lo + ld * t; var uv := Vector2(h.x, h.z) / (s[1] as Vector2) + Vector2(.5, .5)
		if t < 0.0 or uv.x < 0 or uv.y < 0 or uv.x > 1 or uv.y > 1: continue
		var px: Vector2 = (s[2] as Rect2).position + uv * (s[2] as Rect2).size
		for q in _hits: if (q[0] as Rect2).has_point(px): return q[1]
	for h in _phys:
		if not _useful(h.id): continue
		var iv: Transform3D = (h.node as Node3D).global_transform.affine_inverse(); if (h.box as AABB).intersects_ray(iv * o, iv.basis * d): return h.id
	return ""

func _input(e: InputEvent) -> void:
	if _end >= 0.0: return
	if e.is_action_pressed("ui_cancel"): get_viewport().set_input_as_handled(); closed.emit(false); return
	if e is InputEventMouseMotion: var id := _pick(e.position); if id != "": _sel = maxi(0, _ids().find(id))
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: var hit := _pick(e.position); if hit != "": _sel = maxi(0, _ids().find(hit)); act(hit)
	elif e.is_action_pressed("nx_use") or e.is_action_pressed("ui_accept"): act(_cur())
	else:
		for q in [["nx_right", 1], ["nx_back", 1], ["ui_right", 1], ["ui_down", 1], ["nx_left", -1], ["nx_fwd", -1], ["ui_left", -1], ["ui_up", -1]]: if e.is_action_pressed(q[0]): _sel = posmod(_sel + int(q[1]), maxi(1, _ids().size())); _beep.pitch_scale = 1.5; _beep.play(); return

func _say(t: String, secs := 4.0) -> void: _msg = t; _msg_t = secs

func _no(t: String) -> void: _say(t, 5.0); _shake = .25

func _next(t := "") -> void: phase += 1; _sel = 0; if t != "": _say(t, 3.0)

## Única puerta de entrada: ratón, teclado y prueba automática pasan por aquí.
func act(id: String) -> void:
	if id == "" or _end >= 0.0: return
	_beep.pitch_scale = 1.0; _beep.play(); var i := int(id.substr(1)) if id.length() == 2 else -1
	match kind:
		"analizador":
			var net: Array = NET[arg]
			if id.begins_with("r"):
				if phase == 1:
					if net[i][0] == "203.0.113.47": _win("203.0.113.47. Los tres termos le cuentan todo.")
					else: _no("Esa solo salió en este camión.")
				elif i in marks: marks.erase(i)
				else: marks.append(i)
			elif id == "ok" and phase == 0:
				var bad: Array = range(net.size()).filter(func(k: int) -> bool: return net[k][0] not in OK_LIST); var a := marks.duplicate(); a.sort()
				if a == bad: if arg == 2: _next() 
				if a == bad and arg < 2: _win("Dos direcciones fuera de lista. Quedan anotadas.")
				elif a != bad: _no("Marcaste una que sí está en la lista." if a.any(func(k: int) -> bool: return k not in bad) else "Falta marcar al menos una que no está en la lista.")
			elif id == "ok": _no("Señala la dirección en la tabla.")
		"faraday":
			if id == "cable" and phase == 0: _no("Todavía tiene señal: podrían borrarlo desde afuera. Primero la bolsa.")
			elif id == "bolsa" and phase == 0: _next("Sin señal. Nadie lo toca desde afuera."); _into_bag()
			elif id == "cable" and phase == 1: marks.append("cable"); _sel = 0; _plug()
			elif id == "c0": _no("Trae los audios, pero no dice quién los mandó. Falta el registro.")
			elif id == "c1": _prog = 0.0; _next()
			elif id.begins_with("h"):
				if COPIES[i] == HASH: marks = []; _next("Idéntica. Esta copia vale.")
				else: _no("No es idéntica: cambia un par. Esa copia no sirve como prueba.")
			elif id.begins_with("e"):
				if i == 3: marks = [2, 3]; _win("03:12. Salió de este teléfono, abierto con la huella del dueño.")
				else: _no(["Una llamada perdida no manda audios.", "Copió fotos, no audios.", "Ahí lo abrieron. ¿Y qué hicieron después?", "", "A esa hora ya andaba rodando: aquí llegó de vuelta."][i])
		"lector":
			if id.begins_with("t"): _read_card(i)
			elif id.begins_with("l") and phase == 1:
				if i in marks: marks.erase(i); return
				marks.append(i); var a := marks.filter(func(x: Variant) -> bool: return x is int); a.sort()
				if a == [3, 4]: _win("La 0147 salió por el patio y abrió la secretaría doce segundos después. Hay dos.")
				elif a.size() == 2: marks = marks.filter(func(x: Variant) -> bool: return x is String); _no("Esos dos pueden ser la misma persona caminando. Busca un tiempo imposible.")
		"consola":
			if phase < 3 and id.begins_with("p"):
				if i in marks: _no("Ese pin ya está conectado.")
				elif i == 0: _no("Ese pin alimenta la placa. No se toca.")
				elif i != int(WIRE[phase][2]): _no(["Ahí hay movimiento. La tierra marca cero, siempre." if i == 3 else "Está cerca de cero, pero no es cero.", "Ese pin está callado. La impresora habla por el que cambia.", ""][phase])
				else: marks.append(i); _wire(phase, i); if phase == 2: marks = []
				if phase < 3 and (marks.has(i) or marks.is_empty()) and i == int(WIRE[phase][2]): _next()
			elif id.begins_with("v") and phase == 3:
				_speed = i
				if i == 2: _next("Se lee. La impresora guardó los dos últimos trabajos.")
			elif id.begins_with("d") and phase == 4:
				if marks.is_empty():
					if i == 0: marks = [0]; _say("La misma matrícula. Es la misma casa, con dos compradores.")
					else: _no(["", "La dirección está escrita distinto. Hace falta un dato que no cambie.", "El nombre se puede abreviar. Hace falta un dato único.", "Los compradores son distintos. Ese es el problema, no la prueba.", "Siete minutos de diferencia. Todavía no prueba que sea la misma casa.", "Eso dice quién imprimió, no qué casa es."][i])
				elif i == 5: marks = [0, 5]; _win("SEC-01, las dos veces. La clave de la secretaria.")
				else: _no("Busca quién las mandó a imprimir.")

func _win(t: String) -> void: _say(t, 9.0); _end = 2.4

## Secuencia correcta, paso a paso, para la prueba automática.
func solve() -> void:
	if _end >= 0.0: return
	match kind:
		"analizador":
			if phase == 1: act("r%d" % range(5).filter(func(k: int) -> bool: return NET[arg][k][0] == "203.0.113.47")[0])
			else: marks = range(5).filter(func(k: int) -> bool: return NET[arg][k][0] not in OK_LIST); act("ok")
		"faraday": act(["bolsa", "cable" if not marks.has("cable") else "c1", "", "h1", "e3"][mini(phase, 4)])
		"lector":
			if phase == 1: act("l3"); act("l4"); return
			for i in 5:
				if ("t%d" % i) not in marks: act("t%d" % i); break
		"consola": act(["p1", "p3", "p2", "v2", "d0" if marks.is_empty() else "d5"][phase])

# --- movimiento de las piezas ---------------------------------------------------------------------------
func _into_bag() -> void: var t := _phone.create_tween(); t.tween_property(_phone, "position", Vector3(-2.1, .5, .3), .4).set_trans(Tween.TRANS_SINE); t.tween_property(_phone, "position", Vector3(-2.1, .045, -1.05), .6).set_trans(Tween.TRANS_SINE); t.parallel().tween_property(_phone, "rotation", Vector3(0, -.05, 0), .6); t.tween_callback(func() -> void: _phone.visible = false; _bag.scale.y = 1.9)

func _plug() -> void:
	(_wires[0] as Node3D).queue_free(); var g := NxGeo.new(); hose(g, [Vector3(-.72, .22, .75), Vector3(-1.0, .16, .85), Vector3(-1.4, .06, .75), Vector3(-1.9, .06, .55), Vector3(-2.08, .1, .22), Vector3(-2.1, .1, .02)], .036, Color("15181a")); shell(g, .26, .34, .04, .04, .2, .03, Color("d9dee0"), Vector3(-2.1, 0, .12)); _wires = [g.commit(bench, pl(Color.WHITE, .5), "Cable")]

func _read_card(i: int) -> void:
	_last = i; if ("t%d" % i) not in marks: marks.append("t%d" % i)
	var c: Node3D = _card[i]; if not c.has_meta("home"): c.set_meta("home", c.position)
	var h: Vector3 = c.get_meta("home"); var t := c.create_tween(); t.tween_property(c, "position", Vector3(-2.65, .75, -1.25), .28).set_trans(Tween.TRANS_SINE); t.tween_interval(.35); t.tween_property(c, "position", h, .32).set_trans(Tween.TRANS_SINE); _beep.pitch_scale = 2.2; _beep.play()
	if marks.size() == 5: _next("Leídas. Dos tarjetas distintas dan el mismo número: 0147.")

func _process(d: float) -> void:
	_t += d; _msg_t -= d; _shake = maxf(0.0, _shake - d); pad.queue_redraw(); (get_node("Hud") as Control).queue_redraw(); var m := (get_local_mouse_position() / size.max(Vector2.ONE) - Vector2(.5, .5)).clamp(Vector2(-.5, -.5), Vector2(.5, .5)); if DisplayServer.get_name() == "headless" or not get_window().has_focus(): m = Vector2.ZERO
	cam.position = cam.position.lerp((CAM[kind][0] as Vector3) + Vector3(m.x * .35 + sin(_shake * 60.0) * _shake * .12, 0, m.y * .2), minf(1.0, d * 6.0)); cam.look_at(CAM[kind][1])
	for i in _lamp.size(): (_lamp[i] as StandardMaterial3D).emission_energy_multiplier = 3.2 if (fmod(_t * (1.3 + i * .7), 1.0) < .45 or _end >= 0.0) and not (kind == "consola" and phase < 3) else .15
	if kind == "faraday" and phase == 2: _prog += d / 3.0; if _prog >= 1.0: _next("Copia terminada. Falta comprobarla.")
	if _end >= 0.0:
		_end -= d
		if _end < 0.0: set_process(false); closed.emit(true)
