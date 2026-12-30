class_name NxMapUI
extends Control
## Mapa de la ciudad. mini = radar del HUD; completo = desplazable con ratón, zoom y punto de ruta con clic.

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

func _ready() -> void: _f = load("res://fonts/Figtree.woff2"); clip_contents = true; if plan.is_empty() and cid != "hq": plan = NxCity.plan(cid)

func _process(_d: float) -> void: if is_visible_in_tree(): queue_redraw()

func _to(p: Vector2, rot: float) -> Vector2: return size * .5 + ((p - center) * zoom).rotated(rot)

func _draw() -> void:
	var w: Array = who.call(); var pos := Vector2(w[0].x, w[0].z); var rot := 0.0
	if mini: center = pos; rot = w[1]
	draw_rect(Rect2(Vector2.ZERO, size), Color(.02, .05, .065, .82)); var rd := Color(.16, .22, .25, .9); var hw := 8.0
	draw_colored_polygon(PackedVector2Array([_to(Vector2(-hw, -620), rot), _to(Vector2(hw, -620), rot), _to(Vector2(hw, 200), rot), _to(Vector2(-hw, 200), rot)]), rd)
	for k in range(-9, 4): var z := k * NxCity.PITCH - 7.0; draw_colored_polygon(PackedVector2Array([_to(Vector2(-260, z - 6), rot), _to(Vector2(260, z - 6), rot), _to(Vector2(260, z + 6), rot), _to(Vector2(-260, z + 6), rot)]), rd)
	if cid in ["cartagena", "panama"]: draw_colored_polygon(PackedVector2Array([_to(Vector2(74, -620), rot), _to(Vector2(500, -620), rot), _to(Vector2(500, 260), rot), _to(Vector2(74, 260), rot)]), Color(.06, .19, .27, .95))
	var far := size.length() / zoom
	for r in plan:
		if (r.get_center() - center).length() > far: continue
		draw_colored_polygon(PackedVector2Array([_to(r.position, rot), _to(Vector2(r.end.x, r.position.y), rot), _to(r.end, rot), _to(Vector2(r.position.x, r.end.y), rot)]), Color(.30, .39, .42, .75))
	for m in marks + ([[way, "", Color("ff9fc4")]] if way.is_finite() else []):
		var p := _to(Vector2(m[0].x, m[0].z), rot)
		if mini: p = p.clamp(Vector2(9, 9), size - Vector2(9, 9))
		draw_circle(p, 6.5, Color(0, 0, 0, .6)); draw_circle(p, 5, m[2]); if not mini and m[1] != "": draw_string(_f, p + Vector2(11, 6), m[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color("eef4f3"))
	var c := _to(pos, rot); var a: float = (0.0 if mini else -float(w[1])) - PI * .5
	draw_colored_polygon(PackedVector2Array([c + Vector2(10, 0).rotated(a), c + Vector2(-7, 6.5).rotated(a), c + Vector2(-4, 0).rotated(a), c + Vector2(-7, -6.5).rotated(a)]), Color.WHITE); draw_rect(Rect2(Vector2.ONE, size - Vector2.ONE * 2), Color(Story.CYAN, .35), false, 1.5)

func _gui_input(e: InputEvent) -> void:
	if mini: return
	if e is InputEventMouseButton:
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and e.pressed: zoom = minf(7, zoom * 1.15)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and e.pressed: zoom = maxf(.7, zoom / 1.15)
		elif e.button_index == MOUSE_BUTTON_RIGHT: _drag = e.pressed
		elif e.button_index == MOUSE_BUTTON_LEFT and e.pressed: var p: Vector2 = center + (e.position - size * .5) / zoom; way = Vector3.INF if way.is_finite() and Vector2(way.x, way.z).distance_to(p) < 9.0 else Vector3(p.x, 0, p.y)
	elif e is InputEventMouseMotion and _drag: center -= e.relative / zoom
