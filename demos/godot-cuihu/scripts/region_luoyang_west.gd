class_name RegionLuoyangWest
extends Node3D
## 洛阳西坊与夜间暗市（任务 #21，Phase 3A 洛阳城最后一个核心街区）。
## 空间边界红线：严格限定在广场以西 x ∈ [-48.0, -15.0], z ∈ [-36.0, 8.0]，
## 无缝衔接中央广场西沿 x = -15.0，严禁侵入中央广场 / 北街 / 东市。
##
## 结构：
## - 西大街：x ∈ [-46.0, -15.0], z ∈ [-2.0, 3.0]，铺青石板，建筑一律摆街北侧面向默认跟随镜头（0% 遮挡）。
##   自东向西：老当铺（恒通当）→ 杂货铺（西坊杂货）→ 偏巷石拱牌门（幽巷）→ 民居院门 → 西端青砖影壁。
## - 南北偏巷：x ∈ [-38.4, -35.2], z ∈ [-26.0, -2.0]，两侧青砖院墙，尽头暗市门扉（昼闭 / 夜半启双态）。
## - 暗市夜间入口：白昼门紧闭、幽灯熄灭、无名接引人隐去；入夜（L 键 / set_dusk(true)）门扉微启透幽青微光、
##   鬼灯亮起带微摇曳、无名斗笠暗市接引人现身，交互开放冷门图纸与江湖传闻对白。

# ---- 可走区域边界（严格落在 x ∈ [-48.0, -15.0], z ∈ [-36.0, 8.0]）
const STREET_MIN_X := -46.0
const STREET_MAX_X := -15.0
const STREET_MIN_Z := -2.0
const STREET_MAX_Z := 3.0

const LANE_MIN_X := -38.4
const LANE_MAX_X := -35.2
const LANE_MIN_Z := -25.8
const LANE_MAX_Z := -1.8
const LANE_CENTER_X := -36.8

const DARK_DOOR_Z := -26.8
const DOOR_HALF_OFFSET_X := 1.04
const DOOR_OPEN_ANGLE_DEG := 38.0

## 西坊建筑清单（全部朝南 +Z 面向默认跟随机位）
const WEST_BUILDINGS := [
	{"id": "west_pawnshop", "glb": "ly_west_pawnshop.glb", "name": "WestPawnshop", "pos": Vector3(-21.5, 0.0, -6.0),
		"boxes": [[Vector3(0.0, 1.8, 0.0), Vector3(6.4, 3.6, 5.2)]]},
	{"id": "west_grocer", "glb": "ly_west_grocer.glb", "name": "WestGrocer", "pos": Vector3(-29.2, 0.0, -6.0),
		"boxes": [[Vector3(0.0, 1.8, 0.1), Vector3(6.0, 3.6, 5.0)]]},
	{"id": "west_courtyard", "glb": "ly_west_courtyard_gate.glb", "name": "WestCourtyardGate", "pos": Vector3(-43.2, 0.0, -4.6),
		"boxes": [[Vector3(0.0, 1.6, 0.0), Vector3(5.6, 3.2, 1.4)]]},
]

## 西坊 5 处 [E] 交互点（全部纯古风文案 <= 45 字，零开发用语）
const INTERACTIONS := [
	{"id": "west_pawnshop", "label": "西坊老当铺", "verb": "询价典当", "pos": Vector3(-21.5, 0.0, -1.5), "radius": 1.6},
	{"id": "west_grocer", "label": "西坊杂货铺", "verb": "采买日用", "pos": Vector3(-29.2, 0.0, -1.5), "radius": 1.6},
	{"id": "west_courtyard", "label": "西坊民居院门", "verb": "叩门问讯", "pos": Vector3(-43.2, 0.0, -1.5), "radius": 1.6},
	{"id": "west_lane_arch", "label": "偏巷石拱牌门", "verb": "驻足观望", "pos": Vector3(LANE_CENTER_X, 0.0, -3.5), "radius": 1.5},
	{"id": "dark_market_gate", "label": "偏巷暗市门扉", "verb": "探询门路", "pos": Vector3(LANE_CENTER_X, 0.0, -24.7), "radius": 1.9},
]

const INTERACT_TEXT := {
	"west_pawnshop": "当铺朝奉拨了拨算盘：「旧物估值公道，夜深落锁前还请早些打点，切莫误了更漏。」",
	"west_grocer": "杂货铺掌柜笑道：「干粮火折、麻绳灯油一应俱全，赶夜路的客官多备盏灯笼准没错。」",
	"west_courtyard": "院内老妪隔门轻唤：「日暮之后莫往北偏巷瞎逛，那青石尽头的门夜里才开。」",
}

