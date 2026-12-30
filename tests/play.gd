extends Node
## Piloto automático: abre la partida real, pulsa las mismas acciones que un jugador y guarda capturas del juego en marcha.
## -- city=<id> script=<nombre> [hour=] [w=clima]
var w: Node
var out := "/home/claude/shots/play/"
var user := "user://shots/"
var fails := 0

func _ready() -> void: DirAccess.make_dir_recursive_absolute(user); _go.call_deferred()

func NxCity_of(x: String) -> String: return "bogota" if x == "hq" else (x.substr(5) if x.begins_with("base_") else x)

func _arg(k: String, d := "") -> String:
	for a in OS.get_cmdline_user_args(): if a.begins_with(k + "="): return a.substr(k.length() + 1)
	return d

func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: fails += 1

func wait(s: float) -> void: # avanza el juego sin dibujar la escena 3D
	var vp := get_viewport(); vp.disable_3d = true; w.refl.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for i in int(s * 30.0): await get_tree().process_frame
	vp.disable_3d = false; w.refl.set_quality(w.refl.scale)

func shot(n: String, fr := 4) -> void:
	fr = mini(fr, 4)
	for i in fr: await get_tree().process_frame
	await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); im.save_png(user + n + ".png"); if DirAccess.dir_exists_absolute(out): im.save_jpg(out + n + ".jpg", .93); print("captura ", n, "  ", Time.get_ticks_msec() / 1000, " s")

func hold(acts: Array, s: float) -> void:
	for a in acts: Input.action_press(a)
	await wait(s)

func free_(acts: Array) -> void: for a in acts: Input.action_release(a)

func tap(a: String) -> void: var e := InputEventAction.new(); e.action = a; e.pressed = true; Input.parse_input_event(e); await get_tree().process_frame; e = InputEventAction.new(); e.action = a; Input.parse_input_event(e); await get_tree().process_frame

func _go() -> void:
	Campaign.persist = false; Story.quality = int(_arg("q", "2")); Story.hour = float(_arg("hour", str(NxCity.CITIES[NxCity_of(Story.city)].hour))); w = load("res://scenes/world.tscn").instantiate(); get_parent().add_child(w); await get_tree().process_frame
	if w.atm and _arg("w") != "": w.atm.set_weather(_arg("w")); w.atm.now = (NxAtmosphere.WEATHER[_arg("w")] as Dictionary).duplicate()
	w._age = 20.0; await wait(1.5); await call("s_" + _arg("script", "walk")); print("RESULTADO ", "TODO PASA" if fails == 0 else "%d FALLAS" % fails); 
	if "sin_msaa" in OS.get_cmdline_user_args(): OS.kill(OS.get_process_id()) # entorno sin GPU: no esperar a la cola de shaders
	get_tree().quit()

func near_(p: Vector3, yaw := 0.0) -> void: w.pl.global_position = p; w.pl.velocity = Vector3.ZERO; w.pl.yaw = yaw; w.pl.human.rotation.y = yaw; await wait(.3)

func fps(tag: String) -> void: # tiempo real de cuadro con el render activo
	var t := Time.get_ticks_usec()
	for i in 6: await get_tree().process_frame
	await RenderingServer.frame_post_draw; print("captura medida ", tag, ": %.0f ms por cuadro, %d dibujos, %.1f M primitivas" % [(Time.get_ticks_usec() - t) / 6000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6])

func body_shots(pre: String, at: Vector3, yaw: float) -> void:
	var p: NxPlayer = w.pl; var h := p.human; await near_(at, yaw); p.locked = true; var f := Basis(Vector3.UP, yaw) * Vector3(0, 0, -1); var s := Basis(Vector3.UP, yaw) * Vector3(1, 0, 0); var o := p.global_position
	p.focus = {"pos": o + f * .72 + s * .22 + Vector3(0, 1.66, 0), "look": o + Vector3(0, 1.60, 0)}; await wait(1.4); await shot(pre + "rostro", 6)
	var hand := h.skel.global_transform * h.skel.get_bone_global_pose(h.skel.find_bone("Bip01 R Hand")).origin; p.focus = {"pos": hand + f * .52 + s * .18 + Vector3(0, .14, 0), "look": hand + Vector3(0, .02, 0)}; await wait(1.2); await shot(pre + "manos", 6)
	p.focus = {"pos": o + f * 2.7 + s * .9 + Vector3(0, 1.2, 0), "look": o + Vector3(0, .95, 0)}; await wait(1.2); await shot(pre + "cuerpo", 6); p.focus = null; p.locked = false; await wait(1.0)

