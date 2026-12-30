extends Node
## Piloto automático: abre la partida real, pulsa las mismas acciones que un jugador y guarda capturas del juego en marcha.
## -- city=<id> script=<nombre> [hour=] [w=clima]
var w: Node
var out := "/home/claude/shots/play/"
var fails := 0

func _ready() -> void: DirAccess.make_dir_recursive_absolute(out); _go.call_deferred()

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: fails += 1

func wait(s: float) -> void: # avanza el juego sin dibujar
	RenderingServer.render_loop_enabled = false; var vp := get_viewport(); vp.disable_3d = true; var n := int(s * 30.0)
	for i in n: await get_tree().process_frame
	vp.disable_3d = false; RenderingServer.render_loop_enabled = true

func shot(n: String, fr := 4) -> void:
	for i in fr: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_png(out + n + ".png"); print("captura ", n)

func hold(acts: Array, s: float) -> void:
	for a in acts: Input.action_press(a)
	await wait(s)

func free_(acts: Array) -> void: for a in acts: Input.action_release(a)

func tap(a: String) -> void: var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e); await get_tree().process_frame; e = InputEventAction.new(); e.action = a; Input.parse_input_event(e); await get_tree().process_frame

func _go() -> void:
	Story.quality = int(_arg("q", "2")); RenderingServer.render_loop_enabled = false; w = load("res://scenes/world.tscn").instantiate(); get_parent().add_child(w); await get_tree().process_frame
	if w.atm and _arg("w") != "": w.atm.set_weather(_arg("w")); w.atm.now = (NxAtmosphere.WEATHER[_arg("w")] as Dictionary).duplicate()
	w._age = 20.0; await wait(1.5); await call("s_" + _arg("script", "walk")); print("RESULTADO ", "TODO PASA" if fails == 0 else "%d FALLAS" % fails); get_tree().quit()

func s_walk() -> void:
	var p: NxPlayer = w.pl; p.yaw = .35; p.pitch = -.06; Story.cam_dist = 2.9; await shot("01_cuerpo"); var z0 := p.global_position
	await hold(["nx_fwd"], 1.6); ok(absf(p.human.speed - 1.4) < .15, "camina a %.2f m/s" % p.human.speed); p.yaw = 0.0; await shot("02_camina", 3)
	await hold(["nx_fwd", "nx_run"], 1.6); ok(absf(p.human.speed - 3.07) < .25, "corre a %.2f m/s" % p.human.speed); await shot("03_corre", 3)
	await hold(["nx_fwd", "nx_sprint"], 1.2); ok(p.human.speed > 5.0, "sprint a %.2f m/s" % p.human.speed); await shot("04_sprint", 3); free_(["nx_fwd", "nx_run", "nx_sprint"]); await wait(1.0); ok(z0.distance_to(p.global_position) > 6.0, "avanzó %.1f m" % z0.distance_to(p.global_position))
	await tap("nx_crouch"); await wait(.8); p.yaw += .9; await shot("05_agachado"); ok(p.human.crouch > .9, "agachado"); await hold(["nx_fwd"], .8); ok(p.human.speed < 1.2 and p.human.speed > .6, "camina agachado a %.2f m/s" % p.human.speed); free_(["nx_fwd"]); await tap("nx_crouch"); await wait(.8); var y0 := p.global_position.y; await tap("nx_jump"); await wait(.28); ok(p.global_position.y > y0 + .35, "salta %.2f m" % (p.global_position.y - y0)); await shot("06_salto", 1); await wait(1.2); ok(p.is_on_floor(), "aterriza")

func near_(p: Vector3, yaw := 0.0) -> void: w.pl.global_position = p; w.pl.yaw = yaw; w.pl.human.rotation.y = yaw; await wait(.3)

