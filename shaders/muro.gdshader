// Muro: una sola proyección por cara (más barata que la triplanar) con variación, mugre de zócalo, escurrimientos y humedad.
shader_type spatial;
global uniform float nx_wet;
uniform sampler2D tex_a : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_n : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_orm : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tex_var : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform float meters = 3.0;
uniform vec3 tint = vec3(1.0);
uniform float rough = 0.95;
uniform float relief = 1.0;
uniform float dirt = 1.0;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(MODEL_NORMAL_MATRIX * NORMAL); }
void fragment() {
	vec3 N = normalize(wn); vec3 T; vec3 U; vec2 q; float wall = step(abs(N.y), 0.7);
	if (wall > 0.5) { T = normalize(vec3(N.z, 0.0, -N.x)); U = vec3(0.0, 1.0, 0.0); q = vec2(dot(wp, T), -wp.y); }
	else { T = vec3(1.0, 0.0, 0.0); U = vec3(0.0, 0.0, -1.0); q = wp.xz; }
	vec2 uv = q / meters; vec3 a = texture(tex_a, uv).rgb * tint * COLOR.rgb; vec3 orm = texture(tex_orm, uv).rgb; vec3 n = texture(tex_n, uv).rgb * 2.0 - 1.0;
	float big = texture(tex_var, q / 17.0).r; float mid = texture(tex_var, q / 4.3 + 0.37).r; float run = texture(tex_var, vec2(q.x / 5.2, q.y / 40.0) + 0.61).r;
	float y = wp.y - 0.14; a *= mix(0.88, 1.10, big) * mix(0.95, 1.05, mid);
	float foot = wall * (1.0 - smoothstep(0.0, 0.45 + 1.1 * mid, y)) * dirt; float drip = wall * smoothstep(0.45, 1.0, run) * smoothstep(0.35, 0.75, big) * smoothstep(0.4, 2.6, y) * dirt;
	a = mix(a, a * vec3(0.40, 0.35, 0.29), foot * 0.55); a *= 1.0 - drip * vec3(0.20, 0.21, 0.24);
	float damp = clamp(foot * 0.8 + drip * 0.5, 0.0, 1.0) * nx_wet; a *= 1.0 - 0.35 * damp;
	NORMAL = normalize((VIEW_MATRIX * vec4(T * n.x * relief + U * n.y * relief + N * max(n.z, 0.35), 0.0)).xyz);
	ALBEDO = a; ROUGHNESS = clamp(orm.g * rough * mix(1.0, 0.45, damp), 0.08, 1.0); METALLIC = orm.b; SPECULAR = 0.4;
	AO = orm.r * mix(1.0, mix(0.42, 1.0, smoothstep(0.0, 0.9, y)), wall); AO_LIGHT_AFFECT = 0.3;
}
