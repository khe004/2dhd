class_name HD2DPlanarReflection
extends Node3D
## 水平面实时平面倒影（通用版，来自 2dhd 的 water_system.gd）。
##
## 做法：SubViewport 共享主 World3D，里面一台镜像相机按水面 Y 做正交镜像（det=+1，不用负缩放），
## 渲染结果作为 reflection_tex 传给水面着色器，在屏幕空间采样。
##
## 视觉层约定（这是倒影干净的关键）：
##   Layer 1 = 水面以上的实景：主相机 + 倒影相机都看得见
##   Layer 2 = 只给主相机：水面本身、水底、水下基座、贴水雾、前景遮挡叶、丁达尔光束、天气粒子
## 用 set_subtree_visual_layer(node, LAYER_MAIN_ONLY) 把节点整棵子树放到 Layer 2。
##
## 用法：
##   var refl := HD2DPlanarReflection.new(); add_child(refl)
##   refl.setup(water_mat, $Camera3D)
##   每帧（主相机动完之后）：refl.sync_camera($Camera3D)
## 水面着色器需要：uniform sampler2D reflection_tex : filter_linear, repeat_disable;
##   在 fragment 里用 SCREEN_UV（x 不变）采样，再叠法线扰动；无头模式下 reflection_enabled=0。

const LAYER_ABOVE_WATER: int = 1
const LAYER_MAIN_ONLY: int = 2

@export var water_y: float = 0.0
@export_range(0.25, 1.0) var reflection_scale: float = 0.5

var reflection_viewport: SubViewport
var reflection_camera: Camera3D
var water_mat: ShaderMaterial
var _last_size := Vector2i.ZERO
var _headless := false


static func set_subtree_visual_layer(root: Node, layer_mask: int) -> void:
	if root == null:
		return
	if root is VisualInstance3D:
		(root as VisualInstance3D).layers = layer_mask
	for c in root.get_children():
		set_subtree_visual_layer(c, layer_mask)


func setup(p_water_mat: ShaderMaterial, main_cam: Camera3D) -> void:
	water_mat = p_water_mat
	_headless = DisplayServer.get_name().to_lower() == "headless"
	if main_cam != null:
		main_cam.set_cull_mask_value(1, true)
		main_cam.set_cull_mask_value(2, true)

	reflection_viewport = SubViewport.new()
	reflection_viewport.name = "PlanarReflectionViewport"
	reflection_viewport.own_world_3d = false  # 共享主世界：灯光、天空、雾、昼夜自动同步
	reflection_viewport.msaa_3d = Viewport.MSAA_DISABLED
	reflection_viewport.use_taa = false
	reflection_viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
	reflection_viewport.render_target_update_mode = (
		SubViewport.UPDATE_DISABLED if _headless else SubViewport.UPDATE_ALWAYS
	)
	reflection_viewport.size = _compute_size()
	add_child(reflection_viewport)

	reflection_camera = Camera3D.new()
	reflection_camera.name = "PlanarReflectionCamera"
	reflection_camera.current = true
	reflection_camera.cull_mask = LAYER_ABOVE_WATER
	var attrs := CameraAttributesPractical.new()  # 倒影里不要景深，否则水面糊成一片
	attrs.dof_blur_far_enabled = false
	attrs.dof_blur_near_enabled = false
	reflection_camera.attributes = attrs
	reflection_viewport.add_child(reflection_camera)

	if water_mat != null:
		water_mat.set_shader_parameter("reflection_tex", reflection_viewport.get_texture())
		water_mat.set_shader_parameter("reflection_enabled", 0.0 if _headless else 1.0)
	if main_cam != null:
		sync_camera(main_cam)


func _compute_size() -> Vector2i:
	var base := Vector2i(1280, 720)
	var vp := get_viewport()
	if vp != null:
		var vs := vp.get_visible_rect().size
		if vs.x >= 64.0 and vs.y >= 64.0:
			base = Vector2i(int(vs.x), int(vs.y))
	return Vector2i(maxi(256, int(base.x * reflection_scale)), maxi(144, int(base.y * reflection_scale)))


func sync_camera(main_cam: Camera3D) -> void:
	if reflection_camera == null or main_cam == null:
		return
	var sz := _compute_size()
	if sz != _last_size:
		_last_size = sz
		reflection_viewport.size = sz
	reflection_camera.projection = main_cam.projection
	reflection_camera.keep_aspect = main_cam.keep_aspect
	reflection_camera.fov = main_cam.fov
	reflection_camera.near = main_cam.near
	reflection_camera.far = main_cam.far

	# 关于 y = water_y 平面镜像，再重新正交化成右手基（det=+1）。负缩放会让背面剔除和阴影全反。
	var src := main_cam.global_transform
	var b := src.basis
	var rx := Vector3(b.x.x, -b.x.y, b.x.z).normalized()
	var rz := Vector3(b.z.x, -b.z.y, b.z.z).normalized()
	var ry := rz.cross(rx).normalized()
	rx = ry.cross(rz).normalized()
	var origin := Vector3(src.origin.x, 2.0 * water_y - src.origin.y, src.origin.z)
	reflection_camera.global_transform = Transform3D(Basis(rx, ry, rz), origin)
