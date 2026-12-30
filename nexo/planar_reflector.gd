class_name NxPlanarReflector
extends Node
## Reflejo planar: cámara espejo respecto a y = plane_y que renderiza a un SubViewport.
## El suelo vive en la capa 2 y no aparece en su propio reflejo. La X llega invertida y el shader la corrige.

const GROUND_LAYER := 2
var plane_y := 0.0
var scale := 0.5
var viewport: SubViewport
var camera: Camera3D
var materials: Array[ShaderMaterial] = []
var reflect_env: Environment

func _init() -> void: process_priority = 1000

func _ready() -> void:
	viewport = SubViewport.new(); viewport.name = "ReflectionViewport"
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.positional_shadow_atlas_size = 1024; viewport.msaa_3d = Viewport.MSAA_DISABLED
	add_child(viewport)
	camera = Camera3D.new(); camera.name = "MirrorCamera"; camera.cull_mask = 1; viewport.add_child(camera); camera.current = true
	set_quality(scale); _bind()

func set_quality(s: float) -> void:
	scale = s
	if viewport == null: return
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if s > 0.0 else SubViewport.UPDATE_DISABLED
	for m in materials: m.set_shader_parameter("reflect_gain", 1.0 if s > 0.0 else 0.0)

func add_material(m: ShaderMaterial) -> void:
	materials.append(m); _bind()

func _bind() -> void:
	if viewport == null: return
	for m in materials: m.set_shader_parameter("reflection", viewport.get_texture())

func set_env(e: Environment) -> void:
	# copia barata: sin volumétrica, SSAO ni glow, y con tonemap lineal para no aplicarlo dos veces
	var c := e.duplicate() as Environment
	c.volumetric_fog_enabled = false; c.ssao_enabled = false; c.glow_enabled = false; c.ssil_enabled = false; c.ssr_enabled = false
	c.adjustment_enabled = false; c.tonemap_mode = Environment.TONE_MAPPER_LINEAR; reflect_env = c; camera.environment = c

static func mirror(t: Transform3D, y: float) -> Transform3D:
	var s := Basis.from_scale(Vector3(1, -1, 1))
	return Transform3D(s * t.basis.orthonormalized() * Basis.from_scale(Vector3(-1, 1, 1)), Vector3(t.origin.x, 2.0 * y - t.origin.y, t.origin.z))

func _process(_d: float) -> void:
	if scale <= 0.0: return
	var main := get_viewport().get_camera_3d()
	if main == null: return
	var sz := get_viewport().get_visible_rect().size
	if get_viewport() is Window: sz = Vector2((get_viewport() as Window).size)
	var want := Vector2i((sz * scale).max(Vector2(64, 64)))
	if viewport.size != want: viewport.size = want
	camera.global_transform = mirror(main.global_transform, plane_y)
	camera.fov = main.fov; camera.near = main.near; camera.far = minf(main.far, 700.0); camera.keep_aspect = main.keep_aspect
