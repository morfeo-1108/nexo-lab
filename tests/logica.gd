extends Node
## Tiempo de procesador por parte de la lógica, sin dibujar.
func _ready() -> void: _go.call_deferred()
func ms(n := 240) -> float:
	for i in 10: await get_tree().process_frame
	var t := Time.get_ticks_usec(); for i in n: await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / n
func _go() -> void:
	Engine.max_fps = 0; OS.low_processor_usage_mode = false; Campaign.persist = false; Story.quality = 0; Story.hour = 16.5; var w: Variant = load("res://scenes/world.tscn").instantiate(); get_parent().add_child(w); w.pl.global_position = Vector3(8.6, .4, -118); for i in 120: await get_tree().process_frame
	print("LOG hijos ", w.get_child_count(), " nodos ", get_tree().get_node_count()); var all := await ms(); print("LOG todo %.2f ms" % all)
	for c in w.get_children():
		var m: int = c.process_mode; c.process_mode = Node.PROCESS_MODE_DISABLED; var x := await ms(120); c.process_mode = m
		if all - x > .12: print("LOG %-26s ahorra %.2f ms" % [c.name, all - x])
	for q in [["traffic.cars", w.traffic.cars.map(func(d: Dictionary) -> Node: return d.node)], ["gente", w.find_children("*", "NxHuman", true, false)], ["animtree", w.find_children("*", "AnimationTree", true, false)], ["rigmod", w.find_children("*", "SkeletonModifier3D", true, false)], ["dogs", w.traffic.dogs.map(func(d: Dictionary) -> Node: return d.op)]]:
		for n in q[1]: if n: n.process_mode = Node.PROCESS_MODE_DISABLED; if n is SkeletonModifier3D: n.active = false
		print("LOG acumulado sin %-12s (%d) %.2f ms" % [q[0], q[1].size(), await ms(120)])
	w.process_mode = Node.PROCESS_MODE_DISABLED; print("LOG nada %.2f ms" % await ms()); OS.kill(OS.get_process_id())
