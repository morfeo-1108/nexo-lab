class_name NxHuman
extends Node3D
## Humano con recursos de Microsoft Rocketbox (MIT): 81 huesos, malla con cara y dedos, captura de movimiento y AnimationTree.
## Mira hacia -Z. `speed` en m/s gobierna la marcha.

signal action_done(name: String)
const LOCO := [["loco_walk_slow_01", .8], ["loco_walk_neutral", 1.4], ["loco_run_neutral", 3.07], ["loco_run_fast_01", 5.84]]
var model := "male_adult_07"
var speed := 0.0
var crouch := 0.0
var air := false
var phase := 0.0
var look_yaw := 0.0: set = _set_look
var talking := false
var idle := "idle_breathe_01"
var umbrella := false
var player_rig := false
var rig: Node3D
var skel: Skeleton3D
var head: MeshInstance3D
var body: MeshInstance3D
var mod: NxRigMod
var tree: AnimationTree
var lib: AnimationLibrary
var seat := "" ## "", in, idle, out
var typing := false
var keyboard: Node3D
var _sp := 0.0
var _seat_t := 0.0
var _act := ""
var _act_t := 0.0
var _airw := 0.0
var _blink := 2.0
var _t := 0.0
var _seed := 0.0
var _um: Node3D
static var _libs: Dictionary = {}

func _init(m := "male_adult_07", player := false) -> void: model = m; player_rig = player

func _set_look(v: float) -> void:
	look_yaw = v
	if mod: mod.look_yaw = v

func female() -> bool: return model.contains("female")

func _ready() -> void:
	_seed = randf() * 9.0; rig = (load("res://chars/%s.scn" % model) as PackedScene).instantiate(); rig.rotation.y = PI; add_child(rig); skel = rig.get_node("Skeleton3D"); head = skel.get_node("Head"); body = skel.get_node("Body")
	for mi in [head, body]: (mi as MeshInstance3D).extra_cull_margin = 1.0; (mi as MeshInstance3D).layers = 1 | 256
	for i in head.mesh.get_surface_count(): var hm := head.mesh.surface_get_material(i) as StandardMaterial3D; if hm: hm.metallic_specular = .04 # sin esto el pelo refleja blanco a contraluz
	mod = NxRigMod.new(); mod.name = "Rig"; skel.add_child(mod); mod.look_yaw = look_yaw; var sx := "f" if female() else "m"
	if not _libs.has(sx): _libs[sx] = load("res://chars/anim_%s.res" % sx)
	lib = _libs[sx]; var ap := AnimationPlayer.new(); ap.name = "Anim"; rig.add_child(ap); ap.root_node = NodePath(".."); ap.add_animation_library("a", lib); _tree(ap)
	if umbrella: _umbrella()
	add_child(contact(Vector3(.78, .5, .78)))

## Oscurecimiento del suelo bajo los pies: sin él la figura parece flotar en la penumbra.
static var _ct: GradientTexture2D
static func contact(size: Vector3) -> Decal:
	if _ct == null: var g := Gradient.new(); g.set_color(0, Color(0, 0, 0, .72)); g.set_color(1, Color(0, 0, 0, 0)); g.add_point(.45, Color(0, 0, 0, .34)); _ct = GradientTexture2D.new(); _ct.gradient = g; _ct.fill = GradientTexture2D.FILL_RADIAL; _ct.fill_from = Vector2(.5, .5); _ct.fill_to = Vector2(.5, 0); _ct.width = 64; _ct.height = 64
	var d := Decal.new(); d.name = "Contacto"; d.texture_albedo = _ct; d.size = size; d.position.y = .04; d.upper_fade = .8; d.lower_fade = .8; d.normal_fade = .4; d.distance_fade_enabled = true; d.distance_fade_begin = 22.0; d.distance_fade_length = 8.0; return d

func _an(n: String) -> AnimationNodeAnimation: var a := AnimationNodeAnimation.new(); a.animation = "a/" + n; return a

