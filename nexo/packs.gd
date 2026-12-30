extends Node
## Autoload «Packs», el primero: carga NEXO_LAB_texturas.pck, que va junto al ejecutable, antes de tocar cualquier material.
const PACK := "NEXO_LAB_texturas.pck"
const PROBE := "res://assets/pbr/asphalt/asphalt_02_a.jpg"

func _init() -> void:
	if ResourceLoader.exists(PROBE): return # proyecto abierto en el editor
	var p := OS.get_executable_path().get_base_dir().path_join(PACK)
	if ProjectSettings.load_resource_pack(p, false) and ResourceLoader.exists(PROBE): return
	OS.alert("Falta %s.\nDescomprime los dos archivos .zip del juego en la misma carpeta." % PACK, "NEXO//LAB"); OS.kill(OS.get_process_id())