func s_base() -> void:
	var p: NxPlayer = w.pl; p.yaw = .25; p.pitch = -.08; Story.cam_dist = 2.6; await wait(.4); await shot("01_inicio_taller", 6); await fps("taller"); await body_shots("02_", Vector3(1.6, .05, .9), PI * .86)
	var b: Vector3 = w.spot("banco"); await near_(b + Vector3(.1, .05, .15), 0.0); ok(not w.near.is_empty() and w.near.t.has("m"), "aparece la acción de misión"); await shot("03_banco", 5); await tap("nx_use"); await wait(.5); ok(w._mini != null, "se abre el instrumento"); await shot("04_instrumento", 3); w._mini.solve(); await wait(3.2); ok(Campaign.oi == 1, "el objetivo se cierra"); await tap("nx_map"); await wait(.4); await shot("05_mapa_colombia_bloqueos", 3); w.nation.sel = "cartagena"; await shot("06_mapa_ciudad_bloqueada", 3); await tap("nx_map")

func s_calle() -> void:
	var p: NxPlayer = w.pl; var n := _arg("city"); p.pitch = -.04; Story.cam_dist = 2.9; await wait(.5); await shot(n + "_1_llegada", 8); await fps(n); p.yaw = float(_arg("yaw", "0.0")); await hold(["nx_fwd"], 2.0); ok(absf(p.human.speed - 1.4) < .3, "camina a %.2f m/s" % p.human.speed); await shot(n + "_2_camina", 6); await hold(["nx_fwd", "nx_sprint"], 2.2); ok(p.human.speed > 4.6, "sprint a %.2f m/s" % p.human.speed); await shot(n + "_3_sprint", 5); free_(["nx_fwd", "nx_sprint"]); await wait(.5)
	var mv := 0
	for c in w.traffic.cars: if c.v > 1.0: mv += 1
	ok(mv > 0, "%d de %d carros en marcha" % [mv, w.traffic.cars.size()]); ok(w.traffic.peds.size() > 5, "%d peatones" % w.traffic.peds.size())

func s_extra() -> void: # vistas de cada ciudad: extra=nombre;lado,desde_borde,z;yaw;pitch|...
	for q in _arg("extra").split("|"):
		var a := q.split(";"); var c := a[1].split_floats(","); await near_(w.city.at([c[0], c[1], c[2]], .3), float(a[2])); w.pl.pitch = float(a[3]); Story.cam_dist = 2.9; await wait(float(a[4]) if a.size() > 4 else .8); await shot(_arg("city") + "_" + a[0], 8)

func s_sigilo() -> void:
	var p: NxPlayer = w.pl; await near_(Vector3(-27.5, .5, -298), PI * .5 + .45); p.crouched = true; await wait(2.0); ok(w.mis.guards.size() > 0, "%d vigilantes" % w.mis.guards.size()); await shot("20_repetidor_vigilado", 8); var g: NxGuard = w.mis.guards[0]; await near_(g.global_position + g.human.global_basis * Vector3(.4, .1, -6.0), g.human.rotation.y + PI); p.crouched = false; await wait(.7); ok(g.sense > .15, "el vigilante sospecha (%.2f)" % g.sense); await shot("21_vigilante", 6)

func s_drive() -> void:
	var p: NxPlayer = w.pl; p.global_position = w.car.global_position + Vector3(-1.9, .3, .4); p.yaw = -1.0; await wait(.8); await shot("30_carro", 6); await tap("nx_car"); ok(w.driving, "sube al carro"); w.car.global_position = Vector3(w.city.hw * .3, .5, w.car.global_position.z - 6.0); await wait(.6); var z: Vector3 = w.car.global_position; await hold(["nx_fwd"], 2.6); ok(w.car.kmh() > 15, "conduce a %d km/h" % int(w.car.kmh())); await shot("31_conduce", 6); free_(["nx_fwd"]); await hold(["nx_back"], 2.2); free_(["nx_back"]); ok(w.car.global_position.distance_to(z) > 6, "recorrió %.0f m" % w.car.global_position.distance_to(z)); await tap("nx_car"); await wait(.6); ok(not w.driving and not p.locked, "baja del carro"); await tap("nx_map"); await wait(.3); w._tab(false); await shot("33_mapa_ciudad", 3); await tap("nx_map")

func s_trafico() -> void: # primer plano del tráfico
	var best: Dictionary = {}; await wait(2.0)
	for c in w.traffic.cars: if best.is_empty() or (c.node.global_position as Vector3).distance_to(w.pl.global_position) < (best.node.global_position as Vector3).distance_to(w.pl.global_position): best = c
	var n: Node3D = best.node; best.max = 0.0; await wait(3.0); w.pl.locked = true; var f := -n.global_basis.z; var s := n.global_basis.x; w.pl.focus = {"pos": n.global_position + f * 4.2 + s * 2.3 + Vector3(0, 1.15, 0), "look": n.global_position + Vector3(0, .7, 0) + f * .6}; await wait(1.4); await shot(_arg("city") + "_trafico_cerca", 8); w.pl.focus = {"pos": n.global_position - f * 3.6 + s * 2.4 + Vector3(0, 1.2, 0), "look": n.global_position + Vector3(0, .8, 0)}; await wait(1.2); await shot(_arg("city") + "_trafico_detras", 8)

