@tool
class_name PainterlyEffect
extends CompositorEffect
## Graphic painterly post-process.
##
## 1. Guided filter (luminance-guided) flattens the frame into a base paint layer.
## 2. A Difference of Gaussians on the original luminance finds light and dark details.
## 3. Those details are masked back in over the paint: lights can only brighten, darks only darken.
##
## Add it to a Compositor on a WorldEnvironment or Camera3D. Runs after transparents, before tonemapping.

enum ViewMode { FINAL, BASE_PAINT, DETAIL_MASK, ORIGINAL }

@export_group("Base Paint (guided blur)")
## Window radius in pixels at 1080p. Scales with resolution. Bigger = broader brush strokes.
@export_range(1, 32, 1) var blur_radius: int = 10
## Edge threshold. Low = edges and texture survive; high = flat, poster-like colour.
@export_range(0.0001, 0.1, 0.0001, "exp") var blur_epsilon: float = 0.004
## Saturation of the base paint layer.
@export_range(0.0, 2.0, 0.01) var saturation: float = 1.1

@export_group("Detail (difference of Gaussians)")
## Size of the finest detail kept, in pixels at 1080p.
@export_range(0.3, 6.0, 0.05) var detail_sigma: float = 1.2
## Ratio of the wide Gaussian to the narrow one.
@export_range(1.1, 5.0, 0.05) var detail_ratio: float = 1.8
## How strong a DoG response must be before it counts as detail.
@export_range(0.0, 0.1, 0.0005) var detail_threshold: float = 0.006
## Width of the fade above the threshold.
@export_range(0.0005, 0.1, 0.0005) var detail_softness: float = 0.012
## How much of the light details (glints, foam, lit edges) to bring back.
@export_range(0.0, 1.0, 0.01) var light_detail: float = 0.85
## How much of the dark details (cracks, crevices, contact shadows) to bring back.
@export_range(0.0, 1.0, 0.01) var dark_detail: float = 1.0
## Extra darkening on dark details, like an ink line.
@export_range(0.0, 1.0, 0.01) var ink: float = 0.1

@export_group("Debug")
@export var view_mode: ViewMode = ViewMode.FINAL

const CONTEXT := &"painterly"
const SHADER_PATHS := {
	"prep": "res://painterly/shaders/guided_prep.glsl",
	"box": "res://painterly/shaders/box_blur.glsl",
	"coef": "res://painterly/shaders/guided_coef.glsl",
	"dog": "res://painterly/shaders/dog_blur.glsl",
	"composite": "res://painterly/shaders/composite.glsl",
}
const TEXTURES: Array[StringName] = [&"guide_a", &"guide_b", &"temp_a", &"temp_b", &"dog_temp", &"dog"]

var rd: RenderingDevice
var shaders := {}
var pipelines := {}


func _init() -> void:
	effect_callback_type = EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	rd = RenderingServer.get_rendering_device()
	RenderingServer.call_on_render_thread(_initialize_compute)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and rd:
		# Freeing a shader also frees the pipelines made from it.
		for shader: RID in shaders.values():
			if shader.is_valid():
				rd.free_rid(shader)
		shaders.clear()
		pipelines.clear()


func _initialize_compute() -> void:
	if not rd:
		return
	for key: String in SHADER_PATHS:
		var file := load(SHADER_PATHS[key]) as RDShaderFile
		if not file:
			push_error("Painterly: could not load %s" % SHADER_PATHS[key])
			return
		var spirv := file.get_spirv()
		if spirv.compile_error_compute != "":
			push_error("Painterly: %s\n%s" % [key, spirv.compile_error_compute])
			return
		var shader := rd.shader_create_from_spirv(spirv, "painterly_" + key)
		shaders[key] = shader
		pipelines[key] = rd.compute_pipeline_create(shader)


