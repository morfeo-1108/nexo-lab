extends Node
## Captura de una escena completa (intro, menú, contratos). Args: escena=intro n=nombre cuadros=N [t=segundo] [archive=i]
func _ready() -> void:
	var a := {}; for q in OS.get_cmdline_user_args(): if "=" in q: a[q.get_slice("=", 0)] = q.get_slice("=", 1)
	Story.quality = int(a.get("q", "1"));
	var s := (load("res://scenes/%s.tscn" % a.escena) as PackedScene).instantiate(); add_child(s)
	for i in int(a.get("cuadros", "8")): await get_tree().process_frame
	await RenderingServer.frame_post_draw; var im := get_viewport().get_texture().get_image(); DirAccess.make_dir_recursive_absolute("user://shots"); im.save_jpg("user://shots/%s.jpg" % a.n, .92)
	if DirAccess.dir_exists_absolute("/home/claude/shots/play"): im.save_jpg("/home/claude/shots/play/%s.jpg" % a.n, .92)
	print("captura ", a.n); OS.kill(OS.get_process_id())