func _tree(ap: AnimationPlayer) -> void:
	var bt := AnimationNodeBlendTree.new(); var bs := AnimationNodeBlendSpace1D.new(); bs.min_space = .5; bs.max_space = 6.0; bs.sync = true
	for p in LOCO: bs.add_blend_point(_an(p[0]), p[1], -1, p[0])
	bt.add_node("loco", bs); bt.add_node("cad", AnimationNodeTimeScale.new()); bt.connect_node("cad", 0, "loco"); bt.add_node("idle", _an(idle)); bt.add_node("mv", AnimationNodeBlend2.new()); bt.connect_node("mv", 0, "idle"); bt.connect_node("mv", 1, "cad")
	bt.add_node("airp", _an("loco_run_neutral")); bt.add_node("airs", AnimationNodeTimeScale.new()); bt.connect_node("airs", 0, "airp"); bt.add_node("air", AnimationNodeBlend2.new()); bt.connect_node("air", 0, "mv"); bt.connect_node("air", 1, "airs")
	bt.add_node("up", _an("umbrella_idle_01")); var ub := AnimationNodeBlend2.new(); ub.filter_enabled = true
	for b in ["R Clavicle", "R UpperArm", "R Forearm", "R Hand", "R Finger0", "R Finger01", "R Finger02", "R Finger1", "R Finger11", "R Finger12", "R Finger2", "R Finger21", "R Finger22", "R Finger3", "R Finger31", "R Finger32", "R Finger4", "R Finger41", "R Finger42"]: ub.set_filter_path(NodePath("Skeleton3D:Bip01 " + b), true)
	bt.add_node("umb", ub); bt.connect_node("umb", 0, "air"); bt.connect_node("umb", 1, "up"); bt.add_node("actn", _an("work_table")); var os := AnimationNodeOneShot.new(); os.fadein_time = .28; os.fadeout_time = .35; bt.add_node("act", os); bt.connect_node("act", 0, "umb"); bt.connect_node("act", 1, "actn")
	var tr := AnimationNodeTransition.new(); tr.xfade_time = .18
	for q in [["free", ""], ["in", "sit_down_chair_01"], ["idle", "sit_chair_breathe_01"], ["out", "sit_stand_up_chair_01"]]: tr.add_input(q[0])
	bt.add_node("mode", tr); bt.connect_node("mode", 0, "act"); var i := 1
	for q in [["sin", "sit_down_chair_01"], ["sid", "sit_chair_breathe_01"], ["sou", "sit_stand_up_chair_01"]]: bt.add_node(q[0], _an(q[1])); bt.connect_node("mode", i, q[0]); i += 1
	bt.connect_node("output", 0, "mode"); tree = AnimationTree.new(); tree.tree_root = bt; rig.add_child(tree); tree.anim_player = tree.get_path_to(ap); tree.root_node = NodePath(".."); tree.active = true; tree.set("parameters/airs/scale", .12); tree.set("parameters/umb/blend_amount", 1.0 if umbrella else 0.0); tree.set("parameters/mode/transition_request", "free"); tree.advance(_seed)

## Reproduce una captura completa una vez (puerta, teléfono, trabajo en mesa…).
func act(n: String, from := 0.0, secs := 0.0) -> void:
	((tree.tree_root as AnimationNodeBlendTree).get_node("actn") as AnimationNodeAnimation).animation = "a/" + n; _act = n; _act_t = secs if secs > 0.0 else lib.get_animation(n).length - .35; tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FIRE)
	if from > 0.0: tree.advance(0.0)

func stop_act() -> void:
	if _act != "": tree.set("parameters/act/request", AnimationNodeOneShot.ONE_SHOT_REQUEST_FADE_OUT); var n := _act; _act = ""; action_done.emit(n)

func busy() -> bool: return _act != "" or seat != ""

func sit(on := true) -> void:
	if on and seat == "": seat = "in"; _seat_t = lib.get_animation("sit_down_chair_01").length - .05; tree.set("parameters/mode/transition_request", "in")
	elif not on and seat == "idle": seat = "out"; typing = false; _seat_t = lib.get_animation("sit_stand_up_chair_01").length - .05; tree.set("parameters/mode/transition_request", "out")

