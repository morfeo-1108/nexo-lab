class_name NxMapUI
extends Control
## Mapa de la ciudad. mini = radar del HUD; completo = desplazable con ratón, zoom y punto de ruta con clic.

var drive := false ## ruta por calzada y en sentido
var mini := true
var cid := "bogota"
var plan: Array = []
var who: Callable ## -> [Vector3, yaw]
var marks: Array = [] ## [Vector3, texto, color]
var way := Vector3.INF
var zoom := 1.9
var center := Vector2.ZERO
var _drag := false
var _f: Font
var route_to := Vector3.INF ## destino de la ruta GPS
var guards: Callable

func _ready() -> void: _f = load("res://fonts/Figtree.woff2"); clip_contents = true; if plan.is_empty() and cid != "hq": plan = NxCity.plan(cid)

func _process(_d: float) -> void: if is_visible_in_tree(): queue_redraw()

func _to(p: Vector2, rot: float) -> Vector2: return size * .5 + ((p - center) * zoom).rotated(rot)

func _draw() -> void:
	var w: Array = who.call(); var pos := Vector2(w[0].x, w[0].z); var rot := 0.0
	if mini: center = pos; rot = w[1]
	draw_rect(Rect2(Vector2.ZERO, size), Color(.02, .05, .065, .82)); var rd := Color(.16, .22, .25, .9); var hw: float = NxCity.CITIES[cid].hw
	if cid == "facatativa": _town(rot)
	else: draw_colored_polygon(PackedVector2Array([_to(Vector2(-hw, -620), rot), _to(Vector2(hw, -620), rot), _to(Vector2(hw, 200), rot), _to(Vector2(-hw, 200), rot)]), rd)
	if cid != "facatativa": for k in range(-9, 4): var z := k * NxCity.PITCH - 7.0; draw_colored_polygon(PackedVector2Array([_to(Vector2(-260, z - 6), rot), _to(Vector2(260, z - 6), rot), _to(Vector2(260, z + 6), rot), _to(Vector2(-260, z + 6), rot)]), rd)
	if NxCity.CITIES[cid].get("water", false): var wx := hw + 34.0; draw_colored_polygon(PackedVector2Array([_to(Vector2(wx, -620), rot), _to(Vector2(500, -620), rot), _to(Vector2(500, 260), rot), _to(Vector2(wx, 260), rot)]), Color(.06, .19, .27, .95))
	var far := size.length() / zoom
	for r in ([] if cid == "facatativa" else plan):
		if (r.get_center() - center).length() > far: continue
		draw_colored_polygon(PackedVector2Array([_to(r.position, rot), _to(Vector2(r.end.x, r.position.y), rot), _to(r.end, rot), _to(Vector2(r.position.x, r.end.y), rot)]), Color(.30, .39, .42, .75))
	if cid == "facatativa": _names(rot)
	var dst := way if way.is_finite() else route_to
	if dst.is_finite():
		var pts: PackedVector2Array = NxFaca.route(pos, Vector2(dst.x, dst.z), drive) if cid == "facatativa" else route(pos, Vector2(dst.x, dst.z), hw); var line := PackedVector2Array()
		for q in pts: line.append(_to(q, rot))
		draw_polyline(line, Color(0, 0, 0, .55), 7.0, true); draw_polyline(line, Color("ff9fc4") if way.is_finite() else Color("f2b76b"), 4.0, true)
	if guards.is_valid():
		for g in guards.call(): var gp := _to(Vector2(g[0].x, g[0].z), rot); var ga: float = rot - float(g[1]) - PI * .5; draw_colored_polygon(PackedVector2Array([gp, gp + Vector2(16 * zoom * .55, 0).rotated(ga - .6), gp + Vector2(18 * zoom * .55, 0).rotated(ga), gp + Vector2(16 * zoom * .55, 0).rotated(ga + .6)]), Color(1, .3, .2, .35)); draw_circle(gp, 4, Color("ff5a40"))
	for m in marks + ([[way, "", Color("ff9fc4")]] if way.is_finite() else []):
		var p := _to(Vector2(m[0].x, m[0].z), rot)
		if mini and p.distance_to(size * .5) > size.x * .5 - 11.0: p = size * .5 + (p - size * .5).normalized() * (size.x * .5 - 11.0)
		draw_circle(p, 6.5, Color(0, 0, 0, .6)); draw_circle(p, 5, m[2]); if not mini and m[1] != "": draw_string(_f, p + Vector2(11, 6), m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("eef4f3"))
	var c := _to(pos, rot); var a: float = (0.0 if mini else -float(w[1])) - PI * .5
	draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0).rotated(a), c + Vector2(-7, 6.5).rotated(a), c + Vector2(-4, 0).rotated(a), c + Vector2(-7, -6.5).rotated(a)]), Color.WHITE)
	if not mini and cid == "facatativa": draw_string(_f, Vector2(size.x - 574, size.y - 14), "Agencia Catastral de Cundinamarca, IGAC y © colaboradores de OpenStreetMap", HORIZONTAL_ALIGNMENT_RIGHT, 560, 13, Color(.8, .86, .86, .8))
	if not mini: draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color(Story.CYAN, .35), false, 1.5)

