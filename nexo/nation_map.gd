class_name NxNation
extends Control
## Mapa nacional: departamentos reales (Natural Earth), seis ciudades, velo sobre lo bloqueado, candados y viaje rápido a lo liberado.

signal travel(id: String)
static var _geo: Dictionary = {}
static var _pts: Dictionary = {} ## clave de rectángulo -> polígonos proyectados
var sel := ""
var here := ""
var _t := 0.0

static func geo_data() -> Dictionary:
	if _geo.is_empty(): _geo = JSON.parse_string(FileAccess.get_file_as_string("res://data/colombia.json"))
	return _geo

const LON := [-79.6, -66.6]
const LAT := [-4.5, 12.9]

static func proj(r: Rect2, lon: float, lat: float) -> Vector2:
	var k := minf(r.size.x / (LON[1] - LON[0]), r.size.y / (LAT[1] - LAT[0])); var c := r.get_center(); return c + Vector2(lon - (LON[0] + LON[1]) * .5, (LAT[0] + LAT[1]) * .5 - lat) * k

static func focus(r: Rect2) -> Rect2: # encuadre sobre el corredor de la campaña (norte y occidente)
	return Rect2(r.position + Vector2(r.size.x * .02, r.size.y * -.02), r.size * 1.0)

static func shapes(r: Rect2) -> Dictionary:
	var key := str(r)
	if _pts.has(key): return _pts[key]
	var d := geo_data(); var a: Array = []; var b: Array = []
	_pts[key] = {"dep": a, "nei": b}
	for q in d.departments:
		for ring in q.rings:
			var p := PackedVector2Array()
			for v in ring: p.append(proj(r, v[0], v[1]))
			a.append([p, q.name])
	for q in d.neighbors:
		for ring in q.rings:
			var p := PackedVector2Array()
			for v in ring: p.append(proj(r, v[0], v[1]))
			b.append(p)
	return _pts[key]

static func at(r: Rect2, id: String) -> Vector2: var l: Array = Campaign.region(id).lonlat; return proj(r, l[0], l[1]) + ({"facatativa": Vector2(-11, -3), "bogota": Vector2(13, 3)}.get(id, Vector2.ZERO) as Vector2) * r.size.y / 600.0

static func paint(ci: CanvasItem, r: Rect2, t: float, sel_id: String, here_id: String, f: Font, fb: Font, k := 1.0) -> void:
	var cy := Color("55e9df"); var am := Color("f2b76b"); var sh := shapes(r); ci.draw_rect(r, Color("07131a"))
	for p in sh.nei: ci.draw_polyline(p + PackedVector2Array([p[0]]), Color(.25, .36, .4, .35), 1.0)
	for q in sh.dep:
		var tri := Geometry2D.triangulate_polygon(q[0])
		if tri.size() > 0: ci.draw_colored_polygon(q[0], Color("0f2630"))
		ci.draw_polyline(q[0] + PackedVector2Array([q[0][0]]), Color(.33, .5, .54, .55), 1.0, true)
	var ord := Campaign.order(); var prev := Vector2.INF
	for i in ord.size():
		var p := at(r, ord[i]); var op := Campaign.unlocked(ord[i])
		if prev != Vector2.INF:
			var n := int(prev.distance_to(p) / (7.0 * k)) + 1
			for u in n: if u % 2 == 0: ci.draw_line(prev.lerp(p, float(u) / n), prev.lerp(p, minf(1.0, float(u + 1) / n)), Color(cy, .9) if op else Color(.45, .55, .58, .4), 2.0 * k)
			if op and Campaign.liberated(ord[i - 1]): var m := fmod(t * .25 + i * .2, 1.0); ci.draw_circle(prev.lerp(p, m), 2.6 * k, Color.WHITE)
		prev = p
	for id in ord: # velo sobre lo bloqueado
		if Campaign.unlocked(id): continue
		var p := at(r, id)
		for q in 7: ci.draw_circle(p, (62.0 - q * 6.5) * k, Color(.015, .04, .055, .17))
	for i in ord.size():
		var id: String = ord[i]; var p := at(r, id); var op := Campaign.unlocked(id); var lib := Campaign.liberated(id); var rg := Campaign.region(id); var act := id == Campaign.city() and not Campaign.finished()
		if act: ci.draw_arc(p, (13.0 + 3.0 * sin(t * 3.0)) * k, 0, TAU, 28, am, 2.0 * k, true)
		if op: ci.draw_circle(p, 7.5 * k, Color("04090c")); ci.draw_circle(p, 5.5 * k, cy if lib else am)
		else: # candado
			ci.draw_arc(p + Vector2(0, -3.5) * k, 4.2 * k, PI, TAU, 12, Color("93a5aa"), 2.0 * k, true); ci.draw_rect(Rect2(p + Vector2(-6, -3) * k, Vector2(12, 9.5) * k), Color("93a5aa"))
		if id == sel_id: ci.draw_arc(p, 18.0 * k, 0, TAU, 32, Color.WHITE, 1.5 * k, true)
		if id == here_id: ci.draw_colored_polygon(PackedVector2Array([p + Vector2(0, -12) * k, p + Vector2(-6, -23) * k, p + Vector2(6, -23) * k]), Color.WHITE)
		var left: bool = id in ["facatativa", "medellin", "cali", "cartagena"]; var nm: String = rg.name; var fs := int(17 * k); var w := fb.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x; ci.draw_string(fb, p + Vector2(-w - 16 * k if left else 16 * k, 6 * k), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("f1f6f5") if op else Color("7c9096"))

