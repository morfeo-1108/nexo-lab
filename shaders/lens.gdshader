shader_type spatial;
// Óptica transparente del carro: solo encienden los faros delanteros (z local negativa).
uniform float on = 0.0;
varying float front;
void vertex() { front = step(VERTEX.z, 0.0); }
void fragment() {
	float f = pow(clamp(dot(NORMAL, VIEW), 0.0, 1.0), 1.5);
	ALBEDO = vec3(0.62, 0.65, 0.67); ROUGHNESS = 0.09; METALLIC = 0.25; SPECULAR = 0.6;
	EMISSION = vec3(1.0, 0.92, 0.78) * on * front * mix(0.8, 6.0, f);
}
