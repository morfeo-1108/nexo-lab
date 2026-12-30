extends Node
## Cuadros del intro en varios segundos: ts=3,10,16 q=1
func _ready() -> void:
	var a := {}; for q in OS.get_cmdline_user_args(): if "=" in q: a[q.get_slice("=", 0)] = q.get_slice("=", 1)
	Story.quality = int(a.get("q", "1")); var s := (load("res://scenes/intro.tscn") as PackedScene).instantiate(); add_child(s); if "radio=5" in OS.get_cmdline_user_args(): s.faca.pins = []
	print("listo en ", Time.get_ticks_msec(), " ms"); DirAccess.make_dir_recursive_absolute("/home/claude/shots/intro")
	for x in str(a.ts).split(","):
		var T := float(x); get_viewport().disable_3d = true; s.refl.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED; s.t = maxf(0.0, T - 1.2); s._shot = -1
		for i in 90: await get_tree().process_frame; s.t = minf(s.t, T - .2)
		get_viewport().disable_3d = false; s.refl.set_quality(s.refl.scale); s.t = T - .2
		for i in 3: await get_tree().process_frame
		await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/home/claude/shots/intro/t%05.1f.jpg" % T, .92); print("captura ", T, " sectores ", s.faca.cells.size())
	OS.kill(OS.get_process_id())