func s_hq() -> void:
	var p: NxPlayer = w.pl; p.yaw = .1; p.pitch = -.05; Story.cam_dist = 2.8; await wait(.6); await shot("10_cuartel", 6); await fps("cuartel"); p.global_position = Vector3(-9.2, .05, 7.6); p.yaw = -.75; await wait(.6); await shot("11_cuartel_lado", 6); await near_(w.hq.stations[1].pos + Vector3(.2, .05, .7), 0.0); await tap("nx_use"); await wait(4.9); ok(p.human.seat == "idle", "queda sentado"); await wait(.8); await shot("12_equipo", 5); await wait(1.8); ok(w.board != null, "el tablero se abre"); w.board.closed.emit(); await wait(5.4)
	await near_(w.abril.global_position + Vector3(1.25, .05, .5), PI * .4); await tap("nx_use"); ok(w.say.text != "", "Abril responde: " + w.say.text); await wait(1.7); await shot("13_abril", 6)

func s_bogota() -> void:
	await s_calle(); await s_trafico()


func s_alta() -> void: # calidad alta: SDFGI, MSAA y desenfoque activos
	await wait(.6); await shot(_arg("n", "arranque") + "_" + _arg("city"), 6); var h: PhysicsDirectSpaceState3D = w.get_viewport().world_3d.direct_space_state; var q := PhysicsRayQueryParameters3D.create(w.pl.global_position + Vector3(0, 1.5, 0), w.pl.cam.global_position, 1); q.exclude = [w.pl.get_rid()]; ok(h.intersect_ray(q).is_empty(), "la cámara de arranque queda dentro del espacio (%.1f m)" % w.pl.global_position.distance_to(w.pl.cam.global_position))

func s_ruta() -> void: # camina sin teletransportes por las vías reales; se ejecuta sin pantalla
	var p: NxPlayer = w.pl; Input.action_press("nx_fwd"); Input.action_press("nx_sprint"); var laps: Array = w.traffic.cars.filter(func(c: Dictionary) -> bool: return c.has("s")).map(func(c: Dictionary) -> float: return c.s)
	for t in [["la caja del Parque Principal", w.city.at([1, 101.8, -79])], ["la puerta de la catedral", Vector3(150.5, .3, -67.5)], ["la Alcaldía", Vector3(200, .3, -130)], ["el andén de la estación", Vector3(-17.5, .3, -60)], ["la reja del repetidor", w.city.at([-1, 17.0, -304.0])], ["el taller", w.city.at([1, 2.0, -130])]]:
		var r := NxFaca.route(Vector2(p.global_position.x, p.global_position.z), Vector2(t[1].x, t[1].z)); var ok_ := true; var tot := 0.0; var fr := 0
		for q in r:
			var last := p.global_position; var stuck := 0; var g := 0
			while Vector2(p.global_position.x, p.global_position.z).distance_to(q) > 1.6 and g < 6000:
				p.yaw = atan2(-(q.x - p.global_position.x), -(q.y - p.global_position.z)) + (.9 if stuck > 40 and stuck < 90 else (-.9 if stuck >= 90 else 0.0)); await get_tree().physics_frame; g += 1; fr += 1
				if g % 10 == 0: stuck = stuck + 10 if p.global_position.distance_to(last) < .25 else maxi(0, stuck - 10); tot += p.global_position.distance_to(last); last = p.global_position
				if stuck > 260: break
			if Vector2(p.global_position.x, p.global_position.z).distance_to(q) > 3.0: ok_ = false; print("  atascado en ", p.global_position, " hacia ", q); break
		ok(ok_ and p.global_position.y > -.5, "llega caminando a %s: %d m en %d s" % [t[0], int(tot), fr / 60])
		if not ok_: p.global_position = t[1] + Vector3(0, .4, 0)
	free_(["nx_fwd", "nx_sprint"]); var i := 0; var mv := 0
	for c in w.traffic.cars:
		if not c.has("s"): continue
		if float(c.v) > 1.0 or absf(float(c.s) - float(laps[i])) > 60.0: mv += 1
		i += 1
	ok(mv >= w.traffic.cars.filter(func(c: Dictionary) -> bool: return c.has("s")).size() - 1, "%d carros circulan por el centro" % mv)
