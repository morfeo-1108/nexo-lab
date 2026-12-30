extends Node3D
## Hoja de contacto: carga los .glb indicados y los alinea para inspección. Args: files=a,b,c out=ruta gap=m cam=dist
func _ready() -> void:
	var a := {}; for q in OS.get_cmdline_user_args(): if "=" in q: a[q.get_slice("=", 0)] = q.get_slice("=", 1)
	var e := WorldEnvironment.new(); var v := Environment.new(); v.background_mode = Environment.BG_COLOR; v.background_color = Color(.55, .6, .65); v.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; v.ambient_light_color = Color.WHITE; v.ambient_light_energy = .7; v.tonemap_mode = Environment.TONE_MAPPER_AGX; e.environment = v; add_child(e)
	var s := DirectionalLight3D.new(); s.rotation_degrees = Vector3(-40, 35, 0); s.shadow_enabled = true; s.light_energy = 1.6; add_child(s); var x := 0.0; var h := 0.0; var gap := float(a.get("gap", "0.6")); var cols := int(a.get("cols", "99")); var n := 0; var z := 0.0; var wmax := 0.0; var rowh := 0.0
	for f in str(a.files).split(","):
		var p := load("res://assets/props/" + f) as PackedScene; if p == null: print("falta ", f); continue
		var o := p.instantiate() as Node3D; add_child(o); var bb := AABB(); var first := true
		for m in o.find_children("*", "MeshInstance3D", true, false): var q: AABB = (m as MeshInstance3D).global_transform * (m as MeshInstance3D).get_aabb(); bb = q if first else bb.merge(q); first = false
		o.position += Vector3(x - bb.position.x, -bb.position.y - z, -bb.position.z); o.rotation.y = float(a.get("yaw", "0")); x += bb.size.x + gap; h = maxf(h, bb.size.y); rowh = maxf(rowh, bb.size.y); wmax = maxf(wmax, x); print(f, " ", bb.size); n += 1
		if n % cols == 0: x = 0; z += rowh + gap; rowh = 0
	var c := Camera3D.new(); add_child(c); var w := maxf(wmax, (z + h) * 1.78); c.fov = 30; var d := w * .5 / tan(deg_to_rad(15)) / 1.78 * 1.08; c.position = Vector3(wmax * .5, h * .5 - z * .5 + d * .18, d); c.look_at(Vector3(wmax * .5, h * .5 - z * .5, 0)); c.current = true
	for i in 12: await get_tree().process_frame
	await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg(str(a.out), .9); get_tree().quit()
