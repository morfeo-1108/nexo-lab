class_name NxBase
extends NxHQ
## Centro de operaciones de cada ciudad, amueblado con piezas reales: banco de radio, equipo, estantería y mapa vivo de la campaña.

const THEME := {
	"facatativa": {"wall": "plaster/painted_plaster_wall", "tint": "d8cfb8", "floor": "concrete/concrete_floor_worn_001", "roof": "metal", "lamp": "ffd9a6", "low": "4f6b5c"},
	"medellin": {"wall": "brick/red_brick_03", "tint": "ffffff", "floor": "concrete/concrete_floor_worn_001", "roof": "concrete", "lamp": "ffe0b8", "low": ""},
	"cali": {"wall": "concrete/concrete_wall_003", "tint": "e8dcc4", "floor": "concrete/concrete_floor_worn_001", "roof": "metal", "lamp": "ffcf98", "low": "2f6f86"},
	"cartagena": {"wall": "stone/coral_stone_wall", "tint": "f4e8d2", "floor": "stone/stone_pavers", "roof": "wood", "lamp": "ffc486", "low": ""},
	"santa_marta": {"wall": "plaster/white_stucco", "tint": "eef0ea", "floor": "stone/stone_pavers", "roof": "wood", "lamp": "ffe3bd", "low": "5f8f98"}}
var cid := "facatativa"
var spots: Dictionary = {}

func _init(city := "facatativa", with_colliders := false) -> void: cid = city; name = "Base"; colliders = with_colliders; exit = Vector3(3.6, 0, 4.86)

func put(path: String, p: Vector3, yaw := 0.0, s := 1.0, solid_ := false, node := "") -> Node3D:
	var n := NxKit.node(path, node, false); n.position = p; n.rotation.y = yaw; n.scale = Vector3.ONE * s; add_child(n)
	if solid_ and colliders: var bb: AABB = n.get_meta("aabb"); var b := StaticBody3D.new(); var c := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = bb.size; c.shape = x; c.position = bb.get_center(); b.add_child(c); n.add_child(b)
	return n

func _floor(W: float, D: float) -> void: var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = Vector3(W + 1, .5, D + 1); cs.shape = x; b.position.y = -.25; b.add_child(cs); add_child(b)

func _wall(c: Vector3, s: Vector3, m: Material) -> void:
	var gg := NxGeo.new(); gg.box(c, s, Color.WHITE, 2.0, 0, true); gg.commit(self, m, "Wall")
	if colliders: var b := StaticBody3D.new(); var cs := CollisionShape3D.new(); var x := BoxShape3D.new(); x.size = s; cs.shape = x; b.position = c; b.add_child(cs); add_child(b)

