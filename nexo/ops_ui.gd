class_name NxOpsUI
extends Control
## Interfaz viva de los monitores del cuartel: datos reales de la partida. mode: 0 cadena, 1 ciudad en curso, 2 contratos, 3 mapa de la campaña, 4 misión y evidencias.

var mode := 0
var _done: Array = []
var _trust := 0
var _poll := 0.0
var _f: Font
var _m: Font
var _fp: Array = []
var _acc := 0.0
var _t := 0.0
var _b: Font
var _cid := ""

## Un SubViewport compartido por modo para todas las pantallas de la escena.
static func feed(parent: Node, m: int) -> ViewportTexture:
	var n := "Ops%d" % m; var v := parent.get_node_or_null(n) as SubViewport
	if v == null: v = SubViewport.new(); v.name = n; v.size = Vector2i(1024, 576); v.disable_3d = true; v.render_target_update_mode = SubViewport.UPDATE_ONCE; parent.add_child(v); var u := NxOpsUI.new(); u.mode = m; u.size = Vector2(1024, 576); v.add_child(u)
	return v.get_texture()

func _ready() -> void: _f = load("res://fonts/Figtree.woff2"); _m = load("res://fonts/jetbrains-mono-latin-700-normal.woff2"); _b = load("res://fonts/Sora.woff2"); _done = Story.completed(); _trust = Story.trust()

func _process(d: float) -> void:
	_t += d; _acc += d; _poll += d
	if _poll > 2.0: _poll = 0.0; _done = Story.completed(); _trust = Story.trust()
	if _acc > .1: _acc = 0.0; queue_redraw(); (get_viewport() as SubViewport).render_target_update_mode = SubViewport.UPDATE_ONCE

