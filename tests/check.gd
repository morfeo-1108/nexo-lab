extends Node
## Verificación: historia ↔ contratos, campaña, 6 ciudades, recursos reales y lógica original. Sale con código 1 si algo falla.
var bad := 0
func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m)
	if not c: bad += 1

func _ready() -> void: _run.call_deferred()

func _run() -> void:
	var story: Node = get_tree().root.get_node("Story"); var d: Dictionary = story.data; var ids: Array = []; var mins: Array = []; var board: GDScript = load("res://scripts/nexolab.gd")
	for c in d.campaigns: for m in c.missions: ids.append(m.id); mins.append(int(m.minute))
	var mids: Array = []; for m in board.MISSIONS: mids.append(m.id)
	ok(mids.size() == 25 and ids.size() == 25, "25 contratos en el tablero y 25 en la historia")
	var miss := mids.filter(func(x: String) -> bool: return x not in ids); ok(miss.is_empty(), "cada contrato pertenece a una campaña %s" % str(miss)); var u := {}; for x in ids: u[x] = 1
	ok(u.size() == 25, "ningún contrato repetido"); var um := {}; for x in mins: um[x] = 1
	ok(um.size() == 25 and mins.min() == 0 and mins.max() == 47, "25 minutos únicos entre 0 y 47")
	ok(story.clock(0) == "23:12" and story.clock(47) == "23:59", "reloj 23:12 a 23:59"); ok(d.campaigns.all(func(c: Dictionary) -> bool: return NxCity.CITIES.has(c.env)), "cada campaña tiene ciudad construida")
	var prev := -1.0; var fine := true
	for b in d.intro: fine = fine and b.a >= prev and b.b > b.a; prev = b.b
	ok(fine, "textos del intro sin solaparse"); var trust := {}; for m in board.MISSIONS: trust[m.id] = m.trust
	for c in d.campaigns: var last := -1; var asc := true; for m in c.missions: asc = asc and trust[m.id] >= last; last = trust[m.id]
	var W: Dictionary = NxCity.WORLD; var kinds := ["goto", "interact", "scan", "tune", "trace", "cut", "match", "evade", "base", "leave", "drive", "talk", "npc", "npcstreet", "tail", "tailcar", "chase", "pursue", "choice"]; var bad_k: Array = []; var seen := {}
	for r in W.regions: for m in r.missions: for q in m.objectives: if q.kind not in kinds: bad_k.append(q.kind)
	for r in W.regions: for m in r.missions: seen[m.contract] = 1
	ok(W.regions.size() == 6 and W.order[0] == "facatativa" and W.order[5] == "santa_marta", "seis regiones en orden, de Facatativá a Santa Marta"); ok(bad_k.is_empty(), "todos los objetivos tienen un tipo jugable"); ok(seen.size() == 18 and seen.keys().all(func(x: String) -> bool: return x in mids), "18 misiones enlazadas a contratos distintos")
	var cp: Node = get_tree().root.get_node("Campaign"); cp.persist = false; cp.reset(); ok(cp.unlocked("facatativa") and not cp.unlocked("bogota") and not cp.unlocked("santa_marta"), "al empezar solo está abierta Facatativá"); ok(cp.requirement("bogota").contains("Canal a la capital"), "Bogotá dice qué falta: " + cp.requirement("bogota"))
	for id in NxCity.CITIES:
		var t0 := Time.get_ticks_msec(); var c := NxCity.make(id, true); get_tree().root.add_child(c); await get_tree().process_frame; var mm := c.find_children("*", "MultiMeshInstance3D", true, false); var inst := 0
		for n in mm: inst += (n as MultiMeshInstance3D).multimesh.instance_count
		var walls := c.find_children("*", "StaticBody3D", true, false).size(); ok(inst > 1500 and walls > 40, "%s: %d piezas reales en %d grupos, %d colisionadores, %d ms" % [id, inst, mm.size(), walls, Time.get_ticks_msec() - t0])
		if id == "bogota":
			var o := NxHuman.new(); get_tree().root.add_child(o); o.speed = 1.4
			for i in 60: await get_tree().process_frame
			var ft := o.skel.find_bone("Bip01 L Foot"); var a := o.skel.get_bone_global_pose(ft).origin; var mv := 0.0
			var tm := Time.get_ticks_msec()
			while Time.get_ticks_msec() - tm < 1000: await get_tree().process_frame; mv = maxf(mv, a.distance_to(o.skel.get_bone_global_pose(ft).origin))
			ok(o.skel.get_bone_count() == 81 and o.head.mesh.get_blend_shape_count() == 21, "humano de 81 huesos y 21 formas faciales"); ok(mv > .15, "la captura mueve los pies (%.2f m)" % mv); ok(c.gate.max_stretch() < 1.4, "polisombra estable (%.2f)" % c.gate.max_stretch()); o.free()
		c.free()
	for m in NxCar.MODELS: var k := NxCar.new(m); get_tree().root.add_child(k); ok(k.wheels.size() == 4 and k.body.mesh.get_surface_count() >= 8, "%s: carrocería de %d materiales y 4 ruedas independientes" % [m, k.body.mesh.get_surface_count()]); k.free()
	var miss_f: Array = []
	for l in FileAccess.get_file_as_string("res://assets/LICENSES.md").split("\n"): if l.contains("| falta |") or l.contains("| incompleto |"): miss_f.append(l)
	ok(miss_f.is_empty(), "todos los recursos listados están verificados")
	var e := NxEnv.city(NxCity.CITIES.bogota); ok(e.fog_enabled, "niebla de respaldo activa (la volumétrica exige Forward+)")
	var rf := NxPlanarReflector.new(); get_tree().root.add_child(rf); await get_tree().process_frame; var t := Transform3D(Basis.from_euler(Vector3(-.3, .8, 0)), Vector3(2, 3, 4)); var mt := NxPlanarReflector.mirror(t, 0.0); ok(mt.origin.is_equal_approx(Vector3(2, -3, 4)) and mt.basis.determinant() > .99, "cámara espejo válida")
	var p := Vector3(-3, 0, -9); var v0 := t.affine_inverse() * p; var v1 := mt.affine_inverse() * p; ok(v1.is_equal_approx(Vector3(-v0.x, v0.y, v0.z)), "un punto del suelo coincide en ambas cámaras")
	var r := NxRain.new(); get_tree().root.add_child(r); ok(r.drops.amount >= 3000 and r.splashes.amount > 0, "lluvia: %d gotas y %d salpicaduras" % [r.drops.amount, r.splashes.amount])
	var b: Node = load("res://scenes/nexo_lab.tscn").instantiate(); get_tree().root.add_child(b); await get_tree().process_frame
	var runs := b.find_children("*", "Button", true, false).filter(func(x: Button) -> bool: return x.text.begins_with("EJECUTAR") or x.text.begins_with("NUEVO")); ok(runs.size() == 1, "un solo panel de contrato (el original apilaba 25)")
	b.authorization_checkbox.button_pressed = true
	for q in [["192.168.56.10", "192.168.56.0/24", 22, true], ["8.8.8.8", "8.8.8.0/24", 53, false], ["192.168.57.10", "192.168.56.0/24", 22, false], ["192.168.56.255", "192.168.56.0/24", 22, false], ["192.168.56.10", "192.168.56.0/24", 23, false]]: ok(b._validate_surveillance(q[0], q[1], q[2]).ok == q[3], "alcance %s en %s:%d → %s" % q)
	for i in 25: b._select_mission(i)
	ok(b.run_button.disabled, "un contrato sin adaptador no se puede ejecutar")
	# contrato real contra un servicio local en 127.0.0.1 no es posible (el juego exige RFC1918): se prueba la conexión TCP directa
	var srv := TCPServer.new(); srv.listen(18080, "127.0.0.1"); var res: Dictionary = await b._probe_tcp("127.0.0.1", 18080); ok(res.ok, "SURVEILLANCE abre una conexión TCP real"); srv.stop()
	print("RESULTADO: ", "TODO PASA" if bad == 0 else "%d FALLAS" % bad); get_tree().quit(1 if bad else 0)
