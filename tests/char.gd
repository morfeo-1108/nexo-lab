extends Node3D
## Visor de personajes: -- escena anim t ox,oy,oz tx,ty,tz fov [forma=valor]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var v := func(s: String) -> Vector3: var p := s.split_floats(","); return Vector3(p[0], p[1], p[2])
	var i := 0
	for n in a[0].split("+"):
		var c: Node3D = load("res://chars/%s.scn" % n).instantiate(); add_child(c); c.position.x = i * .8; i += 1; var ap := AnimationPlayer.new(); c.add_child(ap); ap.add_animation_library("a", load("res://chars/anim_%s.res" % ("f" if n.contains("female") else "m"))); ap.root_node = NodePath(".."); ap.play("a/" + a[1]); ap.seek(float(a[2]), true); ap.speed_scale = 0
		for q in a.slice(6): var h := c.get_node("Skeleton3D/Head") as MeshInstance3D; h.set("blend_shapes/" + q.get_slice("=", 0), float(q.get_slice("=", 1)))
		print(n, " aabb ", (c.get_node("Skeleton3D/Body") as MeshInstance3D).get_aabb(), " sk ", (c.get_node("Skeleton3D") as Node3D).transform)
	var e := Environment.new(); e.background_mode = Environment.BG_COLOR; e.background_color = Color("5b666c"); e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; e.ambient_light_color = Color("9fb0ba"); e.ambient_light_energy = .55; e.tonemap_mode = Environment.TONE_MAPPER_FILMIC; e.ssao_enabled = true; var we := WorldEnvironment.new(); we.environment = e; add_child(we)
	var f := MeshInstance3D.new(); var pl := PlaneMesh.new(); pl.size = Vector2(30, 30); f.mesh = pl; f.material_override = NxMats.pbr("concrete", 4.0); add_child(f)
	for l in [[Vector3(-35, 35, 0), 1.9, "fff0dc"], [Vector3(-20, 200, 0), 1.1, "9cc6e0"]]: var d := DirectionalLight3D.new(); d.rotation_degrees = l[0]; d.light_energy = l[1]; d.light_color = Color(l[2]); d.shadow_enabled = true; d.directional_shadow_max_distance = 12; add_child(d)
	get_viewport().msaa_3d = Viewport.MSAA_4X; var cam := Camera3D.new(); add_child(cam); cam.position = v.call(a[3]); cam.look_at(v.call(a[4])); cam.fov = float(a[5]); cam.current = true
