extends Node
## Recorre la campaña completa en el juego real (sin ventana): 6 ciudades, 18 misiones. Acorta trayectos moviendo al jugador;
## cada objetivo lo cierra la propia lógica del juego (E mantenida, minijuegos, conducción, vigilantes, diálogos).
## Args: desde=<mision>  hasta=<mision>  final=completo|meridiano
var fails := 0
var t0 := 0
var _seen := {}

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func ok(c: bool, m: String) -> void:
	printerr(("PASS  " if c else "FAIL  ") + m)
	if not c: fails += 1

func _ready() -> void:
	if name != "Auto":
		var n: Node = load("res://tests/campaign.gd").new(); n.name = "Auto"; get_tree().root.add_child.call_deferred(n); return
	_go.call_deferred()

func fr(n := 1) -> void:
	for i in n: await get_tree().physics_frame

func W() -> Node: var s := get_tree().current_scene; return s if s and s.has_meta("ready") else null

func tap(a: String) -> void:
	for p in [true, false]:
		var e := InputEventAction.new(); e.action = a; e.pressed = p; Input.parse_input_event(e); await fr(2)

func ready_world(want := "") -> Node:
	printerr("  espera ", want); for i in 900:
		var w := W()
		if w and (want == "" or w.id == want) and w.mis: await fr(20); return W()
		await fr()
	ok(false, "no abrió la escena " + want); return null

func put(w: Node, p: Vector3, off := Vector3(.7, .1, .7)) -> void: w.pl.global_position = p + off; w.pl.velocity = Vector3.ZERO; await fr(3)

## Espera a que ningún vigilante cubra el punto, como haría un jugador agachado.
func clear_at(w: Node, p: Vector3) -> void:
	w.pl.crouched = true; await put(w, p, Vector3(0, 60, 0)); w.pl.locked = true
	for i in 60 * 50:
		var ok_ := true
		for g in w.mis.guards:
			if not is_instance_valid(g): continue
			var to: Vector3 = p - g.global_position; var d := to.length(); var an := absf(angle_difference(g.human.rotation.y, atan2(-to.x, -to.z))); g.sense = 0.0; if g.state != NxGuard.PATROL or d < 5.0 or (d < 11.0 and an < 1.0): ok_ = false
		if ok_: break
		w.pl.global_position = p + Vector3(0, 60, 0); await fr()
	w.pl.locked = false

func face(w: Node, p: Vector3) -> void: var d: Vector3 = p + Vector3(0, .8, 0) - w.pl.cam.global_position; w.pl.yaw = atan2(-d.x, -d.z); w.pl.pitch = atan2(d.y, Vector2(d.x, d.z).length()); await fr(6)

func _go() -> void:
	Campaign.persist = false; Campaign.reset()
	if _arg("desde") != "": Campaign.jump(_arg("desde"))
	Story.quality = 0; Story.city = "base_facatativa" if Campaign.city() == "facatativa" else Campaign.city(); Story.go("world"); t0 = Time.get_ticks_msec(); var guard := 0
	while not Campaign.finished() and guard < 200:
		guard += 1; var id: String = Campaign.mission().id; var k := "%s:%d" % [id, Campaign.oi]
		if _arg("hasta") != "" and Campaign.mission_done(_arg("hasta")): break
		printerr("> ", k, " ", (Time.get_ticks_msec() - t0) / 1000, " s"); _seen[k] = int(_seen.get(k, 0)) + 1
		if _seen[k] > 3: ok(false, "atascado en %s: %s" % [k, Campaign.objective().text]); break
		var ob := Campaign.objective(); var before := [Campaign.ci, Campaign.mi, Campaign.oi]; await _do(ob); var moved: bool = before != [Campaign.ci, Campaign.mi, Campaign.oi] or Campaign.finished(); ok(moved, "%s  %-9s %s" % [k, ob.kind, ob.text])
	ok(Campaign.finished() or _arg("hasta") != "", "campaña cerrada con %d de %d misiones, final «%s»" % [Campaign.done_count(), Campaign.total(), Campaign.ending]); ok(NxCity.CITIES.keys().all(func(c: String) -> bool: return Campaign.unlocked(c)) or _arg("hasta") != "", "las seis ciudades quedaron abiertas"); printerr("RESULTADO ", "TODO PASA" if fails == 0 else "%d FALLAS" % fails, "  (%d s)" % ((Time.get_ticks_msec() - t0) / 1000)); get_tree().quit(1 if fails else 0)

func enter_base(w: Node) -> Node: await put(w, w.door_pos(), Vector3.ZERO); await fr(4); await tap("nx_use"); return await ready_world(w.base_of(w.id))

func leave_base(w: Node) -> Node: await put(w, w.hq.exit + Vector3(0, 0, -.9), Vector3.ZERO); await fr(4); await tap("nx_use"); return await ready_world(w.city_of(w.id))

