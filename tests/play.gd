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
	var p: NxPlayer = w.pl; await near_(Vector3(-44.4, .5, -224), PI * .5 + .45); p.crouched = true; await wait(2.0); ok(w.mis.guards.size() > 0, "%d vigilantes" % w.mis.guards.size()); await shot("20_repetidor_vigilado", 8); var g: NxGuard = w.mis.guards[0]; await near_(g.global_position + g.human.global_basis * Vector3(.4, .1, -6.0), g.human.rotation.y + PI); p.crouched = false; await wait(.7); ok(g.sense > .15, "el vigilante sospecha (%.2f)" % g.sense); await shot("21_vigilante", 6)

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
	for v in w.rides: v.global_position += Vector3(0, 0, 60) # el robot no sabe rodear su propio carro parqueado
	var p: NxPlayer = w.pl; Input.action_press("nx_fwd"); Input.action_press("nx_sprint"); var laps: Array = w.traffic.cars.filter(func(c: Dictionary) -> bool: return c.has("pts")).map(func(c: Dictionary) -> float: return c.get("s", 0.0))
	for t in [["la caja del Parque Principal", w.city.at([1, 101.8, -79])], ["la puerta de la catedral", Vector3(150.5, .3, -67.5)], ["la Alcaldía", Vector3(200, .3, -130)], ["la estación", Vector3(-13.4, .3, -86)], ["la reja del repetidor", w.city.at([-1, 34.0, -231.0])], ["el taller", w.city.at([1, 2.0, -130])]]:
		var r := NxFaca.route(Vector2(p.global_position.x, p.global_position.z), Vector2(t[1].x, t[1].z)); var ok_ := true; var tot := 0.0; var fr := 0
		for tr in 4:
			if tr > 0: r = NxFaca.route(Vector2(p.global_position.x, p.global_position.z), Vector2(t[1].x, t[1].z)); ok_ = true
			for q in r:
				var last := p.global_position; var stuck := 0; var g := 0; var av := 0; var sd := 1.0
				while Vector2(p.global_position.x, p.global_position.z).distance_to(q) > 1.6 and g < 6000:
					p.yaw = atan2(-(q.x - p.global_position.x), -(q.y - p.global_position.z)) + (1.5 * sd if av > 0 else 0.0); await get_tree().physics_frame; g += 1; fr += 1; av -= 1; if av <= 0 and stuck in [30, 120, 200]: av = 75; sd = -sd if stuck > 30 else sd
					if g % 10 == 0: stuck = stuck + 10 if p.global_position.distance_to(last) < .25 else maxi(0, stuck - 10); tot += p.global_position.distance_to(last); last = p.global_position
					if stuck > 260: break
				if Vector2(p.global_position.x, p.global_position.z).distance_to(q) > 3.0: ok_ = false; print("  atascado en ", p.global_position, " hacia ", q); break
			if ok_: break
		ok(ok_ and p.global_position.y > -.5, "llega caminando a %s: %d m en %d s" % [t[0], int(tot), fr / 60])
		if not ok_: p.global_position = t[1] + Vector3(0, .4, 0)
	free_(["nx_fwd", "nx_sprint"]); var i := 0; var mv := 0
	for c in w.traffic.cars:
		if not c.has("pts"): continue
		if float(c.v) > 1.0 or absf(float(c.get("s", 0.0)) - float(laps[i])) > 60.0: mv += 1
		i += 1
	ok(mv >= w.traffic.cars.filter(func(c: Dictionary) -> bool: return c.has("pts")).size() - 1, "%d carros circulan por el centro" % mv)

func _lane(r: PackedVector2Array, i: int) -> float: # en doble vía se corre a su derecha; en un sentido va al centro
	if i < 1 or r.size() < 2: return 0.0
	var m := (r[i - 1] + r[i]) * .5; for e in NxFaca.town().edges: if int(e[4]) >= 1 and (e[8] as Rect2).grow(1.0).has_point(m): for k in e[6].size() - 1: if Geometry2D.get_closest_point_to_segment(m, e[6][k], e[6][k + 1]).distance_to(m) < .5: return 0.0 if int(e[2]) == 1 else minf(1.6, float(e[3]) * .22)
	return 0.0