const LANE_ARCH_DAY_TEXT := "斑驳石拱横跨偏巷，白日静谧无人，唯有秋风卷着残叶掠过幽深青石道。"
const LANE_ARCH_NIGHT_TEXT := "石拱灯火摇曳，巷深处隐隐浮起一抹幽青微光，似有低语随夜风传来。"

const DARK_MARKET_DAY_TEXT := "厚重铁环暗门紧闭，门缝无半点光亮。听闻亥时月升之后，方有提灯人在此候客。"
const DARK_MARKET_NIGHT_RUMORS := [
	"接引人压低斗笠：「夜雾既起，冷门图纸与江湖秘闻皆可一问，切莫多生事端。」",
	"接引人低声道：「听闻黑风官道近来镖车频失，寨中头目似乎换了新打的厚刀。」",
	"接引人轻敲竹杖：「欲换旧铁谱与古方者，待子时铃响三声，凭灯号入内便是。」",
]

## 无名暗市接引人贴图（0.0175 m/px, 256x384 4x4, foot_y=92, 二值 alpha）
const GUIDE_SHEET := "npc_west_dm_guide_sheet.png"
const GUIDE_NORMAL := "npc_west_dm_guide_normal.png"

var building_nodes: Dictionary = {}
var lane_arch_node: Node3D
var lane_wall_nodes: Array[Node3D] = []
var dark_market_frame_node: Node3D
var left_door_pivot: Node3D
var right_door_pivot: Node3D
var inner_glow_mesh: MeshInstance3D
var inner_glow_mat: StandardMaterial3D
var inner_void_mesh: MeshInstance3D
var guide_node: Node3D
var guide_sprite_mesh: MeshInstance3D

var warm_lantern_lights: Array[OmniLight3D] = []
var mid_lane_lights: Array[OmniLight3D] = []
var lane_sconce_nodes: Array[Node3D] = []
var mid_lane_lamp_mats: Array[StandardMaterial3D] = []
var front_fill_light: OmniLight3D
var ghost_lantern_lights: Array[OmniLight3D] = []
var ghost_lantern_mats: Array[StandardMaterial3D] = []
var dark_plaque_mats: Array[StandardMaterial3D] = []
var old_tree_nodes: Dictionary = {}

var is_dark_market_open: bool = false
var _rumor_index: int = 0
var _collision_body: StaticBody3D


## 从 albedo 贴图生成像素遮罩自发光贴图：暗色木格/竹骨严格置黑，避免 EMISSION_OP_ADD 糊成白块
static func build_masked_emission_tex(albedo_tex: Texture2D, lum_threshold: float, tint: Color = Color.WHITE) -> Texture2D:
	if albedo_tex == null:
		return null
	var src := albedo_tex.get_image()
	if src == null:
		return null
	var out := Image.create(src.get_width(), src.get_height(), false, Image.FORMAT_RGB8)
	for y in range(src.get_height()):
		for x in range(src.get_width()):
			var c := src.get_pixel(x, y)
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if lum >= lum_threshold:
				out.set_pixel(x, y, Color(c.r * tint.r, c.g * tint.g, c.b * tint.b))
			else:
				out.set_pixel(x, y, Color.BLACK)
	return ImageTexture.create_from_image(out)


## 为深底金字匾额生成字面专属自发光遮罩（忽略四周 2px 边框，仅保留明显亮于匾底的字迹像素）
static func build_plaque_text_emission_tex(albedo_tex: Texture2D, tint: Color = Color(1.0, 0.84, 0.48)) -> Texture2D:
	if albedo_tex == null:
		return null
	var src := albedo_tex.get_image()
	if src == null:
		return null
	var w := src.get_width()
	var h := src.get_height()
	# 采样匾额内侧背景基准色（角落 4px 均值）
	var bg := Color(0, 0, 0)
	var samples := [Vector2i(3, 3), Vector2i(w - 4, 3), Vector2i(3, h - 4), Vector2i(w - 4, h - 4)]
	for sp: Vector2i in samples:
		var sc := src.get_pixel(clampi(sp.x, 0, w - 1), clampi(sp.y, 0, h - 1))
		bg.r += sc.r * 0.25
		bg.g += sc.g * 0.25
		bg.b += sc.b * 0.25
	var bg_lum := bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		for x in range(w):
			if x < 3 or x >= w - 3 or y < 3 or y >= h - 3:
				out.set_pixel(x, y, Color.BLACK)
				continue
			var c := src.get_pixel(x, y)
			var lum := c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			var diff := absf(c.r - bg.r) + absf(c.g - bg.g) + absf(c.b - bg.b)
			if lum > bg_lum + 0.14 and diff > 0.28:
				out.set_pixel(x, y, Color(tint.r, tint.g, tint.b))
			else:
				out.set_pixel(x, y, Color.BLACK)
	return ImageTexture.create_from_image(out)


