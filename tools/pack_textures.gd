extends SceneTree
## Empaqueta assets/pbr y assets/hdri aparte del ejecutable. Uso: godot --headless --path . -s tools/pack_textures.gd -- salida.pck
func _init() -> void:
	var k := PCKPacker.new(); var out := OS.get_cmdline_user_args()[0]; k.pck_start(out); var n := 0; var todo := ["res://assets/pbr", "res://assets/hdri"]
	while not todo.is_empty():
		var d: String = todo.pop_back(); for q in DirAccess.get_directories_at(d): todo.append(d + "/" + q)
		for f in DirAccess.get_files_at(d):
			if not f.ends_with(".import"): continue
			var p := d + "/" + f; var c := ConfigFile.new(); if c.load(p) != OK: continue
			k.add_file(p, p); n += 1
			for key in ["path", "path.s3tc", "path.bptc"]: if c.has_section_key("remap", key): k.add_file(c.get_value("remap", key), c.get_value("remap", key))
	k.flush(); print("empaquetadas ", n, " texturas en ", out); quit()
