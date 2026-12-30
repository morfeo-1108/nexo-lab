extends Node3D
## Visor: -- city=<id> hour=<h> w=<clima> q=<0-2> s=nombre;x,y,z;tx,ty,tz;fov|...  Guarda en /home/claude/shots/v/
func _ready() -> void:
	var a := {}; for q in OS.get_cmdline_user_args(): if "=" in q: a[q.get_slice("=", 0)] = q.substr(q.find("=") + 1)
	var v := func(s: String) -> Vector3: var p := s.split_floats(","); return Vector3(p[0], p[1], p[2])
	Story.quality = int(a.get("q", "1")); var refl := NxPlanarReflector.new(); add_child(refl); var c := NxCity.make(a.city, true); var t0 := Time.get_ticks_msec(); add_child(c); var t1 := Time.get_ticks_msec(); var e := NxEnv.city(c.spec); refl.add_material(c.ground); var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var atm := NxAtmosphere.new(); atm.setup(c, e, refl, a.get("w", c.spec.weather), float(a.get("hour", str(c.spec.hour)))); atm.auto_weather = false; add_child(atm); Story.apply_quality(e, refl, atm.rain); print("construcción ", t1 - t0, " ms, triángulos de piezas ", c.kit.tris, ", nodos ", c.get_child_count(), ", luces ", c.lamp_nodes.size())
	var cam := Camera3D.new(); add_child(cam); cam.far = 1600; cam.current = true; DirAccess.make_dir_recursive_absolute("/home/claude/shots/v")
	for s in str(a.s).split("|"):
		var p := s.split(";"); cam.position = v.call(p[1]); cam.look_at(v.call(p[2])); cam.fov = float(p[3]); var tp := Time.get_ticks_msec(); if c is NxFaca: (c as NxFaca).prepare(cam.position, (c as NxFaca).radius); print("  sectores ", (c as NxFaca).cells.size(), " en ", Time.get_ticks_msec() - tp, " ms")
		for i in int(a.get("f", "10")): await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/home/claude/shots/v/%s_%s.jpg" % [a.city, p[0]], .92); print(p[0], " primitivas ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), " dibujos ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	print("VRAM texturas %d MB, mallas %d MB, total %d MB" % [RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576])
	OS.kill(OS.get_process_id())
