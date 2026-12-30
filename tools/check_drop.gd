extends SceneTree
## Valida lo que se haya puesto en assets/chars, assets/animations y las piezas opcionales. Imprime una línea por archivo.
const OPT := ["vehicles/metro_train", "vehicles/city_bus", "vehicles/cargo_ship", "colonial_port/palm"]
func _initialize() -> void:
	for p in OPT: print("OPCIONAL %-28s %s" % [p, "presente" if ResourceLoader.exists("res://assets/props/%s.glb" % p) else "falta"])
	for d in ["res://assets/chars", "res://assets/animations"]:
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".import") or not ResourceLoader.exists(d + "/" + f): continue
			var r := load(d + "/" + f)
			if r is PackedScene:
				var n := (r as PackedScene).instantiate(); var sk := n.find_children("*", "Skeleton3D", true, false); var ap := n.find_children("*", "AnimationPlayer", true, false); var bones: int = (sk[0] as Skeleton3D).get_bone_count() if sk.size() else 0
				print("%s %s  huesos=%d  mallas=%d  clips=%d" % ["OK   " if bones >= 20 else "MAL  ", f, bones, n.find_children("*", "MeshInstance3D", true, false).size(), (ap[0] as AnimationPlayer).get_animation_list().size() if ap.size() else 0]); n.free()
	quit()
