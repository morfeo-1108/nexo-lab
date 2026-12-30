shader_type spatial;
// Faros, stops y direccionales de los vehículos de calle: el color viene pintado en la malla.
uniform float on = 0.0;
uniform float braking = 0.0;
void fragment() {
	vec3 c = COLOR.rgb; float red = clamp((c.r - max(c.g, c.b)) * 3.0, 0.0, 1.0); float white = clamp(min(c.r, min(c.g, c.b)) * 1.6, 0.0, 1.0);
	ALBEDO = c; ROUGHNESS = .16; SPECULAR = .7; EMISSION = c * (on * (white * 5.0 + red * 1.6) + braking * red * 7.0);
}
