// Pantallas y holograma: mapa emisivo con barrido.
shader_type spatial;
render_mode cull_disabled, shadows_disabled, unshaded, blend_add, depth_draw_never;
uniform sampler2D tex_e : source_color, filter_linear_mipmap;
uniform float gain = 1.4;
uniform float alpha = 1.0;
uniform vec3 edge : source_color = vec3(0.33, 0.91, 0.87);
void fragment() {
	vec3 t = texture(tex_e, UV).rgb; float s = 0.85 + 0.15 * sin(UV.y * 700.0);
	float sweep = (1.0 - smoothstep(0.0, 0.02, abs(fract(TIME * 0.13) - UV.y))) * 0.25;
	vec2 b = min(UV, 1.0 - UV); float rim = step(min(b.x * 1.78, b.y), 0.006);
	ALBEDO = t * s * gain + edge * (sweep * 0.3 + rim * 0.7 * alpha); ALPHA = alpha;
}
