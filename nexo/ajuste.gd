class_name NxAjuste
extends Node
## «Ajustar a mi PC»: carga Facatativá, mide cuadros por segundo con varias calidades en dos sitios y guarda la mejor que va fluida.
## Si junto al ejecutable hay un «medir.txt» con la palabra medir, corre solo, escribe el resultado en el registro, guarda capturas en user://medicion y, con «salir», cierra.

const TRY := [[1, 1.0], [1, .77], [0, 1.0], [0, .85], [0, .7], [0, .55]]
const SPOTS := [["taller", Vector3(8.6, .4, -118.0), 0.35], ["parque", Vector3(124.0, .4, -80.0), -.7]]
const GOAL := 45.0
var w: Variant
var lbl: Label
var opts := ""
var auto := false
var out: Array = []
var _stop := false

static func note() -> String: return OS.get_executable_path().get_base_dir().path_join("medir.txt")

static func pending() -> bool: return not OS.has_feature("editor") and FileAccess.file_exists(note()) and FileAccess.get_file_as_string(note()).contains("medir")

func _ready() -> void:
	auto = pending(); if auto: opts = FileAccess.get_file_as_string(note())
	var cl := CanvasLayer.new(); cl.layer = 90; add_child(cl); var bg := ColorRect.new(); bg.color = Color(.01, .025, .035, .82); bg.position = Vector2(0, 0); bg.size = Vector2(4000, 74); cl.add_child(bg); lbl = Story.label(cl, "", 21, Color("eef4f3")); lbl.position = Vector2(34, 22); _go.call_deferred()

func _input(e: InputEvent) -> void: if e.is_action_pressed("ui_cancel"): _stop = true; get_viewport().set_input_as_handled()

func _say(t: String) -> void: lbl.text = t + "        Esc: cancelar"

func _load(q: int) -> void:
	if w: w.queue_free(); await get_tree().process_frame; await get_tree().process_frame
	Story.quality = q; Story.scale3d = 1.0; Story.city = "facatativa"; Story.hour = 16.5; w = load("res://scenes/world.tscn").instantiate(); add_child(w); await get_tree().process_frame; w.hud.visible = false; w.set_process_unhandled_input(false); w.pl.locked = true; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	for n in w.get_children(): if n is NxRitmo: n.queue_free()

func _wait(s: float) -> void:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < s * 1000.0 and not _stop: await get_tree().process_frame

## Cuadros por segundo medios y el tiempo del 5 % más lento.
func _measure(s: float) -> Array:
	var v: Array = []; var a := Time.get_ticks_usec(); var t0 := a; var g := 0.0; var rid := get_viewport().get_viewport_rid(); RenderingServer.viewport_set_measure_render_time(rid, true)
	while Time.get_ticks_usec() - t0 < s * 1e6 and not _stop: await get_tree().process_frame; var b := Time.get_ticks_usec(); v.append((b - a) / 1000.0); a = b; g += RenderingServer.viewport_get_measured_render_time_gpu(rid)
	if v.is_empty(): return [0.0, 999.0, 0.0]
	var n := v.size(); v.sort(); return [n * 1e6 / float(Time.get_ticks_usec() - t0), v[mini(n - 1, int(n * .95))], g / n]

func _spot(i: int) -> void: var s: Array = SPOTS[i]; w.pl.global_position = s[1]; w.pl.velocity = Vector3.ZERO; w.pl.yaw = s[2]; w.pl.human.rotation.y = s[2]; (w.city as NxFaca).prepare(s[1], 90.0)

## Pasa por los sitios para que se compilen los sombreadores antes de medir.
func _warm() -> void:
	for i in SPOTS.size(): _spot(i); await _wait(6.0)

func _shot(n: String) -> void:
	if "fotos" not in opts: return
	for i in 3: await get_tree().process_frame
	await RenderingServer.frame_post_draw; DirAccess.make_dir_recursive_absolute("user://medicion"); get_viewport().get_texture().get_image().save_jpg("user://medicion/%s.jpg" % n, .9)

## Diagnóstico: cuánto cuesta cada parte en esta tarjeta. Se pide con «perfil» en medir.txt.
func _profile() -> void:
	lbl.add_theme_color_override("font_color", Color("f2b76b"))
	for q in [1, 0]:
		_say("DIAGNÓSTICO, esto no es el juego. Cargando"); await _load(q); await _warm(); Story.scale3d = .77; Story.apply_scale()
		for i in SPOTS.size():
			_spot(i); await _wait(2.0); await _probe("q%d %s completo" % [q, SPOTS[i][0]], true)
			Story.scale3d = .5; Story.apply_scale(); await _probe("q%d %s escala .5" % [q, SPOTS[i][0]]); Story.scale3d = 1.0; Story.apply_scale(); await _probe("q%d %s escala 1" % [q, SPOTS[i][0]]); Story.scale3d = .77; Story.apply_scale()
			var sun: DirectionalLight3D = w.atm.sun; sun.shadow_enabled = false; await _probe("q%d %s sin sombra del sol" % [q, SPOTS[i][0]]); sun.shadow_enabled = true
			w.traffic.visible = false; await _probe("q%d %s sin tráfico" % [q, SPOTS[i][0]]); w.traffic.visible = true
			w.map.get_parent().visible = false; await _probe("q%d %s sin mapa" % [q, SPOTS[i][0]]); w.map.get_parent().visible = true
			w.process_mode = Node.PROCESS_MODE_DISABLED; await _probe("q%d %s sin lógica" % [q, SPOTS[i][0]]); w.process_mode = Node.PROCESS_MODE_INHERIT
			var e: Environment = w.env
			if q == 0:
				for f in ["ssao_enabled", "volumetric_fog_enabled", "ssr_enabled", "ssil_enabled", "glow_enabled"]:
					var was: bool = e.get(f); e.set(f, not was); await _probe("q0 %s %s %s" % [SPOTS[i][0], "sin" if was else "con", f]); e.set(f, was)
				w.refl.set_quality(.4); await _probe("q0 %s con reflejo planar" % SPOTS[i][0]); w.refl.set_quality(0.0); get_viewport().msaa_3d = Viewport.MSAA_2X; await _probe("q0 %s con MSAA 2x" % SPOTS[i][0]); get_viewport().msaa_3d = Viewport.MSAA_DISABLED
				Story.quality = 2; Story.scale3d = .67; Story.apply_scale(); await _probe("q0 %s con FSR2 .67" % SPOTS[i][0]); Story.quality = 0; Story.scale3d = .77; Story.apply_scale()
			w.city.visible = false; await _probe("q%d %s sin ciudad" % [q, SPOTS[i][0]]); w.city.visible = true
			if _stop: return

