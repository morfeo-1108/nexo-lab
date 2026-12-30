extends Control
## Abre cada gadget, comprueba que un error no lo resuelve, lo resuelve con sus pasos y captura cada fase. -- [solo=kind] [fotos]
var fails := 0

func _ready() -> void: _go.call_deferred()

func ok(c: bool, m: String) -> void:
	print(("PASS  " if c else "FAIL  ") + m); fails += 0 if c else 1

func shot(n: String) -> void:
	if "fotos" not in OS.get_cmdline_user_args(): return
	for a in OS.get_cmdline_user_args(): if a.begins_with("fase=") and not (n in a.substr(5).split(",")): return
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("/home/claude/shots/gadget/" + n + ".jpg", .92); print("captura ", n)

func _go() -> void:
	DirAccess.make_dir_recursive_absolute("/home/claude/shots/gadget"); var only := ""
	for a in OS.get_cmdline_user_args(): if a.begins_with("solo="): only = a.substr(5)
	for q in [["analizador", 0, ["r0", "ok"]], ["analizador", 2, ["ok"]], ["faraday", 0, ["cable", "c0"]], ["lector", 0, ["l1"]], ["consola", 0, ["p0", "v0", "d1"]]]:
		if only != "" and q[0] != only: continue
		var g := NxGadget.new(q[0], q[1]); add_child(g); var res := [null]; g.closed.connect(func(o: bool) -> void: res[0] = o)
		for i in 4: await get_tree().process_frame
		for b in q[2]: g.act(b)
		ok(g._end < 0.0, "%s %d: un paso equivocado no lo resuelve" % [q[0], q[1]]); if q[0] == "analizador" and q[1] == 0: g.marks = []
		g._msg_t = 0.0; await shot("%s_%d_f0" % [q[0], q[1]]); var ph := 0; var n := 0
		while res[0] == null and n < 900:
			n += 1; if n % 8 == 0: g.solve()
			await get_tree().process_frame
			if g.phase != ph or (g._end > 2.0 and ph < 90): ph = 99 if g._end > 2.0 else g.phase; g._msg_t = 0.0 if ph < 90 else 3.0; await shot("%s_%d_f%d" % [q[0], q[1], ph])
		ok(res[0] == true, "%s %d: se resuelve (%d cuadros)" % [q[0], q[1], n]); g.queue_free(); await get_tree().process_frame
	print("RESULTADO ", "TODO PASA" if fails == 0 else "%d FALLAS" % fails); OS.kill(OS.get_process_id())
