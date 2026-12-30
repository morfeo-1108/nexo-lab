class_name NxProp
extends RigidBody3D
## Objeto físico: se empuja y, si es frágil, se rompe en fragmentos con un golpe fuerte.

var size: Vector3
var mat: Material
var fragile := false
var _broken := false

func _init(s: Vector3, m: Material, kg: float, breaks := false) -> void: size = s; mat = m; mass = kg; fragile = breaks; contact_monitor = breaks; max_contacts_reported = 4

func _ready() -> void:
	var g := NxGeo.new(); g.box(Vector3.ZERO, size, Color.WHITE, 1.0, 0, true); g.commit(self, mat, "M"); var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = size; cs.shape = b; add_child(cs)

func _integrate_forces(st: PhysicsDirectBodyState3D) -> void:
	if not fragile or _broken: return
	for i in st.get_contact_count():
		if st.get_contact_impulse(i).length() > mass * 5.5: _broken = true; shatter.call_deferred(st.linear_velocity); return

func shatter(v: Vector3) -> void:
	if not is_inside_tree(): return
	for x in 2: for y in 2: for z in 2:
		var o := (Vector3(x, y, z) - Vector3.ONE * .5) * size * .5; var p := NxProp.new(size * Vector3(randf_range(.3, .48), randf_range(.1, .48), randf_range(.3, .48)), mat, mass / 8.0); get_parent().add_child(p); p.global_transform = global_transform.translated_local(o); p.linear_velocity = v * .6 + global_basis * o.normalized() * randf_range(1, 3); p.angular_velocity = Vector3(randf(), randf(), randf()) * 8.0; get_tree().create_timer(14.0).timeout.connect(p.queue_free)
	var d := GPUParticles3D.new(); d.amount = 24; d.one_shot = true; d.lifetime = .9; d.explosiveness = .95; var pm := ParticleProcessMaterial.new(); pm.direction = Vector3.UP; pm.spread = 80; pm.initial_velocity_min = .6; pm.initial_velocity_max = 2.2; pm.gravity = Vector3(0, -1.2, 0); pm.scale_min = .3; pm.scale_max = .9; d.process_material = pm; var q := QuadMesh.new(); q.size = Vector2(.5, .5); var m := StandardMaterial3D.new(); m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA; m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES; m.albedo_color = Color(.55, .48, .4, .10); var gt := GradientTexture2D.new(); var g := Gradient.new(); g.set_color(0, Color.WHITE); g.set_color(1, Color(1, 1, 1, 0)); gt.gradient = g; gt.fill = GradientTexture2D.FILL_RADIAL; gt.fill_from = Vector2(.5, .5); gt.fill_to = Vector2(.95, .5); m.albedo_texture = gt; q.material = m; d.draw_pass_1 = q; get_parent().add_child(d); d.global_position = global_position; d.emitting = true; d.finished.connect(d.queue_free); queue_free()
