class_name SceneSign
extends RefCounted
## 场景里的实体路牌 / 石碑 / 挂牌。牌面用毛笔字贴图（assets/textures/sign_*，由
## assets_build/22_scene_signs/build_signs.py 按 signs.json 出图），尺寸 = 贴图像素 × 0.0175 m。
## 不要再用悬空的 Label3D 写地名：Label3D 是半透明的、不写深度，景深会按背后的远景把它虚掉，
## 而且是界面打印字体。牌面是不透明网格，和角色同一套景深和像素密度。
##
## 新增路牌：在 signs.json 的 world 组加一行 → 跑 build_signs.py → SceneSign.post / stele / board。

const GROUP := "scene_signs"
const FACE_GAP := 0.004
const FRAME := 0.05
const EMISSION_ENERGY := 1.0


## 木柱路牌：一根柱子 + 横牌 + 压顶。origin 在柱脚，牌面朝 +Z
static func post(parent: Node3D, tex_name: String, pos: Vector3, bottom: float = 1.15, yaw_deg: float = 0.0) -> Node3D:
	var root := _root(parent, tex_name, pos, yaw_deg)
	var size := face_size(tex_name)
	var stone := _mat("stone_block", Color(0.76, 0.78, 0.76))
	var wood := _mat("wood_red", Color(0.86, 0.76, 0.68))
	var top := bottom + size.y + FRAME
	_box(root, Vector3(0.0, 0.14, 0.0), Vector3(0.36, 0.28, 0.36), stone, "Base")
	_box(root, Vector3(0.0, top * 0.5, -0.07), Vector3(0.12, top, 0.12), wood, "Shaft")
	_plank_and_face(root, tex_name, size, Vector3(0.0, bottom + size.y * 0.5, 0.03), 0.07, wood)
	_box(root, Vector3(0.0, top + 0.02, 0.0), Vector3(size.x + 0.22, 0.05, 0.24), wood, "Cap")
	_solid(root, Vector3(0.36, 1.6, 0.36))
	return root


## 竖石碑：石座 + 碑身 + 碑帽
static func stele(parent: Node3D, tex_name: String, pos: Vector3, yaw_deg: float = 0.0) -> Node3D:
	var root := _root(parent, tex_name, pos, yaw_deg)
	var size := face_size(tex_name)
	var stone := _mat("stone_block", Color(0.74, 0.78, 0.77))
	_box(root, Vector3(0.0, 0.14, 0.0), Vector3(size.x + 0.34, 0.28, 0.46), stone, "Base")
	_plank_and_face(root, tex_name, size, Vector3(0.0, 0.28 + FRAME + size.y * 0.5, 0.0), 0.20, stone)
	_box(root, Vector3(0.0, 0.28 + FRAME * 2.0 + size.y + 0.05, 0.0), Vector3(size.x + 0.26, 0.10, 0.32), stone, "Cap")
	_solid(root, Vector3(size.x + 0.34, 1.6, 0.46))
	return root


## 只有牌子本身：挂在旗杆、墙或别的东西上。pos 是牌面中心
static func board(parent: Node3D, tex_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> Node3D:
	var root := _root(parent, tex_name, pos, 0.0)
	root.rotation_degrees = rot_deg
	_plank_and_face(root, tex_name, face_size(tex_name), Vector3.ZERO, 0.04, _mat("wood_red", Color(0.86, 0.76, 0.68)))
	return root


## 翠湖不随切图释放，只是隐藏：离开时要把它的牌子碰撞一起关掉，否则会在别的地图里留下看不见的墙
static func set_solid(parent: Node3D, solid: bool) -> void:
	for n in parent.find_children("SignCollision", "StaticBody3D", true, false):
		(n as StaticBody3D).collision_layer = CollisionBuilder.LAYER_LOWER if solid else 0


static func face_size(tex_name: String) -> Vector2:
	var tex := TextureLoader.load_tex(tex_name + "_albedo.png")
	if tex == null:
		push_error("SceneSign 找不到牌面贴图：" + tex_name)
		return Vector2(1.0, 0.5)
	return Vector2(tex.get_width(), tex.get_height()) * TextureLoader.WORLD_PIXEL_SIZE


static func _root(parent: Node3D, tex_name: String, pos: Vector3, yaw_deg: float) -> Node3D:
	var root := Node3D.new()
	root.name = "SceneSign_" + tex_name
	root.position = pos
	root.rotation_degrees.y = yaw_deg
	root.add_to_group(GROUP)
	parent.add_child(root)
	return root


static func _solid(root: Node3D, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "SignCollision"
	body.collision_layer = CollisionBuilder.LAYER_LOWER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = size.y * 0.5
	body.add_child(cs)
	root.add_child(body)


static func _plank_and_face(root: Node3D, tex_name: String, size: Vector2, center: Vector3, depth: float, mat: Material) -> void:
	_box(root, center, Vector3(size.x + FRAME, size.y + FRAME, depth), mat, "Plank")
	var mi := MeshInstance3D.new()
	mi.name = "Face"
	var quad := QuadMesh.new()
	quad.size = size
	mi.mesh = quad
	mi.position = center + Vector3(0.0, 0.0, depth * 0.5 + FACE_GAP)
	var fm := TextureLoader.make_emissive_pixel(tex_name + "_albedo.png", tex_name + "_emission.png", EMISSION_ENERGY)
	fm.resource_name = tex_name
	fm.roughness = 0.9
	mi.material_override = fm
	# 只给主镜头看，免得水面倒影里出现反字
	mi.layers = WaterSystem.LAYER_MAIN_ONLY
	root.add_child(mi)


static func _mat(prefix: String, tint: Color) -> StandardMaterial3D:
	var mat := TextureLoader.make_pixel_pbr(prefix, true, TextureLoader.pixel_uv_scale_for(prefix), tint)
	mat.resource_name = "sign_" + prefix
	return mat


static func _box(root: Node3D, pos: Vector3, size: Vector3, mat: Material, node_name: String) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	root.add_child(mi)
