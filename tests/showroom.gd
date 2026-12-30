extends Node3D
## Banco de revisión de la vida de calle: vehículos, conductores, perros y puestos. Guarda en /home/claude/shots/v/
func _ready() -> void:
	NxFaca.data(); var sun := DirectionalLight3D.new(); sun.rotation = Vector3(-.85, .6, 0); sun.shadow_enabled = true; sun.light_energy = 1.3; add_child(sun); var we := WorldEnvironment.new(); var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("aebdc8"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("c8d2da"); e.ambient_light_energy = .7; e.tonemap_mode = Environment.TONE_MAPPER_AGX; we.environment = e; add_child(we)
	var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(90, 60); fl.mesh = pm; fl.material_override = NxMats.real("asphalt/asphalt_02", 3.0); add_child(fl); NxStreet.warm(); var r := RandomNumberGenerator.new(); r.seed = 4; var x := -9.0
	for m in ["moto_trabajo", "moto_barrio", "moto_trail", "bicicleta"]: var c := NxCar.new(m, NxTraffic.tone(m, r)); add_child(c); c.position.x = x; c.rotation.y = -.9; c.seat_rider(NxTraffic.RIDERS[r.randi() % 5], Color("dfe2e4") if m != "moto_barrio" else Color("a3211b")); c.box(m == "moto_trabajo"); x += 1.9
	for i in 5: var o := NxHuman.new(NxTraffic.RIDERS[i]); add_child(o); o.position = Vector3(-20 + i * .8, 0, 0); o.ride(NxCar.street()["moto_trabajo"].mount, 0.0, Color("dfe2e4"))
	x = 2.0
	for m in ["taxi_base", "compacto", "camion_reparto", "buseta", "intermunicipal"]: var c := NxCar.new(m, NxTraffic.tone(m, r)); add_child(c); c.position = Vector3(x, 0, -4); c.rotation.y = -.6; x += float(c.sp().w) + 2.2
	x = -9.0
	for m in ["quieto", "sentado", "echado", "paso", "trote", "olfatear"]: var g := NxDog.new(int(x + 9), 1.0); add_child(g); g.position = Vector3(x, 0, 6); g.rotation.y = -1.9; g.to_mode(m); g.speed = 1.0 if m in ["paso", "trote"] else 0.0; for i in 20: g.step(.05); if i == 19: x += 1.3
	var k := NxCity.make("facatativa", false); k.kit = NxKit.new()
	for i in 4: NxStreet.stand(k, Vector3(-8 + i * 4.2, 0, 14), 0.0, i, r)
	for i in 3: k.kit.put("st", "parche%d" % i, Transform3D(Basis.IDENTITY.scaled(Vector3(1.2, 1, .8)), Vector3(-6 + i * 3, .008, 20)), "d"); k.kit.put("st", "hueco%d" % i, Transform3D(Basis.IDENTITY.scaled(Vector3(.7, 1, .7)), Vector3(4 + i * 2, .011, 20)), "d")
	for i in 4: k.kit.put("city/trashbag", "trashbag", Transform3D(Basis(Vector3.UP, i), Vector3(10 + i * .5, 0, 20)), "v")
	k.kit.commit(self); var cam := Camera3D.new(); add_child(cam); cam.current = true; await get_tree().create_timer(.8).timeout
	for s in [["cascos", Vector3(-17.6, 1.6, 4.2), Vector3(-17.6, 1.35, 0), 50], ["frente", Vector3(-1.5, 1.6, -11.5), Vector3(6, .9, -4), 50], ["cascosf", Vector3(-17.6, 1.6, -4.2), Vector3(-17.6, 1.35, 0), 50], ["motos", Vector3(-7.6, 1.5, 3.6), Vector3(-7.2, .8, 0), 48], ["motos2", Vector3(-4.0, 1.4, 3.2), Vector3(-3.8, .8, 0), 48], ["autos", Vector3(1, 2.2, 6), Vector3(5.6, 1, -4), 50], ["buses", Vector3(9, 2.6, 9), Vector3(15.5, 1.4, -4), 55], ["perros", Vector3(-5.7, 1.0, 10.2), Vector3(-5.7, .3, 6), 48], ["puestos", Vector3(-5.9, 1.7, 19.5), Vector3(-5.9, 1.0, 14), 60], ["puestos2", Vector3(2.5, 1.7, 19.5), Vector3(2.5, 1.0, 14), 60], ["huecos", Vector3(2, 3.0, 24.5), Vector3(2.4, 0, 20), 62]]:
		cam.position = s[1]; cam.look_at(s[2]); cam.fov = s[3]; for i in 6: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/home/claude/shots/v/sr_%s.jpg" % s[0], .92); print("foto ", s[0])
	OS.kill(OS.get_process_id())
