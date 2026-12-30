class_name NxHQ
extends Node3D
## Cuartel subterráneo según los conceptos 01, 02 y 03: sala, muro de video, mesa, altillo, celda aislada y holograma.

var ground: ShaderMaterial
var banner: NxCloth
var holo: MeshInstance3D
var colliders := false
var stations: Array = [] ## {chair, kb, desk, seat}
var door: Node3D
var exit := Vector3(3.0, 0, 14.24) ## hoja de salida a la calle
var kit := NxKit.new()
var _g: Dictionary = {}

func _init(with_colliders := false) -> void: name = "HQ"; colliders = with_colliders

func g(k: String) -> NxGeo:
	if not _g.has(k): _g[k] = NxGeo.new()
	return _g[k]

func solid(k: String, c: Vector3, s: Vector3, yaw := 0.0) -> void:
	g(k).box(c, s, Color.WHITE, 2.0, yaw, true)
	if colliders and c.y - s.y * .5 < 1.8: var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = s; cs.shape = bx; b.position = c; b.rotation.y = yaw; b.add_child(cs); add_child(b)

func _light(p: Vector3, c: Color, e: float, r: float, shadow := false, fog := 1.0) -> OmniLight3D:
	var l := OmniLight3D.new(); l.position = p; l.light_color = c; l.light_energy = e; l.omni_range = r; l.shadow_enabled = shadow; l.light_volumetric_fog_energy = fog; l.omni_attenuation = 1.2; add_child(l); return l

func _screen(p: Vector3, s: Vector2, yaw: float, tex: String, gain := 1.3, tilt := 0.0) -> MeshInstance3D:
	return _live(p, s, yaw, {"screen_a": 0, "screen_b": 1, "screen_c": 2}[tex], gain, tilt)

func _prop(path: String, p: Vector3, yaw := 0.0, s := 1.0, box := Vector3.ZERO) -> void: # mueble real, con caja de colisión opcional
	var l := NxKit.lib(path); var x := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), p); var multi := l.size() > 1 and not path.ends_with("power_box_01") and not path.ends_with("wooden_crate_01")
	for n in l:
		kit.put(path, n, x * Transform3D(Basis.IDENTITY, (l[n][1] as Transform3D).origin if multi else Vector3.ZERO), "hq")
		if not multi: break
	if colliders and box != Vector3.ZERO: var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = box; cs.shape = bx; b.position = p + Vector3(0, box.y * .5, 0); b.rotation.y = yaw; b.add_child(cs); add_child(b)

func _live(p: Vector3, s: Vector2, yaw: float, mode: int, gain := 1.3, tilt := 0.0) -> MeshInstance3D:
	var m := MeshInstance3D.new(); var q := QuadMesh.new(); q.size = s; m.mesh = q; m.material_override = NxMats.screen(NxOpsUI.feed(self, mode), gain); m.position = p; m.rotation = Vector3(tilt, yaw, 0); m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(m); return m

