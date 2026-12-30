class_name NxRadar
extends Control
## Radar circular del HUD: mapa giratorio recortado, aro con norte, objetivo, velocidad y barra de sigilo.

var map: NxMapUI
var speed := -1.0
var sense := 0.0
var goal := Vector3.INF
var _clip: Control
var _ring: Control
var _f: Font

func _init(m: NxMapUI) -> void: map = m; custom_minimum_size = Vector2(212, 212); size = custom_minimum_size; mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	_f = load("res://fonts/Sora.woff2"); _clip = Control.new(); _clip.size = size; _clip.clip_children = CanvasItem.CLIP_CHILDREN_ONLY; _clip.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_clip); _clip.draw.connect(func() -> void: _clip.draw_circle(size * .5, size.x * .5 - 7.0, Color.WHITE)); map.size = size; map.position = Vector2.ZERO; _clip.add_child(map)
	_ring = Control.new(); _ring.size = size; _ring.mouse_filter = Control.MOUSE_FILTER_IGNORE; add_child(_ring); _ring.draw.connect(_paint)

func _process(_d: float) -> void: _ring.queue_redraw()

func _paint() -> void:
	var c := size * .5; var r := size.x * .5 - 6.0; var w: Array = map.who.call(); var rot: float = w[1]; _ring.draw_arc(c, r, 0, TAU, 96, Color(.01, .03, .04, .9), 9.0, true); _ring.draw_arc(c, r - 4.0, 0, TAU, 96, Color(.33, .91, .87, .55), 1.5, true)
	for i in 24: var a := TAU * i / 24.0 + rot; var v := Vector2(sin(a), -cos(a)); _ring.draw_line(c + v * (r - 2), c + v * (r + (3 if i % 6 == 0 else 1)), Color(1, 1, 1, .75 if i % 6 == 0 else .3), 2.0 if i % 6 == 0 else 1.0)
	var nr := rot + (deg_to_rad(49.71) if map.cid == "facatativa" else 0.0); var n := c + Vector2(sin(nr), -cos(nr)) * (r + 1); _ring.draw_circle(n, 10, Color("081418")); _ring.draw_string(_f, n + Vector2(-10, 5), "N", HORIZONTAL_ALIGNMENT_CENTER, 20, 13, Color.WHITE)
	if goal.is_finite(): var dd := Vector2(goal.x - w[0].x, goal.z - w[0].z).length(); _ring.draw_string(_f, Vector2(0, size.y + 20), "%d m" % int(dd), HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color("f2b76b"))
	if speed >= 0.0: _ring.draw_arc(c, r + 9.0, PI * .5, PI * .5 + TAU * .5 * clampf(speed / 140.0, 0, 1), 60, Color("e8efee"), 4.0, true); _ring.draw_string(_f, Vector2(size.x + 14, size.y - 22), "%d" % int(speed), HORIZONTAL_ALIGNMENT_LEFT, -1, 40, Color.WHITE); _ring.draw_string(_f, Vector2(size.x + 14, size.y - 2), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("b5c4c7"))
	if sense > .02: _ring.draw_arc(c, r + 9.0, -PI * .5 - PI * sense, -PI * .5 + PI * sense, 60, Color("ffd27a").lerp(Color("ff4a30"), sense), 5.0, true)
