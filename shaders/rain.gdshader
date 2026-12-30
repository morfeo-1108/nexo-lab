shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
uniform vec3 tint : source_color = vec3(0.55, 0.68, 0.74);
uniform float alpha = 0.16;
void vertex() {
	vec3 wp = MODEL_MATRIX[3].xyz;
	vec3 up = normalize(vec3(0.05, 1.0, 0.03));
	vec3 side = normalize(cross(up, CAMERA_POSITION_WORLD - wp));
	float d = distance(CAMERA_POSITION_WORLD, wp);
	vec3 p = wp + up * VERTEX.y + side * VERTEX.x * clamp(d * 0.12, 0.6, 3.0);
	MODELVIEW_MATRIX = VIEW_MATRIX; VERTEX = p;
	COLOR.a = smoothstep(0.6, 2.5, d);
}
void fragment() { ALBEDO = tint; ALPHA = alpha * COLOR.a * (1.0 - abs(UV.x * 2.0 - 1.0)) * smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.6, 1.0, UV.y)); }