func _ready() -> void:
	var cy := Color("a6e9e2"); var am := Color("ffb468")
	var m := MeshInstance3D.new(); m.name = "ReflectiveGround"; var pl := PlaneMesh.new(); pl.size = Vector2(34, 30); m.mesh = pl; m.layers = NxPlanarReflector.GROUND_LAYER; ground = NxMats.ground("concrete/concrete_floor_worn_001", 4.0, .5, Color("8d9596")); ground.set_shader_parameter("rain", 0.0); m.material_override = ground; add_child(m)
	if colliders: solid("void", Vector3(0, -.55, 0), Vector3(34, 1, 30))
	# envolvente
	solid("concrete", Vector3(0, 4.5, -14), Vector3(34, 9, .6)); solid("concrete", Vector3(-16.5, 4.5, 0), Vector3(.6, 9, 30)); solid("concrete", Vector3(16.5, 4.5, 0), Vector3(.6, 9, 30)); solid("concrete", Vector3(0, 4.5, 14.6), Vector3(34, 9, .6)); solid("concrete", Vector3(0, 9.2, 0), Vector3(34, .5, 30))
	for z in [-9.0, -2.0, 5.0, 11.5]: solid("concrete", Vector3(0, 8.45, z), Vector3(33, 1.1, .9))
	for x in [-6.0, 6.0]: solid("concrete", Vector3(x, 8.65, 0), Vector3(.7, .7, 29))
	for x in [-7.2, 7.2]:
		solid("concrete", Vector3(x, 4.2, -12.6), Vector3(1.4, 8.4, 2.0)); g("concrete").box(Vector3(x, 1.0, -11.3), Vector3(1.7, 2.0, 1.2), Color.WHITE, 2.0)
	g("concrete").tube(Vector3(12.6, 0, 6.0), Vector3(12.6, 9, 6.0), 1.05, 1.05, 24); for y in [1.4, 4.6, 7.4]: g("metal").tube(Vector3(12.6, y, 6.0), Vector3(12.6, y + .22, 6.0), 1.12, 1.12, 24)
	if colliders: solid("void", Vector3(12.6, 1, 6), Vector3(1.4, 1.9, 1.4))
	# tuberías y bandejas
	for q in 5: g("metal").tube(Vector3(-15.9 + q * .02, 7.7 - q * .28, -13.4), Vector3(-15.9, 7.7 - q * .28, 14), .09, .09, 8); g("metal").tube(Vector3(8.6 + q * .24, .0, -13.5), Vector3(8.6 + q * .24, 9, -13.5), .07, .07, 8)
	for x in [-2.6, 2.9]: g("metal").box(Vector3(x, 7.7, 0), Vector3(.7, .08, 28), Color.WHITE, 2.0, 0, true); for q in 4: g("wire").tube(Vector3(x - .2 + q * .13, 7.78, -13.5), Vector3(x - .2 + q * .13, 7.78, 13.5), .04, .04, 5)
	# tubos de luz
	for t in [[Vector3(-3, 7.35, -7), 3.4], [Vector3(9.5, 6.4, -6.0), 3.6], [Vector3(2.5, 6.4, 3.5), 3.4], [Vector3(-5.0, 5.2, 6.4), 3.8], [Vector3(3.4, 5.6, 10.6), 3.0], [Vector3(10.2, 5.8, 3.0), 3.0]]:
		g("tube").box(t[0], Vector3(t[1], .07, .12), Color.WHITE, 1.0, 0, true); g("metal").box(t[0] + Vector3(0, .1, 0), Vector3(t[1] + .2, .1, .26), Color.WHITE, 2.0, 0, true); _light(t[0] - Vector3(0, .5, 0), Color("d3efec"), 7.5, 13.5, true, .7)
	# muro de video frontal y consola
	solid("metal", Vector3(0, 3.7, -13.55), Vector3(9.6, 4.6, .3)); _screen(Vector3(0, 3.7, -13.38), Vector2(6.0, 3.9), 0, "screen_a", 1.7); _live(Vector3(-3.9, 4.75, -13.38), Vector2(1.7, .96), 0, 2, 1.2); _live(Vector3(-3.9, 3.7, -13.38), Vector2(1.7, .96), 0, 1, 1.2); _live(Vector3(-3.9, 2.65, -13.38), Vector2(1.7, .96), 0, 0, 1.2); _live(Vector3(3.9, 4.75, -13.38), Vector2(1.7, .96), 0, 1, 1.2); _live(Vector3(3.9, 3.7, -13.38), Vector2(1.7, .96), 0, 2, 1.2); _live(Vector3(3.9, 2.65, -13.38), Vector2(1.7, .96), 0, 0, 1.2)
	_light(Vector3(0, 3.6, -11.6), cy, 3.4, 9.0, false, 1.4); solid("metal", Vector3(0, .5, -11.7), Vector3(9.8, 1.0, 1.1)); g("metal").box(Vector3(0, 1.08, -11.75), Vector3(10.0, .1, 1.3), Color.WHITE, 2.0)
	for x in [-3.4, -1.2, 1.1, 3.3]: _screen(Vector3(x, 1.38, -11.75), Vector2(.95, .52), 0, ["screen_c", "screen_a", "screen_b", "screen_c"][int(x + 4) % 4], 1.2, -.35)
	# muro de video lateral (concepto 01)
	solid("metal", Vector3(16.1, 3.9, -4.5), Vector3(.25, 4.5, 7.4)); _screen(Vector3(15.95, 3.9, -4.5), Vector2(7.1, 4.2), -PI * .5, "screen_b", 1.7); for q in 3: g("metal").box(Vector3(15.93, 3.9, -4.5 + (q - 1) * 1.8), Vector3(.02, 4.2, .04), Color.WHITE, 2.0)
	_light(Vector3(14.0, 3.6, -4.5), Color("9fdccb"), 3.0, 8.5, false, 1.2); solid("metal", Vector3(14.6, .78, -4.5), Vector3(1.1, .09, 5.0)); for z in [-6.7, -2.3]: g("metal").box(Vector3(14.6, .38, z), Vector3(1.0, .76, .1), Color.WHITE, 2.0)
	_screen(Vector3(14.75, 1.2, -5.4), Vector2(.95, .55), -PI * .5, "screen_a", 1.2); solid("crate", Vector3(14.6, .3, -3.2), Vector3(.8, .6, .9))
	# altillo ámbar
	solid("concrete", Vector3(-13.2, 3.7, -9.6), Vector3(6.4, .35, 8.4)); for z in [-13.0, -5.6]: solid("metal", Vector3(-10.2, 1.8, z), Vector3(.35, 3.6, .35))
	for z in range(9): g("metal").tube(Vector3(-10.15, 3.9, -13.6 + z), Vector3(-10.15, 4.95, -13.6 + z), .025, .025, 5)
	for y in [4.4, 4.95]: g("metal").tube(Vector3(-10.15, y, -13.6), Vector3(-10.15, y, -5.5), .03, .03, 6)
	for x in [-11.6, -11.1]: g("metal").tube(Vector3(x, 0, -5.2), Vector3(x, 5.2, -5.2), .035, .035, 6)
	for y in 14: g("metal").tube(Vector3(-11.6, .35 + y * .34, -5.2), Vector3(-11.1, .35 + y * .34, -5.2), .02, .02, 5)
	_light(Vector3(-13.4, 2.9, -9.2), am, 4.2, 8.0, false, 1.6); _light(Vector3(-13.4, 6.8, -9.2), am, 4.0, 8.5, false, 1.4); for p in [Vector3(-13.4, 3.45, -9.2), Vector3(-13.4, 8.2, -9.2)]: g("amber").box(p, Vector3(.5, .08, .5), Color.WHITE, 1.0, 0, true)
	for i in 3:
		_prop("office/steel_frame_shelves_01", Vector3(-15.8, 0, -12.6 + i * 1.6), PI * .5, .1, Vector3(1.1, 2.1, .55))
		for u in 6: _prop(["city/cardboard_box_01", "city/plastic_crate_02", "rural_faca/metal_toolbox"][(u + i) % 3], Vector3(-15.8, .12 + (u / 2) * .48, -12.85 + i * 1.6 + (u % 2) * .45), PI * .5 + u * .2, .7)
	for i in 4: _prop("city/wooden_crate_01", Vector3(-13.9 + (i % 2) * .95, .7 * (i / 3), -12.6 + (i % 3) * .95), .1 * i, 1.0, Vector3(.8, .75, .8))
	_prop("rural_faca/portable_generator", Vector3(-11.6, 0, -12.9), .3, 1.0, Vector3(.9, .7, .7)); _prop("city/barrel_03", Vector3(-12.6, 0, -13.1), .3, 1.0, Vector3(.6, .9, .6)); _prop("city/power_box_01", Vector3(-10.2, 1.5, -13.62), 0.0)
	# racks
	for z in [1.0, 2.6, 4.2, 5.8]:
		solid("metal", Vector3(-15.2, 1.2, z), Vector3(1.4, 2.4, 1.25)); for r in 9: g("led_c" if (r + int(z)) % 4 else "led_a").box(Vector3(-14.48, .35 + r * .23, z - .32 + (r % 3) * .1), Vector3(.02, .035, .28)); g("crate").box(Vector3(-14.49, .35 + r * .23 - .08, z), Vector3(.02, .1, 1.05), Color.WHITE, 1.0)
	_light(Vector3(-13.4, 1.6, 3.4), cy, 1.1, 5.0, false, .6)
	# mesa central con mapas, maletines y holograma
	var tb := Vector3(0, 0, -1.6); solid("metal", tb + Vector3(0, .42, 0), Vector3(5.2, .84, 1.9)); solid("metal", tb + Vector3(0, .9, 0), Vector3(6.8, .14, 3.2)); g("amber_dim").box(tb + Vector3(0, .975, 0), Vector3(2.6, .012, 1.5))
	var rr := RandomNumberGenerator.new(); rr.seed = 47
	for i in 16: g("paper").box(tb + Vector3(rr.randf_range(-2.9, 2.9), .985 + i * .0008, rr.randf_range(-1.3, 1.3)), Vector3(.3, .002, .21) * rr.randf_range(.9, 1.6), Color.WHITE, 1.0, rr.randf_range(-.6, .6))
	for p in [Vector3(-2.4, 1.07, -.8), Vector3(-1.5, 1.07, .9), Vector3(2.2, 1.07, -.7)]: g("crate").box(tb + p, Vector3(.62, .19, .42), Color.WHITE, 2.0, p.x * .2)
	_light(tb + Vector3(0, 2.6, 0), am, 2.6, 6.0, true, 1.0); var sp := SpotLight3D.new(); sp.position = tb + Vector3(0, 7.4, 0); sp.rotation.x = -PI * .5; sp.light_color = am; sp.light_energy = 9.0; sp.spot_range = 9.0; sp.spot_angle = 27.0; sp.light_volumetric_fog_energy = 2.0; sp.shadow_enabled = true; add_child(sp)
	holo = MeshInstance3D.new(); holo.name = "Holo"; var hq_ := QuadMesh.new(); hq_.size = Vector2(2.2, 1.24); holo.mesh = hq_; holo.material_override = NxMats.screen(NxOpsUI.feed(self, 0), 1.0, .85); holo.position = tb + Vector3(-2.0, 1.95, -.7); holo.rotation.y = .35; holo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(holo); _light(tb + Vector3(0, 2.0, .7), cy, 1.6, 5.0, false, .8)
	for c in [[Vector3(-4.3, 0, -2.3), 1.2], [Vector3(-3.0, 0, .7), .5], [Vector3(2.6, 0, .8), -.4], [Vector3(4.4, 0, -1.2), -1.3], [Vector3(-1.4, 0, -4.1), 2.9]]: _chair(c[0], c[1])
	# celda aislada (concepto 02)
	var ce := Vector3(11.0, 0, 11.0); for x in [-2.6, 2.6]:
		for z in [-2.2, 2.2]: solid("metal", ce + Vector3(x, 1.6, z), Vector3(.14, 3.2, .14))
	g("metal").box(ce + Vector3(0, 3.35, 0), Vector3(5.4, .5, 4.6), Color.WHITE, 2.0, 0, true); g("cyan").box(ce + Vector3(0, .03, -2.3), Vector3(5.3, .04, .05)); g("cyan").box(ce + Vector3(-2.7, .03, 0), Vector3(.05, .04, 4.6)); solid("metal", ce + Vector3(.9, 1.1, .8), Vector3(1.5, 2.2, .9)); for r in 6: g("led_c").box(ce + Vector3(.9, .5 + r * .28, .34), Vector3(1.1, .04, .02))
	for w in [[Vector3(0, 1.6, -2.2), Vector3(5.1, 3.1, .03)], [Vector3(-2.6, 1.6, 0), Vector3(.03, 3.1, 4.3)]]: var gm := MeshInstance3D.new(); var b := BoxMesh.new(); b.size = w[1]; gm.mesh = b; var mt := StandardMaterial3D.new(); mt.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; mt.albedo_color = Color(.5, .75, .78, .10); mt.roughness = .05; mt.metallic = .3; gm.material_override = mt; gm.position = ce + w[0]; gm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(gm)
	_light(ce + Vector3(0, 2.8, 0), Color("dff6f4"), 2.0, 5.0, false, .8)
	_prop("office/sofa_02", Vector3(-13.6, 0, 12.6), PI, 1.15, Vector3(1.9, .8, .9)); _prop("office/sofa_02", Vector3(-15.4, 0, 10.4), PI * .5, 1.15, Vector3(1.9, .8, .9)); _prop("office/drawer_cabinet", Vector3(-10.6, 0, 13.9), PI, 1.1, Vector3(1.2, 1.9, .6)); _prop("office/worn_metal_rack", Vector3(-9.0, 0, 13.9), PI, 1.1, Vector3(1, 2, .7)); _prop("rural_faca/metal_tool_chest", Vector3(-7.6, 0, 13.9), PI, 1.2, Vector3(.9, .8, .6)); _prop("rural_faca/ladder_sectioned_01", Vector3(-6.3, 0, 14.15), PI, 1.2); _prop("office/tool_cart", Vector3(-11.4, 0, 9.4), .5, 1.0, Vector3(1.2, 1, .8)); _prop("city/potted_plant_01", Vector3(-15.3, 0, 13.4), 0.0, 1.0)
	for i in 4: _prop("office/plastic_monobloc_chair_01", Vector3(-12.6 + i * .9, 0, 8.0 + (i % 2) * .5), 2.6 + i * .4, 1.0, Vector3(.6, .8, .6))
	for q in [[Vector3(9.0, 0, -11.9), 0.0], [Vector3(11.2, 0, -11.9), 0.0]]: _prop("office/metal_office_desk", q[0], q[1], 1.0, Vector3(2, .8, .95)); _prop("office/classic_laptop", q[0] + Vector3(-.4, .79, 0), .2); _prop("office/desk_lamp_arm_01", q[0] + Vector3(.75, .79, -.2), -.5); _prop("office/office_notepads", q[0] + Vector3(.2, .79, .2), .3, .5)
	_prop("office/vintage_radio_transceiver", Vector3(11.8, .79, -12.0), -.2); _prop("office/steel_frame_shelves_03", Vector3(14.6, 0, -13.2), 0.0, 1.0, Vector3(2.3, 2.3, .8)); _prop("office/worn_metal_rack", Vector3(15.8, 0, 1.2), -PI * .5, 1.1, Vector3(.7, 2, 1)); _prop("rural_faca/drill_press_01", Vector3(15.6, 0, 2.6), -PI * .5, 1.2, Vector3(.6, 1.1, .5))
	for i in 3: _station(Vector3(-7.6 + i * 2.5, 0, 6.6), i)
	_door(); kit.commit(self)
	# estandarte de tela
	g("metal").tube(Vector3(7.25, 7.3, -11.42), Vector3(7.25, 7.3, -11.0), .03, .03, 6); g("metal").tube(Vector3(6.3, 7.3, -11.1), Vector3(8.2, 7.3, -11.1), .035, .035, 6)
	var an := Node3D.new(); an.name = "BannerAnchor"; an.position = Vector3(7.25, 7.28, -11.1); add_child(an); banner = NxCloth.new(); banner.name = "BannerCloth"; add_child(banner); banner.wind = Vector3(.25, 0, .55); banner.gust = 1.0; banner.iterations = 5
	banner.setup(an, Vector3(-.8, 0, 0), Vector3(1.6, 0, 0), Vector3(0, -3.6, 0), 11, 20, func(_i: int, j: int) -> bool: return j == 0, _banner_mat())
	for k in _g: _g[k].commit(self, _mat(k), k, not (k in ["tube", "amber", "cyan", "led_a", "led_c", "amber_dim", "paper", "wire"]))