func _ready() -> void: mouse_filter = Control.MOUSE_FILTER_STOP; sel = Campaign.city()

func _process(d: float) -> void:
	if is_visible_in_tree(): _t += d; queue_redraw()

func area() -> Rect2: return Rect2(Vector2(0, 0), Vector2(size.x * .60, size.y))

func _draw() -> void:
	var f: Font = load("res://fonts/Figtree.woff2"); var fb: Font = load("res://fonts/Sora.woff2"); paint(self, area(), _t, sel, here, f, fb, 1.0)
	if sel == "": return
	var rg := Campaign.region(sel); var x := size.x * .60 + 34.0; var w := size.x * .40 - 60.0; var op := Campaign.unlocked(sel); var lib := Campaign.liberated(sel); var y := 46.0; var tx := Color("e8efee"); var dm := Color("9fb2b7")
	draw_rect(Rect2(size.x * .60, 0, size.x * .40, size.y), Color("0a1a21")); draw_string(fb, Vector2(x, y), rg.name, HORIZONTAL_ALIGNMENT_LEFT, w, 30, tx); y += 28; draw_string(f, Vector2(x, y), "%s, %s" % [rg.act, "liberada" if lib else ("en curso" if op else "bloqueada")], HORIZONTAL_ALIGNMENT_LEFT, w, 17, Color("55e9df") if lib else (Color("f2b76b") if op else dm)); y += 34
	draw_multiline_string(f, Vector2(x, y), rg.place, HORIZONTAL_ALIGNMENT_LEFT, w, 17, 3, dm); y += 66
	if not op: draw_multiline_string(f, Vector2(x, y), Campaign.requirement(sel), HORIZONTAL_ALIGNMENT_LEFT, w, 19, 3, Color("f2b76b")); return
	for m in rg.missions:
		var dn := Campaign.mission_done(m.id); var cur: bool = not Campaign.finished() and Campaign.mission().id == m.id; draw_circle(Vector2(x + 6, y - 6), 5, Color("55e9df") if dn else (Color("f2b76b") if cur else Color("33484f"))); draw_string(f, Vector2(x + 22, y), m.name, HORIZONTAL_ALIGNMENT_LEFT, w - 22, 19, tx if dn or cur else dm); y += 25
		if dn: draw_multiline_string(f, Vector2(x + 22, y - 3), m.evidence.title, HORIZONTAL_ALIGNMENT_LEFT, w - 22, 15, 2, dm); y += 24
		elif cur: draw_multiline_string(f, Vector2(x + 22, y - 3), Campaign.objective().text, HORIZONTAL_ALIGNMENT_LEFT, w - 22, 15, 2, Color("f2b76b")); y += 40
	if sel != here: var b := btn(); draw_rect(b, Color("134a4c")); draw_string(fb, Vector2(b.position.x, b.position.y + 29), "Viajar", HORIZONTAL_ALIGNMENT_CENTER, b.size.x, 18, Color.WHITE)
	else: draw_string(f, Vector2(x, size.y - 40), "Estás aquí", HORIZONTAL_ALIGNMENT_LEFT, w, 17, dm)

func btn() -> Rect2: return Rect2(size.x * .60 + 34.0, size.y - 74.0, 190, 44)

func _gui_input(e: InputEvent) -> void:
	if not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	if btn().has_point(e.position) and sel != here and Campaign.unlocked(sel): travel.emit(sel); return
	for id in Campaign.order(): if at(area(), id).distance_to(e.position) < 24.0: sel = id