func s_hq() -> void:
	var p: NxPlayer = w.pl; var h := p.human
	# rostro y manos del protagonista, dentro de la sala
	if _arg("solo") == "": pass
	await near_(Vector3(3.2, .05, 9.4), 0.0); p.locked = true; h.rotation.y = PI * .92; p.focus = {"pos": Vector3(3.02, 1.66, 10.12), "look": Vector3(3.2, 1.60, 9.4)}; await wait(1.4); await shot("10_rostro", 6); var hand := h.skel.global_transform * h.skel.get_bone_global_pose(h.skel.find_bone("Bip01 R Hand")).origin; p.focus = {"pos": hand + Vector3(-.12, .12, .52), "look": hand + Vector3(0, -.03, 0)}; await wait(1.2); await shot("11_manos", 6); p.focus = {"pos": Vector3(2.5, 1.15, 12.6), "look": Vector3(3.2, .95, 9.4)}; await wait(1.2); await shot("12_cuerpo", 6); p.focus = null; p.locked = false; await wait(1.0)
	# sentarse y usar el equipo
	await near_(w.hq.stations[1].pos + Vector3(.2, .05, .7), 0.0); ok(not w.near.is_empty() and w.near.t.text.begins_with("Sentarse"), "aparece la indicación de sentarse"); await tap("nx_use"); await wait(1.9); await shot("13_sentandose"); await wait(2.9); ok(h.seat == "idle", "queda sentado"); ok(h.typing, "usa el teclado con IK de manos"); var kb: Vector3 = w.station.kb.global_position; await wait(.8); await shot("14_equipo", 5); var d: float = h.mod.hand_now[1].distance_to(kb); ok(d < .26, "mano a %.2f m del centro del teclado" % d)
	await wait(1.6); ok(w.board != null, "el tablero se abre en el equipo"); await shot("15_tablero"); w.board.closed.emit(); await wait(5.2); ok(h.seat == "" and not p.locked, "se levanta y recupera el control"); await shot("16_de_pie")
	# conversación
	await near_(w.abril.global_position + Vector3(1.25, .05, .5), PI * .4); await tap("nx_use"); ok(w.say.text != "", "Abril responde: " + w.say.text); await wait(1.7); await shot("17_abril", 6); await tap("nx_use"); await tap("nx_use"); await tap("nx_use"); ok(w.say.text == "" and not p.locked, "termina la conversación"); await wait(1.0)
	await near_(w.hq.stations[0].pos + Vector3(-1.15, .05, .35), -PI * .5); await tap("nx_use"); await wait(1.7); await shot("18_teo", 6); for i in 3: await tap("nx_use")
	await wait(.6); await near_(Vector3(3.0, .05, 12.9), PI); await tap("nx_use"); await wait(2.1); p.yaw = PI; await shot("19_puerta"); ok(w.hq.door.rotation.y > .2, "la puerta gira al abrirla")

func s_city() -> void:
	var p: NxPlayer = w.pl; var n := _arg("city"); p.yaw = float(_arg("yaw", ".25")); p.pitch = -.05; await shot(n + "_1", 10); await hold(["nx_fwd"], 2.0); await shot(n + "_2", 6); p.yaw = 0.0; await hold(["nx_fwd", "nx_sprint"], 2.2); ok(p.human.speed > 5.0, "sprint a %.2f m/s" % p.human.speed); await shot(n + "_3", 4); free_(["nx_fwd", "nx_sprint"]); await wait(.6)
	var mv := 0; for c in w.traffic.cars: if c.v > 1.0: mv += 1
	ok(mv > 0, "%d de %d carros en marcha" % [mv, w.traffic.cars.size()]); ok(w.traffic.peds.size() > 5, "%d peatones" % w.traffic.peds.size())

func s_drive() -> void:
	var p: NxPlayer = w.pl; p.global_position = w.car.global_position + Vector3(-1.7, .3, 0); p.yaw = -1.2; await wait(.8); await shot("30_carro", 5); await tap("nx_car"); ok(w.driving, "sube al carro"); await wait(.3); var z: Vector3 = w.car.global_position; await hold(["nx_fwd", "nx_left"], .7); free_(["nx_left"]); await hold(["nx_fwd"], 2.3); ok(w.car.kmh() > 15, "conduce a %d km/h" % int(w.car.kmh())); await shot("31_conduce", 6); free_(["nx_fwd"]); await hold(["nx_back"], 2.2); free_(["nx_back"]); ok(w.car.global_position.distance_to(z) > 6, "recorrió %.0f m" % w.car.global_position.distance_to(z)); await tap("nx_car"); await wait(.6); ok(not w.driving and not p.locked, "baja del carro"); await shot("32_baja", 5); await tap("nx_map"); await wait(.2); await shot("33_mapa", 2); await tap("nx_map"); await tap("ui_cancel"); await shot("34_pausa", 2); get_tree().paused = false

func s_mano() -> void:
	var h: NxHuman = w.pl.human; await near_(w.hq.stations[1].pos + Vector3(.2, .05, .7), 0.0); await tap("nx_use"); await wait(5.6); var kb: Vector3 = w.station.kb.global_position; ok(h.mod.hand_now[1].distance_to(kb) < .26, "mano a %.2f m del teclado" % h.mod.hand_now[1].distance_to(kb)); await shot("14_equipo", 5); await wait(2.5); w.board.closed.emit(); await wait(5.2)
	await near_(w.abril.global_position + Vector3(1.25, .05, .5), PI * .4); await tap("nx_use"); await wait(1.7); await shot("17_abril", 6)