static func sample_walkable_height(p: Vector2) -> float:
	var on_street := p.x >= STREET_MIN_X and p.x <= STREET_MAX_X and p.y >= STREET_MIN_Z and p.y <= STREET_MAX_Z
	var in_lane := p.x >= LANE_MIN_X and p.x <= LANE_MAX_X and p.y >= LANE_MIN_Z and p.y <= LANE_MAX_Z
	return 0.0 if (on_street or in_lane) else -999.0


func build(shared_collision: StaticBody3D) -> void:
	name = "WestQuarter"
	_collision_body = shared_collision
	_build_ground_and_walls()
	_build_buildings()
	_build_lane_and_dark_market()
	_build_props()
	_build_lanterns()
	_build_bounds()
	_build_guide_sprite()
	apply_dusk_state(0.0, false, 0.0)


func _add_box_col(center: Vector3, size: Vector3, tag: String) -> void:
	if _collision_body == null:
		return
	var cs := CollisionShape3D.new()
	cs.name = "Col_West_%s_%d" % [tag, _collision_body.get_child_count()]
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	_collision_body.add_child(cs)


func _build_ground_and_walls() -> void:
	GlbLoader.instantiate_glb("ly_west_ground.glb", self, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "WestGround")
	# 西大街和偏巷地面碰撞
	_add_box_col(Vector3(-31.4, -0.15, 0.4), Vector3(33.2, 0.3, 7.2), "GroundStreet")
	_add_box_col(Vector3(LANE_CENTER_X, -0.15, -14.8), Vector3(5.2, 0.3, 27.6), "GroundLane")

	# 西端青砖影壁（正对东向西大街）
	GlbLoader.instantiate_glb("ly_west_screen_wall.glb", self, Vector3(-47.2, 0.0, 0.5), Vector3(0.0, 90.0, 0.0), Vector3.ONE, "WestScreenWall")
	_add_box_col(Vector3(-47.2, 1.8, 0.5), Vector3(1.0, 3.6, 5.2), "ScreenWall")


func _build_buildings() -> void:
	var root := Node3D.new()
	root.name = "WestBuildings"
	add_child(root)
	for b: Dictionary in WEST_BUILDINGS:
		var res := GlbLoader.instantiate_glb(str(b["glb"]), root, b["pos"], Vector3.ZERO, Vector3.ONE, str(b["name"]))
		var node := res["node"] as Node3D
		building_nodes[str(b["id"])] = node
		var base: Vector3 = b["pos"]
		for bx: Array in b.get("boxes", []):
			_add_box_col(base + (bx[0] as Vector3), bx[1], str(b["id"]))