func _render_callback(callback_type: int, render_data: RenderData) -> void:
	if not rd or pipelines.size() != SHADER_PATHS.size():
		return
	if callback_type != EFFECT_CALLBACK_TYPE_POST_TRANSPARENT:
		return
	if view_mode == ViewMode.ORIGINAL:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if not buffers:
		return
	var size := buffers.get_internal_size()
	if size.x == 0 or size.y == 0:
		return
	_ensure_textures(buffers, size)

	# Parameters are authored for 1080p and scaled so the look holds at any resolution.
	var res_scale := float(size.y) / 1080.0
	var radius := maxi(1, roundi(blur_radius * res_scale))
	var sigma1 := maxf(0.3, detail_sigma * res_scale)
	var sigma2 := sigma1 * detail_ratio
	var groups := Vector3i(ceili(size.x / 8.0), ceili(size.y / 8.0), 1)
	var w := float(size.x)
	var h := float(size.y)

	for view in buffers.get_view_count():
		var color := buffers.get_color_layer(view)
		var ga := buffers.get_texture_slice(CONTEXT, &"guide_a", view, 0, 1, 1)
		var gb := buffers.get_texture_slice(CONTEXT, &"guide_b", view, 0, 1, 1)
		var ta := buffers.get_texture_slice(CONTEXT, &"temp_a", view, 0, 1, 1)
		var tb := buffers.get_texture_slice(CONTEXT, &"temp_b", view, 0, 1, 1)
		var dog_temp := buffers.get_texture_slice(CONTEXT, &"dog_temp", view, 0, 1, 1)
		var dog := buffers.get_texture_slice(CONTEXT, &"dog", view, 0, 1, 1)

		# Guided filter: means of (p, I, Ip, II) -> coefficients (a, b) -> means of (a, b).
		_dispatch("prep", [color, ga, gb], [w, h, 0.0, 0.0], groups)
		_dispatch("box", [ga, gb, ta, tb], [w, h, 1.0, 0.0, radius, 0.0, 0.0, 0.0], groups)
		_dispatch("box", [ta, tb, ga, gb], [w, h, 0.0, 1.0, radius, 0.0, 0.0, 0.0], groups)
		_dispatch("coef", [ga, gb, ta, tb], [w, h, blur_epsilon, 0.0], groups)
		_dispatch("box", [ta, tb, ga, gb], [w, h, 1.0, 0.0, radius, 0.0, 0.0, 0.0], groups)
		_dispatch("box", [ga, gb, ta, tb], [w, h, 0.0, 1.0, radius, 0.0, 0.0, 0.0], groups)

		# Difference of Gaussians on the untouched frame.
		_dispatch("dog", [color, dog_temp], [w, h, 1.0, 0.0, sigma1, sigma2, 0.0, 0.0], groups)
		_dispatch("dog", [dog_temp, dog], [w, h, 0.0, 1.0, sigma1, sigma2, 1.0, 0.0], groups)

		_dispatch("composite", [color, ta, tb, dog], [
			w, h, detail_threshold, detail_softness,
			light_detail, dark_detail, ink, saturation,
			float(view_mode), 0.0, 0.0, 0.0,
		], groups)


func _ensure_textures(buffers: RenderSceneBuffersRD, size: Vector2i) -> void:
	if buffers.has_texture(CONTEXT, TEXTURES[0]):
		var fmt := buffers.get_texture_format(CONTEXT, TEXTURES[0])
		if fmt.width == size.x and fmt.height == size.y:
			return
		buffers.clear_context(CONTEXT)
	var usage := RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT
	for tex_name in TEXTURES:
		buffers.create_texture(CONTEXT, tex_name, RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT, usage,
			RenderingDevice.TEXTURE_SAMPLES_1, size, buffers.get_view_count(), 1, true, false)


func _dispatch(pass_name: String, images: Array, push: PackedFloat32Array, groups: Vector3i) -> void:
	var uniforms: Array[RDUniform] = []
	for i in images.size():
		var uniform := RDUniform.new()
		uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
		uniform.binding = i
		uniform.add_id(images[i])
		uniforms.append(uniform)
	var uniform_set := UniformSetCacheRD.get_cache(shaders[pass_name], 0, uniforms)
	var bytes := push.to_byte_array()
	var list := rd.compute_list_begin()
	rd.compute_list_bind_compute_pipeline(list, pipelines[pass_name])
	rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	rd.compute_list_set_push_constant(list, bytes, bytes.size())
	rd.compute_list_dispatch(list, groups.x, groups.y, groups.z)
	rd.compute_list_end()