func _banner_mat() -> StandardMaterial3D:
	var m := NxMats.pbr("fabric", 1.0, Color.WHITE, .9, false).duplicate() as StandardMaterial3D; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.albedo_texture = load("res://tex/banner.png"); m.uv1_scale = Vector3(1 / 1.6, 1 / 3.6, 1); m.normal_enabled = false; m.roughness_texture = null; m.roughness = .85; m.metallic = 0; m.metallic_texture = null; m.ao_enabled = false; return m

## Puesto de trabajo: escritorio, dos monitores vivos, teclado con teclas, ratón, torre, lámpara, cableado y silla rodante.
func _station(p: Vector3, i: int) -> void:
	var n := Node3D.new(); n.position = p; n.name = "Station%d" % i; add_child(n); var top := NxGeo.new(); var me := NxGeo.new(); var bk := NxGeo.new(); var key := NxGeo.new(); var z0 := -.62
	top.box(Vector3(0, .735, z0 - .40), Vector3(1.9, .035, .80), Color.WHITE, 2.0, 0, true); top.box(Vector3(0, .715, z0 - .40), Vector3(1.84, .02, .74), Color.WHITE, 2.0, 0, true)
	for s in [-1, 1]:
		for z in [z0 - .08, z0 - .72]: me.box(Vector3(s * .88, .36, z), Vector3(.05, .72, .05), Color.WHITE, 2.0); me.tube(Vector3(s * .88, 0, z), Vector3(s * .88, .015, z), .04, .04, 12)
		me.box(Vector3(s * .88, .68, z0 - .40), Vector3(.05, .05, .64), Color.WHITE, 2.0, 0, true)
	me.box(Vector3(0, .40, z0 - .73), Vector3(1.7, .5, .02), Color.WHITE, 2.0)
	var kb := Node3D.new(); kb.name = "Keyboard"; kb.position = Vector3(-.05, .753, z0 - .20); n.add_child(kb); bk.box(Vector3(-.05, .762, z0 - .20), Vector3(.44, .018, .15), Color.WHITE, 1.0)
	for r in 5:
		for c in 15: if r != 4 or c < 3 or c > 9: key.box(Vector3(-.05 - .203 + c * .029, .777 + (4 - r) * .0012, z0 - .20 - .056 + r * .028), Vector3(.024, .012, .023), Color.WHITE, 1.0)
	key.box(Vector3(-.05 - .203 + 6 * .029, .777, z0 - .20 + .056), Vector3(.2, .012, .023), Color.WHITE, 1.0); bk.loft([NxCity._ring(-.05, .018, .0, .02), NxCity._ring(-.03, .03, 0, .034, .8, 2.4), NxCity._ring(.02, .032, 0, .036, .8, 2.4), NxCity._ring(.05, .02, 0, .02)], Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(.33, .753, z0 - .20))); bk.box(Vector3(.33, .7545, z0 - .21), Vector3(.26, .003, .22), Color.WHITE, 1.0)
	for s in [-1, 1]:
		var b := Basis(Vector3.UP, -s * .24); var c := Vector3(s * .31, 1.12, z0 - .55); bk.box(c + b * Vector3(0, 0, -.018), Vector3(.60, .35, .022), Color.WHITE, 1.0, -s * .24, true); bk.box(c + b * Vector3(0, 0, -.035), Vector3(.34, .2, .02), Color.WHITE, 1.0, -s * .24, true); me.tube(c + b * Vector3(0, 0, -.05), Vector3(s * .06, 1.12, z0 - .68), .016, .016, 10); var q := _live(p + c + b * Vector3(0, 0, -.0065), Vector2(.575, .323), -s * .24, [2, 1, 0][i] if s < 0 else [0, 2, 1][i], 1.15); q.name = "Mon_%d_%d" % [i, s]
	me.tube(Vector3(0, .75, z0 - .68), Vector3(0, 1.17, z0 - .68), .02, .02, 12); me.box(Vector3(0, .757, z0 - .68), Vector3(.2, .012, .16), Color.WHITE, 1.0)
	bk.box(Vector3(.62, .22, z0 - .42), Vector3(.2, .44, .44), Color.WHITE, 1.0); g("led_c").box(p + Vector3(.62, .38, z0 - .198), Vector3(.012, .012, .004)); g("led_c").box(p + Vector3(.62, .10, z0 - .198), Vector3(.12, .006, .004))
	for q in [[Vector3(.55, .44, z0 - .62), Vector3(.1, .72, z0 - .72)], [Vector3(-.1, .75, z0 - .29), Vector3(-.02, .72, z0 - .74)], [Vector3(.62, .3, z0 - .64), Vector3(.8, .01, z0 - .8)]]:
		var a: Vector3 = q[0]; for u in 8: var f := (u + 1) / 8.0; var nx: Vector3 = (q[0] as Vector3).lerp(q[1], f) - Vector3(0, .09 * sin(f * PI), 0); bk.tube(a, nx, .0045, .0045, 6); a = nx
	bk.tube(Vector3(-.72, .753, z0 - .55), Vector3(-.72, .775, z0 - .55), .075, .07, 18); me.tube(Vector3(-.72, .77, z0 - .55), Vector3(-.78, 1.08, z0 - .58), .009, .009, 8); me.tube(Vector3(-.78, 1.08, z0 - .58), Vector3(-.56, 1.24, z0 - .46), .009, .009, 8); bk.tube(Vector3(-.56, 1.25, z0 - .46), Vector3(-.50, 1.17, z0 - .42), .025, .07, 16); g("amber").tube(p + Vector3(-.508, 1.178, z0 - .425), p + Vector3(-.505, 1.174, z0 - .422), .05, .055, 14)
	var sp := SpotLight3D.new(); sp.position = p + Vector3(-.52, 1.2, z0 - .43); sp.rotation = Vector3(-1.25, -.5, 0); sp.light_color = Color("ffcf9a"); sp.light_energy = 1.6; sp.spot_range = 1.6; sp.spot_angle = 48; add_child(sp); _light(p + Vector3(0, 1.15, z0 - .25), Color("a9e4e4"), .55, 1.9, false, .2)
	g("mug").tube(p + Vector3(.72, .753, z0 - .2), p + Vector3(.72, .845, z0 - .2), .036, .04, 18); g("paper").box(p + Vector3(.60, .756, z0 - .32), Vector3(.21, .006, .297), Color.WHITE, 1.0, .18)
	top.commit(n, NxMats.pbr("metal", 1.6, Color("5a5148"), .8), "Top"); me.commit(n, _mat("metal"), "Frame"); var bm := StandardMaterial3D.new(); bm.albedo_color = Color("15191b"); bm.roughness = .42; bk.commit(n, bm, "Plastic"); var km := StandardMaterial3D.new(); km.albedo_color = Color("2a3134"); km.roughness = .6; key.commit(n, km, "Keys")
	if colliders: var bd := StaticBody3D.new(); var cs := CollisionShape3D.new(); var bx := BoxShape3D.new(); bx.size = Vector3(1.9, 1.3, .8); cs.shape = bx; bd.position = Vector3(0, .65, z0 - .4); bd.add_child(cs); n.add_child(bd)
	var ch := _office_chair(); n.add_child(ch); stations.append({"node": n, "chair": ch, "kb": kb, "pos": p})

