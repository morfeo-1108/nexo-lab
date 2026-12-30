shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, fog_disabled, shadows_disabled;
// Bogotá al fondo de la Sabana: halo de alumbrado contra las nubes y puntos de luz, en cuatro distritos que se apagan por separado.
uniform vec4 sector = vec4(1.0);
uniform float gain = 1.0;
float h(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
void fragment() {
	float x = UV.x, y = 1.0 - UV.y; float a = clamp(x * 4.0, 0.0, 3.999); int i = int(a); float f = fract(a); float p = 0.0;
	for (int k = 0; k < 4; k++) { float d = (a - float(k) - .5); p += sector[k] * exp(-d * d * 1.5); }
	float edge = smoothstep(0.0, .16, x) * smoothstep(1.0, .84, x); float halo = exp(-y * 5.2) * (.84 + .16 * sin(x * 23.0 + sin(x * 9.0) * 2.0)) + .5 * exp(-y * 17.0);
	vec2 g = vec2(x * 520.0, y * 90.0); vec2 c = floor(g); float s = h(c); float dots = 0.0;
	if (y < .085 && s > .60) { vec2 q = fract(g) - .5 - (vec2(h(c + 3.1), h(c + 7.7)) - .5) * .6; dots = smoothstep(.30, .05, length(q * vec2(1.0, .8))) * (.5 + .5 * sin(TIME * (2.0 + 5.0 * s) + s * 60.0) * .3 + .3) * smoothstep(.085, .0, y) * 1.6; }
	float on = sector[i]; vec3 col = mix(vec3(1.0, .56, .27), vec3(1.0, .78, .55), s);
	ALBEDO = (vec3(1.0, .58, .32) * halo * .34 * p + col * dots * on) * edge * gain; ALPHA = 1.0;
}
