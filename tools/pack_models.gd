extends SceneTree
## Empaqueta assets/props y chars aparte del ejecutable. Uso: godot --headless --path . -s tools/pack_models.gd -- salida.pck
func _init() -> void:
	var k := PCKPacker.new(); var out := OS.get_cmdline_user_args()[0]; k.pck_start(out); var n := 0; var todo := ["res://assets/props", "res://chars"]
	while not todo.is_empty():
		var d: String = todo.pop_back(); for q in DirAccess.get_directories_at(d): todo.append(d + "/" + q)
		for f in DirAccess.get_files_at(d):
			var p := d + "/" + f
			if f.get_extension() in ["scn", "res", "txt"]: k.add_file(p, p); n += 1; continue
			if not f.ends_with(".import"): continue
			var c := ConfigFile.new(); if c.load(p) != OK: continue
			k.add_file(p, p); n += 1
			for key in c.get_section_keys("remap"): if key == "path" or key.begins_with("path."): k.add_file(c.get_value("remap", key), c.get_value("remap", key))
	k.flush(); print("empaquetados ", n, " recursos en ", out); quit()