func _build_lane_and_dark_market() -> void:
	var lane_root := Node3D.new()
	lane_root.name = "WestLane"
	add_child(lane_root)

	# 偏巷入口石拱牌门（跨偏巷 z = -4.8，纳入视线让位 occluder！）
	var arch_res := GlbLoader.instantiate_glb("ly_west_lane_arch.glb", lane_root, Vector3(LANE_CENTER_X, 0.0, -4.8), Vector3.ZERO, Vector3.ONE, "WestLaneArch")
	lane_arch_node = arch_res["node"] as Node3D
	building_nodes["west_lane_arch"] = lane_arch_node
	# 石拱左右墩碰撞（中间留出净宽 3.4 m 通道）
	_add_box_col(Vector3(LANE_CENTER_X - 2.15, 1.8, -4.8), Vector3(0.95, 3.6, 1.25), "ArchPierW")
	_add_box_col(Vector3(LANE_CENTER_X + 2.15, 1.8, -4.8), Vector3(0.95, 3.6, 1.25), "ArchPierE")

	# 偏巷两侧青砖院墙（每段 6 m，对称排列至暗市门框）
	var seg_idx := 0
	for wz in [-8.4, -14.4, -20.4, -24.4]:
		for side in [-1.0, 1.0]:
			var wx: float = LANE_CENTER_X + float(side) * 2.25
			var s_scale := Vector3(0.82 if wz == -24.4 else 1.0, 1.0, 1.0)
			var wres := GlbLoader.instantiate_glb(
				"ly_west_lane_wall.glb",
				lane_root,
				Vector3(wx, 0.0, wz),
				Vector3(0.0, 90.0, 0.0),
				s_scale,
				"LaneWall_%d" % seg_idx
			)
			var wn := wres["node"] as Node3D
			if wn != null:
				lane_wall_nodes.append(wn)
			seg_idx += 1

	# 偏巷尽头：暗市门框（固定）+ 幽青鬼灯材质独立复制
	var dm_res := GlbLoader.instantiate_glb("ly_dark_market_frame.glb", lane_root, Vector3(LANE_CENTER_X, 0.0, DARK_DOOR_Z), Vector3.ZERO, Vector3.ONE, "DarkMarketFrame")
	dark_market_frame_node = dm_res["node"] as Node3D
	building_nodes["dark_market_frame"] = dark_market_frame_node
	_add_box_col(Vector3(LANE_CENTER_X, 1.8, DARK_DOOR_Z - 0.1), Vector3(5.2, 3.6, 1.1), "DarkMarketFrame")
	# 独立复制鬼灯材质与暗市匾额材质，保证白天熄灭、夜里幽青亮起且保留竹骨细节
	for n in dark_market_frame_node.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.mesh == null:
			continue
		for s in range(mi.mesh.get_surface_count()):
			var mat := mi.get_active_material(s)
			if mat == null:
				continue
			var mname := mat.resource_name.to_lower()
			if mname.contains("ghost_lantern") and mat is StandardMaterial3D:
				var lm := mat as StandardMaterial3D
				var dup := lm.duplicate() as StandardMaterial3D
				dup.resource_name = lm.resource_name + "_west_local"
				dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				dup.emission_enabled = true
				dup.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				var gmask := build_masked_emission_tex(dup.albedo_texture, 0.35, Color(0.58, 1.0, 0.94))
				if gmask != null:
					dup.emission_texture = gmask
				dup.emission = Color.WHITE
				dup.emission_energy_multiplier = 0.0
				ghost_lantern_mats.append(dup)
				mi.set_surface_override_material(s, dup)
			elif mname.contains("plaque_dark"):
				var pm := StandardMaterial3D.new()
				pm.resource_name = "ly_west_plaque_dark_local"
				pm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				var ptex: Texture2D = null
				var petex: Texture2D = null
				if mat is StandardMaterial3D:
					var smat := mat as StandardMaterial3D
					ptex = smat.albedo_texture
					petex = smat.emission_texture
				if ptex == null and mat is ShaderMaterial:
					var t_v: Variant = (mat as ShaderMaterial).get_shader_parameter("albedo_tex")
					if t_v is Texture2D:
						ptex = t_v as Texture2D
				if ptex != null:
					pm.albedo_texture = ptex
				if petex == null and ptex != null:
					petex = build_masked_emission_tex(ptex, 0.32, Color(0.55, 0.96, 0.92))
				pm.emission_texture = petex
				pm.emission_enabled = true
				pm.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
				pm.emission = Color.WHITE
				pm.emission_energy_multiplier = 0.08
				pm.roughness = 0.85
				dark_plaque_mats.append(pm)
				mi.set_surface_override_material(s, pm)

	# 门后深暗玄室遮罩（遮住门缝后被照明的砖墙，营造深邃暗市纵深感，不再像砌死）
	inner_void_mesh = MeshInstance3D.new()
	inner_void_mesh.name = "DarkMarketVoidBack"
	var vq := QuadMesh.new()
	vq.size = Vector2(2.08, 2.66)
	inner_void_mesh.mesh = vq
	inner_void_mesh.position = Vector3(LANE_CENTER_X, 1.44, DARK_DOOR_Z - 0.56)
	var vmat := StandardMaterial3D.new()
	vmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	vmat.albedo_color = Color(0.012, 0.026, 0.036, 1.0)
	inner_void_mesh.material_override = vmat
	inner_void_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lane_root.add_child(inner_void_mesh)

	# 门内幽光薄雾光幕（夜间微启时从门缝透出克制的幽青微光，白天隐藏）
	inner_glow_mesh = MeshInstance3D.new()
	inner_glow_mesh.name = "DarkMarketInnerGlow"
	var gq := QuadMesh.new()
	gq.size = Vector2(1.96, 2.52)
	inner_glow_mesh.mesh = gq
	inner_glow_mesh.position = Vector3(LANE_CENTER_X, 1.40, DARK_DOOR_Z - 0.44)
	inner_glow_mat = StandardMaterial3D.new()
	inner_glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	inner_glow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	inner_glow_mat.albedo_color = Color(0.14, 0.62, 0.60, 0.0)
	inner_glow_mesh.material_override = inner_glow_mat
	inner_glow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inner_glow_mesh.visible = false
	lane_root.add_child(inner_glow_mesh)

	# 两扇独立可旋转厚木门扉（铰链在门框两侧 ±1.04 m）
	left_door_pivot = Node3D.new()
	left_door_pivot.name = "DarkDoorLeftPivot"
	left_door_pivot.position = Vector3(LANE_CENTER_X - DOOR_HALF_OFFSET_X, 0.0, DARK_DOOR_Z + 0.04)
	lane_root.add_child(left_door_pivot)
	GlbLoader.instantiate_glb("ly_dark_market_door_leaf.glb", left_door_pivot, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "LeftLeaf")

	right_door_pivot = Node3D.new()
	right_door_pivot.name = "DarkDoorRightPivot"
	right_door_pivot.position = Vector3(LANE_CENTER_X + DOOR_HALF_OFFSET_X, 0.0, DARK_DOOR_Z + 0.04)
	lane_root.add_child(right_door_pivot)
	GlbLoader.instantiate_glb("ly_dark_market_door_leaf.glb", right_door_pivot, Vector3.ZERO, Vector3(0.0, 180.0, 0.0), Vector3.ONE, "RightLeaf")


