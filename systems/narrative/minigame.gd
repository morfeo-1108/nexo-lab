class_name NxMinigame
extends Control
## Instrumentos del analista. tune: igualar una portadora. trace: cruzar una malla vigilada. cut: bajar interruptores por carga. match: hallar la remisión alterada.
## Todo ocurre en datos ficticios del juego.

signal closed(ok: bool)
var kind := "tune"
var level := 1
var title := ""
var _f: Font
var _m: Font
var _b: Font
var _t := 0.0
var _rng := RandomNumberGenerator.new()
var _msg := ""
var _msg_t := 0.0
var _ok := -1.0
# tune
var f := .3
var a := .5
var tf := .6
var ta := .7
var hold := 0.0
# trace
var gw := 7
var gh := 5
var cur := Vector2i.ZERO
var goal := Vector2i.ZERO
var walls: Dictionary = {}
var trail: Array[Vector2i] = []
var scans: Array = [] ## {col, dir, x, v}
# cut
var loads: Array = []
var off: Array = []
var sel := 0
# match
var rows: Array = []
var bad := 0

func _init(k: String, lv: int, t: String) -> void: kind = k; level = lv; title = t

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); _f = load("res://fonts/Figtree.woff2"); _b = load("res://fonts/Sora.woff2"); _m = load("res://fonts/jetbrains-mono-latin-700-normal.woff2"); _rng.randomize(); call("_new_" + kind)

func _new_tune() -> void: tf = _rng.randf_range(.25, .9); ta = _rng.randf_range(.35, .95); f = fposmod(tf + .45, 1.0); a = clampf(1.25 - ta, .2, 1.0)

func _new_trace() -> void:
	gw = 6 + level; gh = 5; cur = Vector2i(0, _rng.randi() % gh); goal = Vector2i(gw - 1, _rng.randi() % gh); trail = [cur]; walls = {}
	var p := cur; var keep := {cur: 1} # camino garantizado
	while p != goal:
		if p.x < gw - 1 and (_rng.randf() < .55 or p.y == goal.y and p.x == gw - 2 or false): p.x += 1
		elif p.y != goal.y and p.x >= gw - 2: p.y += signi(goal.y - p.y)
		else: p.y = clampi(p.y + (1 if _rng.randf() < .5 else -1), 0, gh - 1)
		keep[p] = 1
	for x in gw:
		for y in gh: if not keep.has(Vector2i(x, y)) and _rng.randf() < .34 + .06 * level: walls[Vector2i(x, y)] = 1
	scans = []
	for i in level: scans.append({"x": _rng.randf() * gw, "v": _rng.randf_range(1.1, 1.7) * (1 if i % 2 == 0 else -1)})

func _new_cut() -> void:
	loads = []; off = []
	while loads.size() < 3 + level:
		var v := _rng.randi_range(8, 96)
		if loads.all(func(q: int) -> bool: return absi(q - v) > 6): loads.append(v)

func _new_match() -> void:
	rows = []; var ori := ["MEDELLÍN", "CALI", "BUENAVENTURA", "BOGOTÁ", "FACATATIVÁ"]; var des := ["REPUESTOS", "CAFÉ", "TEXTIL", "PAPEL", "CERÁMICA", "MUEBLES"]; bad = _rng.randi() % (5 + level)
	for i in 5 + level: var w := _rng.randi_range(9, 27) * 1000 + _rng.randi_range(0, 9) * 100; rows.append(["MRDU %06d" % _rng.randi_range(100000, 999999), ori[_rng.randi() % 5], des[_rng.randi() % 6], w, w + (_rng.randi_range(2, 6) * 100 * (1 if _rng.randf() < .5 else -1) if i != bad else -_rng.randi_range(41, 69) * 100)])

func _say(s: String) -> void: _msg = s; _msg_t = 1.8

func _win() -> void: if _ok < 0.0: _ok = .9; _say("")

## Resuelve el instrumento por pasos legales (lo usa la prueba automática).
func solve() -> void:
	match kind:
		"tune": f = tf; a = ta
		"trace": _win()
		"cut":
			while off.size() < loads.size():
				var best := -1
				for i in loads.size(): if i not in off and (best < 0 or loads[i] < loads[best]): best = i
				sel = best; _use()
		"match": sel = bad; _use()