func sit_now() -> void: seat = "idle"; tree.set("parameters/mode/transition_request", "idle"); tree.advance(.5)

var _helmet: BoneAttachment3D
var mount: Dictionary = {}

## Monta en una moto o bicicleta. `m` viene de data/street.json (asiento, manillar, pies, parrilla).
func ride(m: Dictionary, crank := 0.0, helmet := Color(0, 0, 0, 0), behind := false) -> void:
	mount = m; if not is_node_ready(): ready.connect(ride.bind(m, crank, helmet, behind), CONNECT_ONE_SHOT); return
	sit_now(); var inv := (rig.transform * skel.transform).affine_inverse(); var st: Array = m.parrilla if behind else m.asiento; var bar: Array = m.manillar; var ft: Array = m.pies; var sy := float(st[0]) + .085; var sz := float(st[1]); var H: Array = []; var F: Array = []
	for s in [-1.0, 1.0]: H.append(null if behind else inv * Vector3(s * float(bar[2]), float(bar[0]) + .035, float(bar[1]) + .07)); F.append(inv * Vector3(s * (float(ft[2]) + .02), float(ft[0]) + (.10 if crank <= 0.0 else .11), float(ft[1]) + (.06 if not behind else .3)))
	var reach := absf(float(bar[1]) + .07 - sz); mod.ride = {"seat": inv * Vector3(0, sy, sz), "hands": H, "feet": F, "lean": .12 if behind else clampf((reach - .34) * 1.5, .05, .62), "crank": crank}
	if helmet.a > 0.0: _wear(helmet)

func unride() -> void:
	mod.ride = {}; mount = {}; if _helmet: _helmet.queue_free(); _helmet = null

func _wear(c: Color) -> void:
	if _helmet: return
	NxStreet.warm(); _helmet = BoneAttachment3D.new(); _helmet.bone_name = "Bip01 Head"; skel.add_child(_helmet); var b := skel.find_bone("Bip01 Head"); var r := skel.get_bone_global_rest(b); var m := MeshInstance3D.new(); m.mesh = NxKit._src["st"]["casco"][0]; m.layers = 1 | 256; var p := (m.mesh as ArrayMesh).surface_get_material(0).duplicate() as StandardMaterial3D; p.albedo_color = c; m.set_surface_override_material(0, p); m.transform = r.affine_inverse() * Transform3D(Basis(Vector3.UP, PI), r.origin + Vector3(0, .095, .03)); _helmet.add_child(m)

func _process(d: float) -> void:
	_t += d; _sp = move_toward(_sp, speed, d * 7.0); var c := 0.0; var pts := [[.8, .68], [1.4, .94], [3.07, 1.30], [5.84, 1.67]]; var v := clampf(_sp, .5, 6.0); c = lerpf(.45, .68, v / .8) if v < .8 else 1.7
	for i in 3: if v >= pts[i][0] and v <= pts[i + 1][0]: c = lerpf(pts[i][1], pts[i + 1][1], (v - pts[i][0]) / (pts[i + 1][0] - pts[i][0]))
	phase += d * c * TAU * (1.0 if _sp > .15 else 0.0); tree.set("parameters/loco/blend_position", v); tree.set("parameters/cad/scale", c); tree.set("parameters/mv/blend_amount", smoothstep(0.0, .7, _sp)); _airw = move_toward(_airw, 1.0 if air else 0.0, d * 5.0); tree.set("parameters/air/blend_amount", _airw * .85); mod.crouch = crouch
	if _act != "": _act_t -= d; if _act_t <= 0.0: stop_act()
	if seat in ["in", "out"]:
		_seat_t -= d
		if _seat_t <= 0.0:
			if seat == "in": seat = "idle"; tree.set("parameters/mode/transition_request", "idle"); action_done.emit("sit")
			else: seat = ""; tree.set("parameters/mode/transition_request", "free"); action_done.emit("stand")
	mod.hand_w = 1.0 if typing and keyboard and seat == "idle" else 0.0
	if keyboard and typing:
		for i in 2: var s := -1.0 if i == 0 else 1.0; var k := sin(_t * (9.0 + i * 2.3)) * sin(_t * 1.7 + i * 2.0); mod.hands[i] = keyboard.global_transform * Transform3D(Basis.IDENTITY, Vector3(s * (.115 + .02 * sin(_t * 1.3 + i)), .058 + .009 * k, .105 + .010 * sin(_t * 2.1 + i * 3.0)))
	_face(d)
	if _um: var h := skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Bip01 R Hand")); _um.global_transform = Transform3D(Basis(Vector3.UP, global_rotation.y) * Basis(Vector3.RIGHT, .06), h.origin + Vector3(0, -.12, 0) + global_basis * Vector3(0, 0, -.07))

