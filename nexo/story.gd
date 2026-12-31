extends Node
## Autoload «Story»: historia, campañas y su enlace con los 25 contratos; ajustes de calidad y flujo de escenas.

const PROGRESS := "user://nexo_progress.cfg"
const SETTINGS := "user://nexo_settings.cfg"
const CYAN := Color("55e9df")
const AMBER := Color("f2b76b")
var data: Dictionary = {}
var by_mission: Dictionary = {} ## id -> {campaign, mission, index}
var quality := 1 ## 0 bajo, 1 medio, 2 alto
const INTRO := "0.6.2" ## al cambiar el intro se sube este número y vuelve a salir una vez
var intro_seen := false
var after_intro := "menu"
var city := "facatativa" ## ciudad que abre «Recorrer»
var focus_mission := ""
var hour := 23.2 ## hora del mundo, se conserva entre escenas
var sens := 1.0
var cam_dist := 2.7
var blur := .35 ## motion blur 0..1
var dof := false
var auto_res := true ## baja la resolución interna cuando el PC no alcanza
var tuned := "" ## tarjeta para la que se ajustó la calidad
var scale3d := 1.0 ## 1 nativa; menor usa FSR 2

func _enter_tree() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/story.json"))
	for c in data.campaigns:
		for i in c.missions.size(): by_mission[c.missions[i].id] = {"campaign": c, "mission": c.missions[i], "index": i}
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS) == OK: quality = clampi(int(cfg.get_value("video", "quality", 1)), 0, 2); intro_seen = str(cfg.get_value("story", "intro_ver", "")) == INTRO; sens = cfg.get_value("play", "sens", 1.0); cam_dist = cfg.get_value("play", "cam", 2.7); NxVoz.volume = cfg.get_value("play", "voces", 1.0); blur = cfg.get_value("video", "blur", .35); dof = cfg.get_value("video", "dof", false); scale3d = cfg.get_value("video", "scale", 1.0)
	auto_res = bool(cfg.get_value("video", "auto", true)); tuned = str(cfg.get_value("video", "gpu", "")); _guess()
	for a in OS.get_cmdline_user_args(): if a.begins_with("city="): city = a.substr(5) # para pruebas
	for a in OS.get_cmdline_user_args(): if a.begins_with("hour="): hour = float(a.substr(5))

func save_settings() -> void:
	var cfg := ConfigFile.new(); cfg.set_value("video", "quality", quality); cfg.set_value("video", "auto", auto_res); cfg.set_value("video", "gpu", tuned); cfg.set_value("story", "intro_ver", INTRO if intro_seen else ""); cfg.set_value("play", "sens", sens); cfg.set_value("play", "cam", cam_dist); cfg.set_value("play", "voces", NxVoz.volume); cfg.set_value("video", "blur", blur); cfg.set_value("video", "dof", dof); cfg.set_value("video", "scale", NxRitmo.chosen if NxRitmo.chosen > 0.0 else scale3d); cfg.save(SETTINGS)

## Primera vez en esta tarjeta: parte de una calidad prudente. «Ajustar a mi PC» la mide de verdad.
func _guess() -> void:
	var g := RenderingServer.get_video_adapter_name() + " r2" # r2: el dibujado nuevo permite más calidad
	if RenderingServer.get_video_adapter_name() == "" or tuned == g or DisplayServer.get_name() == "headless" or RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_CPU: return
	tuned = g; var weak := RegEx.create_from_string("(?i)\\bMX ?\\d|GT ?\\d|9[1-6]0M|GTX ?(9[56]0|10[35]0)|UHD|Iris|HD Graphics|Vega|Radeon\\(TM\\) Graphics").search(g) != null
	if RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU: quality = 0; scale3d = .6
	elif weak: quality = 1; scale3d = .8

func completed() -> Array:
	var cfg := ConfigFile.new()
	return cfg.get_value("progress", "completed", []) if cfg.load(PROGRESS) == OK else []

func trust() -> int:
	var cfg := ConfigFile.new()
	return int(cfg.get_value("progress", "trust", 0)) if cfg.load(PROGRESS) == OK else 0

## Hora de la noche para un minuto de la cadena (0 = 23:12).
func clock(minute: int) -> String: var t := 23 * 60 + 12 + minute; return "%02d:%02d" % [t / 60, t % 60]

func reflect_scale() -> float: return [0.0, 0.0, .6][quality] # en media, el piso refleja con SSR: el reflejo planar dibuja la ciudad dos veces

func apply_quality(e: Environment, refl: NxPlanarReflector, rain: NxRain) -> void:
	if quality == 0: e.volumetric_fog_enabled = false; e.ssao_enabled = NxEnv.forward() and scale3d > .62
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM][quality], quality < 2, .5, 2, 50.0, 300.0)
	if quality < 2: e.ssil_enabled = false; e.ssr_enabled = quality == 1 and NxEnv.forward() and e.background_mode == Environment.BG_SKY; e.ssr_max_steps = 24
	RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096][quality], true); RenderingServer.directional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][quality]); RenderingServer.positional_soft_shadow_filter_set_quality([RenderingServer.SHADOW_QUALITY_SOFT_VERY_LOW, RenderingServer.SHADOW_QUALITY_SOFT_LOW, RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM][quality]); get_viewport().positional_shadow_atlas_size = [1024, 2048, 4096][quality]
	if refl: refl.set_env(e); refl.set_quality(reflect_scale())
	if rain and quality == 0: rain.drops.amount_ratio = .45
	if e.background_mode == Environment.BG_SKY and NxEnv.forward(): e.sdfgi_enabled = quality == 2; e.sdfgi_use_occlusion = true; e.sdfgi_cascades = 4; e.sdfgi_min_cell_size = .4; e.sdfgi_energy = 1.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if "sin_msaa" in OS.get_cmdline_user_args() else [Viewport.SCREEN_SPACE_AA_FXAA, Viewport.SCREEN_SPACE_AA_SMAA, Viewport.SCREEN_SPACE_AA_DISABLED][quality]
	apply_scale(); get_viewport().msaa_3d = Viewport.MSAA_DISABLED if "sin_msaa" in OS.get_cmdline_user_args() else [Viewport.MSAA_DISABLED, Viewport.MSAA_DISABLED, Viewport.MSAA_4X][quality]

## Escalado temporal FSR 2 cuando la resolución interna baja de la nativa.
func apply_scale() -> void: var v := get_viewport(); v.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if scale3d > .985 or not NxEnv.forward() else (Viewport.SCALING_3D_MODE_FSR if quality < 2 else Viewport.SCALING_3D_MODE_FSR2); v.scaling_3d_scale = scale3d

func mission_name(id: String) -> String:
	for m in NexoBoard.MISSIONS: if m.id == id: return m.name
	return id

func go(scene: String) -> void: get_tree().change_scene_to_file.call_deferred("res://scenes/%s.tscn" % scene)

func label(parent: Node, text: String, size: int, col: Color, font := "Figtree") -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_override("font", load("res://fonts/%s.woff2" % font)); l.add_theme_font_size_override("font_size", size); l.add_theme_color_override("font_color", col); parent.add_child(l); return l