func _office_chair() -> Node3D:
	var c := Node3D.new(); c.name = "Chair"; var f := NxGeo.new(); var m := NxGeo.new(); var sm := NxGeo.new()
	var rg := func(z: float, hw: float, y0: float, y1: float) -> Array: return NxCity._ring(z, hw, y0, y1, .96, 3.0)
	f.loft([rg.call(-.27, .12, .425, .45), rg.call(-.25, .21, .41, .475), rg.call(-.12, .25, .405, .488), rg.call(.08, .25, .405, .485), rg.call(.2, .22, .41, .488), rg.call(.24, .12, .43, .47)])
	var bx := Transform3D(Basis(Vector3.RIGHT, -PI * .5 + .16), Vector3(0, .60, .27)); f.loft([rg.call(-.02, .14, -.02, .01), rg.call(.02, .20, -.032, .03), rg.call(.18, .235, -.03, .036), rg.call(.38, .225, -.028, .03), rg.call(.52, .19, -.024, .024), rg.call(.56, .11, -.012, .012)], Color.WHITE, bx)
	m.tube(Vector3(0, .12, 0), Vector3(0, .41, 0), .028, .024, 14); m.box(Vector3(0, .40, .02), Vector3(.24, .03, .26), Color.WHITE, 1.0, 0, true); m.tube(Vector3(0, .40, .12), Vector3(0, .46, .27), .02, .02, 10); m.tube(Vector3(0, .46, .27), Vector3(0, .78, .315), .02, .018, 10)
	for i in 5: var a := i * TAU / 5 + .3; var e := Vector3(cos(a) * .31, .075, sin(a) * .31); m.tube(Vector3(0, .13, 0), e, .024, .014, 10); sm.tube(e + Vector3(-.022, -.045, 0), e + Vector3(.022, -.045, 0), .03, .03, 14)
	for s in [-1, 1]: m.tube(Vector3(s * .22, .42, .06), Vector3(s * .30, .45, .06), .013, .013, 8); m.tube(Vector3(s * .30, .45, .06), Vector3(s * .30, .64, .05), .014, .014, 10); sm.loft([rg.call(-.13, .015, .63, .655), rg.call(-.11, .034, .63, .668), rg.call(.12, .034, .63, .668), rg.call(.14, .015, .63, .655)], Color.WHITE, Transform3D(Basis.IDENTITY, Vector3(s * .30, 0, 0)))
	var cm := NxMats.pbr("fabric", .5, Color("3a4448"), .95).duplicate() as StandardMaterial3D; cm.normal_scale = .18; f.commit(c, cm, "Cushion"); m.commit(c, NxMats.pbr("metal", 1.0, Color("a4adb0"), .5), "Steel"); var b := StandardMaterial3D.new(); b.albedo_color = Color("121516"); b.roughness = .5; sm.commit(c, b, "Rubber"); return c

