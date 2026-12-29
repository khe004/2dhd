class_name WaterSystem
extends Node3D

const LAYER_ABOVE_WATER: int = 1
const LAYER_MAIN_ONLY: int = 2
const WATER_Y: float = 0.0

var reflection_viewport: SubViewport
## 用倒影的那片湖面
var water_surface: GeometryInstance3D
## 这一刻要不要画倒影
var reflecting := true
var reflection_camera: Camera3D
var water_mat: ShaderMaterial
var mist_mats: Array[ShaderMaterial] = []
var reflection_scale: float = 0.5 # 水面本来就有波纹，半尺寸看不出差别，省一半填充

var _last_vp_size: Vector2i = Vector2i.ZERO
var _is_headless: bool = false


static func set_subtree_visual_layer(root: Node, layer_mask: int) -> void:
	if root == null:
		return
	if root is VisualInstance3D:
		(root as VisualInstance3D).layers = layer_mask
	for child in root.get_children():
		set_subtree_visual_layer(child, layer_mask)


func setup(
	p_water_mat: ShaderMaterial,
	p_mist_mats: Array[ShaderMaterial],
	main_cam: Camera3D,
	sun_light: DirectionalLight3D = null
) -> void:
	water_mat = p_water_mat
	mist_mats = p_mist_mats
	_is_headless = DisplayServer.get_name().to_lower() == "headless"

	# Ensure main camera sees both Layer 1 (above-water scene) and Layer 2 (water, bed, underwater bases, fog/FG)
	if main_cam != null:
		main_cam.set_cull_mask_value(1, true)
		main_cam.set_cull_mask_value(2, true)

	# Build planar reflection SubViewport sharing the main World3D (auto-inherits lights, sky, fog, day/dusk)
	reflection_viewport = SubViewport.new()
	reflection_viewport.name = "PlanarReflectionViewport"
	reflection_viewport.own_world_3d = false
	reflection_viewport.transparent_bg = false
	reflection_viewport.msaa_3d = Viewport.MSAA_DISABLED
	reflection_viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	reflection_viewport.use_taa = false
	reflection_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	reflection_viewport.render_target_update_mode = (
		SubViewport.UPDATE_DISABLED if _is_headless else SubViewport.UPDATE_ALWAYS
	)
	reflection_viewport.size = _compute_reflection_size()
	add_child(reflection_viewport)

	# Mirrored reflection camera (Layer 1 only, DoF explicitly disabled for crisp reflections)
	reflection_camera = Camera3D.new()
	reflection_camera.name = "PlanarReflectionCamera"
	reflection_camera.current = true
	reflection_camera.cull_mask = LAYER_ABOVE_WATER
	var refl_attrs := CameraAttributesPractical.new()
	refl_attrs.dof_blur_far_enabled = false
	refl_attrs.dof_blur_near_enabled = false
	reflection_camera.attributes = refl_attrs
	reflection_viewport.add_child(reflection_camera)

	if water_mat != null:
		water_mat.set_shader_parameter("reflection_tex", reflection_viewport.get_texture())
		water_mat.set_shader_parameter("reflection_enabled", 0.0 if _is_headless else 1.0)
		if sun_light != null:
			update_sun_light(sun_light)

	if main_cam != null:
		sync_camera(main_cam)


func _compute_reflection_size() -> Vector2i:
	var root_vp := get_viewport()
	var base := Vector2i(1280, 720)
	if root_vp != null:
		var vs := root_vp.get_visible_rect().size
		if vs.x >= 64.0 and vs.y >= 64.0:
			base = Vector2i(int(round(vs.x)), int(round(vs.y)))
	var rw := maxi(256, int(round(float(base.x) * reflection_scale)))
	var rh := maxi(144, int(round(float(base.y) * reflection_scale)))
	return Vector2i(rw, rh)


