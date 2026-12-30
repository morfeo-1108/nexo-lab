extends Node
## Autoload «Campaign»: estado de la campaña «Proyecto Cordilleras». Orden de ciudades, misiones, objetivos, evidencias, banderas y guardado.

signal changed
signal evidence_added(ev: Dictionary)
signal city_unlocked(id: String)
const SAVE := "user://nexo_campaign.cfg"
var data: Dictionary = {}
var ci := 0 ## ciudad de la campaña
var mi := 0 ## misión dentro de la ciudad
var oi := 0 ## objetivo dentro de la misión
var evidence: Array = []
var flags: Array = []
var dark: Dictionary = {} ## ciudad -> distritos sin energía
var ending := ""
var debug_open := false ## solo con «-- abrir_todo»: abre todas las ciudades
var persist := true

func _enter_tree() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/world_regions.json")); var a := OS.get_cmdline_user_args(); debug_open = "abrir_todo" in a; persist = not ("sin_guardar" in a); _load()
	for x in a: if x.begins_with("mision="): jump(x.substr(7)) # pruebas: mision=f2 o mision=f2:1

func _load() -> void:
	var c := ConfigFile.new()
	if not persist or c.load(SAVE) != OK: return
	ci = clampi(int(c.get_value("c", "ci", 0)), 0, order().size() - 1); mi = int(c.get_value("c", "mi", 0)); oi = int(c.get_value("c", "oi", 0)); evidence = c.get_value("c", "ev", []); flags = c.get_value("c", "fl", []); dark = c.get_value("c", "dk", {}); ending = c.get_value("c", "end", "")
	if not finished() and (mi >= region().missions.size() or oi >= mission().objectives.size()): mi = 0; oi = 0

func save() -> void:
	if not persist: return
	var c := ConfigFile.new()
	for k in [["ci", ci], ["mi", mi], ["oi", oi], ["ev", evidence], ["fl", flags], ["dk", dark], ["end", ending]]: c.set_value("c", k[0], k[1])
	c.save(SAVE)

func reset() -> void: ci = 0; mi = 0; oi = 0; evidence = []; flags = []; dark = {}; ending = ""; save(); changed.emit()

func started() -> bool: return ci + mi + oi > 0 or ending != ""

func order() -> Array: return data.order

func region(id := "") -> Dictionary:
	var k: String = id if id != "" else order()[ci]
	for r in data.regions: if r.id == k: return r
	return {}

func city() -> String: return order()[ci]

func mission() -> Dictionary: return {} if finished() else region().missions[mi]

func objective() -> Dictionary: return {} if finished() else mission().objectives[oi]

func finished() -> bool: return ending != "" and mission_done(order_last())

func unlocked(id: String) -> bool: return debug_open or order().find(id) <= ci

## Ciudad terminada: sus misiones están cerradas y su base queda liberada.
func liberated(id: String) -> bool: return order().find(id) < ci or finished()

func mission_done(id: String) -> bool: return evidence.any(func(e: Dictionary) -> bool: return e.id == id)

## Qué falta para abrir una ciudad bloqueada.
func requirement(id: String) -> String:
	var i := order().find(id)
	if i <= 0: return ""
	var p := region(order()[i - 1]); return "Cierra «%s» en %s" % [p.missions[-1].name, p.name]

func order_last() -> String: return data.regions[-1].missions[-1].id

func done_count() -> int: return evidence.size()

func total() -> int:
	var n := 0
	for r in data.regions: n += r.missions.size()
	return n

func jump(s: String) -> void:
	var q := s.split(":")
	for i in data.regions.size():
		for j in data.regions[i].missions.size(): if data.regions[i].missions[j].id == q[0]: ci = i; mi = j; oi = int(q[1]) if q.size() > 1 else 0; persist = false

## Cierra el objetivo actual. Devuelve "objetivo", "mision", "ciudad" o "final".
func advance() -> String:
	if finished(): return ""
	var ob := objective()
	if ob.has("power"):
		var l: Array = dark.get(city(), [])
		for d in ob.power: if int(d) not in l: l.append(int(d))
		dark[city()] = l
	oi += 1; var out := "objetivo"
	if oi >= mission().objectives.size():
		var m := mission(); var ev := {"id": m.id, "city": city(), "title": m.evidence.title, "text": m.evidence.text}; evidence.append(ev); flags.append_array(m.flags)
		oi = 0; mi += 1; out = "mision"; evidence_added.emit(ev)
		if mi >= region().missions.size():
			dark.erase(city()); mi = 0
			if ci + 1 < order().size(): ci += 1; out = "ciudad"; city_unlocked.emit(city())
			else:
				mi = region().missions.size() - 1; oi = mission_objs() - 1; out = "final"
				if ending == "": ending = "completo"
	save(); changed.emit(); return out

func mission_objs() -> int: return region().missions[mi].objectives.size()

## Vuelve al primer objetivo sigiloso contiguo (tras ser descubierto).
func rewind() -> void:
	while oi > 0 and mission().objectives[oi].get("keep_guards", 0): oi -= 1
	save(); changed.emit()