func _clear_(c: NxVehicle, f: Vector2, s: float, far: float) -> bool:
	var h := .55 if c.car.two() else 1.15; var sp := c.get_world_3d().direct_space_state
	for e: float in [-h, 0.0, h]: var o := c.global_position + Vector3(-f.y, 0, f.x) * (s + e) + Vector3(0, .75, 0); var q := PhysicsRayQueryParameters3D.create(o, o + Vector3(f.x, 0, f.y) * far); q.exclude = [c.get_rid()]; if not sp.intersect_ray(q).is_empty(): return false
	return true

## Ruta por calzada corrida a la derecha donde hay doble vía.
func _path(c: NxVehicle, g: Vector3) -> PackedVector2Array:
	var r := NxFaca.route(Vector2(c.global_position.x, c.global_position.z), Vector2(g.x, g.z), true); var o := PackedVector2Array()
	for i in r.size():
		var t := (r[mini(i + 1, r.size() - 1)] - r[maxi(i - 1, 0)]).normalized(); o.append(r[i] + (Vector2(-t.y, t.x) * _lane(r, i) if i > 1 and i < r.size() - 2 else Vector2.ZERO))
	return o

## Piloto de prueba: maneja con las mismas teclas del jugador siguiendo la ruta del radar hasta `g`.
func _pilot(g: Vector3, secs: float) -> bool:
	var c: NxVehicle = w.car; var r := _path(c, g); var s := 0.0; var t := 0.0; var still := 0.0; var back := 0.0; var tilt := 0.0; var top := 0.0; var side := 0.0; var dodge := 0.0; var dt := get_physics_process_delta_time(); var plan := 0.0; var rest := 0.0; var keys := ["nx_fwd", "nx_back", "nx_left", "nx_right", "nx_jump"]; var nrep := 0
	while t < secs:
		var p := Vector2(c.global_position.x, c.global_position.z); var v := c.kmh() / 3.6; var gd := p.distance_to(Vector2(g.x, g.z)); if gd < 7.5 and c.kmh() < 3.0: free_(keys); print("     llegó en %d s, %d km/h máx, inclinación máx %.2f, %d recálculos" % [roundi(t), roundi(top), tilt, nrep]); return true
		var L := NxTraffic._len(r); var best := 1e9; var bs := s
		for k in 24: var q := minf(s + k * .8, L); var d := NxTraffic._at(r, q).distance_to(p); if d < best: best = d; bs = q
		s = bs; plan += dt; if best > 7.0 and plan > 5.0: r = _path(c, g); s = 0.0; plan = 0.0; nrep += 1; await get_tree().physics_frame; continue
		var to := NxTraffic._at(r, minf(s + 4.0 + v * .55, L)) - p; if gd < 9.0: to = Vector2(g.x, g.z) - p
		var bend := absf((NxTraffic._at(r, minf(s + 7.0 + v, L)) - NxTraffic._at(r, minf(s + 4.0 + v, L))).angle_to(NxTraffic._at(r, minf(s + 14.0 + v * 1.6, L)) - NxTraffic._at(r, minf(s + 11.0 + v * 1.6, L)))); var f := Vector2(-c.global_basis.z.x, -c.global_basis.z.z).normalized(); dodge = maxf(0.0, dodge - dt)
		if gd > 9.0 and dodge <= .5 and not _clear_(c, f, 0.0, 4.0 + v * 1.0): for q: float in [-1.6, 1.6, -2.6, 2.6, -3.6]: if _clear_(c, f, q, 9.0): side = q; dodge = 1.1; break
		if dodge > 0.0: to = f * 7.0 + Vector2(-f.y, f.x) * side
		var an := f.angle_to(to); free_(keys); var want := 36.0; if absf(an) > .3 or bend > .4: want = 13.0
		if absf(an) > .9: want = 8.0
		if dodge > 0.0: want = minf(want, 12.0)
		if gd < 26.0: want = minf(want, 14.0)
		if gd < 6.5: want = 0.0
		if back > 0.0: back -= dt; Input.action_press("nx_back"); Input.action_press("nx_left" if an > 0.0 else "nx_right")
		else:
			if absf(an) > .03: Input.action_press("nx_right" if an > 0.0 else "nx_left", clampf(absf(an) * 2.2, .1, 1.0))
			if c.kmh() < want: Input.action_press("nx_fwd", .75)
			elif c.kmh() > want + 5.0 or want == 0.0: Input.action_press("nx_jump")
		still = still + dt if c.kmh() < 1.5 else 0.0; if still > 5.0: still = 0.0; back = 2.2
		rest -= dt; if absf(an) > 1.5 and back <= 0.0 and rest <= 0.0 and dodge <= 0.0 and v < 3.0: back = 1.5; rest = 4.2 # vuelta en tres tiempos
		if _arg("traza") != "" and int(t * 60.0) % 240 == 0: print("     t%d pos %s v %.0f ang %.2f s %.0f/%.0f desvío %.1f quiere %.0f esquive %.1f cuidado %.2f" % [int(t), str(p.snapped(Vector2(.1, .1))), c.kmh(), an, s, L, best, want, dodge, w.jobs.care])
		tilt = maxf(tilt, 1.0 - c.global_basis.y.y); top = maxf(top, c.kmh()); t += dt; await get_tree().physics_frame
	free_(keys); print("     no llegó: ", c.global_position, " → ", g); return false