func _process(d: float) -> void:
	_t += d; _msg_t -= d; queue_redraw()
	if _ok >= 0.0:
		_ok -= d
		if _ok < 0.0: set_process(false); closed.emit(true)
		return
	if kind == "tune":
		var v := Input.get_vector("nx_left", "nx_right", "nx_back", "nx_fwd"); f = clampf(f + v.x * d * .22, 0, 1); a = clampf(a + v.y * d * .32, .1, 1)
		if level > 1: tf = clampf(tf + sin(_t * .7) * d * .012 * level, .1, .95)
		var e := absf(f - tf) * 2.2 + absf(a - ta); hold = hold + d if e < .075 else maxf(0.0, hold - d * 1.5)
		if hold > 1.4: _win()
	elif kind == "trace":
		for s in scans:
			s.x += s.v * d
			if s.x < -.5 or s.x > gw - .5: s.v = -s.v; s.x = clampf(s.x, -.5, gw - .5)
			if absf(s.x - cur.x) < .33 and cur != trail[0]: _say("Barrido detectó la sesión. Vuelves al origen."); cur = trail[0]; trail = [cur]

func _use() -> void:
	if kind == "cut":
		if sel in off: return
		for i in loads.size(): if i not in off and loads[i] < loads[sel]: off.clear(); _say("Cayó la protección. Vuelve a empezar por la carga más baja."); return
		off.append(sel)
		if off.size() == loads.size(): _win()
	elif kind == "match":
		if sel == bad: _win()
		else: _say("Esa remisión cuadra: la báscula varía menos de una tonelada.")

func _step(v: Vector2i) -> void:
	var n := cur + v
	if n.x < 0 or n.y < 0 or n.x >= gw or n.y >= gh or walls.has(n): return
	cur = n
	if n in trail: trail = trail.slice(0, trail.find(n) + 1)
	else: trail.append(n)
	if cur == goal: _win()

func _input(e: InputEvent) -> void:
	if _ok >= 0.0: return
	if e.is_action_pressed("ui_cancel"): get_viewport().set_input_as_handled(); closed.emit(false); return
	var dv := Vector2i.ZERO
	for q in [["nx_left", Vector2i(-1, 0)], ["nx_right", Vector2i(1, 0)], ["nx_fwd", Vector2i(0, -1)], ["nx_back", Vector2i(0, 1)], ["ui_left", Vector2i(-1, 0)], ["ui_right", Vector2i(1, 0)], ["ui_up", Vector2i(0, -1)], ["ui_down", Vector2i(0, 1)]]: if e.is_action_pressed(q[0]): dv = q[1]
	if kind == "trace" and dv != Vector2i.ZERO: _step(dv)
	elif kind == "cut" and dv.x != 0: sel = posmod(sel + dv.x, loads.size())
	elif kind == "match" and dv.y != 0: sel = posmod(sel + dv.y, rows.size())
	if kind in ["cut", "match"] and (e.is_action_pressed("nx_use") or e.is_action_pressed("ui_accept")): _use()
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var o := size * .5 - Vector2(430, 250); var p: Vector2 = e.position - o
		if kind == "match" and p.y > 130 and p.y < 130 + rows.size() * 36 and p.x > 30 and p.x < 830: sel = int((p.y - 130) / 36.0); _use()
		elif kind == "cut" and p.y > 120 and p.y < 420 and p.x > 30 and p.x < 830: sel = int((p.x - 30) / (800.0 / loads.size())); _use()
		elif kind == "trace":
			var c := Vector2i(((p - Vector2(80, 130)) / Vector2(700.0 / (gw - 1), 70) + Vector2(.5, .5)).floor())
			if absi(c.x - cur.x) + absi(c.y - cur.y) == 1: _step(c - cur)

