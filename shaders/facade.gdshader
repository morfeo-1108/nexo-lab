// Fachada PBR con mapa emisivo por vano. COLOR.r = semilla, COLOR.g = distrito eléctrico (0..3), COLOR.b = tinte.
shader_type spatial;
global uniform vec4 nx_power;
global uniform float nx_wet;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_e : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lit = 0.42;
uniform float energy = 1.7;
varying flat vec4 vc;
varying float wy;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
void vertex() { vc = COLOR; wy = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y; }
void fragment() {
	vec3 orm = texture(tex_orm, UV).rgb;
	float tint = mix(0.55, 1.15, vc.b);
	ALBEDO = texture(tex_a, UV).rgb * tint * mix(1.0, 0.72, nx_wet);
	NORMAL_MAP = texture(tex_n, UV).rgb;
	NORMAL_MAP_DEPTH = 0.9;
	AO = orm.r;
	ROUGHNESS = clamp(orm.g * mix(1.0, 0.62, nx_wet), 0.06, 1.0);
	METALLIC = orm.b;
	int d = int(clamp(floor(vc.g * 4.0), 0.0, 3.0));
	vec2 cell = floor(UV * 8.0);
	float r = h21(cell + floor(vc.r * 997.0));
	float on = step(r, lit) * mix(0.45, 1.25, h21(cell * 1.7 + vc.r * 31.0));
	vec3 e = texture(tex_e, UV).rgb;
	float glass = 1.0 - smoothstep(0.10, 0.2, orm.g);
	// cuarto detrás de cada vano: intersección rayo-caja en espacio tangente
	vec3 v = normalize(vec3(dot(-VIEW, TANGENT), dot(-VIEW, BINORMAL), dot(-VIEW, -NORMAL)));
	vec2 f = fract(UV * 8.0) * 2.0 - 1.0; vec2 dir = v.xy * vec2(1.0, -1.0) / max(v.z, 0.05);
	vec2 tw = abs((sign(dir) * 1.0 - f) / (sign(dir) * max(abs(dir), 1e-3)));
	float zt = min(min(tw.x, tw.y), 1.5); vec2 hit = f + dir * zt;
	float back = step(1.499, zt); float ceilw = step(tw.y, tw.x) * (1.0 - back);
	float shade = mix(mix(0.55, ceilw * step(hit.y, 0.0) * 0.9 + 0.35, ceilw), 0.8, back) * mix(1.0, 0.55, zt / 1.5);
	float r2 = h21(cell * 2.3 + vc.r * 77.0); vec2 q = abs(hit - vec2(mix(-0.5, 0.5, r2), 0.55));
	float obj = back * (1.0 - step(0.28 + 0.3 * r2, q.x) * 1.0) * step(q.y, 0.45); shade *= 1.0 - 0.6 * obj;
	float lampd = length(hit - vec2(mix(0.45, -0.45, r2), -0.35)); shade += back * 0.9 * exp(-lampd * lampd * 14.0);
	float lum = dot(e, vec3(0.33)); vec3 hue = e / max(lum, 0.02);
	float near = clamp(1.0 - length(VERTEX) / 70.0, 0.0, 1.0);
	float curtain = smoothstep(0.32, 0.42, r2);
	e = mix(e, hue * shade * 0.42 * step(0.02, lum), glass * near * curtain);
	EMISSION = e * on * energy * nx_power[d];
}