func s_rebusque() -> void: # domicilio en moto y carrera en carro, sin teletransportes durante el servicio
	var p: NxPlayer = w.pl; await wait(1.0); ok(w.rides.size() == 2, "carro y moto junto a la base"); w.jobs.rng.seed = 5; w.jobs.cash = 0
	for k in 2:
		var v: NxVehicle = w.rides[1 - k]; await near_(v.global_position - v.global_basis.x * 1.3 + Vector3(0, .3, 0)); await wait(.4); await tap("nx_car"); await wait(.6); ok(w.driving and w.car == v, "sube a " + ("la moto" if k == 0 else "el carro")); var a0: int = w.jobs.cash
		await tap("nx_job"); await wait(.3); ok(w.jobs.on and w.jobs.stage == 1, "pedido: " + w.jobs.text); var r1: bool = await _pilot(w.jobs.goal, float(_arg("t1", "500"))); await _until(func() -> bool: return w.jobs.stage == 2, 40.0); ok(r1 and w.jobs.stage == 2, "recogido: " + w.jobs.text)
		if not r1: await tap("nx_job"); await tap("nx_car"); continue
		if k == 0: ok(v.car._box != null and v.car._box.visible, "la caja va en la parrilla")
		else: ok(is_instance_valid(w.jobs.pax) and w.jobs.pax.get_parent() == v, "el pasajero va sentado")
		var r2: bool = await _pilot(w.jobs.goal, 600.0); var cz: float = w.jobs.care; await wait(5.0); ok(r2 and w.jobs.cash > a0, "cobró %s (cuidado %d %%)" % [NxJobs.pesos(int(w.jobs.cash) - a0), roundi(cz * 100)]); await tap("nx_job"); await wait(7.0); ok(not NxOficios.known().is_empty() and NxOficios.pending(k == 1) != ("t2" if k == 1 else "t1"), "testimonio en el cuaderno: %s" % [NxOficios.known()]); ok(not w.jobs.on, "termina el turno"); await tap("nx_car"); await wait(.3); ok(not w.driving and w.pl.human.mount.is_empty(), "se baja")

func _cam(pos: Vector3, look: Vector3) -> void: w.pl.focus = {"pos": pos, "look": look}; w.pl._w = 1.0

