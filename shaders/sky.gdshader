shader_type sky;
uniform vec3 top : source_color = vec3(0.012, 0.02, 0.03);
uniform vec3 hor : source_color = vec3(0.09, 0.075, 0.06);
uniform vec3 cloud : source_color = vec3(0.1, 0.1, 0.11);
uniform vec3 sun_col : source_color = vec3(1.0, 0.8, 0.6);
uniform vec3 sun_dir = vec3(0.0, -1.0, 0.0);
uniform float cover = 1.0;   // nubosidad 0..1
uniform float night = 1.0;
uniform float flash = 0.0;
uniform float drift = 0.0;
uniform sampler2D hdri : source_color, hint_default_black, filter_linear_mipmap, repeat_enable; // cielo HDRI real (Poly Haven)
uniform float hdri_gain = 0.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float n2(vec2 p) { vec2 i = floor(p), f = fract(p); f = f * f * (3.0 - 2.0 * f); return mix(mix(h(i), h(i + vec2(1, 0)), f.x), mix(h(i + vec2(0, 1)), h(i + vec2(1, 1)), f.x), f.y); }
float fbm(vec2 p) { return n2(p) * 0.45 + n2(p * 2.1 + 7.0) * 0.27 + n2(p * 4.3 + 3.0) * 0.16 + n2(p * 9.1) * 0.12; }
void sky() {
	float y = max(EYEDIR.y, 0.0); vec3 c = mix(hor, top, pow(y, 0.42));
	float sd = max(dot(EYEDIR, sun_dir), 0.0); float day = 1.0 - night;
	c += sun_col * day * (pow(sd, 900.0) * 14.0 * (1.0 - cover * 0.95) + pow(sd, 12.0) * 0.35 * (1.0 - cover * 0.6));
	c += vec3(0.7, 0.8, 1.0) * night * (1.0 - cover) * step(0.9985, fract(sin(dot(floor(EYEDIR * 260.0), vec3(12.9898, 78.233, 37.719))) * 43758.5453)) * 0.55 * smoothstep(0.05, 0.3, y);
	vec2 p = EYEDIR.xz / (y + 0.16) * 1.4 + drift; float f = fbm(p);
	float dens = smoothstep(0.72 - cover * 0.62, 0.95 - cover * 0.35, f); float lit = clamp(fbm(p + sun_dir.xz * 0.35) - f + 0.5, 0.0, 1.0);
	vec3 cc = mix(cloud * 0.55, cloud * 1.35 + sun_col * day * 0.25 * (1.0 - cover), lit) * mix(1.0, 0.3 + 0.72 * f * 1.6, night);
	c = mix(c, cc, dens * smoothstep(0.0, 0.16, y) * 0.92);
	vec3 hd = textureLod(hdri, SKY_COORDS, 1.0).rgb; float hl = dot(hd, vec3(0.3, 0.6, 0.1)); hd *= min(1.0, 6.0 / max(hl, 1e-3));
	if (AT_CUBEMAP_PASS) c = mix(c, hd * hdri_gain, night * 0.6 * step(0.001, hdri_gain)); // luz ambiental y reflejos
	COLOR = c + vec3(0.5, 0.6, 0.7) * flash * f * f;
}
