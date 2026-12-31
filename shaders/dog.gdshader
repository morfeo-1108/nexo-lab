shader_type spatial;
// Perro con ciclos horneados: cada fila de la textura es un cuadro (posiciones y luego normales).
uniform sampler2D vat : filter_nearest, repeat_disable;
uniform sampler2D fur : source_color, filter_linear_mipmap_anisotropic;
uniform int frames = 76;
instance uniform vec4 fa = vec4(28.0, 28.0, 0.0, 0.0); // cuadro a, cuadro b, mezcla
instance uniform vec4 fb = vec4(28.0, 28.0, 0.0, 0.0); // ciclo entrante y su peso en w
instance uniform vec4 coat : source_color = vec4(1.0, 1.0, 1.0, 0.0);
vec3 at(int v, float f, int half_) { return texelFetch(vat, ivec2(v, int(f) + half_), 0).xyz; }
void vertex() {
	int v = int(UV2.x + .5);
	vec3 p = mix(at(v, fa.x, 0), at(v, fa.y, 0), fa.z); vec3 q = mix(at(v, fb.x, 0), at(v, fb.y, 0), fb.z); VERTEX = mix(p, q, fb.w);
	vec3 n = mix(at(v, fa.x, frames), at(v, fa.y, frames), fa.z); vec3 m = mix(at(v, fb.x, frames), at(v, fb.y, frames), fb.z); NORMAL = normalize(mix(n, m, fb.w));
	VERTEX.xz = -VERTEX.xz; NORMAL.xz = -NORMAL.xz; // la malla mira a +Z y el juego camina hacia -Z
}
void fragment() {
	vec3 c = texture(fur, UV).rgb; float l = dot(c, vec3(.3, .59, .11));
	ALBEDO = mix(c, coat.rgb * clamp(pow(l / .1, .38), .35, 1.25), coat.a); ROUGHNESS = .92; SPECULAR = .2;
}
