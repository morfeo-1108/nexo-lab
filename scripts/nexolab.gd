class_name NexoBoard
extends Node3D
signal closed
## Tablero de contratos. La lógica de red y validación es la original; se añadieron entorno, historia y navegación.

const SAVE_PATH := "user://nexo_progress.cfg"
const ALLOWED_PORTS := [22, 53, 80, 443, 445, 3389, 8080, 8443]
const CYAN := Color("55e9df")
const AMBER := Color("f2b76b")
const INK := Color("071016")
const PANEL := Color("0c1820")
const MISSIONS := [
	{ "id": "data_theft", "name": "DATA THEFT", "group": "ESTÁNDAR", "trust": 0, "brief": "Recupera un archivo de prueba del objetivo y registra su entrega en el buzón de laboratorio.", "status": "PRÓXIMAMENTE"},
	{ "id": "record_tampering", "name": "RECORD TAMPERING", "group": "ESTÁNDAR", "trust": 0, "brief": "Modifica un registro sintético autorizado y conserva evidencia antes/después.", "status": "PRÓXIMAMENTE"},
	{ "id": "data_destruction", "name": "DATA DESTRUCTION", "group": "ESTÁNDAR", "trust": 0, "brief": "Elimina un conjunto desechable de datos de laboratorio con recuperación verificada.", "status": "PRÓXIMAMENTE"},
	{ "id": "server_crash", "name": "SERVER CRASH", "group": "ESTÁNDAR", "trust": 0, "brief": "Detén un servicio de prueba aislado y documenta su recuperación controlada.", "status": "PRÓXIMAMENTE"},
	{ "id": "surveillance", "name": "SURVEILLANCE", "group": "ESTÁNDAR", "trust": 0, "brief": "Comprueba un único servicio TCP en una dirección privada dentro del CIDR que autorizaste.", "status": "OPERATIVA"},
	{ "id": "evidence_plant", "name": "EVIDENCE PLANT", "group": "ESTÁNDAR", "trust": 0, "brief": "Coloca un marcador inofensivo en un sistema desechable y verifica la cadena de custodia.", "status": "PRÓXIMAMENTE"},
	{ "id": "phone_jobs", "name": "PHONE JOBS", "group": "ESTÁNDAR", "trust": 0, "brief": "Ejecuta una tarea de diagnóstico sobre un dispositivo móvil de laboratorio propio.", "status": "PRÓXIMAMENTE"},
	{ "id": "phishing_campaign", "name": "PHISHING CAMPAIGN", "group": "ESPECIALIZADA", "trust": 2, "brief": "Ensaya una campaña educativa solo contra buzones sink locales con cuentas sintéticas.", "status": "PRÓXIMAMENTE"},
	{ "id": "chain_trace", "name": "CHAIN TRACE", "group": "ESPECIALIZADA", "trust": 8, "brief": "Sigue transacciones de una cadena de bloques de prueba y presenta un informe forense.", "status": "PRÓXIMAMENTE"},
	{ "id": "identify_target", "name": "IDENTIFY TARGET", "group": "ESPECIALIZADA", "trust": 12, "brief": "Correlaciona indicadores sintéticos del laboratorio para identificar un perfil ficticio.", "status": "PRÓXIMAMENTE"},
	{ "id": "financial_intel", "name": "FINANCIAL INTEL", "group": "ESPECIALIZADA", "trust": 14, "brief": "Analiza un flujo financiero sintético capturado en un entorno de prueba.", "status": "PRÓXIMAMENTE"},
	{ "id": "dead_air", "name": "DEAD AIR", "group": "ESPECIALIZADA", "trust": 15, "brief": "Analiza una captura IQ preparada para entrenamiento; no transmite ni interfiere RF.", "status": "PRÓXIMAMENTE"},
	{ "id": "bent_pipe", "name": "BENT PIPE", "group": "ESPECIALIZADA", "trust": 15, "brief": "Demodula una muestra VSAT grabada y aislada; no se conecta a satélites.", "status": "PRÓXIMAMENTE"},
	{ "id": "ddos_world", "name": "DDoS [WORLD]", "group": "ESPECIALIZADA", "trust": 15, "brief": "Prueba resiliencia con carga baja y limitada sobre un servicio local desechable.", "status": "PRÓXIMAMENTE"},
	{ "id": "postal_infection", "name": "POSTAL INFECTION", "group": "ESPECIALIZADA", "trust": 15, "brief": "Inspecciona un dispositivo USB de prueba en un sandbox desechable sin persistencia externa.", "status": "PRÓXIMAMENTE"},
	{ "id": "asset_recruit", "name": "ASSET RECRUIT", "group": "ESPECIALIZADA", "trust": 15, "brief": "Evalúa un escenario ficticio de riesgo interno con identidades totalmente sintéticas.", "status": "PRÓXIMAMENTE"},
	{ "id": "covert_op", "name": "COVERT OP", "group": "ESPECIALIZADA", "trust": 18, "brief": "Audita una WLAN propia de laboratorio con credenciales creadas para este ejercicio.", "status": "PRÓXIMAMENTE"},
	{ "id": "swift_redirect", "name": "SWIFT REDIRECT", "group": "ESPECIALIZADA", "trust": 20, "brief": "Practica detección y respuesta ante una orden de transferencia simulada, sin bancos ni fondos reales.", "status": "PRÓXIMAMENTE"},
	{ "id": "atm_cashout", "name": "ATM CASHOUT", "group": "ESPECIALIZADA", "trust": 25, "brief": "Completa un ejercicio con un switch ATM virtual y saldos ficticios; no interactúa con cajeros reales.", "status": "PRÓXIMAMENTE"},
	{ "id": "fraud_case", "name": "FRAUD CASE", "group": "ESPECIALIZADA", "trust": 62, "brief": "Compila evidencia de varias fases desde datos de prueba y entrega un dossier verificable.", "status": "PRÓXIMAMENTE"},
	{ "id": "skeleton_key", "name": "SKELETON KEY", "group": "FACCIÓN", "trust": 0, "brief": "Recupera una clave señuelo generada para el laboratorio y entrégala al dead-drop local.", "status": "PRÓXIMAMENTE"},
	{ "id": "hot_paper", "name": "HOT PAPER", "group": "FACCIÓN", "trust": 0, "brief": "Recupera un documento sintético de una cola de impresión de prueba.", "status": "PRÓXIMAMENTE"},
	{ "id": "cold_trail", "name": "COLD TRAIL", "group": "FACCIÓN", "trust": 0, "brief": "Sigue registros DNS de una zona privada de entrenamiento hasta su host señuelo.", "status": "PRÓXIMAMENTE"},
	{ "id": "blackout", "name": "BLACKOUT", "group": "FACCIÓN", "trust": 0, "brief": "Activa una señal de alarma en un PLC simulado, sin tocar equipos industriales reales.", "status": "PRÓXIMAMENTE"},
	{ "id": "grinder", "name": "GRINDER", "group": "FACCIÓN", "trust": 0, "brief": "Ejecuta una prueba de sensores sobre un PLC simulado y conserva su estado seguro.", "status": "PRÓXIMAMENTE"}
]

