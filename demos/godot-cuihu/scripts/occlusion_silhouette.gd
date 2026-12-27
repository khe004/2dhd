class_name OcclusionSilhouette
extends Node
## 角色被建筑挡住时显示剪影（HD-2D 的"透视"）。通用：任何用 pixel_sprite_normal 的精灵都能挂。
##
## 用法：OcclusionSilhouette.attach(player.sprite_mesh, player.sprite_mat[, color, owner])
## owner 不为空时节点挂在 owner 下面（例如区域根节点），区域卸载时跟着释放并自动摘掉 next_pass
## 原理：在精灵材质的 next_pass 上挂 shaders/occlusion_silhouette.gdshader（depth_test_inverted），
## 只在被前景几何挡住的像素上画半透明剪影 + 亮描边；每帧把帧号 / 贴图同步过去。

const SHADER := preload("res://shaders/occlusion_silhouette.gdshader")
const SYNC_PARAMS := ["albedo_tex", "grid_size", "frame_coords", "alpha_scissor_threshold"]

var source_mat: ShaderMaterial
var silhouette_mat: ShaderMaterial


static func attach(sprite: MeshInstance3D, mat: ShaderMaterial, color: Color = Color(0.52, 0.70, 0.72, 0.42), owner_node: Node = null) -> OcclusionSilhouette:
	if sprite == null or mat == null:
		return null
	var node := OcclusionSilhouette.new()
	node.name = "OcclusionSilhouette"
	node.source_mat = mat
	node.silhouette_mat = ShaderMaterial.new()
	node.silhouette_mat.shader = SHADER
	node.silhouette_mat.set_shader_parameter("silhouette_color", color)
	# 透明队列里最后画，保证盖在建筑上面
	node.silhouette_mat.render_priority = 10
	# 在角色动画更新帧号之后再同步，剪影不慢一帧
	node.process_priority = 100
	mat.next_pass = node.silhouette_mat
	if owner_node != null:
		owner_node.add_child(node)
	else:
		sprite.add_child(node)
	node.sync_now()
	return node


## 节点被移除（换场景、角色销毁）时把挂上的 next_pass 摘掉，不留引用
func _exit_tree() -> void:
	if source_mat != null and source_mat.next_pass == silhouette_mat:
		source_mat.next_pass = null


func _process(_delta: float) -> void:
	sync_now()


func sync_now() -> void:
	if source_mat == null or silhouette_mat == null:
		return
	if source_mat.next_pass == null:
		source_mat.next_pass = silhouette_mat
	for p: String in SYNC_PARAMS + SpriteBreath.PARAMS:
		silhouette_mat.set_shader_parameter(p, source_mat.get_shader_parameter(p))
