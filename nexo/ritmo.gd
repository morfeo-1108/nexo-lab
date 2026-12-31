class_name NxRitmo
extends Node
## Resolución dinámica: mide los cuadros por segundo y baja o sube la resolución interna para mantener el juego fluido. La interfaz no cambia.

const LOW := 34.0
const HIGH := 57.0
static var chosen := 0.0 ## la que se guarda en ajustes mientras la automática trabaja
var top := 1.0: ## la que eligió el jugador
	set(v): top = v; chosen = v
var _t := -4.0 ## deja pasar la carga
var _n := 0
var _cool := 0.0
var _log := 0.0
var _good := 0
var _prev: Array = [] ## [fps, escala] antes de bajar: si no mejora, el límite es el procesador y se devuelve
var _floor := .5
static var _shots := 0
static var _see := -1 ## con la palabra «mirar» en medir.txt guarda un cuadro cada 20 s en user://medicion, sin interrumpir el juego
func _look() -> void:
	if _see < 0: _see = 1 if FileAccess.file_exists(NxAjuste.note()) and FileAccess.get_file_as_string(NxAjuste.note()).contains("mirar") else 0
	if _see == 0 or _shots >= 12: return
	_shots += 1; DirAccess.make_dir_recursive_absolute("user://medicion"); get_viewport().get_texture().get_image().save_jpg("user://medicion/juego_%02d.jpg" % _shots, .85)

func _ready() -> void: RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); top = Story.scale3d; process_mode = Node.PROCESS_MODE_PAUSABLE

func _exit_tree() -> void: Story.scale3d = top; chosen = 0.0

func _process(d: float) -> void:
	_t += d; _log += d; _cool -= d
	if _t <= 0.0: return
	_n += 1
	if _t < 2.0: return
	var fps := _n / _t; _t = 0.0; _n = 0
	if _log > 20.0:
		_log = 0.0; _look(); _floor = maxf(.5, _floor - .1); print("ritmo %.0f fps, dibujos %d, CPU %.1f ms, calidad %d, escala %.2f, video %d MB, cuadro GPU %.1f ms" % [fps, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Story.quality, Story.scale3d, int(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0), RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid())])
	if not Story.auto_res or _cool > 0.0 or get_viewport().disable_3d: return
	if not _prev.is_empty():
		var gain := fps / maxf(1.0, float(_prev[0])); var was: float = _prev[1]; _prev = []
		if gain < 1.05: _floor = was; _apply(was); return
	if fps < LOW and Story.scale3d > _floor + .01: _prev = [fps, Story.scale3d]
	if fps < LOW and Story.scale3d > _floor + .01: _apply(maxf(_floor, Story.scale3d - (.12 if fps < 24.0 else .07))); _good = 0
	elif fps > HIGH and Story.scale3d < top - .01:
		_good += 1
		if _good >= 5: _good = 0; _apply(minf(top, Story.scale3d + .05))
	else: _good = 0

func _apply(v: float) -> void: Story.scale3d = v; Story.apply_scale(); _cool = 4.0
