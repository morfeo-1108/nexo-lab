extends Node
## Cuenta dibujos y primitivas por parte de la escena: qué pesa en el procesador. -- q=1
func _ready() -> void: _go.call_deferred()
func n(tag: String) -> void:
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; print("DIB %-22s %6d dibujos %7.2f M primitivas %5d objetos" % [tag, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
func _go() -> void:
	var q := 1
	for a in OS.get_cmdline_user_args(): if a.begins_with("q="): q = int(a.substr(2))
	Campaign.persist = false; Story.quality = q; Story.hour = 16.5; var w: Variant = load("res://scenes/world.tscn").instantiate(); get_viewport().disable_3d = true; get_parent().add_child(w); w.pl.global_position = Vector3(8.6, .4, -118); w.pl.yaw = .35; for i in 40: await get_tree().process_frame
	get_viewport().disable_3d = false; await n("todo"); w.refl.viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED; await n("sin reflejo"); w.atm.sun.shadow_enabled = false; await n("sin sombra del sol")
	var s := 0; for l in w.find_children("*", "Light3D", true, false): if l.shadow_enabled: l.shadow_enabled = false; s += 1
	await n("sin %d sombras más" % s); w.traffic.visible = false; await n("sin tráfico ni gente"); w.city.visible = false; await n("sin ciudad"); print("DIB fin"); OS.kill(OS.get_process_id())
