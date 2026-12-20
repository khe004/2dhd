class_name TextureLoader
extends RefCounted

static var _tex_cache: Dictionary = {}

## 全项目统一像素密度：1 个贴图像素 = 0.0175 米，和角色精灵 PIXEL_SIZE 相同（见 memory 像素规范）
const WORLD_PIXEL_SIZE := 0.0175


## 三平面映射贴图的平铺系数：让 tex_px 宽的贴图在世界里正好是 WORLD_PIXEL_SIZE 米/像素
static func pixel_uv_scale(tex_px: int) -> Vector3:
	var s := 1.0 / (float(tex_px) * WORLD_PIXEL_SIZE)
	return Vector3(s, s, s)


## 按 <prefix>_albedo.png 的实际宽度算平铺系数，换图后不会悄悄错配
static func pixel_uv_scale_for(prefix: String) -> Vector3:
	var tex := load_tex(prefix + "_albedo.png")
	return pixel_uv_scale(tex.get_width() if tex != null else 64)

static func load_tex(file_name: String) -> Texture2D:
	if _tex_cache.has(file_name):
		return _tex_cache[file_name]
	var res_path := "res://assets/textures/" + file_name
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		var abs_path := ProjectSettings.globalize_path(res_path)
		var img := Image.load_from_file(abs_path)
		if img != null:
			tex = ImageTexture.create_from_image(img)
	_tex_cache[file_name] = tex
	return tex

static func make_pixel_pbr(
	prefix: String,
	triplanar: bool = true,
	uv_scale: Vector3 = Vector3(0.75, 0.75, 0.75),
	tint: Color = Color.WHITE
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = tint
	mat.albedo_texture = load_tex(prefix + "_albedo.png")
	var n_tex := load_tex(prefix + "_normal.png")
	if n_tex != null:
		mat.normal_enabled = true
		mat.normal_texture = n_tex
		mat.normal_scale = 0.85
	var r_tex := load_tex(prefix + "_roughness.png")
	if r_tex != null:
		mat.roughness_texture = r_tex
		mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	if triplanar:
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
	mat.uv1_scale = uv_scale
	return mat

static func make_emissive_pixel(
	albedo_file: String,
	emission_file: String,
	emission_energy: float = 2.0,
	uv_scale: Vector3 = Vector3.ONE
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_texture = load_tex(albedo_file)
	mat.emission_enabled = true
	mat.emission_texture = load_tex(emission_file)
	mat.emission_energy_multiplier = emission_energy
	mat.uv1_scale = uv_scale
	mat.roughness = 0.65
	return mat

static func make_foliage_mat(
	tex_file: String,
	sway_strength: float = 0.06,
	sway_speed: float = 1.5,
	phase: float = 0.0,
	tint: Color = Color.WHITE,
	foliage_mode: int = 0
) -> ShaderMaterial:
	var shader := load("res://shaders/foliage_sway.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_tex", load_tex(tex_file))
	mat.set_shader_parameter("alpha_scissor_threshold", 0.42)
	mat.set_shader_parameter("sway_strength", sway_strength)
	mat.set_shader_parameter("sway_speed", sway_speed)
	mat.set_shader_parameter("phase_offset", phase)
	mat.set_shader_parameter("tint_color", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("foliage_mode", foliage_mode)
	return mat