func s_vida() -> void: # la ciudad viva: ventas, perros, tráfico, moto y domicilio
	var c: NxFaca = w.city; var p: NxPlayer = w.pl; w.help.visible = false; p.locked = true; var best: Array = []; var bd := 1e9
	await near_(Vector3(140, .4, -96)); c.prepare(p.global_position, 50.0); await wait(3.0)
	for s in c.stands(): var d := (s[0] as Vector3).distance_to(p.global_position); if d < bd: bd = d; best = s
	var o: Vector3 = best[0]; var b := Basis(Vector3.UP, float(best[1])); await near_(o + b * Vector3(.9, .25, 1.5)); p.human.rotation.y = float(best[1]) + .4; await wait(2.0); _cam(o + b * Vector3(3.6, 1.55, 3.4), o + b * Vector3(-.3, .9, 0)); await wait(.3); await shot("v_venta")
	if _arg("parte") == "venta": return
	var n := 0
	for s in c.stands(): if n < (0 if _arg("parte") == "perro" else 3) and s[0] != o and int(s[2]) != int(best[2]): n += 1; var q: Vector3 = s[0]; var e := Basis(Vector3.UP, float(s[1])); await near_(q + e * Vector3(5, .3, 1.2)); await wait(1.6); _cam(q + e * Vector3(3.2, 1.6, 3.6), q + Vector3(0, .9, 0)); await wait(.2); await shot("v_venta%d" % n)
	var g: NxDog = w.traffic.dogs[0].op; g.position = p.global_position + Vector3(2, -.1, 1); await wait(3.0); _cam(g.global_position + Vector3(1.8, .9, 1.9), g.global_position + Vector3(0, .35, 0)); await shot("v_perro")
	if _arg("parte") == "perro": return
	for m in ["moto_trabajo", "buseta", "intermunicipal", "bicicleta", "taxi_base", "camion_reparto"]:
		var t: Dictionary = {}; for q in w.traffic.cars: if (q.vis as NxCar).model == m and q.node.visible: t = q
		if t.is_empty(): print("sin ", m); continue
		await near_(t.node.global_position + t.node.global_basis.x * 9.0 + Vector3(0, .5, 0)); await wait(.6); var x: Node3D = t.node; var L := float(t.sp.len); var f := -x.global_basis.z; _cam(x.global_position + f * (L * .62 + 2.6) + x.global_basis.x * (1.7 + L * .3) + Vector3(0, 1.75, 0), x.global_position + Vector3(0, .95, 0)); await get_tree().process_frame; await shot("v_" + m, 2)
	p.focus = null; p.locked = false; var v: NxVehicle = w.rides[1]; await near_(v.global_position - v.global_basis.x * 1.3 + Vector3(0, .3, 0)); await wait(1.0); await shot("v_moto_parqueada"); await tap("nx_car"); await wait(.8); w.jobs.rng.seed = 5; await tap("nx_job"); await wait(1.0); await hold(["nx_fwd"], 2.6); await shot("v_moto"); free_(["nx_fwd"]); w.jobs._go(); await wait(.6); v.car.box(true); await hold(["nx_fwd"], 1.2); await shot("v_domicilio"); free_(["nx_fwd"]); await tap("nx_map"); await wait(.8); await shot("v_mapa"); await tap("nx_map")

func s_fuga() -> void: # memoria con partes apagadas: quita=perros,vendedores,motos,carros,gente
	var q := _arg("quita"); if "perros" in q: for g in w.traffic.dogs: g.op.queue_free()
	if "perros" in q: w.traffic.dogs.clear()
	if "vendedores" in q: for s in w.traffic.sellers: s.op.queue_free()
	if "vendedores" in q: w.traffic.sellers.clear()
	if "motos" in q: for c in w.traffic.cars.duplicate(): if (c.vis as NxCar).two(): w.traffic.cars.erase(c); c.node.queue_free()
	if "carros" in q: for c in w.traffic.cars.duplicate(): w.traffic.cars.erase(c); c.node.queue_free()
	if "gente" in q: for c in w.traffic.peds: c.op.queue_free()
	if "gente" in q: w.traffic.peds.clear()
	if "mapa" in q: w.radar.queue_free(); w.radar = null
	if "dibuja" in q:
		for i in 14:
			for k in 5: await get_tree().process_frame
			var f := FileAccess.open("/proc/self/statm", FileAccess.READ); print("PASS dibujado ", i * 5, " cuadros, RSS ", int(f.get_line().split(" ")[1]) / 256, " MB, t ", Time.get_ticks_msec() / 1000)
		return
	for i in 9: await wait(2.0); print("PASS mem ", OS.get_static_memory_usage() / 1048576, " vram ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576, " tex ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, " t ", Time.get_ticks_msec() / 1000)

