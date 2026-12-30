// Vidrio de ventana con habitación en profundidad: intersección rayo-caja en el espacio local del módulo de 3 m.
// INSTANCE_CUSTOM: x = encendido (0-1), y = semilla, z = tipo (0 vivienda, .5 oficina, 1 comercio), w = distrito/4.
shader_type spatial;
render_mode cull_back;
global uniform vec4 nx_power;
uniform sampler2D shop : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 lp; varying vec3 lc; varying flat vec4 cu;
float h11(float p) { p = fract(p * 0.1031); p *= p + 33.33; p *= p + p; return fract(p); }
void vertex() { lp = VERTEX; lc = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz; cu = INSTANCE_CUSTOM; }
void fragment() {
	vec3 rd = normalize(lp - lc); float seed = cu.y * 97.0; float deep = cu.z > 0.75 ? 2.6 : 4.2;
	vec3 lo = vec3(-3.4, 0.02, -deep); vec3 hi = vec3(0.4, 2.85, 0.4); vec3 inv = 1.0 / (rd + vec3(1e-5));
	vec3 t1 = (lo - lp) * inv; vec3 t2 = (hi - lp) * inv; vec3 tm = max(t1, t2); float t = min(tm.x, min(tm.y, tm.z)); vec3 p = lp + rd * max(t, 0.0);
	vec3 wall = mix(vec3(0.80, 0.70, 0.55), vec3(0.62, 0.68, 0.70), h11(seed + 3.0)); vec3 c = wall; float back = step(abs(p.z + deep), 0.02);
	if (tm.y <= min(tm.x, tm.z)) c = rd.y < 0.0 ? wall * vec3(0.45, 0.36, 0.28) : wall * 1.15; // piso y cielo raso
	if (back > 0.5) { // muebles, cuadros y puerta sobre el muro del fondo
		float q = fract(p.x * 0.62 + h11(seed) * 3.0); float hh = 0.7 + 1.3 * h11(floor(p.x * 0.62 + h11(seed) * 3.0) + seed); if (p.y < hh && q > 0.12) c *= mix(0.25, 0.55, h11(floor(p.y * 3.2) + seed + floor(p.x * 5.0) * 0.7));
		vec2 f = abs(p.xy - vec2(-1.5 + (h11(seed + 7.0) - 0.5), 1.75)); if (f.x < 0.34 && f.y < 0.24 && hh < 1.4) c = vec3(0.35, 0.42, 0.45) * (0.5 + h11(seed + 9.0)); }
	float lampy = exp(-length(p - vec3(-1.5, 2.6, -deep * 0.5)) * 0.42); c *= 0.35 + 1.9 * lampy;
	if (cu.z > 0.75) { vec2 suv = vec2(fract((p.x + 3.4) / 3.8 * 0.25 + floor(h11(seed) * 4.0) * 0.25), 1.0 - p.y / 2.85); if (back > 0.5) c = texture(shop, suv).rgb * 1.7; else c *= 0.9; }
	float cur = h11(seed + 21.0); float drape = 0.0; // cortinas y persianas
	if (cu.z < 0.75) { float e = min(lp.x + 2.6, -0.4 - lp.x); drape = cur < 0.35 ? step(e, 0.42 + 0.03 * sin(lp.y * 9.0)) : (cur < 0.62 ? step(1.9 - 1.1 * h11(seed + 5.0), lp.y) : 0.0); }
	vec3 cloth = mix(vec3(0.78, 0.72, 0.62), vec3(0.45, 0.52, 0.56), h11(seed + 13.0)) * (0.72 + 0.28 * sin((cur < 0.35 ? lp.x * 70.0 : lp.y * 75.0)));
	vec3 warm = mix(vec3(1.0, 0.66, 0.34), vec3(0.86, 0.95, 1.0), cu.z > 0.75 ? 0.75 : step(0.72, h11(seed + 1.0)) + cu.z * 0.7);
	int d = int(cu.w * 4.0); float pw = d == 0 ? nx_power.x : (d == 1 ? nx_power.y : (d == 2 ? nx_power.z : nx_power.w));
	float tv = step(0.9, h11(seed + 31.0)); vec3 li = mix(warm, vec3(0.42, 0.62, 1.0) * (0.55 + 0.45 * h11(floor(TIME * 5.0) + seed)), tv);
	float on = cu.x * pw; vec3 inside = mix(c, cloth * 0.42, drape);
	ALBEDO = inside * 0.05; EMISSION = inside * li * on * (cu.z > 0.75 ? 0.85 : 0.34 + 0.38 * h11(seed + 17.0));
	ROUGHNESS = 0.05; METALLIC = 0.0; SPECULAR = 0.62; float fr = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0); EMISSION *= 1.0 - fr * 0.7;
}
