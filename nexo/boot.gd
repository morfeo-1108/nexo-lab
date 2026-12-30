extends Node
## Arranque: la primera vez abre el intro; después, el menú.
func _ready() -> void:
	var c := ColorRect.new(); c.color = Color(.01, .02, .027); c.set_anchors_preset(Control.PRESET_FULL_RECT); add_child(c); var l := Story.label(c, "Cargando. La primera vez tarda un poco más.", 20, Color("8fa5ab")); l.set_anchors_preset(Control.PRESET_FULL_RECT); l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	for i in 3: await get_tree().process_frame
	Story.go("ajuste" if NxAjuste.pending() else ("menu" if Story.intro_seen else "intro"))
