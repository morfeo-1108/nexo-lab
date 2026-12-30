extends SceneTree
## Herramienta de compilación (no se exporta): convierte los FBX de Microsoft Rocketbox en escenas y una biblioteca de animación de Godot.
## uso: godot --headless --path . -s res://tools/build_chars.gd -- <ruta a Rocketbox/Assets>

const LEADS := ["Male_Adult_07", "Male_Adult_04", "Business_Female_01"]
const SHAPES := ["AK_01_BrowDownLeft", "AK_02_BrowDownRight", "AK_03_BrowInnerUp", "AK_09_EyeBlinkLeft", "AK_10_EyeBlinkRight", "AK_19_EyeSquintLeft", "AK_20_EyeSquintRight", "AK_25_JawOpen", "AK_30_MouthFrownLeft", "AK_31_MouthFrownRight", "AK_44_MouthSmileLeft", "AK_45_MouthSmileRight", "AK_38_MouthPucker", "AA_VI_01_PP", "AA_VI_02_FF", "AA_VI_07_SS", "AA_VI_10_aa", "AA_VI_11_E", "AA_VI_12_I", "AA_VI_13_O", "AA_VI_14_U"]
var root_dir := ""

func _find(n: Node, c: String) -> Node:
	if n.is_class(c): return n
	for k in n.get_children():
		var r := _find(k, c)
		if r: return r
	return null

func _load(f: String) -> Node:
	var doc := FBXDocument.new(); var st := FBXState.new(); doc.append_from_file(f, st, 0, f.get_base_dir()); return doc.generate_scene(st, 30.0)

func _init() -> void:
	root_dir = OS.get_cmdline_user_args()[0]
	for g in DirAccess.get_directories_at(root_dir + "/Avatars"):
		for n in DirAccess.get_directories_at(root_dir + "/Avatars/" + g): if n.find("Construction") < 0: _avatar(n, root_dir + "/Avatars/%s/%s/Export/%s_facial.fbx" % [g, n, n])
	_anims("m"); _anims("f"); quit()

func _mat(n: String, part: String) -> StandardMaterial3D:
	var b := "res://chars/tex/%s_" % n.to_lower(); var m := StandardMaterial3D.new(); m.resource_name = part; m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC; m.metallic_specular = .45
	if part == "opacity":
		m.albedo_texture = load(b + "opacity_c.png"); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS; m.cull_mode = BaseMaterial3D.CULL_DISABLED; m.roughness = .55; return m
	m.albedo_texture = load(b + part + "_c.jpg"); m.normal_enabled = true; m.normal_texture = load(b + part + "_n.jpg"); m.normal_scale = 1.0; m.roughness_texture = load(b + part + "_r.jpg"); m.roughness = 1.0
	if part == "head": m.subsurf_scatter_enabled = true; m.subsurf_scatter_strength = .22; m.subsurf_scatter_skin_mode = true
	return m

