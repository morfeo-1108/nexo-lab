extends Node3D
## Visor de comprobación: -- <ciudad|hq> x,y,z tx,ty,tz fov [op]
func _ready() -> void:
	var a := OS.get_cmdline_user_args(); var v := func(s: String) -> Vector3: var p := s.split_floats(","); return Vector3(p[0], p[1], p[2])
	var refl := NxPlanarReflector.new(); add_child(refl); var e: Environment; var rain: NxRain
	if a[0] == "hq": var h := NxHQ.new(); add_child(h); e = NxEnv.hq(); refl.add_material(h.ground); RenderingServer.global_shader_parameter_set("nx_wet", .25)
	else:
		var c := NxCity.new(a[0]); add_child(c); e = NxEnv.city(c.spec); refl.add_material(c.ground); RenderingServer.global_shader_parameter_set("nx_wet", 1.0 if c.spec.rain else .35)
		if c.spec.rain: rain = NxRain.new(); add_child(rain)
		var tr := 0
		for g in c.geos.values(): tr += g.count
		print("tris ", tr, " luces ", c.lamp_nodes.size())
	var we := WorldEnvironment.new(); we.environment = e; add_child(we); Story.quality = 2; Story.apply_quality(e, refl, rain)
	var cam := Camera3D.new(); add_child(cam); cam.position = v.call(a[1]); cam.look_at(v.call(a[2])); cam.fov = float(a[3]); cam.current = true; cam.far = 1600
	if a.size() > 4: var o := NxHuman.new(); add_child(o); var q := a[4].split_floats(","); o.position = Vector3(q[0], q[1], q[2]); o.rotation.y = q[3]; o.speed = q[4]
	print("metodo ", RenderingServer.get_current_rendering_method())