func _do(ob: Dictionary) -> void:
	var w: Node = await ready_world()
	if w == null: return
	var c0 := [Campaign.ci, Campaign.mi, Campaign.oi]; var changed := func() -> bool: return c0 != [Campaign.ci, Campaign.mi, Campaign.oi] or Campaign.finished()
	if w.city_of(w.id) != Campaign.city(): # viaje rápido por el mapa nacional
		if w.id != w.city_of(w.id): w = await leave_base(w)
		ok(Campaign.unlocked(Campaign.city()), "viaje a " + Campaign.city()); w._travel(Campaign.city()); w = await ready_world(Campaign.city())
		if w == null: return
	if ob.kind == "leave" and w.hq: await leave_base(w)
	if ob.kind == "base" and w.city: await enter_base(w)
	if changed.call(): return
	if ob.get("scene", "") == "base" and w.city: w = await enter_base(w)
	elif ob.get("scene", "") != "base" and w.hq and ob.kind not in ["base"]: w = await leave_base(w)
	if w == null or changed.call(): return
	var m: NxMission = w.mis; await fr(5)
	match str(ob.kind):
		"goto": await put(w, m.goal)
		"drive":
			await put(w, w.car.global_position, Vector3(-2.0, .2, 0)); await tap("nx_car"); ok(w.driving, "sube al carro"); w.car.global_position = Vector3(2.5 * signf(m.goal.x), .5, m.goal.z + 26.0); await fr(10); Input.action_press("nx_fwd")
			for i in 420:
				await fr()
				if changed.call(): break
			Input.action_release("nx_fwd")
			if not changed.call(): w.car.global_position = m.goal + Vector3(0, .6, 0); await fr(20)
			if w.driving: await tap("nx_car")
		"interact":
			if ob.get("stealth", 0): await clear_at(w, m.goal)
			await put(w, m.goal); await tap("nx_use"); await fr(int(float(ob.time) * 60) + 60)
		"scan":
			for i in 8:
				if changed.call(): break
				if float(ob.get("far", 0)) > 0.0: await face(w, m.goal)
				else:
					if ob.get("stealth", 0): await clear_at(w, m.goal)
					await put(w, m.goal, Vector3(.8, .1, 1.0))
				Input.action_press("nx_use"); await fr(int(float(ob.time) * 60) + 40); Input.action_release("nx_use"); await fr(4)
		"tune", "trace", "cut", "match":
			if ob.get("stealth", 0): await clear_at(w, m.goal)
			await put(w, m.goal, Vector3(.1, .1, .5)); await tap("nx_use"); await fr(8); ok(w._mini != null, "abre el instrumento %s" % ob.kind)
			if w._mini == null: return
			w._mini.solve(); await fr(180); await get_tree().process_frame
		"evade": await put(w, m._anchor if m._anchor.is_finite() else w.me(), Vector3(0, .2, float(ob.dist) + 6.0) if w.me().z < -60 else Vector3(0, .2, -float(ob.dist) - 6.0)); w.pl.global_position.x = 0.0; await fr(300)
		"talk":
			for i in ob.lines.size() + 1:
				await fr(8)
				if not changed.call(): await tap("nx_use")
			if ob.has("ask"):
				await fr(4); var b := (w._choice.find_child("Op_1", true, false) if w._choice else null) as Button; ok(b != null, "pregunta con respuestas"); if b == null: return
				b.pressed.emit(); for i in 6: await fr(6); if not w._dlg.is_empty(): await tap("nx_use")
				ok(Campaign.flags.has("dijo47"), "la respuesta a Abril queda escrita")
		"npc":
			var h: NxHuman = w.abril if ob.who == "abril" else w.teo; await put(w, h.global_position, Vector3(-1.1, .1, .5) if ob.who == "teo" else Vector3(1.1, .1, .5))
			for i in ob.lines.size() + 1: await tap("nx_use"); await fr(10)
		"npcstreet":
			await put(w, m.goal, Vector3(-1.2, .1, 0)); await tap("nx_use")
			for i in ob.lines.size(): await fr(6); await tap("nx_use")
		"tail":
			for i in 60 * 90:
				if changed.call() or m.npc == null or not is_instance_valid(m.npc): break
				w.pl.global_position = m.npc.global_position + Vector3(0, .2, 14.0); await fr()
		"chase":
			for i in 60 * 12:
				if changed.call(): break
				w.pl.global_position = w.pl.global_position.move_toward(m.npc.global_position + Vector3(0, .2, 0), 5.6 / 60.0) if i > 4 else m.npc.global_position + Vector3(0, .2, 9.0); await fr()
		"tailcar", "pursue":
			for i in 60 * 70:
				if changed.call(): break
				if m.tcar.has("node") and is_instance_valid(m.tcar.node): w.pl.global_position = m.tcar.node.global_position + Vector3(1.8, .3, (24.0 if ob.kind == "tailcar" else 9.0) * -float(m.tcar.dir))
				await fr()
		"choice":
			await fr(4); var b := (w._choice as Control).find_child("End_" + _arg("final", "completo"), true, false) as Button; ok(b != null, "aparecen los finales")
			if b: b.pressed.emit(); await fr(3); ok(is_instance_valid(w._choice) and str(w._choice.name) == "Ending" and w._choice.is_inside_tree(), "se muestra la secuencia final"); ok(Campaign.done_count() == Campaign.total() or _arg("desde") != "", "quedan registradas las %d misiones" % Campaign.done_count())
	for i in 90:
		if changed.call(): break
		await fr()