var trust := 0
var xp := 0
var contracts_closed := 0
var completed: Array[String] = []
var successful_contract_keys: Array[String] = []
var selected_index := 4
var status_label: Label
var detail_label: Label
var meta_label: Label
var brief_label: Label
var instruction_label: RichTextLabel
var target_input: LineEdit
var scope_input: LineEdit
var port_input: OptionButton
var authorization_checkbox: CheckBox
var validation_label: Label
var evidence_box: RichTextLabel
var run_button: Button
var mission_list: VBoxContainer
var mission_buttons: Array[Button] = []
var _busy := false
var embedded := false ## abierto desde un puesto del cuartel, sobre la partida en curso

func _ready() -> void:
	_load_progress()
	for i in MISSIONS.size():
		if MISSIONS[i].id == Story.focus_mission: selected_index = i
	Story.focus_mission = ""
	if not embedded: _build_world()
	_build_interface()
	_select_mission(selected_index)

func _build_world() -> void:
	RenderingServer.global_shader_parameter_set("nx_wet", 0.25)
	var refl := NxPlanarReflector.new()
	add_child(refl)
	var hq := NxHQ.new()
	add_child(hq)
	refl.add_material(hq.ground)
	var operator := NxHuman.new()
	add_child(operator)
	operator.position = Vector3(4.6, 0, -4.2)
	operator.rotation.y = 0.9
	var env := NxEnv.hq()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	Story.apply_quality(env, refl, null)
	var camera := Camera3D.new()
	camera.position = Vector3(7.5, 3.2, 10.0)
	camera.fov = 58.0
	add_child(camera)
	camera.look_at(Vector3(-0.5, 2.4, -7.0))
	camera.current = true