func _build_props() -> void:
	var root := Node3D.new()
	root.name = "WestProps"
	add_child(root)
	# 古树（放西大街北侧安全空隙，纳入统一 OccluderFader 避免偏巷西沿全遮挡！）
	var te_res := GlbLoader.instantiate_glb("ly_west_old_tree.glb", root, Vector3(-25.4, 0.0, -4.6), Vector3(0.0, 22.0, 0.0), Vector3.ONE, "WestOldTree_E")
	if te_res["node"] != null:
		old_tree_nodes["west_old_tree_e"] = te_res["node"]
	var tw_res := GlbLoader.instantiate_glb("ly_west_old_tree.glb", root, Vector3(-40.1, 0.0, -4.8), Vector3(0.0, -35.0, 0.0), Vector3(0.95, 0.95, 0.95), "WestOldTree_W")
	if tw_res["node"] != null:
		old_tree_nodes["west_old_tree_w"] = tw_res["node"]
	# 杂货铺旁低矮木桶木箱（严格靠北侧墙根，不阻塞西大街通行）
	var crates := [
		["prop_barrel.glb", Vector3(-31.7, 0.0, -2.9), 15.0, 0.42],
		["prop_crate.glb", Vector3(-26.8, 0.0, -2.9), -12.0, 0.48],
		["prop_barrel.glb", Vector3(-18.2, 0.0, -2.9), 0.0, 0.42],
		["prop_crate.glb", Vector3(-45.2, 0.0, -2.6), 8.0, 0.48],
	]
	for p: Array in crates:
		GlbLoader.instantiate_glb(str(p[0]), root, p[1] as Vector3, Vector3(0.0, float(p[2]), 0.0))
		_add_box_col((p[1] as Vector3) + Vector3(0.0, 0.55, 0.0), Vector3(float(p[3]) * 2.0, 1.1, float(p[3]) * 2.0), "Prop")
	# 西大街南缘低矮灌木压边（<= 0.75m，绝不挡默认跟随镜头！）
	for bx in [-44.5, -40.5, -33.0, -27.5, -22.5, -17.5]:
		GlbLoader.instantiate_glb("shrub_kit.glb", root, Vector3(bx, 0.0, 4.15), Vector3(0.0, bx * 13.0, 0.0), Vector3.ONE * 0.68)


