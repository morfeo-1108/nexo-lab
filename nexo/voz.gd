class_name NxVoz
extends RefCounted
## Voces de la historia: data/voz.json (texto y duración) y audio/voz/<id>.ogg. Voces sintéticas Kokoro-82M (Apache-2.0).

const NAMES := {"julia": "Radio", "op": "Tú", "abril": "Abril Santacruz", "guardia": "Guardia", "vecina": "Vecina", "conductor": "Conductor", "tendero": "Tendero", "policia": "Policía", "bombera": "Bomberos", "hernando": "Don Hernando", "wilson": "Wilson", "gladys": "Rectora Gladys", "coordinador": "Coordinador", "elvira": "Doña Elvira", "juliad": "Julia, grabación"}
static var _d: Dictionary = {}
static var volume := 1.0

static func line(id: String) -> Dictionary:
	if _d.is_empty(): _d = JSON.parse_string(FileAccess.get_file_as_string("res://data/voz.json"))
	return _d.get(id, {"who": "", "text": "", "dur": 0.0})

## Voz grabada de un texto de diálogo, si existe.
static func find(text: String) -> String:
	line("i01"); for k in _d: if _d[k].text == text: return k
	return ""

## Reproduce una línea. Con `at` suena en el espacio desde ese personaje.
static func play(host: Node, id: String, duck := true, at: Node3D = null) -> Node:
	var s := load("res://audio/voz/%s.ogg" % id) as AudioStream
	if s == null or not host.is_inside_tree(): return null
	var p: Node
	if at: var q := AudioStreamPlayer3D.new(); q.stream = s; q.unit_size = 5.0; q.max_distance = 45.0; q.volume_db = linear_to_db(maxf(volume, .001)) + 5.0; q.position.y = 1.6; at.add_child(q); q.play(); p = q
	else: var q := AudioStreamPlayer.new(); q.stream = s; q.volume_db = linear_to_db(maxf(volume, .001)) + (1.0 if duck else 0.0); host.add_child(q); q.play(); p = q
	p.connect("finished", p.queue_free); return p
