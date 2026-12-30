// Suelo húmedo: PBR + reflejo planar (cámara espejo en SubViewport) + ondas de lluvia. Zona de agua opcional.
shader_type spatial;
global uniform float nx_wet;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_puddle : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D reflection : source_color, hint_default_black, filter_linear, repeat_disable;
uniform float tile = 8.0;
uniform float reflect_gain = 1.0;
uniform float base_reflect = 0.35;
uniform float rain = 1.0;
uniform vec4 water_rect = vec4(9e5, 9e5, 9e5, 9e5); // x0,z0,x1,z1
uniform vec3 tint : source_color = vec3(1.0);
uniform bool lanes = false;
uniform float hw = 8.0; // media calzada
uniform float median = 0.0;
uniform vec2 lane_z = vec2(-1e6, 1e6); // tramo recto pintado
uniform int ncross = 0; // cruces en posiciones reales; 0 = retícula de 62 m
uniform float crosses[8];
uniform vec3 paint : source_color = vec3(0.62, 0.6, 0.52);
varying vec3 wp;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec2 ripples(vec2 p) {
	vec2 g = vec2(0.0);
	for (int l = 0; l < 2; l++) {
		vec2 q = p * (1.6 + float(l) * 0.9) + float(l) * 7.3; vec2 c = floor(q);
		vec2 o = vec2(h21(c), h21(c + 19.7)) * 0.6 + 0.2; float ph = fract(TIME * (0.9 + 0.5 * h21(c + 3.1)) + h21(c + 8.8));
		vec2 d = fract(q) - o; float r = length(d) + 1e-4; float w = r - ph * 0.42;
		g += d / r * sin(w * 62.0) * exp(-abs(w) * 26.0) * (1.0 - ph);
	}
	return g;
}
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	vec2 uv = wp.xz / tile;
	float water = step(water_rect.x, wp.x) * step(wp.x, water_rect.z) * step(water_rect.y, wp.z) * step(wp.z, water_rect.w);
	vec3 orm = texture(tex_orm, uv).rgb;
	float dist = length(CAMERA_POSITION_WORLD - wp);
	float near = clamp(1.0 - dist / 40.0, 0.0, 1.0);
	float pud = texture(tex_puddle, wp.xz / 23.0).r * nx_wet;
	vec3 n = texture(tex_n, uv).rgb * 2.0 - 1.0;
	vec2 rip = ripples(wp.xz) * rain * near * 0.35;
	vec2 wav = vec2(sin(wp.x * 0.9 + TIME * 1.1) + sin(wp.z * 1.7 - TIME * 0.8 + wp.x * 0.4), cos(wp.z * 0.8 + TIME * 0.9) + sin(wp.x * 2.1 + TIME)) * 0.05 * clamp(1.0 - dist / 160.0, 0.12, 1.0);
	pud = smoothstep(0.0, 1.0, pud);
	vec2 pn = mix(n.xy * mix(0.5, 0.06, pud), wav, water) + rip * max(pud, water);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(vec3(pn.x, 1.0, pn.y)), 0.0)).xyz);
	vec2 uv2 = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * uv * 0.63 + 0.37; float mixr = smoothstep(0.35, 0.65, texture(tex_puddle, wp.xz / 71.0 + 0.3).r * 0.6 + 0.5 * h21(floor(wp.xz / 9.0)) * 0.0 + 0.2 + 0.25 * sin(wp.x * 0.11 + 1.7 * sin(wp.z * 0.07))); // rompe la repetición
	vec3 a = mix(texture(tex_a, uv).rgb, texture(tex_a, uv2).rgb, mixr) * tint * (0.86 + 0.28 * texture(tex_puddle, wp.xz / 37.0 + 0.6).r);
	if (lanes) {
		float lx = median > 0.0 ? abs(abs(wp.x) - (median + hw) * 0.5) : abs(wp.x);
		float dash = step(lx, 0.075) * step(fract(wp.z / 6.0), 0.45) * step(lx, hw) * step(abs(wp.x), hw);
		float edge = step(abs(abs(wp.x) - (hw - 0.7)), 0.07);
		float cz = abs(fract((wp.z + 7.0) / 62.0) * 62.0 - 7.0); if (ncross > 0) { cz = 1e5; for (int i = 0; i < ncross; i++) cz = min(cz, abs(wp.z - crosses[i])); }
		float zebra = step(7.6, cz) * step(cz, 10.6) * step(abs(wp.x), hw - 1.0) * step(fract(wp.x / 1.1), 0.5);
		float worn = 0.45 + 0.55 * texture(tex_puddle, wp.xz / 3.1).r;
		a = mix(a, paint, step(lane_z.x, wp.z) * step(wp.z, lane_z.y) * clamp(dash + edge + zebra, 0.0, 1.0) * worn * (1.0 - water) * 0.75);
	}
	ALBEDO = mix(a * mix(1.0, 0.45, nx_wet), vec3(0.006, 0.014, 0.018), water);
	float ro = mix(orm.g * mix(1.0, 0.45, nx_wet), 0.05, max(pud * 0.68, water));
	ROUGHNESS = clamp(ro, 0.05, 1.0);
	AO = orm.r; SPECULAR = 0.35;
	vec2 suv = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y) + vec2(-pn.x, pn.y) * 0.11;
	float blur = ro * 0.035;
	vec3 r = vec3(0.0); float tw = 0.0;
	for (int i = -3; i <= 3; i++) {
		float f = float(i) / 3.0; float w = 1.0 - abs(f) * 0.7;
		r += texture(reflection, suv + vec2(f * blur * 0.35, f * blur * 1.8)).rgb * w; tw += w;
	}
	r /= tw;
	float fr = 0.04 + 0.96 * pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 4.0);
	float k = mix(base_reflect * (1.0 - ro * 0.6), 1.0, max(pud * 0.68, water));
	EMISSION = r * reflect_gain * clamp(k * (0.16 + fr * 0.9), 0.0, 1.0);
}