func _build_lanterns() -> void:
	# 街面与石拱暖红橘灯笼点光（白昼收敛，入夜明亮带微摇曳）
	var warm_spots := [
		Vector3(-21.5 - 2.15, 2.55, -6.0 + 2.88), # 老当铺左
		Vector3(-21.5 + 2.15, 2.55, -6.0 + 2.88), # 老当铺右
		Vector3(-29.2 - 1.95, 2.25, -6.0 + 3.15), # 杂货铺左
		Vector3(-29.2 + 1.95, 2.25, -6.0 + 3.15), # 杂货铺右
		Vector3(-43.2 - 1.05, 2.45, -4.6 + 0.56), # 民居院门左
		Vector3(-43.2 + 1.05, 2.45, -4.6 + 0.56), # 民居院门右
		Vector3(LANE_CENTER_X - 1.90, 2.75, -4.8 + 0.58), # 石拱左
		Vector3(LANE_CENTER_X + 1.90, 2.75, -4.8 + 0.58), # 石拱右
	]
	for p: Vector3 in warm_spots:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.56, 0.24)
		l.light_energy = 0.22
		l.omni_range = 6.2
		l.omni_attenuation = 1.15
		l.shadow_enabled = false
		add_child(l)
		warm_lantern_lights.append(l)

	# 偏巷中段两盏贴墙古巷壁灯/石灯（墙内表面位于 ±2.03m，完全贴合不悬空）。
	# 灯体挂在所在院墙（wall = lane_wall_nodes 下标）下面，院墙让位淡出时一起淡出；点光源留在本节点，巷子不会变暗
	var sconce_specs := [
		{"wall": 0, "wall_pos": Vector3(LANE_CENTER_X - 2.03, 2.08, -10.5), "side": 1.0, "light_pos": Vector3(LANE_CENTER_X - 0.55, 2.02, -10.5), "range": 8.0, "color": Color(1.0, 0.66, 0.34)},
		{"wall": 3, "wall_pos": Vector3(LANE_CENTER_X + 2.03, 2.08, -16.8), "side": -1.0, "light_pos": Vector3(LANE_CENTER_X + 0.55, 2.02, -16.8), "range": 8.4, "color": Color(0.92, 0.70, 0.42)},
	]
	for idx in range(sconce_specs.size()):
		var sp: Dictionary = sconce_specs[idx]
		var snode := Node3D.new()
		snode.name = "LaneWallSconce_%d" % idx
		var wall := lane_wall_nodes[int(sp["wall"])]
		snode.transform = wall.transform.affine_inverse() * Transform3D(Basis.IDENTITY, sp["wall_pos"] as Vector3)
		wall.add_child(snode)
		lane_sconce_nodes.append(snode)
		var side := float(sp["side"])
		var arm_mat := StandardMaterial3D.new()
		arm_mat.albedo_color = Color(0.18, 0.15, 0.12)
		arm_mat.roughness = 0.90
		# 木托臂（略微嵌入墙体确保零缝隙）
		var arm := MeshInstance3D.new()
		var arm_m := BoxMesh.new()
		arm_m.size = Vector3(0.42, 0.06, 0.06)
		arm.mesh = arm_m
		arm.position = Vector3(side * 0.14, 0.16, 0.0)
		arm.material_override = arm_mat
		snode.add_child(arm)
		# 小檐顶盖
		var cap := MeshInstance3D.new()
		var cap_m := BoxMesh.new()
		cap_m.size = Vector3(0.26, 0.04, 0.26)
		cap.mesh = cap_m
		cap.position = Vector3(side * 0.28, 0.13, 0.0)
		cap.material_override = arm_mat
		snode.add_child(cap)
		# 纸灯芯
		var lamp := MeshInstance3D.new()
		var lamp_m := BoxMesh.new()
		lamp_m.size = Vector3(0.16, 0.22, 0.16)
		lamp.mesh = lamp_m
		lamp.position = Vector3(side * 0.28, 0.0, 0.0)
		var lmat := StandardMaterial3D.new()
		lmat.albedo_color = Color(0.68, 0.50, 0.28)
		lmat.emission_enabled = true
		lmat.emission = sp["color"] as Color
		lmat.emission_energy_multiplier = 0.0
		lmat.roughness = 0.80
		lamp.material_override = lmat
		snode.add_child(lamp)
		mid_lane_lamp_mats.append(lmat)
		# 底座
		var base := MeshInstance3D.new()
		var base_m := BoxMesh.new()
		base_m.size = Vector3(0.20, 0.03, 0.20)
		base.mesh = base_m
		base.position = Vector3(side * 0.28, -0.125, 0.0)
		base.material_override = arm_mat
		snode.add_child(base)
		var ml := OmniLight3D.new()
		ml.name = "LaneMidLight_%d" % idx
		ml.position = sp["light_pos"] as Vector3
		ml.light_color = sp["color"] as Color
		ml.light_energy = 0.0
		ml.omni_range = float(sp["range"])
		ml.omni_attenuation = 1.05
		ml.shadow_enabled = false
		add_child(ml)
		mid_lane_lights.append(ml)

	# 暗市门扉两侧幽青鬼灯点光（白昼彻底为 0，入夜克制幽青微亮，避免烧白匾额与门框）
	var ghost_spots := [
		Vector3(LANE_CENTER_X - 1.48, 2.25, DARK_DOOR_Z + 0.85),
		Vector3(LANE_CENTER_X + 1.48, 2.25, DARK_DOOR_Z + 0.85),
		Vector3(LANE_CENTER_X, 1.38, DARK_DOOR_Z + 0.45), # 门缝透出的克制幽青底光
	]
	for i in range(ghost_spots.size()):
		var gl := OmniLight3D.new()
		gl.position = ghost_spots[i]
		gl.light_color = Color(0.24, 0.88, 0.82) if i < 2 else Color(0.28, 0.82, 0.76)
		gl.light_energy = 0.0
		gl.omni_range = 5.4 if i < 2 else 4.4
		gl.omni_attenuation = 1.15
		gl.shadow_enabled = false
		add_child(gl)
		ghost_lantern_lights.append(gl)

	# 暗市门前南侧（镜头一侧）柔和弱补光：勾勒侠客与斗笠接引人正面层次，告别纯黑剪影
	front_fill_light = OmniLight3D.new()
	front_fill_light.name = "DarkMarketFrontFill"
	front_fill_light.position = Vector3(LANE_CENTER_X + 0.05, 1.85, -22.2)
	front_fill_light.light_color = Color(0.72, 0.82, 0.88)
	front_fill_light.light_energy = 0.0
	front_fill_light.omni_range = 6.6
	front_fill_light.omni_attenuation = 1.05
	front_fill_light.shadow_enabled = false
	add_child(front_fill_light)