func _ready() -> void:
	var th: Dictionary = THEME.get(cid, THEME.facatativa); var W := 12.0; var D := 9.6; var H := 3.7; var wm := NxMats.real(th.wall, 2.4, Color(th.tint)); var fl := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(W, D); fl.mesh = pm; fl.layers = NxPlanarReflector.GROUND_LAYER; ground = NxMats.ground(th.floor, 3.0, .10, Color("b8b2a6")); ground.set_shader_parameter("rain", 0.0); fl.material_override = ground; add_child(fl)
	_wall(Vector3(0, -.28, 0), Vector3(W + 1, .5, D + 1), wm); 
	if colliders: _floor(W, D)
	_wall(Vector3(0, H * .5, -D * .5 - .1), Vector3(W + .4, H, .2), wm); _wall(Vector3(-W * .5 - .1, H * .5, 0), Vector3(.2, H, D), wm); _wall(Vector3(W * .5 + .1, H * .5, 0), Vector3(.2, H, D), wm); _wall(Vector3(-1.5, H * .5, D * .5 + .1), Vector3(9.0, H, .2), wm); _wall(Vector3(5.1, H * .5, D * .5 + .1), Vector3(1.8, H, .2), wm); _wall(Vector3(3.6, 3.0, D * .5 + .1), Vector3(1.2, 1.4, .2), wm)
	var roof: Material = {"metal": NxMats.real("metal/corrugated_iron_02", 2.0, Color("9b968e")), "concrete": NxMats.real("concrete/concrete_wall_008", 3.0, Color("c8c8c4")), "wood": NxMats.real("wood/weathered_brown_planks", 1.6, Color("8d6e52"))}[th.roof]; _wall(Vector3(0, H + .06, 0), Vector3(W + .4, .12, D + .4), roof)
	var beam := NxMats.real("wood/weathered_brown_planks", 1.2, Color("7a5d44")) if th.roof == "wood" else NxMats.real("metal/metal_plate", 1.6, Color("6b7476"))
	for k in 5: var gg := NxGeo.new(); gg.box(Vector3(0, H - .12, -3.9 + k * 1.95), Vector3(W, .2, .14), Color.WHITE, 1.0, 0, true); gg.commit(self, beam, "Beam%d" % k)
	if th.low != "": for q in [[Vector3(0, .6, -D * .5 + .006), Vector3(W, 1.2, .012)], [Vector3(-W * .5 + .006, .6, 0), Vector3(.012, 1.2, D)], [Vector3(W * .5 - .006, .6, 0), Vector3(.012, 1.2, D)]]: var gg := NxGeo.new(); gg.box(q[0], q[1]); gg.commit(self, NxMats.real("plaster/painted_plaster_wall", 2.4, Color(th.low) * 1.5), "Low", false)
	# ventana alta con la luz de la calle
	kit.put(NxCity.APT, "window_centered_large_03", Transform3D(Basis(Vector3.UP, PI * .5), Vector3(-W * .5 + .16, 1.0, -.1)), "in", Color.WHITE, Color(.35, .3, 0, 0)); var moon := SpotLight3D.new(); moon.position = Vector3(-W * .5 + .4, 2.9, -1.6); moon.rotation = Vector3(-.6, -PI * .5, 0); moon.light_color = Color("9fc0dc"); moon.light_energy = 3.0; moon.spot_range = 9; moon.spot_angle = 40; moon.light_volumetric_fog_energy = 3.0; add_child(moon)
	# banco de radio (izquierda) y equipo (centro)
	var b := Vector3(-3.6, 0, -4.1); put("office/metal_office_desk", b, 0, 1.0, true); var y := .79; put("office/vintage_radio_transceiver", b + Vector3(-.45, y, -.12), .12); put("office/retro_multimeter", b + Vector3(.12, y, -.16), -.3); put("office/circuit_board", b + Vector3(.30, y, .16), .4, .7); put("office/circuit_board", b + Vector3(-.02, y, .22), 1.9, .5); put("rural_faca/bench_vice_01", b + Vector3(.82, y, .1), 0.0); put("office/desk_lamp_arm_01", b + Vector3(.62, y, -.28), .5); _lampspot(b + Vector3(.35, 1.45, 0)); spots["banco"] = b + Vector3(-.2, 0, .95); put("office/metal_stool_02", b + Vector3(.95, 0, .95), .6, 1.0, true)
	var sp := Vector3(.4, 0, -3.25); _station(sp, 0); spots["equipo"] = sp + Vector3(0, 0, -.1); put("office/Television_01", Vector3(1.86, .79, -4.35), -.25); _crt(Vector3(1.86, .79, -4.35), -.25); put("office/metal_office_desk", Vector3(2.4, 0, -4.2), 0, 1.0, true); put("office/classic_laptop", Vector3(2.75, .79, -4.1), .15)
	# muro de mapa: estado real de la campaña
	_live(Vector3(0.4, 2.45, -D * .5 + .03), Vector2(2.6, 1.46), 0, 3, 1.05); var fr := NxGeo.new(); fr.box(Vector3(.4, 2.45, -D * .5 + .012), Vector3(2.74, 1.6, .03), Color.WHITE, 1.0, 0, true); var fm := StandardMaterial3D.new(); fm.albedo_color = Color("14181a"); fm.roughness = .4; fr.box(Vector3(3.55, 2.35, -D * .5 + .012), Vector3(1.6, .94, .03), Color.WHITE, 1.0, 0, true); fr.commit(self, fm, "Frame"); _live(Vector3(3.55, 2.35, -D * .5 + .03), Vector2(1.5, .84), 0, 4, 1.0)
	# estantería, herramienta y taller
	for q in [[Vector3(-5.55, 0, 1.2), PI * .5], [Vector3(-5.55, 0, 3.4), PI * .5]]: put("office/steel_frame_shelves_01", q[0], q[1], .1, true)
	for k in 9: put(["city/cardboard_box_01", "city/plastic_crate_02", "rural_faca/metal_toolbox"][k % 3], Vector3(-5.6 + .06 * (k % 2), [.12, .60, 1.08][k / 3], .85 + (k % 3) * .38 + (0.0 if k < 5 else 2.0)), PI * .5 + k * .13, .72)
	put("office/worn_metal_rack", Vector3(5.6, 0, -2.2), -PI * .5, 1.0, true); put("rural_faca/metal_tool_chest", Vector3(5.62, 0, -.7), -PI * .5, 1.0, true); put("office/tool_cart", Vector3(5.0, 0, 1.0), -1.3, 1.0, true); put("rural_faca/drill_press_01", Vector3(5.62, .65, -.7), -PI * .5); put("office/drawer_cabinet", Vector3(-1.6, 0, 4.5), PI, 1.0, true)
	put("office/sofa_02", Vector3(-3.7, 0, 4.05), PI, 1.0, true); put("office/plastic_monobloc_chair_01", Vector3(1.0, 0, 3.5), 2.4, 1.0, true); put("office/ceiling_fan", Vector3(0, H - .02, .4)).name = "Fan"; put("rural_faca/ladder_sectioned_01", Vector3(5.75, 0, 2.9), -PI * .5)
	if cid in ["facatativa", "medellin"]: put("rural_faca/portable_welding_cart", Vector3(5.3, 0, 3.9), -2.0, 1.0, true); put("vehicles/old_tyre", Vector3(4.8, 0, -4.2)); put("vehicles/old_tyre", Vector3(4.82, .2, -4.22), 1.0); put("vehicles/old_tyre", Vector3(4.79, .4, -4.2), 2.0)
	if cid in ["cartagena", "santa_marta", "cali"]: put("city/potted_plant_02", Vector3(4.9, 0, 3.9), 1.0, 1.3); put("city/wooden_crate_01", Vector3(4.9, 0, -4.1), .3, 1.0, true); put("city/barrel_03", Vector3(5.5, 0, 2.4), .2, 1.0, true)
	put("office/clipboard", Vector3(-3.15, y, -3.85), .5); put("office/office_notepads", Vector3(-3.0, y, -4.2), .1, .5)
	for x in [-3.0, 2.6]: var fx_ := put("office/mounted_fluorescent_lights", Vector3(x, H - .24, -1.0)); fx_.scale = Vector3(1.6, 1.6, 1.6); g("tube").box(Vector3(x, H - .30, -1.0), Vector3(1.2, .03, .08), Color.WHITE, 1.0, 0, true); _light(Vector3(x, H - .7, -1.0), Color(str(th.lamp)), 3.0, 8.5, true, .5)
	_light(Vector3(.4, 2.0, -3.7), Color("a9dce0"), .7, 4.0, false, .3).light_specular = 0.0; _light(Vector3(-2.6, 2.4, 3.2), Color(str(th.lamp)), 1.2, 5.0, false, .3); _door(); kit.commit(self)
	for k in _g: _g[k].commit(self, _mat(k), k, not (k in ["tube", "amber", "cyan", "led_a", "led_c", "amber_dim", "paper", "wire"]))

func _lampspot(p: Vector3) -> void: var l := SpotLight3D.new(); l.position = p; l.rotation.x = -PI * .5; l.light_color = Color("ffd2a0"); l.light_energy = 4.0; l.spot_range = 2.0; l.spot_angle = 50; l.shadow_enabled = true; add_child(l)

func _crt(p: Vector3, yaw: float) -> void: var q := _live(p + Basis(Vector3.UP, yaw) * Vector3(-.045, .245, .206), Vector2(.36, .27), yaw, 0, 1.0); q.name = "Crt"

func _process(d: float) -> void:
	var f := get_node_or_null("Fan")
	if f: (f as Node3D).rotate_y(d * 2.4)