func _build_interface() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 2
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	var top := _panel(root, Rect2(26, 20, 1228, 66), Color(0.025, 0.06, 0.08, 0.9))
	var brand := _label(top, "NEXO//LAB    •    CUARTEL SUBTERRÁNEO", 21, CYAN)
	brand.position = Vector2(18, 17); brand.size = Vector2(560, 42)
	status_label = _label(top, "OPERADOR 01    |    TRUST 0    |    XP 0    |    TIER 1", 15, Color("e0e9eb"))
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_label.position = Vector2(620, 20); status_label.size = Vector2(450, 36)
	var back := NxUI.button(top, "Levantarse" if embedded else "Menú", func() -> void: closed.emit() if embedded else Story.go("menu"), 15, false); back.position = Vector2(1096, 14); back.custom_minimum_size = Vector2(110, 38)
	var left := _panel(root, Rect2(26, 101, 382, 580), Color(0.02, 0.05, 0.065, 0.86))
	var title := _label(left, "TABLERO DE CONTRATOS", 18, Color("e9f0ef")); title.position = Vector2(18, 14); title.size = Vector2(340, 28)
	var count := _label(left, "25 TIPOS  •  FILTRADOS POR TRUST", 11, CYAN); count.position = Vector2(18, 42); count.size = Vector2(340, 20)
	var scroll := ScrollContainer.new(); scroll.position = Vector2(10, 72); scroll.size = Vector2(360, 490); scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	mission_list = VBoxContainer.new(); mission_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL; mission_list.add_theme_constant_override("separation", 5); scroll.add_child(mission_list)
	for i in MISSIONS.size():
		var data: Dictionary = MISSIONS[i]
		var b := Button.new(); b.custom_minimum_size = Vector2(330, 42); b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = "%02d   %s" % [i + 1, data.name]
		b.tooltip_text = "%s  |  Trust %d  |  %s" % [data.group, int(data.trust), data.status]
		b.pressed.connect(_select_mission.bind(i)); mission_list.add_child(b); mission_buttons.append(b)
	_scroll_to_selected.call_deferred(scroll)
	var right := _panel(root, Rect2(426, 101, 828, 580), Color(0.02, 0.045, 0.06, 0.86))
	var header := _label(right, "CONTRATO / BRIEF", 11, CYAN); header.position = Vector2(24, 18); header.size = Vector2(300, 20)
	detail_label = _label(right, "", 21, Color("eef4f3")); detail_label.position = Vector2(24, 38); detail_label.size = Vector2(775, 30); detail_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	meta_label = _label(right, "", 13, AMBER); meta_label.position = Vector2(24, 68); meta_label.size = Vector2(775, 20)
	brief_label = _label(right, "", 15, Color("d5e0e2")); brief_label.position = Vector2(24, 90); brief_label.size = Vector2(775, 58); brief_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; brief_label.add_theme_constant_override("line_spacing", 0)
	var steps_title := _label(right, "PROTOCOLO GUIADO", 11, CYAN); steps_title.position = Vector2(24, 154); steps_title.size = Vector2(300, 18)
	instruction_label = RichTextLabel.new(); instruction_label.position = Vector2(24, 172); instruction_label.size = Vector2(775, 46); instruction_label.bbcode_enabled = true; instruction_label.add_theme_font_size_override("normal_font_size", 14); instruction_label.add_theme_font_size_override("bold_font_size", 14); instruction_label.scroll_active = false; instruction_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; right.add_child(instruction_label)
	var scope_caption := _label(right, "CIDR AUTORIZADO (RANGO DE TU LAB)", 11, Color("9eb3ba")); scope_caption.position = Vector2(24, 220); scope_caption.size = Vector2(430, 20)
	scope_input = LineEdit.new(); scope_input.text = "192.168.56.0/24"; scope_input.placeholder_text = "p. ej. 192.168.56.0/24"; scope_input.position = Vector2(24, 243); scope_input.size = Vector2(360, 36); right.add_child(scope_input)
	var target_caption := _label(right, "IP DE LA VM OBJETIVO", 11, Color("9eb3ba")); target_caption.position = Vector2(406, 220); target_caption.size = Vector2(200, 20)
	target_input = LineEdit.new(); target_input.text = "192.168.56.10"; target_input.placeholder_text = "IP privada de tu VM"; target_input.position = Vector2(406, 243); target_input.size = Vector2(245, 36); right.add_child(target_input)
	var port_caption := _label(right, "PUERTO TCP", 11, Color("9eb3ba")); port_caption.position = Vector2(672, 220); port_caption.size = Vector2(100, 20)
	port_input = OptionButton.new(); port_input.position = Vector2(672, 243); port_input.size = Vector2(125, 36)
	for p in ALLOWED_PORTS: port_input.add_item(str(p), p)
	right.add_child(port_input)
	authorization_checkbox = CheckBox.new(); authorization_checkbox.text = "Confirmo que administro este objetivo y su red de laboratorio."; authorization_checkbox.position = Vector2(24, 285); authorization_checkbox.size = Vector2(760, 30); right.add_child(authorization_checkbox)
	validation_label = _label(right, "", 11, AMBER); validation_label.position = Vector2(24, 316); validation_label.size = Vector2(770, 22)
	run_button = Button.new(); run_button.text = "EJECUTAR OPERACIÓN DE LAB"; run_button.position = Vector2(24, 344); run_button.size = Vector2(310, 42); run_button.pressed.connect(_run_selected); right.add_child(run_button)
	var loghead := _label(right, "EVIDENCIA / SALIDA ESTRUCTURADA", 11, CYAN); loghead.position = Vector2(24, 400); loghead.size = Vector2(400, 20)
	evidence_box = RichTextLabel.new(); evidence_box.position = Vector2(24, 427); evidence_box.size = Vector2(770, 126); evidence_box.bbcode_enabled = true; evidence_box.scroll_following = true; evidence_box.text = "[color=#9eb3ba]Selecciona un contrato. Los adaptadores sin implementar no ejecutan acciones ni otorgan progreso.[/color]"; right.add_child(evidence_box)
	scope_input.text_changed.connect(func(_text: String) -> void: _refresh_validation())
	target_input.text_changed.connect(func(_text: String) -> void: _refresh_validation())
	port_input.item_selected.connect(func(_index: int) -> void: _refresh_validation())
	authorization_checkbox.toggled.connect(func(_checked: bool) -> void: _refresh_validation())
	var foot := _label(root, "NEXO//LAB   /   OPERACIONES AUTORIZADAS   /   RESULTADOS LOCALES", 10, Color("8aa0a8")); foot.position = Vector2(30, 690); foot.size = Vector2(900, 20)
	_refresh_validation()
	_refresh_mission_buttons()