func _walk(g: Vector3, secs: float) -> float: # camina con las teclas hacia un punto
	var p: NxPlayer = w.pl; Input.action_press("nx_fwd")
	for i in int(secs * 60.0): p.yaw = atan2(-(g.x - p.global_position.x), -(g.z - p.global_position.z)); await get_tree().physics_frame; if NxMission._flat(p.global_position, g) < 1.6: break
	Input.action_release("nx_fwd"); return NxMission._flat(p.global_position, g)

func s_oficios() -> void: # mision=f2:1
	var p: NxPlayer = w.pl; var m: NxMission = w.mis; var o: NxOficios = w.ofi; await wait(2.0); ok(w._vline != "" or not w._vq.is_empty(), "suena la voz del objetivo: " + w._vline); ok(m.guards.size() == 2, "dos vigilantes sin testimonios"); var cab: Vector3 = m.goal
	await near_(Vector3(-17, .3, -262)); await wait(.5); ok(w.mhint2.begins_with("B:") or w.hint.text.begins_with("B:"), "ofrece llamar a los bomberos: " + w.hint.text); await tap("nx_call"); await wait(1.0); ok(o._call == 1 and is_instance_valid(o.truck), "el camión sale")
	p.global_position = Vector3(-76, .3, -266.5); p.crouched = true
	for i in 60 * 40:
		if o._call == 2: break
		await get_tree().physics_frame
	ok(o._call == 2, "el camión llega a %s con %d bomberos" % [o.truck.global_position.snappedf(.1), o.crew.size()])
	for i in 60 * 34:
		if m.guards.all(func(g: NxGuard) -> bool: return g.global_position.distance_to(cab) > 32.0): break
		await get_tree().physics_frame
	var ds := m.guards.map(func(g: NxGuard) -> int: return int(g.global_position.distance_to(cab))); ok(ds.all(func(q: int) -> bool: return q > 30), "los hombres se alejan del gabinete: %s m, quedan %d s" % [ds, int(o._left)])
	for i in 60 * 75:
		if m.guards.all(func(g: NxGuard) -> bool: return g.state == NxGuard.PATROL): break
		await get_tree().physics_frame
	ok(m.guards.all(func(g: NxGuard) -> bool: return g.state == NxGuard.PATROL and g.global_position.distance_to(cab) < 40.0), "vuelven a su ronda: %s" % [m.guards.map(func(g: NxGuard) -> int: return int(g.global_position.distance_to(cab)))])
	Campaign.flags.append("testimonio:t1"); Campaign.flags.append("testimonio:t2"); m.start(); m._clear(); m.start(); await wait(1.0); ok(m.guards.size() == 1, "con el testimonio del turno queda %d vigilante" % m.guards.size())
	await near_(NxOficios.BACK[0]); await wait(.6); ok(w.near.has("t") and "reja" in str(w.near.t.text), "la reja de atrás responde"); await tap("nx_use"); await wait(5.0); ok(NxMission._flat(p.global_position, NxOficios.BACK[1]) < 2.0, "entra por atrás"); for g in m.guards: g.set_physics_process(false)
	var q := await _walk(cab, 14.0); ok(q < 2.4, "llega caminando al gabinete desde atrás: a %.1f m" % q); for g in m.guards: g.set_physics_process(true)
	await near_(o.patrol.global_position + Vector3(-3.4, .4, 2)); var g0: NxGuard = m.guards[0]; g0.global_position = p.global_position + Vector3(-5, .2, 9); g0.state = NxGuard.CHASE; g0.sense = 1.0; g0._last = p.global_position; await wait(.5); ok(g0.state == NxGuard.RETREAT, "junto a la patrulla desisten")
	g0.queue_free(); m.guards.clear(); w.jobs.cash = 60000; var c: Dictionary = {}; await wait(6.0)
	for x in w.traffic.cars: if x.vis.model == "taxi_base" and x.node.global_position.y > -1.0: c = x
	ok(not c.is_empty(), "circula un taxi")
	if not c.is_empty():
		for i in 10:
			if w.hint.text.begins_with("T:"): break
			p.global_position = c.node.global_position + c.node.global_basis.x * 4.5 + Vector3(0, .4, 0); p.velocity = Vector3.ZERO; await wait(.2)
		if not w.hint.text.begins_with("T:"): print("dbg taxi: ", w.hint.text, " | ", w.mhint, " d ", c.node.global_position.distance_to(w.me()), " visible ", c.node.visible, " guardias ", w.mis.guards.map(func(g: Variant) -> Variant: return g.state if is_instance_valid(g) else -1))
		await tap("nx_taxi"); await wait(3.0); ok(not o._cab.is_empty(), "el taxi para"); p.global_position = c.node.global_position + c.node.global_basis.x * 2.6 + Vector3(0, .4, 0); await wait(.4); var h: String = w.hint.text; await tap("nx_taxi"); await wait(5.0); ok(w.jobs.cash < 60000 and NxMission._flat(p.global_position, m.goal) < 95.0, "%s: queda a %d m del objetivo, paga %s" % [h, int(NxMission._flat(p.global_position, m.goal)), NxJobs.pesos(60000 - int(w.jobs.cash))])
	w.jobs.cash = 20000; await near_(w.rides[0].global_position + Vector3(-2, .3, 0)); await tap("nx_car"); await wait(.5); w.car.global_position = o.patrol.global_position + Vector3(6, .4, 30); w.car.global_rotation = Vector3.ZERO; await wait(.6); o._v = Vector3(0, 0, -12); await wait(.2); ok(int(w.jobs.cash) == 14000 or o._fine > 0.0, "choque junto a la patrulla: comparendo, quedan " + NxJobs.pesos(w.jobs.cash))

