extends Node
## Arranque: la primera vez abre el intro; después, el menú.
func _ready() -> void: Story.go("ajuste" if NxAjuste.pending() else ("menu" if Story.intro_seen else "intro"))
