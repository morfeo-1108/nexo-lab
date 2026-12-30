extends Node
func _ready() -> void: _go.call_deferred()
func fr(n: int, tag: String) -> void:
	for i in n:
		var t := Time.get_ticks_msec(); await get_tree().process_frame; await RenderingServer.frame_post_draw; printerr(tag, " ", i, " ", (Time.get_ticks_msec() - t) / 1000.0, " s  ms")
func _go() -> void:
	Campaign.persist = false; Story.quality = 1; var w = load("res://scenes/world.tscn").instantiate(); get_parent().add_child(w); await fr(6, "cuadro"); w.atm.auto_weather = false
	w.traffic.visible = false; await fr(2, "sin trafico"); w.refl.set_quality(0.0); await fr(2, "sin reflejo"); w.env.volumetric_fog_enabled = false; await fr(2, "sin volumetrica")
	for l in w.find_children("*", "Light3D", true, false): l.shadow_enabled = false
	await fr(2, "sin sombras"); w.city.visible = false; await fr(2, "sin ciudad"); get_tree().quit()