## Subdivisión 1→4 con teselado de Phong: suaviza la silueta y conserva UV, pesos y formas faciales.
func _subdivide(a: Array, bs: Array) -> void:
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]; var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]; var T: PackedFloat32Array = a[Mesh.ARRAY_TANGENT]; var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]; var B: PackedInt32Array = a[Mesh.ARRAY_BONES]; var W: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]; var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]; var J := PackedInt32Array(); var mids := {}; var nb := B.size() / V.size(); var SV: Array = []; var SN: Array = []
	for s in bs: SV.append(s[Mesh.ARRAY_VERTEX]); SN.append(s[Mesh.ARRAY_NORMAL])
	var mid := func(i: int, j: int) -> int:
		var k := mini(i, j) * 1000003 + maxi(i, j)
		if mids.has(k): return mids[k]
		var p := V[i]; var q := V[j]; var c := (p + q) * .5; var f := ((c - N[i] * (c - p).dot(N[i])) + (c - N[j] * (c - q).dot(N[j]))) * .5; var off := (f - c) * .6; var id := V.size()
		V.append(c + off); N.append((N[i] + N[j]).normalized()); U.append((U[i] + U[j]) * .5)
		if T.size() > 0: var t := (Vector3(T[i * 4], T[i * 4 + 1], T[i * 4 + 2]) + Vector3(T[j * 4], T[j * 4 + 1], T[j * 4 + 2])).normalized(); T.append_array([t.x, t.y, t.z, T[i * 4 + 3]])
		var w := {}
		for z in nb: w[B[i * nb + z]] = w.get(B[i * nb + z], 0.0) + W[i * nb + z] * .5; w[B[j * nb + z]] = w.get(B[j * nb + z], 0.0) + W[j * nb + z] * .5
		var ks := w.keys(); ks.sort_custom(func(x: int, y: int) -> bool: return w[x] > w[y]); var tot := 0.0
		for z in nb: tot += w[ks[z]] if z < ks.size() else 0.0
		for z in nb: B.append(ks[z] if z < ks.size() else 0); W.append(w[ks[z]] / tot if z < ks.size() else 0.0)
		for z in SV.size(): var sv: PackedVector3Array = SV[z]; var sn: PackedVector3Array = SN[z]; sv.append((sv[i] + sv[j]) * .5 + off); sn.append((sn[i] + sn[j]).normalized()); SV[z] = sv; SN[z] = sn
		mids[k] = id; return id
	for t in range(0, I.size(), 3):
		var x := I[t]; var y := I[t + 1]; var z := I[t + 2]; var xy: int = mid.call(x, y); var yz: int = mid.call(y, z); var zx: int = mid.call(z, x); J.append_array([x, xy, zx, xy, y, yz, zx, yz, z, xy, yz, zx])
	a[Mesh.ARRAY_VERTEX] = V; a[Mesh.ARRAY_NORMAL] = N; a[Mesh.ARRAY_TANGENT] = T if T.size() > 0 else null; a[Mesh.ARRAY_TEX_UV] = U; a[Mesh.ARRAY_BONES] = B; a[Mesh.ARRAY_WEIGHTS] = W; a[Mesh.ARRAY_INDEX] = J
	for s in bs.size(): bs[s][Mesh.ARRAY_VERTEX] = SV[s]; bs[s][Mesh.ARRAY_NORMAL] = SN[s]; bs[s][Mesh.ARRAY_TANGENT] = null

func _avatar(n: String, f: String) -> void:
	var sc := _load(f); var sk := _find(sc, "Skeleton3D") as Skeleton3D; var src: MeshInstance3D = null
	for c in sc.find_children("*", "MeshInstance3D", true, false): if c.mesh and c.mesh.get_surface_count() > 0: src = c
	if src == null: print("SIN MALLA ", n); return
	var mesh := src.mesh as ArrayMesh; var names: Array = []; for i in mesh.get_blend_shape_count(): names.append(str(mesh.get_blend_shape_name(i)))
	if n == "Male_Adult_07": print("formas origen ", names.size(), " ", names.slice(0, 4))
	var out := Node3D.new(); out.name = n; var s2 := Skeleton3D.new(); s2.name = "Skeleton3D"; out.add_child(s2); s2.owner = out; s2.transform = sk.transform
	for i in sk.get_bone_count(): s2.add_bone(sk.get_bone_name(i)); if sk.get_bone_parent(i) >= 0: s2.set_bone_parent(i, sk.get_bone_parent(i))
	for i in sk.get_bone_count(): s2.set_bone_rest(i, sk.get_bone_rest(i)); s2.set_bone_pose(i, sk.get_bone_pose(i))
	var tris := 0; var shapes_ok := 0
	for part in ["body", "head"]:
		var am := ArrayMesh.new(); am.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED; var keep: Array = []
		if part == "head":
			for s in SHAPES:
				var ix := -1
				for q in names.size(): if names[q].ends_with(s): ix = q
				if ix >= 0: keep.append(ix); am.add_blend_shape(s)
		for i in mesh.get_surface_count():
			var mn: String = src.get_active_material(i).resource_name if src.get_active_material(i) else ""; var isbody := mn.find("body") >= 0
			if isbody != (part == "body"): continue
			var a := mesh.surface_get_arrays(i); var bs: Array = []; var all := mesh.surface_get_blend_shape_arrays(i)
			for k in keep: var q: Array = all[k].duplicate(); q.resize(3); bs.append(q)
			if n in LEADS: _subdivide(a, bs)
			else: for q in bs: q[Mesh.ARRAY_TANGENT] = null
			for z in range(5, Mesh.ARRAY_MAX): if z not in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_INDEX]: a[z] = null
			a[Mesh.ARRAY_COLOR] = null
			var st := SurfaceTool.new(); st.create_from_arrays(a) # tangentes coherentes
			if bs.is_empty(): st.generate_tangents(); a = st.commit_to_arrays()
			for q in bs: q[Mesh.ARRAY_TANGENT] = a[Mesh.ARRAY_TANGENT]
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, bs); var si := am.get_surface_count() - 1; am.surface_set_name(si, mn); am.surface_set_material(si, _mat(n, "opacity" if mn.find("opacity") >= 0 else part)); tris += a[Mesh.ARRAY_INDEX].size() / 3
		shapes_ok = am.get_blend_shape_count(); var mi := MeshInstance3D.new(); mi.name = part.capitalize(); mi.mesh = am; mi.skin = src.skin; s2.add_child(mi); mi.owner = out; mi.skeleton = NodePath("..")
	var ps := PackedScene.new(); ps.pack(out); var e := ResourceSaver.save(ps, "res://chars/%s.scn" % n.to_lower(), ResourceSaver.FLAG_COMPRESS); print(n, " tris ", tris, " huesos ", s2.get_bone_count(), " formas ", shapes_ok, " guardado ", e); sc.free(); out.free()

