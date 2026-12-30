extends Node
## Autoload «Packs», el primero: carga los paquetes de recursos que van junto al ejecutable, antes de tocar cualquier material.
const PACKS := [["NEXO_LAB_texturas.pck", "res://assets/pbr/asphalt/asphalt_02_a.jpg"], ["NEXO_LAB_modelos.pck", "res://chars/male_adult_07.scn"]]

func _init() -> void:
	for q in PACKS:
		if ResourceLoader.exists(q[1]): continue # proyecto abierto en el editor
		var p := OS.get_executable_path().get_base_dir().path_join(q[0])
		if ProjectSettings.load_resource_pack(p, false) and ResourceLoader.exists(q[1]): continue
		OS.alert("Falta %s.\nTodos los archivos del juego deben quedar en la misma carpeta." % q[0], "NEXO//LAB"); OS.kill(OS.get_process_id())