func _scroll_to_selected(scroll: ScrollContainer) -> void:
	await get_tree().process_frame
	if is_instance_valid(scroll): scroll.scroll_vertical = maxi(0, selected_index * 47 - 188)

func _panel(parent: Control, rect: Rect2, color: Color) -> Panel:
	var p := Panel.new(); p.position = rect.position; p.size = rect.size
	var style := StyleBoxFlat.new(); style.bg_color = color; style.border_color = Color(CYAN, 0.28); style.set_border_width_all(1); style.set_corner_radius_all(5); style.shadow_color = Color(0, 0, 0, 0.45); style.shadow_size = 12
	p.add_theme_stylebox_override("panel", style); parent.add_child(p); return p

func _label(parent: Control, text: String, font_size: int, color: Color) -> Label:
	var l := Label.new(); l.text = text; l.add_theme_font_size_override("font_size", font_size); l.add_theme_color_override("font_color", color); parent.add_child(l); return l

func _select_mission(index: int) -> void:
	selected_index = clampi(index, 0, MISSIONS.size() - 1)
	var mission: Dictionary = MISSIONS[selected_index]
	var locked := trust < int(mission.trust)
	var done: bool = str(mission.id) in completed
	var visible_status := "TIPO DISPONIBLE • %d CIERRES" % contracts_closed if done else("BLOQUEADO" if locked else str(mission.status))
	var link: Dictionary = Story.by_mission[mission.id]
	detail_label.text = mission.name
	meta_label.text = "%s  •  TRUST %d  •  %s  •  Campaña %s, %s  •  %s" % [mission.group, int(mission.trust), visible_status, link.campaign.num, link.campaign.city, Story.clock(int(link.mission.minute))]
	brief_label.text = "%s\n%s" % [mission.brief, link.mission.clue if done else link.mission.hook]
	if mission.id == "surveillance":
		instruction_label.text = "[b]1.[/b] Confirma que administras la VM y su red.  [b]2.[/b] Indica un solo host privado dentro de tu CIDR.  [b]3.[/b] Elige un puerto permitido y ejecuta; solo se intenta una conexión TCP."
	else:
		instruction_label.text = "[color=#f2b76b]Este adaptador aún no está implementado. No se ejecuta una operación ni se concede Trust por este contrato.[/color]"
	run_button.disabled = _busy or locked or mission.status != "OPERATIVA"
	run_button.text = ("NUEVO CONTRATO • REPETIBLE" if done else "EJECUTAR OPERACIÓN DE LAB") if not locked and mission.status == "OPERATIVA" else("REQUISITO: TRUST %d" % int(mission.trust) if locked else "ADAPTADOR EN PREPARACIÓN")
	_refresh_validation()
	_refresh_mission_buttons()

