class_name NxRain
extends Node3D
## Lluvia: partículas GPU que siguen a la cámara, más salpicaduras sobre el suelo.

var drops: GPUParticles3D
var splashes: GPUParticles3D

func _init(amount := 5200) -> void:
	name = "Rain"
	drops = GPUParticles3D.new(); drops.name = "Drops"; drops.amount = amount; drops.lifetime = 0.95; drops.preprocess = 1.0; drops.local_coords = false
	var pm := ParticleProcessMaterial.new(); pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; pm.emission_box_extents = Vector3(17, 3, 17)
	pm.direction = Vector3(-0.05, -1, -0.03); pm.spread = 1.5; pm.initial_velocity_min = 19.0; pm.initial_velocity_max = 25.0; pm.gravity = Vector3.ZERO
	drops.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.011, 0.62)
	var mat := ShaderMaterial.new(); mat.shader = load("res://shaders/rain.gdshader"); q.material = mat; drops.draw_pass_1 = q
	drops.visibility_aabb = AABB(Vector3(-60, -60, -60), Vector3(120, 120, 120)); drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; drops.layers = 4
	add_child(drops)
	splashes = GPUParticles3D.new(); splashes.name = "Splashes"; splashes.amount = 900; splashes.lifetime = 0.32; splashes.preprocess = 0.5; splashes.local_coords = false
	var sm := ParticleProcessMaterial.new(); sm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX; sm.emission_box_extents = Vector3(13, 0, 13); sm.gravity = Vector3.ZERO; sm.scale_min = 0.5; sm.scale_max = 1.2
	splashes.process_material = sm
	var pl := PlaneMesh.new(); pl.size = Vector2(0.17, 0.17); var smat := ShaderMaterial.new(); smat.shader = load("res://shaders/splash.gdshader"); pl.material = smat; splashes.draw_pass_1 = pl
	splashes.visibility_aabb = AABB(Vector3(-40, -5, -40), Vector3(80, 10, 80)); splashes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; splashes.layers = 4
	add_child(splashes)

func _process(_d: float) -> void:
	var c := get_viewport().get_camera_3d()
	if c == null: return
	var f := -c.global_basis.z; f.y = 0.0; f = f.normalized() if f.length() > 0.01 else Vector3.FORWARD
	var p := c.global_position + f * 9.0
	drops.global_position = Vector3(p.x, c.global_position.y + 9.5, p.z); splashes.global_position = Vector3(p.x, 0.02, p.z)
	splashes.emitting = visible and c.global_position.y < 12.0; drops.emitting = visible