func _door() -> void: # salida a la calle: marco, hoja abatible con barra y luz de estado
	var x := exit.x; var z := exit.z; g("metal").box(Vector3(x - .58, 1.12, z), Vector3(.12, 2.24, .22), Color.WHITE, 2.0); g("metal").box(Vector3(x + .58, 1.12, z), Vector3(.12, 2.24, .22), Color.WHITE, 2.0); g("metal").box(Vector3(x, 2.30, z), Vector3(1.28, .14, .22), Color.WHITE, 2.0, 0, true); g("void").box(Vector3(x, 1.1, z + .09), Vector3(1.04, 2.2, .02)); g("cyan").box(Vector3(x, 2.46, z - .08), Vector3(.5, .03, .03)); _light(Vector3(x, 2.35, z - .5), Color("a6e9e2"), 1.3, 3.5, false, .6)
	door = Node3D.new(); door.name = "Door"; door.position = Vector3(x - .51, 0, z - .02); add_child(door); var q := NxGeo.new(); q.box(Vector3(.51, 1.11, 0), Vector3(1.0, 2.2, .055), Color.WHITE, 2.0, 0, true); q.box(Vector3(.51, 1.62, -.032), Vector3(.7, .7, .012), Color.WHITE, 2.0); q.box(Vector3(.51, .5, -.032), Vector3(.7, .6, .012), Color.WHITE, 2.0); q.commit(door, NxMats.pbr("metal", 1.8, Color("6c5a45"), .8), "Leaf"); var h := NxGeo.new(); h.tube(Vector3(.90, 1.02, -.03), Vector3(.90, 1.02, -.085), .012, .012, 10); h.tube(Vector3(.92, 1.02, -.085), Vector3(.78, 1.02, -.085), .012, .010, 10); h.tube(Vector3(.90, 1.02, -.028), Vector3(.90, 1.02, -.036), .028, .028, 14); h.commit(door, NxMats.pbr("metal", 1.0, Color("d5dcde"), .35), "Handle")