func _refresh_mission_buttons() -> void:
	for i in mission_buttons.size():
		var m: Dictionary = MISSIONS[i]
		var locked := trust < int(m.trust)
		mission_buttons[i].modulate = Color(1, 1, 1, 0.55) if locked else Color.WHITE
	status_label.text = "T%d  •  TRUST %d  •  XP %d  •  TIPOS %d/25  •  CIERRES %d" % [_tier_for_trust(trust), trust, xp, completed.size(), contracts_closed]

func _tier_for_trust(value: int) -> int:
	if value >= 75: return 6
	if value >= 60: return 5
	if value >= 45: return 4
	if value >= 30: return 3
	if value >= 15: return 2
	return 1

func _run_selected() -> void:
	if _busy or MISSIONS[selected_index].id != "surveillance": return
	var host := target_input.text.strip_edges()
	var cidr := scope_input.text.strip_edges()
	var port := port_input.get_item_id(port_input.selected)
	var validation := _validate_surveillance(host, cidr, port)
	if not bool(validation.ok):
		_log("[color=#ff8b7b]OPERACIÓN BLOQUEADA[/color] — %s. No se envió tráfico." % validation.message)
		return
	var contract_key := "%s:%d" % [host, port]
	if contract_key in successful_contract_keys:
		_log("[color=#f2b76b]CONTRATO REPETIDO[/color] — %s:%d ya generó Trust y XP; no se enviará una nueva conexión." % [host, port])
		return
	_busy = true; run_button.disabled = true; run_button.text = "CONECTANDO…"
	_log("[color=#55e9df]INICIO[/color] — SURVEILLANCE / %s:%d dentro de %s" % [host, port, cidr])
	var result := await _probe_tcp(host, port)
	_busy = false
	if result.ok:
		_log("[color=#55e9df]EVIDENCIA[/color] — Conexión TCP completada a %s:%d. Latencia observada: %d ms. Ningún otro host ni puerto fue consultado." % [host, port, result.ms])
		if "surveillance" not in completed: completed.append("surveillance")
		successful_contract_keys.append(contract_key); contracts_closed += 1; trust += 1; xp += 100; _save_progress()
		_log("[color=#f2b76b]CONTRATO CERRADO[/color] — +1 Trust / +100 XP. Evidencia guardada localmente.")
		_log("[color=#eef4f3]ARCHIVO 47, %s[/color]: %s" % [Story.clock(int(Story.by_mission.surveillance.mission.minute)), Story.by_mission.surveillance.mission.clue])
	else:
		_log("[color=#f2b76b]EVIDENCIA[/color] — No se estableció conexión TCP con %s:%d (estado %s). El resultado no modifica Trust." % [host, port, result.state])
	_select_mission(selected_index)

func _validate_surveillance(host: String, cidr: String, port: int) -> Dictionary:
	if host.strip_edges().is_empty(): return { "ok": false, "message": "falta la IP del objetivo"}
	if cidr.strip_edges().is_empty(): return { "ok": false, "message": "falta el CIDR autorizado"}
	if not authorization_checkbox.button_pressed: return { "ok": false, "message": "confirma que el objetivo es tuyo y está en un laboratorio autorizado"}
	var host_num := _ipv4_number(host)
	var scope := _parse_cidr(cidr)
	if host_num < 0 or scope.is_empty(): return { "ok": false, "message": "IP o CIDR inválido; utiliza IPv4 privada y prefijo entre /8 y /30"}
	if not _is_private(host_num) or not _is_private(int(scope.network)):
		return { "ok": false, "message": "solo se permiten direcciones privadas RFC1918"}
	var mask := int(scope.mask)
	var network := int(scope.network)
	if (host_num & mask) != network:
		return { "ok": false, "message": "el objetivo no está dentro del CIDR autorizado"}
	var broadcast := network | ((~ mask) & 4294967295)
	if host_num == network or host_num == broadcast:
		return { "ok": false, "message": "elige una IP de host; las direcciones de red y difusión están bloqueadas"}
	if port not in ALLOWED_PORTS: return { "ok": false, "message": "el puerto no está en la lista TCP permitida"}
	return { "ok": true, "message": "alcance validado"}