func _build_bounds() -> void:
	var h := 3.2
	# 西大街南缘封挡
	_add_box_col(Vector3(-30.5, h * 0.5, STREET_MAX_Z + 0.35), Vector3(31.8, h, 0.6), "BoundStreetS")
	# 西大街北缘（偏巷口 x ∈ [-38.6, -35.0] 留通，其余封挡）
	_add_box_col(Vector3(-25.0, h * 0.5, STREET_MIN_Z - 0.35), Vector3(20.2, h, 0.6), "BoundStreetNE")
	_add_box_col(Vector3(-42.4, h * 0.5, STREET_MIN_Z - 0.35), Vector3(7.6, h, 0.6), "BoundStreetNW")
	# 西大街西端封挡（影壁前）
	_add_box_col(Vector3(STREET_MIN_X - 0.35, h * 0.5, 0.5), Vector3(0.6, h, 6.2), "BoundStreetW")
	# 偏巷东西院墙封挡 & 北端暗市门前封挡
	_add_box_col(Vector3(LANE_MIN_X - 0.32, h * 0.5, -14.2), Vector3(0.6, h, 25.0), "BoundLaneW")
	_add_box_col(Vector3(LANE_MAX_X + 0.32, h * 0.5, -14.2), Vector3(0.6, h, 25.0), "BoundLaneE")
	_add_box_col(Vector3(LANE_CENTER_X, h * 0.5, LANE_MIN_Z - 0.35), Vector3(4.2, h, 0.6), "BoundLaneN")


func _build_guide_sprite() -> void:
	guide_node = Node3D.new()
	guide_node.name = "DarkMarketGuide"
	guide_node.position = Vector3(LANE_CENTER_X + 0.92, 0.0, -25.15)
	add_child(guide_node)

	var mi := MeshInstance3D.new()
	mi.name = "GuideSprite"
	var quad := QuadMesh.new()
	quad.size = Vector2(
		PlayerController.CELL_W_STD * PlayerController.PIXEL_SIZE,
		PlayerController.CELL_H * PlayerController.PIXEL_SIZE
	)
	mi.mesh = quad
	mi.position = Vector3(0.0, PlayerController.FEET_OFFSET_PX * PlayerController.PIXEL_SIZE, 0.0)
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

	var sh := load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("albedo_tex", TextureLoader.load_tex(GUIDE_SHEET))
	mat.set_shader_parameter("normal_tex", TextureLoader.load_tex(GUIDE_NORMAL))
	mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
	mat.set_shader_parameter("frame_coords", Vector2(0.0, 0.0))
	mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	mat.set_shader_parameter("normal_depth", 1.15)
	mat.set_shader_parameter("roughness_val", 0.88)
	mat.set_shader_parameter("specular_val", 0.14)
	mi.material_override = mat
	guide_node.add_child(mi)
	guide_sprite_mesh = mi
	guide_node.visible = false