func s_choque() -> void: # qué hay alrededor de x,z: en=91.9;-112.6
	var a := _arg("en").split_floats(";"); await near_(Vector3(a[0], .4, a[1])); await wait(1.0); var sp: PhysicsDirectSpaceState3D = w.pl.get_world_3d().direct_space_state
	for k in 16: var d := Vector3(cos(TAU * k / 16), 0, sin(TAU * k / 16)); var o := Vector3(a[0], .55, a[1]); var q := PhysicsRayQueryParameters3D.create(o, o + d * 3.0, 1 | 4); q.exclude = [w.pl.get_rid()]; var r := sp.intersect_ray(q); if not r.is_empty(): print("PASS ", d.snappedf(.01), " ", r.position.snappedf(.01), " ", r.collider.get_path().get_concatenated_names().right(60), " shape ", r.shape)

## Los tres encargos de la calle, de punta a punta, con las mismas teclas del jugador. Con c4 en el taller: city=base_facatativa script=notaria
func _until(f: Callable, s := 20.0) -> bool:
	for i in int(s * 4.0):
		if f.call(): return true
		await wait(.25)
	return f.call()

func _talk_all() -> void:
	for i in 14:
		if w._dlg.is_empty(): return
		await tap("nx_use"); await wait(.1)

func _contract(id: String, pick: int) -> void:
	var c: Dictionary = w.ctr._list.filter(func(x: Dictionary) -> bool: return x.id == id)[0]; ok(NxContratos.is_open(c), id + ": abierto"); var cash0: int = w.jobs.cash if w.jobs else NxJobs.saved()
	for n in c.steps.size():
		var s: Dictionary = c.steps[n]; var p: Vector3 = w.ctr._pos(c, s)
		if w.city: (w.city as NxFaca).prepare(p, 60.0)
		await near_(p + Vector3(.2, .5, 1.5 if w.city == null or id == "c3" else 1.4)); if s.has("who"): ok(await _until(func() -> bool: return w.ctr.npcs.has(s.who), 25.0), "%s paso %d: %s está" % [id, n, s.who])
		p = w.ctr._pos(c, s); await near_(p + (Vector3(1.3, .4, .3) if s.has("who") else Vector3(.3, .4, .6))); await wait(.6); var d := NxMission._flat(w.me(), p); ok(not w.near.is_empty() and w.hint.text.begins_with("E: "), "%s paso %d: se puede usar a %.1f m, «%s»" % [id, n, d, w.hint.text])
		if _arg("foto") == "%s%d" % [id, n]:
			var fv := _arg("cam", "3.4;1.7;5.5;0;1.1;0").split_floats(";"); p = w.ctr._pos(c, s); _cam(p + Vector3(fv[0], fv[1], fv[2]), p + Vector3(fv[3], fv[4], fv[5])); await wait(1.6); await shot("contrato_%s_%d" % [id, n]); return
		await tap("nx_use"); await wait(.2)
		match str(s.k):
			"talk": ok(not w._dlg.is_empty() and w.say.text != "", "%s paso %d: diálogo «%s: %s»" % [id, n, w.say_name.text, w.say.text.left(40)]); await _talk_all()
			"use": await wait(6.0)
			"gadget":
				ok(w._mini is NxGadget, "%s paso %d: abre %s" % [id, n, s.gadget]); if not (w._mini is NxGadget): return
				await tap("ui_cancel"); await wait(.3); ok(w._mini == null and NxContratos.step(id) == n, "%s paso %d: Esc lo deja para después" % [id, n]); await wait(.3); await tap("nx_use"); await wait(.3)
				var k := 0; while w._mini != null and k < 200: k += 1; (w._mini as NxGadget).solve(); await wait(.25)
			"ask":
				ok(w._choice != null, "%s: pide decidir" % id); if w._choice == null: return
				var b := w._choice.find_child("Op_%d" % pick, true, false) as Button; b.pressed.emit(); await wait(.3); await _talk_all()
		await wait(.4); ok(NxContratos.step(id) == n + 1 or NxContratos.done(id) != "", "%s paso %d: cerrado" % [id, n])
	var o := NxContratos.option(c); var now: int = w.jobs.cash if w.jobs else NxJobs.saved(); ok(o.id == c.steps[-1].options[pick].id and now - cash0 == int(o.pay), "%s: decisión «%s» escrita y pago de %s" % [id, o.get("id", ""), NxJobs.pesos(now - cash0)])