func _refresh_validation() -> void:
	if validation_label == null: return
	if MISSIONS[selected_index].id != "surveillance":
		validation_label.text = "ADAPTADOR INACTIVO — no se generará tráfico desde este contrato."
		validation_label.add_theme_color_override("font_color", AMBER)
		return
	var result := _validate_surveillance(target_input.text, scope_input.text, port_input.get_item_id(port_input.selected))
	if bool(result.ok):
		validation_label.text = "LISTO — un host y un puerto TCP. Se consultará al pulsar Ejecutar."
		validation_label.add_theme_color_override("font_color", CYAN)
	else:
		validation_label.text = "ACCIÓN NECESARIA — %s" % result.message
		validation_label.add_theme_color_override("font_color", Color("ff8b7b"))

func _probe_tcp(host: String, port: int) -> Dictionary:
	var peer := StreamPeerTCP.new()
	var started := Time.get_ticks_msec()
	var error := peer.connect_to_host(host, port)
	if error != OK: return { "ok": false, "state": "connect_error_%d" % error}
	var deadline := started + 1800
	while Time.get_ticks_msec() < deadline:
		peer.poll()
		var state := peer.get_status()
		if state == StreamPeerTCP.STATUS_CONNECTED:
			var elapsed := Time.get_ticks_msec() - started; peer.disconnect_from_host(); return { "ok": true, "ms": elapsed}
		if state == StreamPeerTCP.STATUS_ERROR or state == StreamPeerTCP.STATUS_NONE: return { "ok": false, "state": "closed_or_filtered"}
		await get_tree().process_frame
	peer.disconnect_from_host()
	return { "ok": false, "state": "timeout"}

func _ipv4_number(value: String) -> int:
	var parts := value.split(".", false)
	if parts.size() != 4: return -1
	var result := 0
	for part in parts:
		if not part.is_valid_int(): return -1
		var octet := int(part)
		if octet < 0 or octet > 255: return -1
		result = (result << 8) | octet
	return result

func _parse_cidr(value: String) -> Dictionary:
	var parts := value.split("/", false)
	if parts.size() != 2 or not parts[1].is_valid_int(): return {}
	var ip := _ipv4_number(parts[0]); var prefix := int(parts[1])
	if ip < 0 or prefix < 8 or prefix > 30: return {}
	var mask := (4294967295 << (32 - prefix)) & 4294967295
	return { "network": ip & mask, "mask": mask}

func _is_private(ip: int) -> bool:
	var a := (ip >> 24) & 255; var b := (ip >> 16) & 255
	return a == 10 or (a == 172 and b >= 16 and b <= 31) or (a == 192 and b == 168)

func _log(message: String) -> void:
	evidence_box.append_text("\n" + message)
	evidence_box.scroll_to_line(evidence_box.get_line_count())

func _load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK: return
	trust = maxi(0, int(cfg.get_value("progress", "trust", 0)))
	xp = maxi(0, int(cfg.get_value("progress", "xp", 0)))
	contracts_closed = maxi(0, int(cfg.get_value("progress", "contracts_closed", 0)))
	var values: Variant = cfg.get_value("progress", "completed", [])
	if values is Array:
		for value in values:
				for mission in MISSIONS:
					if str(value) == str(mission.id):
						if str(value) not in completed:
							completed.append(str(value))
						break
	var keys: Variant = cfg.get_value("progress", "successful_contract_keys", [])
	if keys is Array:
		for key in keys:
			if str(key) not in successful_contract_keys:
				successful_contract_keys.append(str(key))

func _save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "trust", trust)
	cfg.set_value("progress", "xp", xp)
	cfg.set_value("progress", "contracts_closed", contracts_closed)
	cfg.set_value("progress", "completed", completed)
	cfg.set_value("progress", "successful_contract_keys", successful_contract_keys)
	var error := cfg.save(SAVE_PATH)
	if error != OK:
		_log("[color=#ff8b7b]ERROR DE GUARDADO[/color] — El progreso no se pudo escribir en el almacenamiento local (%d)." % error)