func _shape(n: String, v: float) -> void: head.set("blend_shapes/" + n, v)

func _face(d: float) -> void:
	_blink -= d; var b := 0.0
	if _blink < 0.0: b = sin(clampf(-_blink / .16, 0, 1) * PI); if _blink < -.16: _blink = 2.0 + fmod(_t * 7.31 + _seed, 3.2)
	_shape("AK_09_EyeBlinkLeft", b); _shape("AK_10_EyeBlinkRight", b); var br := .12 + .12 * sin(_t * .37 + _seed); _shape("AK_03_BrowInnerUp", br + (.22 * maxf(0, sin(_t * 1.9)) if talking else 0.0)); _shape("AK_19_EyeSquintLeft", .12); _shape("AK_20_EyeSquintRight", .12)
	var vs := ["AA_VI_10_aa", "AA_VI_13_O", "AA_VI_11_E", "AA_VI_01_PP", "AA_VI_12_I", "AA_VI_07_SS"]; var k := int(_t * 7.0) % vs.size(); var f := sin(fmod(_t * 7.0, 1.0) * PI) * (.55 + .35 * sin(_t * 3.1))
	for i in vs.size(): _shape(vs[i], (f if i == k else 0.0) if talking else 0.0)

func first_person(on: bool) -> void:
	for m in [head, body]: (m as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if on else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

func head_pos() -> Vector3: return skel.global_transform * skel.get_bone_global_pose(skel.find_bone("Bip01 Head")).origin

func _umbrella() -> void:
	_um = Node3D.new(); _um.top_level = true; add_child(_um); var g := NxGeo.new(); g.tube(Vector3(0, 0, 0), Vector3(0, .98, 0), .009, .007, 8); g.tube(Vector3(0, -.02, 0), Vector3(0, .1, 0), .016, .015, 10); g.commit(_um, NxMats.pbr("metal", 1.0, Color("2b2f32"), .5), "Shaft"); var c := NxGeo.new(); var seg := 48; var col := Color("14191d")
	for j in 6:
		var a0 := j / 6.0; var a1 := (j + 1) / 6.0
		for i in seg:
			var p := func(a: float, q: int) -> Vector3: var an := TAU * q / seg; var sc := 1.0 - .035 * a * absf(sin(an * 4.0)); return Vector3(cos(an) * .56 * a * sc, .98 - a * a * .20 + .018 * a * absf(sin(an * 4.0)), sin(an) * .56 * a * sc)
			c.quad(p.call(a0, i + 1), p.call(a0, i), p.call(a1, i), p.call(a1, i + 1), Vector2(i / 8.0, a0), Vector2((i + 1) / 8.0, a1), col)
	var m := NxMats.pbr("fabric", .8, [Color("20262b"), Color("5a1f1f"), Color("1f3b4a"), Color("4a4636")][int(_seed) % 4], .35).duplicate() as StandardMaterial3D; m.uv1_triplanar = false; m.cull_mode = BaseMaterial3D.CULL_DISABLED; c.commit(_um, m, "Canopy")
