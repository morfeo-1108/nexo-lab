shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
varying float age;
void vertex() { age = INSTANCE_CUSTOM.y; VERTEX *= mix(0.25, 1.0, age); }
void fragment() { float r = length(UV * 2.0 - 1.0); ALBEDO = vec3(0.5, 0.62, 0.66); ALPHA = (1.0 - smoothstep(0.0, 0.22, abs(r - 0.75))) * (1.0 - age) * 0.28; }
