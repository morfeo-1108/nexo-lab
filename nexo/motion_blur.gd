class_name NxMotionBlur
extends CompositorEffect
## Desenfoque de movimiento por píxel con los vectores de movimiento del motor (solo Forward+).

const CODE := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D src;
layout(set = 0, binding = 1) uniform sampler2D vel;
layout(rgba16f, set = 0, binding = 2) uniform writeonly image2D dst;
layout(push_constant) uniform P { vec2 size; float amount; float copy; } p;
void main() {
	ivec2 i = ivec2(gl_GlobalInvocationID.xy); if (any(greaterThanEqual(i, ivec2(p.size)))) return;
	vec2 uv = (vec2(i) + 0.5) / p.size; vec4 c = textureLod(src, uv, 0.0);
	if (p.copy < 0.5) {
		vec2 v = textureLod(vel, uv, 0.0).xy * p.amount; float l = length(v); if (l > 0.035) v *= 0.035 / l;
		if (l * p.size.x > 0.7) { vec4 s = c; for (int k = 1; k <= 8; k++) s += textureLod(src, clamp(uv + v * (float(k) / 8.0 - 0.5), vec2(0.001), vec2(0.999)), 0.0); c = s / 9.0; }
	}
	imageStore(dst, i, c);
}"""
var amount := .5
var rd: RenderingDevice
var shader: RID
var pipe: RID
var samp: RID

func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT; needs_motion_vectors = true; RenderingServer.call_on_render_thread(_setup)

func _setup() -> void:
	rd = RenderingServer.get_rendering_device()
	if rd == null: return
	var s := RDShaderSource.new(); s.language = RenderingDevice.SHADER_LANGUAGE_GLSL; s.source_compute = CODE; var sp := rd.shader_compile_spirv_from_source(s)
	if sp.compile_error_compute != "": push_error(sp.compile_error_compute); return
	shader = rd.shader_create_from_spirv(sp); pipe = rd.compute_pipeline_create(shader); var ss := RDSamplerState.new(); ss.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; ss.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR; samp = rd.sampler_create(ss)

func _notification(w: int) -> void:
	if w == NOTIFICATION_PREDELETE and rd and shader.is_valid(): RenderingServer.free_rid(shader); RenderingServer.free_rid(samp)

func _u(bind: int, type: int, ids: Array) -> RDUniform:
	var u := RDUniform.new(); u.binding = bind; u.uniform_type = type
	for i in ids: u.add_id(i)
	return u

func _render_callback(_t: int, data: RenderData) -> void:
	if rd == null or not pipe.is_valid() or amount <= .01: return
	var b := data.get_render_scene_buffers() as RenderSceneBuffersRD
	if b == null: return
	var sz := b.get_internal_size()
	if sz.x == 0: return
	if not b.has_texture("nx_mb", "tmp"): b.create_texture("nx_mb", "tmp", RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT, RenderingDevice.TEXTURE_SAMPLES_1, sz, 1, 1, true, false)
	var tmp := b.get_texture_slice("nx_mb", "tmp", 0, 0, 1, 1); var col := b.get_color_layer(0); var vel := b.get_velocity_layer(0); var S := RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE; var I := RenderingDevice.UNIFORM_TYPE_IMAGE
	for ps in 2:
		var src := col if ps == 0 else tmp; var dst := tmp if ps == 0 else col; var us := UniformSetCacheRD.get_cache(shader, 0, [_u(0, S, [samp, src]), _u(1, S, [samp, vel]), _u(2, I, [dst])]); var pc := PackedFloat32Array([sz.x, sz.y, amount, float(ps)]).to_byte_array()
		var l := rd.compute_list_begin(); rd.compute_list_bind_compute_pipeline(l, pipe); rd.compute_list_bind_uniform_set(l, us, 0); rd.compute_list_set_push_constant(l, pc, pc.size()); rd.compute_list_dispatch(l, (sz.x + 7) / 8, (sz.y + 7) / 8, 1); rd.compute_list_end()