func sync_camera(main_cam: Camera3D) -> void:
	if reflection_camera == null or main_cam == null:
		return
	# 倒影要把整个场景再画一遍。湖面没显示（城里、山上、洞里）就停掉，画面一样，省下一半绘制
	reflecting = water_surface == null or water_surface.is_visible_in_tree()
	if not _is_headless: # 无头模式一直不画，门禁看 reflecting
		reflection_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if reflecting else SubViewport.UPDATE_DISABLED
	if not reflecting:
		return

	# Keep reflection buffer aspect-locked to main viewport
	var target_size := _compute_reflection_size()
	if target_size != _last_vp_size:
		_last_vp_size = target_size
		reflection_viewport.size = target_size

	# Sync projection parameters exactly
	reflection_camera.projection = main_cam.projection
	reflection_camera.keep_aspect = main_cam.keep_aspect
	reflection_camera.fov = main_cam.fov
	reflection_camera.near = main_cam.near
	reflection_camera.far = main_cam.far

	# Pure orthonormal right-handed mirrored basis across horizontal plane Y = WATER_Y (det == +1, zero negative scale)
	var src: Transform3D = main_cam.global_transform
	var b: Basis = src.basis
	var rx := Vector3(b.x.x, -b.x.y, b.x.z).normalized()
	var rz := Vector3(b.z.x, -b.z.y, b.z.z).normalized()
	var ry := rz.cross(rx).normalized()
	rx = ry.cross(rz).normalized()

	var refl_origin := Vector3(src.origin.x, 2.0 * WATER_Y - src.origin.y, src.origin.z)
	reflection_camera.global_transform = Transform3D(Basis(rx, ry, rz), refl_origin)


func update_sun_light(sun_light: DirectionalLight3D) -> void:
	if water_mat == null or sun_light == null:
		return
	# DirectionalLight3D shines along -basis.z; vector toward sun is +basis.z
	var to_sun := sun_light.global_transform.basis.z.normalized()
	water_mat.set_shader_parameter("sun_dir_world", to_sun)
	water_mat.set_shader_parameter("sun_color", sun_light.light_color)


func update_boat_pose(boat: Node3D) -> void:
	if water_mat == null or boat == null:
		return
	var p := boat.global_position
	water_mat.set_shader_parameter("boat_center_xz", Vector2(p.x, p.z))
	water_mat.set_shader_parameter("boat_yaw", boat.global_rotation.y)


func set_dusk_mode(is_dusk: bool, sun_light: DirectionalLight3D = null) -> void:
	if sun_light != null:
		update_sun_light(sun_light)
	if water_mat != null:
		if is_dusk:
			water_mat.set_shader_parameter("dusk_amount", 1.0)
			water_mat.set_shader_parameter("shallow_color", Color(0.036, 0.135, 0.170))
			water_mat.set_shader_parameter("deep_color", Color(0.010, 0.044, 0.082))
			water_mat.set_shader_parameter("foam_color", Color(0.32, 0.44, 0.56))
			water_mat.set_shader_parameter("reflection_strength", 0.90)
			water_mat.set_shader_parameter("reflection_gain", 1.02)
			water_mat.set_shader_parameter("lantern_glow_boost", 1.48)
			water_mat.set_shader_parameter("sun_sparkle_strength", 0.04)
			water_mat.set_shader_parameter("caustic_strength", 0.04)
			water_mat.set_shader_parameter("sky_fallback_color", Color(0.05, 0.08, 0.14))
		else:
			water_mat.set_shader_parameter("dusk_amount", 0.0)
			water_mat.set_shader_parameter("shallow_color", Color(0.048, 0.215, 0.178))
			water_mat.set_shader_parameter("deep_color", Color(0.009, 0.052, 0.056))
			water_mat.set_shader_parameter("foam_color", Color(0.76, 0.89, 0.86))
			water_mat.set_shader_parameter("reflection_strength", 0.74)
			water_mat.set_shader_parameter("reflection_gain", 0.72)
			water_mat.set_shader_parameter("lantern_glow_boost", 1.55)
			water_mat.set_shader_parameter("sun_sparkle_strength", 0.95)
			water_mat.set_shader_parameter("caustic_strength", 0.34)
			water_mat.set_shader_parameter("sky_fallback_color", Color(0.14, 0.25, 0.24))

	for mm in mist_mats:
		if mm == null:
			continue
		if is_dusk:
			mm.set_shader_parameter("mist_color", Color(0.34, 0.46, 0.64))
			mm.set_shader_parameter("mist_opacity", 0.15)
		else:
			mm.set_shader_parameter("mist_color", Color(0.84, 0.93, 0.90))
			mm.set_shader_parameter("mist_opacity", 0.18)