func _probe(n: String, pic := false) -> void:
	if _stop: return
	_say("DIAGNÓSTICO, esto no es el juego: " + n); await _wait(.7); var rid := get_viewport().get_viewport_rid(); var c := 0.0; var r: Array = await _measure(1.6); c = RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()
	print("PERFIL %-34s %5.1f fps  lento %5.1f  GPU %5.1f  CPU dibujo %5.1f  lógica %4.1f  física %4.1f  dibujos %d  tri %.2f M  video %d MB" % [n, r[0], r[1], r[2], c, Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1e6, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)])
	if pic: await _shot(n.replace(" ", "_"))

func _go() -> void:
	var keep := [Story.quality, Story.scale3d, Story.city, Story.hour, Campaign.persist]; Campaign.persist = false; var vs := DisplayServer.window_get_vsync_mode(); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED); var gpu := RenderingServer.get_video_adapter_name()
	print("AJUSTE %s, versión %s, ventana %s, %d hilos, %d MB de RAM" % [gpu, ProjectSettings.get_setting("application/config/version"), DisplayServer.window_get_size(), OS.get_processor_count(), int(OS.get_memory_info().physical / 1048576.0)]); var pick: Array = []; var best: Array = []; var loaded := -1
	if auto and "perfil" in opts:
		await _profile(); print("PERFIL fin"); DisplayServer.window_set_vsync_mode(vs); Story.quality = keep[0]; Story.scale3d = keep[1]; get_tree().quit(); return
	for c in TRY:
		if _stop: break
		if int(c[0]) != loaded: _say("Cargando Facatativá en calidad %s" % ["baja", "media", "alta"][c[0]]); await get_tree().process_frame; await get_tree().process_frame; await _load(c[0]); loaded = c[0]; await _warm()
		Story.scale3d = c[1]; Story.apply_scale(); var worst := 1e9; var slow := 0.0
		for i in SPOTS.size():
			_say("Midiendo: calidad %s, resolución %d %%, %s" % [["baja", "media", "alta"][c[0]], int(float(c[1]) * 100), SPOTS[i][0]]); _spot(i); await _wait(2.0); var r: Array = await _measure(3.5); worst = minf(worst, r[0]); slow = maxf(slow, r[1])
			print("AJUSTE calidad %d escala %.2f %s: %.1f fps, lentos %.1f ms, GPU %.1f ms, video %d MB" % [c[0], c[1], SPOTS[i][0], r[0], r[1], r[2], int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)]); await _shot("q%d_%d_%s" % [c[0], int(float(c[1]) * 100), SPOTS[i][0]])
		if _stop: break
		if best.is_empty() or worst > float(best[2]): best = [c[0], c[1], worst]
		if worst >= GOAL and slow < 40.0 and pick.is_empty(): pick = [c[0], c[1], worst]
		if not pick.is_empty() and "todo" not in opts: break
	if pick.is_empty(): pick = best
	if w: w.queue_free(); w = null
	DisplayServer.window_set_vsync_mode(vs); Story.city = keep[2]; Story.hour = keep[3]; Campaign.persist = keep[4]
	if _stop or pick.is_empty(): Story.quality = keep[0]; Story.scale3d = keep[1]
	else: Story.quality = pick[0]; Story.scale3d = pick[1]; Story.tuned = gpu + " r2"; Story.save_settings(); print("AJUSTE elegido: calidad %d, escala %.2f, %.0f fps en el peor sitio" % pick)
	if auto and "intro" in opts and not _stop: await _intro()
	print("AJUSTE fin")
	if auto and "salir" in opts: get_tree().quit(); return
	if not auto: Story.go("menu"); return
	Story.go("menu" if Story.intro_seen else "intro")

## Recorre el intro y anota cómo corre en cada parte.
func _intro() -> void:
	var seen := Story.intro_seen; var s: Node = (load("res://scenes/intro.tscn") as PackedScene).instantiate(); add_child(s); lbl.get_parent().visible = false; await _wait(3.0)
	for t: float in [10.0, 22.0, 40.0, 50.0, 60.0, 76.0, 88.0, 94.0]:
		if _stop: break
		s.t = t; await _wait(1.5); var r: Array = await _measure(2.0); print("AJUSTE intro %d s: %.1f fps, lentos %.1f ms" % [int(t), r[0], r[1]]); await _shot("intro_%02d" % int(t))
	s.queue_free(); Story.intro_seen = seen; await get_tree().process_frame