func _anims(sex: String) -> void:
	var lib := AnimationLibrary.new(); var done := {}
	for d in DirAccess.get_directories_at(root_dir + "/Animations"):
		for f in DirAccess.get_files_at(root_dir + "/Animations/" + d):
			if not f.begins_with(sex + "_") or not f.ends_with(".max.fbx"): continue
			var name_ := f.trim_prefix(sex + "_").trim_suffix(".max.fbx"); if done.has(name_): continue
			var sc := _load(root_dir + "/Animations/" + d + "/" + f); var ap := _find(sc, "AnimationPlayer") as AnimationPlayer; var src := ap.get_animation(ap.get_animation_list()[0]); var an := Animation.new(); an.length = src.length; an.step = 1.0 / 30.0; var loop := name_.contains("idle") or name_.begins_with("walk_") and not (name_.contains("start") or name_.contains("stop") or name_.contains("to_")) or name_.begins_with("run_") and not (name_.contains("stop") or name_.contains("to_")) or name_.contains("breathe") or name_.begins_with("work") or name_.contains("talk") or name_.contains("listen") or name_.contains("textmessage"); an.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE; var drift := Vector3.ZERO
			for t in src.get_track_count():
				var p := src.track_get_path(t); var bone := str(p.get_concatenated_subnames()); var ty := src.track_get_type(t)
				if bone == "" or bone.contains("Nub") or bone.contains("Footsteps") or ty == Animation.TYPE_SCALE_3D: continue
				if ty == Animation.TYPE_POSITION_3D and bone not in ["Bip01", "Bip01 Pelvis"]: continue
				var nt := an.add_track(ty); an.track_set_path(nt, "Skeleton3D:" + bone); an.track_set_interpolation_type(nt, Animation.INTERPOLATION_LINEAR); var kc := src.track_get_key_count(t)
				if ty == Animation.TYPE_POSITION_3D and bone == "Bip01": drift = src.track_get_key_value(t, kc - 1) - src.track_get_key_value(t, 0)
				for k in kc: an.track_insert_key(nt, src.track_get_key_time(t, k), src.track_get_key_value(t, k))
			# el importador descarta pistas constantes: se completan con la pose del esqueleto de la captura
			var sk := _find(sc, "Skeleton3D") as Skeleton3D
			for b in sk.get_bone_count():
				var bn := sk.get_bone_name(b)
				if bn.contains("Nub") or bn.contains("Footsteps"): continue
				var pa := NodePath("Skeleton3D:" + bn)
				if an.find_track(pa, Animation.TYPE_ROTATION_3D) < 0: var nt := an.add_track(Animation.TYPE_ROTATION_3D); an.track_set_path(nt, pa); an.track_insert_key(nt, 0.0, sk.get_bone_pose_rotation(b))
				if bn == "Bip01" and an.find_track(pa, Animation.TYPE_POSITION_3D) < 0: var nt := an.add_track(Animation.TYPE_POSITION_3D); an.track_set_path(nt, pa); an.track_insert_key(nt, 0.0, sk.get_bone_pose_position(b))
			# locomoción sobre el sitio: se resta el avance; la velocidad queda en los metadatos
			if name_.begins_with("walk") or name_.begins_with("run"):
				var rt := an.find_track(NodePath("Skeleton3D:Bip01"), Animation.TYPE_POSITION_3D)
				for k in an.track_get_key_count(rt): var v: Vector3 = an.track_get_key_value(rt, k); var u := an.track_get_key_time(rt, k) / an.length; an.track_set_key_value(rt, k, Vector3(v.x - drift.x * u, v.y, v.z - drift.z * u))
				an.set_meta("speed", drift.z / an.length)
			an.set_meta("drift", drift); done[name_] = 1; lib.add_animation(name_, an); print(sex, " ", name_, " %.2fs pistas %d deriva %s %s" % [an.length, an.get_track_count(), drift, d.right(6)]); sc.free()
	# marcha normalizada: 1 ciclo = 1 s, con el pie izquierdo adelante en t = 0, para mezclar velocidades sin patinar
	var ch: Node3D = load("res://chars/%s.scn" % ("male_adult_07" if sex == "m" else "business_female_01")).instantiate(); var sk: Skeleton3D = ch.get_node("Skeleton3D"); var lf := sk.find_bone("Bip01 L Foot"); var rf := sk.find_bone("Bip01 R Foot"); var N := 32
	for nm in ["walk_slow_01", "walk_neutral", "walk_fast_01", "run_neutral", "run_fast_01"]:
		var an := lib.get_animation(nm); var best := -9.0; var off := 0.0
		for q in N:
			_pose(sk, an, an.length * q / N); var v := _fk(sk, lf).z - _fk(sk, rf).z
			if v > best: best = v; off = float(q) / N
		var o := Animation.new(); o.length = 1.0; o.step = 1.0 / N; o.loop_mode = Animation.LOOP_LINEAR; o.set_meta("speed", an.get_meta("speed")); o.set_meta("cps", 1.0 / an.length)
		for t in an.get_track_count():
			var ty := an.track_get_type(t); var nt := o.add_track(ty); o.track_set_path(nt, an.track_get_path(t))
			for q in N + 1: var tm := fposmod(off + float(q) / N, 1.0) * an.length; o.track_insert_key(nt, float(q) / N, an.rotation_track_interpolate(t, tm) if ty == Animation.TYPE_ROTATION_3D else an.position_track_interpolate(t, tm))
		lib.add_animation("loco_" + nm, o); print(sex, " loco ", nm, " %.2f m/s desfase %.2f zancada %.2f" % [an.get_meta("speed"), off, best])
	ch.free()
	# sentado: se traslada al punto donde termina la captura de sentarse
	for nm in lib.get_animation_list():
		if nm.begins_with("sit_chair") or nm == "sit_stand_up_chair_01":
			var an := lib.get_animation(nm); var rt := an.find_track(NodePath("Skeleton3D:Bip01"), Animation.TYPE_POSITION_3D)
			for k in an.track_get_key_count(rt): an.track_set_key_value(rt, k, an.track_get_key_value(rt, k) + Vector3(0, 0, -.46))
	print("BIBLIOTECA ", sex, " ", lib.get_animation_list().size(), " ", ResourceSaver.save(lib, "res://chars/anim_%s.res" % sex, ResourceSaver.FLAG_COMPRESS))

func _pose(sk: Skeleton3D, an: Animation, t: float) -> void:
	for i in an.get_track_count():
		var b := sk.find_bone(str(an.track_get_path(i).get_concatenated_subnames()))
		if b < 0: continue
		if an.track_get_type(i) == Animation.TYPE_ROTATION_3D: sk.set_bone_pose_rotation(b, an.rotation_track_interpolate(i, t))
		else: sk.set_bone_pose_position(b, an.position_track_interpolate(i, t))

func _fk(sk: Skeleton3D, b: int) -> Vector3: # cinemática directa a mano: fuera del árbol el esqueleto no se actualiza
	var x := Transform3D.IDENTITY
	while b >= 0: x = sk.get_bone_pose(b) * x; b = sk.get_bone_parent(b)
	return x.origin
