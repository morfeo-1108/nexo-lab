// Edificios lejanos: muros y cubiertas con las mismas texturas del modelo cercano; vanos dibujados en el sombreador.
// UV en metros. CUSTOM0 = (tinte rgb, material*32 + frente*16 + semilla).
shader_type spatial;
render_mode cull_disabled;
global uniform vec4 nx_power;
uniform sampler2D t_plaster : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_brick : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_dirty : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_tile : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_zinc : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D t_conc : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lit = 0.34;
varying flat vec4 cu; varying vec3 wp; varying vec3 wn;
float h21(vec2 p) { p = fract(p * vec2(123.34, 456.21)); p += dot(p, p + 45.32); return fract(p.x * p.y); }
vec3 lin(vec3 c) { return pow(c, vec3(2.2)); }
void vertex() { cu = CUSTOM0; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	int k = int(cu.a * 255.0 + 0.5); int m = k / 32; bool front = (k / 16) % 2 == 1; int sd = k % 16; vec3 tint = lin(cu.rgb); vec2 uv = UV; vec3 a; float ro = 0.9; vec3 em = vec3(0.0);
	vec2 cs = floor(wp.xz / 11.0) + float(sd) * 7.3;
	if (m == 0) a = texture(t_plaster, uv / 3.2).rgb * tint * 1.1; else if (m == 1) a = texture(t_brick, uv / 2.7).rgb * tint; else if (m == 2) a = texture(t_dirty, uv / 3.4).rgb * tint;
	else if (m == 3) { a = texture(t_tile, uv / 2.2).rgb * vec3(0.76, 0.48, 0.32); } else if (m == 4) { a = texture(t_zinc, uv / 2.2).rgb * lin(vec3(0.70, 0.71, 0.70)); ro = 0.55; }
	else if (m == 5) a = texture(t_conc, wp.xz / 4.6).rgb * lin(vec3(0.66, 0.65, 0.61)); else { a = tint * (0.6 + 0.6 * h21(floor(wp.xz * 2.0) + floor(wp.y * 2.0))); ro = 0.95; }
	if (front && m < 3) { // frente: persianas, avisos y ventanas en la misma retícula de 3 m
		float bay = floor(uv.x / 3.0); float fx = fract(uv.x / 3.0) * 3.0; bool low = uv.y < 3.3; float fl = low ? 0.0 : floor((uv.y - 3.3) / 2.75) + 1.0; float y = low ? uv.y : mod(uv.y - 3.3, 2.75); float r = h21(vec2(bay, fl) + cs); bool com = sd % 2 == 1;
		if (low) {
			if (com && fx > 0.3 && fx < 2.7 && y < 2.5) a = mix(vec3(0.28, 0.31, 0.33), vec3(0.24, 0.10, 0.08), step(0.8, r)) * (0.8 + 0.2 * sin(y * 60.0)); else if (com && y > 2.58 && y < 3.16 && fx > 0.06 && fx < 2.94) a = r < 0.25 ? vec3(0.42, 0.02, 0.02) : (r < 0.5 ? vec3(0.02, 0.09, 0.28) : (r < 0.7 ? vec3(0.75, 0.36, 0.02) : vec3(0.02, 0.19, 0.06)));
			else if (!com && r < 0.35 && fx > 0.4 && fx < 2.7 && y < 2.4) a = vec3(0.22, 0.20, 0.19); else if (!com && r > 0.55 && fx > 0.9 && fx < 2.1 && y > 1.0 && y < 2.1) { a = vec3(0.03); ro = 0.1; em = vec3(1.0, 0.66, 0.34) * step(h21(vec2(bay, 9.0) + cs), lit) * 0.30; }
		} else if (r > 0.17 && fx > 0.62 && fx < 2.38 && y > 0.98 && y < 2.2) { bool fr = fx < 0.69 || fx > 2.31 || y < 1.04 || y > 2.14 || abs(fx - 1.5) < 0.04; a = fr ? vec3(0.45, 0.47, 0.48) : vec3(0.03, 0.035, 0.04); ro = fr ? 0.5 : 0.08; if (!fr) em = mix(vec3(1.0, 0.66, 0.34), vec3(0.86, 0.95, 1.0), step(0.75, r)) * step(h21(vec2(bay, fl + 20.0) + cs), lit) * 0.34; }
		if (!low && y < 0.16) a = vec3(0.45, 0.44, 0.42);
	}
	int d = (wp.x < 0.0 ? 0 : 1) + (wp.z > -150.0 ? 0 : 2); float pw = d == 0 ? nx_power.x : (d == 1 ? nx_power.y : (d == 2 ? nx_power.z : nx_power.w));
	ALBEDO = a; ROUGHNESS = ro; SPECULAR = 0.35; EMISSION = em * pw; AO = clamp(0.55 + wp.y * 0.12, 0.0, 1.0);
}