func _chair(p: Vector3, yaw: float) -> void:
	var o := _office_chair(); o.position = p; o.rotation.y = yaw; add_child(o)
	if colliders: var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var y := CylinderShape3D.new(); y.radius = .30; y.height = .95; c.shape = y; c.position.y = .48; b.add_child(c); o.add_child(b)

func _mat(k: String) -> Material:
	match k:
		"concrete": return NxMats.real("concrete/concrete_wall_008", 4.0, Color("aab0b0"))
		"metal": return NxMats.real("metal/metal_plate", 2.0, Color("7e898c"), .85)
		"crate": return NxMats.pbr("metal", 1.3, Color("39423f"), 1.1)
		"wire": return NxMats.pbr("metal", 1.0, Color("101314"))
		"tube": return NxMats.glow(Color("a8fff4"), 5.5)
		"amber": return NxMats.glow(Color("ffb468"), 6.0)
		"amber_dim": return NxMats.glow(Color("ffb468"), .35)
		"cyan", "led_c": return NxMats.glow(Color("55e9df"), 4.0)
		"led_a": return NxMats.glow(Color("f2b76b"), 4.0)
		"paper":
			var p := StandardMaterial3D.new(); p.albedo_color = Color("b9b4a4"); p.roughness = .9; return p
		"mug":
			var mg := StandardMaterial3D.new(); mg.albedo_color = Color("c9d2d0"); mg.roughness = .25; return mg
		"void":
			var v := StandardMaterial3D.new(); v.albedo_color = Color("030506"); return v
	return NxMats.pbr("concrete", 4.0)

func _process(_d: float) -> void:
	if holo: holo.position.y = 1.95 + .03 * sin(Time.get_ticks_msec() * .001)
