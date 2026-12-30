// Volumen de fondo con fachada fotográfica y mapa emisivo real. UV en metros; COLOR = (semilla, distrito, tinte, 1).
shader_type spatial;
global uniform vec4 nx_power;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_r : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_e : source_color, hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float tile = 18.0; uniform float lit = 0.5;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void fragment() {
	vec2 off = floor(vec2(COLOR.r * 6.0, fract(COLOR.r * 37.0) * 6.0)); vec2 uv = UV / tile + off * vec2(3.0, 3.0) / tile; vec3 e = texture(tex_e, uv).rgb; vec3 a = texture(tex_a, uv).rgb;
	int d = int(COLOR.g * 4.0); float pw = d == 0 ? nx_power.x : (d == 1 ? nx_power.y : (d == 2 ? nx_power.z : nx_power.w));
	vec2 cell = floor(UV / 3.0); float on = step(h21(cell + COLOR.r * 91.0), lit); float m = max(e.r, max(e.g, e.b));
	ALBEDO = mix(a, vec3(0.03, 0.035, 0.045), smoothstep(0.03, 0.12, m)) * mix(0.75, 1.15, COLOR.b);
	NORMAL_MAP = texture(tex_n, uv).rgb; NORMAL_MAP_DEPTH = 1.0; ROUGHNESS = texture(tex_r, uv).r; METALLIC = 0.0; EMISSION = e * on * pw * 1.35;
}