func s_contratos() -> void:
	Campaign.evidence.append({"id": "f1", "city": "facatativa", "title": "", "text": ""}); NxContratos.act = ""; var L: Array = w.ctr._list; ok(NxContratos.is_open(L[0]) and NxContratos.is_open(L[1]) and not NxContratos.is_open(L[2]) and not NxContratos.is_open(L[3]), "al cerrar la misión 1 se abren dos encargos")
	var only := _arg("solo"); if only in ["", "c1"]: await _contract("c1", 0)
	if only in ["", "c2"]: await _contract("c2", 0)
	if only == "c3": Campaign.flags.append("contrato:c1:nombre")
	if only in ["", "c3"]: await _contract("c3", 1)
	if only == "": ok(NxContratos.trust() == 5, "confianza del pueblo %d" % NxContratos.trust()); ok(NxContratos.is_open(L[3]), "se abre el encargo del taller"); await wait(.5); ok(w.ctr.marks().size() == 1, "el mapa manda al taller")

func s_notaria() -> void: Campaign.flags.append_array(["contrato:c1:nombre", "contrato:c2:alaire"]); await _contract("c4", 0)

func s_trazos() -> void: # rutas calculadas, sin caminar
	for q in [[Vector2(200, -130), Vector2(-13.4, -86)], [Vector2(101.8, -79), Vector2(-44, -96)], [Vector2(9, -130), Vector2(-161, -164)], [Vector2(-161, -164), Vector2(-179.6, -263)]]: print("dbg ", q, " -> ", NxFaca.route(q[0], q[1]))
