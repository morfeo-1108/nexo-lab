// Malla eslabonada: rombos analíticos con cobertura filtrada (sin muaré a distancia). Coordenadas locales en metros.
shader_type spatial;
render_mode cull_disabled, depth_draw_opaque;
varying vec3 lp;
void vertex() { lp = VERTEX; }
float ln(float v, float w) { float f = fwidth(v); float d = abs(fract(v) - 0.5); return clamp((w * 0.5 + f * 0.5 - d) / max(f, 1e-4), 0.0, 1.0) * min(1.0, w / max(f, w) + 0.02); }
void fragment() {
	vec2 q = vec2(lp.x + lp.y, lp.x - lp.y) / 0.082; float a = ln(q.x, 0.075); float b = ln(q.y, 0.075);
	ALPHA = max(a, b); ALBEDO = vec3(0.42, 0.45, 0.46); METALLIC = 0.85; ROUGHNESS = 0.42; NORMAL = normalize(NORMAL + vec3(a - b, a - b, 0.0) * 0.4);
}