static var _plan: Texture2D

## Plano real de Facatativá: imagen de 1 m por píxel hecha con el catastro y la cartografía oficial.
func _town(rot: float) -> void:
	if _plan == null: _plan = load("res://assets/ui/faca_plan.png")
	draw_set_transform(_to(Vector2(-760, -2160), rot), rot, Vector2.ONE * zoom); draw_texture_rect(_plan, Rect2(Vector2.ZERO, _plan.get_size()), false, Color(1.35, 1.35, 1.35)); draw_set_transform(Vector2.ZERO)

## Nombres de las vías: cada uno sobre el tramo más cercano al centro de la vista.
func _names(rot: float) -> void:
	if mini: return
	var c := NxFaca.town(); var view := Rect2(center - size * .5 / zoom, size / zoom)
	for l in c.labels: var q := Vector2(l[1], l[2]); if view.has_point(q) and (zoom > 1.1 or str(l[0]).begins_with("Parque") or str(l[0]).begins_with("Hospital")): var w := _f.get_string_size(l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x; draw_string_outline(_f, _to(q, rot) - Vector2(w * .5, 0), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 5, Color(.03, .06, .07, .9)); draw_string(_f, _to(q, rot) - Vector2(w * .5, 0), l[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(.98, .86, .62))
	if zoom < .75: return
	var by := {}
	for e in c.edges:
		if str(e[5]) == "" or (zoom < 1.3 and int(e[4]) < 2) or not view.intersects(e[8]): continue
		var v: PackedVector2Array = e[6]
		for i in v.size() - 1:
			var L := v[i].distance_to(v[i + 1]); if L * zoom < 46.0: continue
			var m := (v[i] + v[i + 1]) * .5; var sc := m.distance_to(center); if view.has_point(m) and (not by.has(e[5]) or sc < float(by[e[5]][0])): by[e[5]] = [sc, m, (v[i + 1] - v[i]).angle()]
	for n in by:
		var t: float = wrapf(float(by[n][2]) + rot, -PI, PI); t = t - PI if t > PI * .5 + .02 else (t + PI if t < -PI * .5 - .02 else t)
		var w := _f.get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x; draw_set_transform(_to(by[n][1], rot), t, Vector2.ONE); draw_string_outline(_f, Vector2(-w * .5, 5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, Color(.03, .06, .07, .9)); draw_string(_f, Vector2(-w * .5, 5), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(.95, .97, .95)); draw_set_transform(Vector2.ZERO)

## Ruta por la retícula: calle transversal más cercana, avenida y calle del destino.
static func route(a: Vector2, b: Vector2, hw: float) -> PackedVector2Array:
	var p := PackedVector2Array([a]); var near := func(z: float) -> float: return roundf((z + 7.0) / NxCity.PITCH) * NxCity.PITCH - 7.0
	if absf(a.x) > hw + 40.0: var k: float = near.call(a.y); p.append(Vector2(a.x, k)); p.append(Vector2(0, k))
	else: p.append(Vector2(0, a.y))
	if absf(b.x) > hw + 52.0: var k: float = near.call(b.y); p.append(Vector2(0, k)); p.append(Vector2(b.x, k))
	else: p.append(Vector2(0, b.y))
	p.append(b); return p

func _gui_input(e: InputEvent) -> void:
	if mini: return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom = minf(7, zoom * 1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom = maxf(.16 if cid == "facatativa" else .7, zoom / 1.15)
		elif e.button_index == MOUSE_BUTTON_RIGHT: _drag = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed: var p: Vector2 = center + (e.position - size * .5) / zoom; way = Vector3.INF if way.is_finite() and Vector2(way.x, way.z).distance_to(p) < 9.0 else Vector3(p.x, 0, p.y)
	elif e is InputEventMouseMotion and _drag: center -= e.relative / zoom