## 根据全城昼夜插值 dusk_f ∈ [0,1] 与离散夜态 is_night 同步西坊灯火、门扉双态与接引人显隐
func apply_dusk_state(dusk_f: float, is_night: bool, elapsed: float) -> void:
	var night_t := clampf(dusk_f, 0.0, 1.0)
	is_dark_market_open = (night_t >= 0.35) if not (is_night and night_t >= 0.99) else true

	# 1. 街面暖橘灯笼点光 + 微摇曳
	var warm_base := lerpf(0.22, 4.2, night_t)
	for i in range(warm_lantern_lights.size()):
		var wl := warm_lantern_lights[i]
		if wl != null:
			var flick := (sin(elapsed * 3.6 + float(i) * 1.7) * 0.20 + cos(elapsed * 5.9 + float(i) * 2.3) * 0.10) * night_t
			wl.light_energy = maxf(0.0, warm_base + flick)

	# 1b. 偏巷中段柔和壁灯/石灯 + 暗市门前南侧弱补光
	var mid_e := 0.0 if night_t < 0.05 else lerpf(0.0, 2.55, clampf((night_t - 0.05) / 0.95, 0.0, 1.0))
	for i in range(mid_lane_lights.size()):
		var ml := mid_lane_lights[i]
		if ml != null:
			var mflick := (sin(elapsed * 3.1 + float(i) * 2.2) * 0.12) * clampf(mid_e / 2.55, 0.0, 1.0)
			ml.light_energy = maxf(0.0, mid_e + mflick)
	for lm in mid_lane_lamp_mats:
		if lm != null:
			lm.emission_energy_multiplier = lerpf(0.0, 0.52, night_t)
	if front_fill_light != null:
		front_fill_light.light_energy = lerpf(0.0, 2.25, clampf((night_t - 0.05) / 0.95, 0.0, 1.0))

	# 2. 暗市幽青鬼灯点光 & 材质（白昼 0 灭，入夜克制微亮并保留清晰墨竹骨架纹理）
	var ghost_e := 0.0 if night_t < 0.08 else lerpf(0.0, 2.15, clampf((night_t - 0.08) / 0.92, 0.0, 1.0))
	for i in range(ghost_lantern_lights.size()):
		var gl := ghost_lantern_lights[i]
		if gl != null:
			var flick := (sin(elapsed * 4.4 + float(i) * 2.1) * 0.16 + sin(elapsed * 7.2 + float(i) * 0.9) * 0.08) * clampf(ghost_e / 2.15, 0.0, 1.0)
			gl.light_energy = maxf(0.0, (ghost_e if i < 2 else ghost_e * 0.62) + flick)
	for gm in ghost_lantern_mats:
		if gm != null:
			gm.emission_energy_multiplier = 0.0 if night_t < 0.08 else lerpf(0.0, 1.15, clampf((night_t - 0.08) / 0.92, 0.0, 1.0))
	for pm in dark_plaque_mats:
		if pm != null:
			pm.emission_energy_multiplier = lerpf(0.06, 1.45, night_t)

	# 3. 暗市门扉双态：平滑随 dusk_f 开合（切回白天时不再瞬间合拢）
	var door_t := smoothstep(0.10, 0.85, night_t)
	if night_t >= 0.99:
		door_t = 1.0
	elif night_t <= 0.01:
		door_t = 0.0
	var door_deg := DOOR_OPEN_ANGLE_DEG * door_t
	if left_door_pivot != null:
		left_door_pivot.rotation_degrees.y = -door_deg
	if right_door_pivot != null:
		right_door_pivot.rotation_degrees.y = door_deg

	if inner_glow_mesh != null and inner_glow_mat != null:
		var glow_on := door_deg > 2.5
		inner_glow_mesh.visible = glow_on
		if glow_on:
			var a := clampf(door_deg / DOOR_OPEN_ANGLE_DEG, 0.0, 1.0) * (0.20 + 0.04 * sin(elapsed * 2.8))
			inner_glow_mat.albedo_color = Color(0.14, 0.64, 0.62, a)

	# 4. 无名斗笠暗市接引人：随 dusk_f 平滑显隐过渡（切回白天不再瞬消）
	if guide_node != null:
		var guide_alpha := smoothstep(0.15, 0.65, night_t)
		if night_t >= 0.99:
			guide_alpha = 1.0
		elif night_t <= 0.01:
			guide_alpha = 0.0
		guide_node.visible = guide_alpha > 0.01
		if guide_sprite_mesh != null:
			guide_sprite_mesh.transparency = 1.0 - guide_alpha
			if guide_node.visible:
				var mat := guide_sprite_mesh.material_override as ShaderMaterial
				if mat != null:
					var frame_x := float(int(elapsed * 1.1) % 2)
					mat.set_shader_parameter("frame_coords", Vector2(frame_x, 0.0))


func find_interaction_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for it: Dictionary in INTERACTIONS:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = str(it["id"])
	return best


func interaction_def(point_id: String) -> Dictionary:
	for it: Dictionary in INTERACTIONS:
		if str(it["id"]) == point_id:
			if point_id == "dark_market_gate" and is_dark_market_open:
				return {
					"id": "dark_market_gate",
					"label": "暗市接引人",
					"verb": "探听传闻",
					"pos": it["pos"],
					"radius": it["radius"],
				}
			return it
	return {}


func get_interaction_text(point_id: String) -> String:
	if point_id == "dark_market_gate":
		if is_dark_market_open:
			var msg: String = str(DARK_MARKET_NIGHT_RUMORS[_rumor_index % DARK_MARKET_NIGHT_RUMORS.size()])
			_rumor_index += 1
			return msg
		return DARK_MARKET_DAY_TEXT
	if point_id == "west_lane_arch":
		return LANE_ARCH_NIGHT_TEXT if is_dark_market_open else LANE_ARCH_DAY_TEXT
	return str(INTERACT_TEXT.get(point_id, ""))


## 返还需纳入默认跟随镜头让位遮挡检测的节点字典 {key: Node3D}
func get_occluder_nodes() -> Dictionary:
	var out: Dictionary = {}
	if lane_arch_node != null:
		out["west_lane_arch"] = lane_arch_node
	for i in range(lane_wall_nodes.size()):
		out["west_lane_wall_%d" % i] = lane_wall_nodes[i]
	for bid: String in ["west_pawnshop", "west_grocer", "west_courtyard"]:
		if building_nodes.has(bid) and building_nodes[bid] != null:
			out[bid] = building_nodes[bid]
	for tk in old_tree_nodes.keys():
		if old_tree_nodes[tk] != null:
			out[tk] = old_tree_nodes[tk]
	return out