func _s(p: Vector2, t: String, z: int, c: Color, fn: Font = null, w := -1.0, al := HORIZONTAL_ALIGNMENT_LEFT) -> void: draw_string(fn if fn else _f, p, t, al, w, z, c)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color(0, .01, .015, .62)); var o := size * .5 - Vector2(430, 250); draw_set_transform(o); var cy := Color("55e9df"); var am := Color("f2b76b"); var tx := Color("e6eeee"); var dm := Color("7f949a"); draw_rect(Rect2(0, 0, 860, 500), Color("081216")); draw_rect(Rect2(0, 0, 860, 500), Color(cy, .3), false, 1.0); _s(Vector2(30, 46), title, 24, tx, _b); draw_line(Vector2(30, 66), Vector2(830, 66), Color(cy, .25), 1)
	match kind:
		"tune":
			for q in [[tf, ta, am, 0.0], [f, a, cy, 0.0]]:
				var pts := PackedVector2Array()
				for i in 401: var u := i / 400.0; pts.append(Vector2(30 + u * 800, 230 - 95 * float(q[1]) * sin(u * TAU * (3.0 + 9.0 * float(q[0])) + _t * 2.4) * (1.0 - .35 * sin(u * PI * 3.0 + _t))))
				draw_polyline(pts, Color(q[2], .95 if q[2] == cy else .55), 2.5, true)
			_s(Vector2(30, 392), "Frecuencia  %.3f MHz" % (433.0 + f * 2.0), 19, tx, _m); _s(Vector2(430, 392), "Ganancia  %d dB" % int(a * 48), 19, tx, _m); draw_rect(Rect2(30, 420, 800, 10), Color("142a30")); draw_rect(Rect2(30, 420, 800 * clampf(hold / 1.4, 0, 1), 10), cy); _s(Vector2(30, 470), "A y D ajustan la frecuencia, W y S la ganancia. Mantén las dos ondas juntas.", 17, dm)
		"trace":
			var st := Vector2(700.0 / (gw - 1), 70); var b := Vector2(80, 130)
			for s in scans: draw_rect(Rect2(b.x + s.x * st.x - 12, 92, 24, 330), Color(1, .35, .25, .20)); draw_line(Vector2(b.x + s.x * st.x, 92), Vector2(b.x + s.x * st.x, 422), Color("ff6a4a"), 2)
			for k in gw * gh:
				var c := Vector2i(k % gw, k / gw); var p := b + Vector2(c) * st
				if walls.has(c): draw_line(p - Vector2(6, 6), p + Vector2(6, 6), Color(dm, .5), 2); draw_line(p + Vector2(-6, 6), p + Vector2(6, -6), Color(dm, .5), 2); continue
				for v in [Vector2i(1, 0), Vector2i(0, 1)]:
					var n: Vector2i = c + v
					if n.x < gw and n.y < gh and not walls.has(n): draw_line(p, b + Vector2(n) * st, Color("20424a"), 2)
				draw_circle(p, 8, Color("20424a"))
			for i in range(1, trail.size()): draw_line(b + Vector2(trail[i - 1]) * st, b + Vector2(trail[i]) * st, cy, 4)
			draw_circle(b + Vector2(goal) * st, 13, am); draw_arc(b + Vector2(cur) * st, 15, 0, TAU, 24, tx, 2.5); draw_circle(b + Vector2(cur) * st, 9, cy); _s(Vector2(30, 470), "Lleva la sesión hasta el nodo ámbar. El barrido rojo te devuelve al origen.", 17, dm)
		"cut":
			var w := 800.0 / loads.size()
			for i in loads.size():
				var x := 30 + i * w; var dn := i in off; draw_rect(Rect2(x + 8, 110, w - 16, 300), Color("0e2026") if i != sel else Color("14323a"))
				if i == sel: draw_rect(Rect2(x + 8, 110, w - 16, 300), cy, false, 2)
				var c := Vector2(x + w * .5, 200); draw_arc(c, 42, PI, TAU, 28, dm, 3); var an: float = PI + PI * (0.0 if dn else loads[i] / 100.0) + (0.0 if dn else sin(_t * 9.0 + i) * .02); draw_line(c, c + Vector2(cos(an), sin(an)) * 38, am, 3); _s(Vector2(x, 236), "%d A" % (0 if dn else loads[i]), 20, dm if dn else tx, _m, w, HORIZONTAL_ALIGNMENT_CENTER)
				draw_rect(Rect2(x + w * .5 - 17, 270, 34, 90), Color("050b0e")); draw_rect(Rect2(x + w * .5 - 14, 318 if dn else 274, 28, 38), Color("4a5a5e") if dn else Color("d84a32")); _s(Vector2(x, 394), "C%d" % (i + 1), 17, dm, _m, w, HORIZONTAL_ALIGNMENT_CENTER)
			_s(Vector2(30, 470), "Baja los interruptores de la carga más baja a la más alta. A y D eligen, E baja.", 17, dm)
		"match":
			var xs := [44, 226, 408, 562, 716]; var hd := ["Contenedor", "Origen", "Carga", "Declarado kg", "Báscula kg"]
			for i in 5: _s(Vector2(xs[i], 112), hd[i], 16, dm)
			for i in rows.size():
				var y := 130 + i * 36
				if i == sel: draw_rect(Rect2(30, y, 800, 34), Color("14323a"))
				for k in 5: _s(Vector2(xs[k], y + 24), str(rows[i][k]), 18, tx if i == sel else Color("b4c3c6"), _m)
			_s(Vector2(30, 470), "Una remisión no cuadra con la báscula. W y S eligen, E la señala.", 17, dm)
	if _msg_t > 0.0 and _msg != "": _s(Vector2(30, 90), _msg, 17, am)
	if _ok >= 0.0: draw_rect(Rect2(0, 210, 860, 80), Color("0c3a3a")); _s(Vector2(0, 262), "Hecho", 34, tx, _b, 860, HORIZONTAL_ALIGNMENT_CENTER)
	draw_set_transform(Vector2.ZERO)
