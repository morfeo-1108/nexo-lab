// Haz de luz barato: complemento de la niebla volumétrica y sustituto en modo Compatibilidad.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(1.0, 0.78, 0.5);
uniform float gain = 0.1;
instance uniform float power = 1.0;
void fragment() {
	float f = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.2);
	ALBEDO = tint; ALPHA = f * pow(1.0 - UV.y, 1.6) * gain * power;
}