func _s(p: Vector2, t: String, z: int, c: Color, f: Font = null, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void: draw_string(f if f else _f, p, t, al, w, z, c)

func _draw() -> void:
	var cy := Story.CYAN; var am := Story.AMBER; var tx := Color("d7e4e6"); var dm := Color("6f888f"); draw_rect(Rect2(0, 0, 1024, 576), Color("050f14")); var now := Time.get_time_dict_from_system(); _s(Vector2(32, 50), ["Cadena de los 47 minutos", "Red de " + str(Campaign.region().name), "Contratos", "Proyecto Cordilleras", "Misión"][mode], 30, tx); _s(Vector2(692, 48), "%02d:%02d:%02d" % [now.hour, now.minute, now.second], 26, cy, _m, 300, HORIZONTAL_ALIGNMENT_RIGHT); draw_line(Vector2(32, 70), Vector2(992, 70), Color(cy, .3), 2)
	var cur := int(_t * .6) % 25; var all: Array = []
	for c in Story.data.campaigns: for q in c.missions: all.append([int(q.minute), q.id, c, q])
	all.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	if mode == 0:
		draw_line(Vector2(48, 200), Vector2(976, 200), Color(dm, .6), 3)
		for i in 25: var x: float = 48.0 + 928.0 * float(all[i][0]) / 47.0; var ok: bool = all[i][1] in _done; draw_circle(Vector2(x, 200), 11 if i == cur else 7, cy if ok else (am if i == cur else Color("2c4148"))); draw_line(Vector2(x, 200), Vector2(x, 160 if i % 2 else 240), Color(dm, .35), 1)
		_s(Vector2(48, 290), "23:12", 22, dm, _m); _s(Vector2(876, 290), "23:59", 22, dm, _m, 100, HORIZONTAL_ALIGNMENT_RIGHT); var r: Array = all[cur]; _s(Vector2(48, 350), "%s  %s" % [Story.clock(r[0]), Story.mission_name(r[1])], 30, am, _m); _s(Vector2(48, 392), "%s, %s" % [r[2].name, r[2].city], 24, tx); draw_multiline_string(_f, Vector2(48, 434), r[3].clue if r[1] in _done else r[3].hook, HORIZONTAL_ALIGNMENT_LEFT, 928, 24, 3, dm)
		_s(Vector2(48, 548), "Eslabones cerrados %d de 25     Trust %d" % [_done.size(), _trust], 22, cy)
	elif mode == 1:
		var o := Vector2(512, 420); var k := 1.15
		if _cid != Campaign.city(): _cid = Campaign.city(); _fp = NxCity.plan(_cid)
		for r in _fp: var q := Rect2(o + Vector2(r.position.x, r.position.y + 60) * k, r.size * k); if q.position.y > 74 and q.end.y < 570 and q.position.x > 20 and q.end.x < 1004: draw_rect(q, Color("12303a")); draw_rect(q, Color(cy, .28), false, 1)
		var sw := fmod(_t * .25, 1.0) * 520.0; draw_arc(o + Vector2(-12, 22) * k, sw, 0, TAU, 64, Color(cy, .35 * (1.0 - sw / 520.0)), 2); draw_circle(o + Vector2(-12, 22) * k, 6, am); _s(o + Vector2(2, 30), str(Campaign.region().base), 20, am); var dk: Array = Campaign.dark.get(_cid, []); _s(Vector2(40, 556), "Sin energía: %s" % ("ningún sector" if dk.is_empty() else str(dk.size()) + " sector"), 20, am if dk.size() else dm)
		if not Campaign.finished() and Campaign.objective().has("at"): var ap: Array = Campaign.objective().at; var q := o + Vector2(float(ap[0]) * (float(NxCity.CITIES[_cid].hw) + float(ap[1])), float(ap[2]) + 60.0) * k; draw_arc(q, 8 + 5 * sin(_t * 4.0), 0, TAU, 24, Color("ff9fc4"), 3)
	elif mode == 3:
		NxNation.paint(self, Rect2(8, 78, 640, 490), _t, "", "", _f, _b, 1.15); var y := 112.0
		_s(Vector2(664, y), "Misiones cerradas", 20, dm); _s(Vector2(664, y + 46), "%d de %d" % [Campaign.done_count(), Campaign.total()], 40, tx, _b); y += 96
		for id in Campaign.order(): var op := Campaign.unlocked(id); var lb := Campaign.liberated(id); _s(Vector2(664, y), Campaign.region(id).name, 23, tx if op else dm); _s(Vector2(820, y), "liberada" if lb else ("en curso" if op else "bloqueada"), 20, cy if lb else (am if op else dm), null, 172, HORIZONTAL_ALIGNMENT_RIGHT); y += 40
	elif mode == 4:
		if Campaign.finished(): _s(Vector2(32, 130), "Expediente firmado", 34, cy, _b)
		else: var m := Campaign.mission(); _s(Vector2(32, 122), m.name, 32, tx, _b); draw_multiline_string(_f, Vector2(32, 164), Campaign.objective().text, HORIZONTAL_ALIGNMENT_LEFT, 960, 25, 2, am); for i in m.objectives.size(): draw_rect(Rect2(32 + i * 46, 236, 38, 9), cy if i < Campaign.oi else (am if i == Campaign.oi else Color("2c4148")))
		var y := 300.0; var ev: Array = Campaign.evidence.slice(-4); _s(Vector2(32, y), "Evidencias", 22, dm); y += 42
		for e in ev: _s(Vector2(32, y), e.title, 24, tx); _s(Vector2(620, y), Campaign.region(e.city).name, 20, dm, null, 370, HORIZONTAL_ALIGNMENT_RIGHT); y += 44
	else:
		var i := 0
		for q in NexoBoard.MISSIONS:
			var c := i % 2; var y := 104 + (i / 2) * 35; var x := 40 + c * 484; var ok: bool = q.id in _done; var op: bool = _trust >= int(q.trust); draw_rect(Rect2(x, y - 15, 10, 16), cy if ok else (am if op else Color("2c4148"))); _s(Vector2(x + 22, y), q.name, 21, tx if op else dm); _s(Vector2(x + 300, y), "cerrado" if ok else ("abierto" if op else "Trust %d" % q.trust), 19, cy if ok else (am if op else dm), null, 150, HORIZONTAL_ALIGNMENT_RIGHT); i += 1
