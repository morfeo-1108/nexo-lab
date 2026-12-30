extends Node
## Arranque: la primera vez abre el intro; después, el menú.
func _ready() -> void: Story.go("menu" if Story.intro_seen else "intro")
