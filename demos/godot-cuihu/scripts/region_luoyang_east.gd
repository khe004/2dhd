class_name RegionLuoyangEast
extends Node3D
## 洛阳东市模块化场景（看板 #20）：
##   - 空间红线：东大街 x∈[15.0,47.5], z∈[-2.6,2.6] + 茶楼区 x∈[23.0,37.0], z∈[-13.0,-3.2]
##               + 摊贩街区 x∈[21.0,47.0], z∈[2.6,11.8]；严禁侵入北街区 (x<=20.5 && z<=-10.0)
##   - 挂载：ly_east_road.glb、ly_teahouse.glb（清茗茶楼）、4 组差异化摊位 GLB、道具点缀、暖光灯笼与边界碰撞
##   - 提供 sample_walkable_height_east(p)、交互点与市井环境声近远混音权重计算

const STREET_MIN := Vector2(15.0, -2.6)
const STREET_MAX := Vector2(47.5, 2.6)
const TEAHOUSE_MIN := Vector2(23.8, -6.2)
const TEAHOUSE_MAX := Vector2(36.2, -2.6)
const STALLS_MIN := Vector2(21.0, 2.6)
const STALLS_MAX := Vector2(47.0, 11.4)

const TEAHOUSE_POS := Vector3(30.0, 0.0, -8.5)

## 摊位布置（改置东大街北侧、正面朝南面向默认跟随镜头：茶楼西侧 1 摊 + 东侧 3 摊，彻底消除南侧遮挡）
const STALL_SPECS := [
	{"id": "stall_fruit", "glb": "ly_stall_fruit.glb", "name": "StallFruit", "pos": Vector3(21.0, 0.0, -4.15), "yaw": 0.0},
	{"id": "stall_snack", "glb": "ly_stall_snack.glb", "name": "StallSnack", "pos": Vector3(37.9, 0.0, -4.15), "yaw": 0.0},
	{"id": "stall_curio", "glb": "ly_stall_curio.glb", "name": "StallCurio", "pos": Vector3(41.7, 0.0, -4.15), "yaw": 0.0},
	{"id": "stall_silk", "glb": "ly_stall_silk.glb", "name": "StallSilk", "pos": Vector3(45.4, 0.0, -4.15), "yaw": 0.0},
]

const EAST_INTERACTIONS := [
	{"id": "teahouse", "label": "清茗茶楼", "verb": "品茗听风", "pos": Vector3(30.0, 0.0, -4.3), "radius": 1.8},
	{"id": "stall_fruit", "label": "果蔬竹筐摊", "verb": "挑拣秋果", "pos": Vector3(21.0, 0.0, -1.85), "radius": 1.65},
	{"id": "stall_snack", "label": "点心蒸笼摊", "verb": "买块茶点", "pos": Vector3(37.9, 0.0, -1.85), "radius": 1.65},
	{"id": "stall_curio", "label": "字画古玩摊", "verb": "鉴赏古玩", "pos": Vector3(41.7, 0.0, -1.85), "radius": 1.65},
	{"id": "stall_silk", "label": "绸布香囊摊", "verb": "挑选绸缎", "pos": Vector3(45.4, 0.0, -1.85), "radius": 1.65},
	{"id": "east_gate_locked", "label": "嵩阳东门", "verb": "探看城门", "pos": Vector3(46.8, 0.0, 0.0), "radius": 1.5},
]

const EAST_INTERACT_TEXT := {
	"teahouse": "清茗茶楼掌柜：「秋阳正好，少侠且坐檐下饮一盏洛阳菊花茶！（茶楼内景暂未开放）」",
	"stall_fruit": "果蔬摊贩：「刚从嵩山脚下摘来的霜柿和秋梨，甜脆得很！」",
	"stall_snack": "点心摊贩：「热腾腾的桂花米糕、糖蒸酥酪，刚出笼！」",
	"stall_curio": "古玩掌柜：「古墨旧砚、山水立轴，少侠可要仔细瞧瞧？」",
	"stall_silk": "绸布摊贩：「洛阳新织的秋色绸缎，附送桂花香囊，少侠瞧瞧？」",
	"east_gate_locked": "守门城卒：「嵩阳门外通往嵩山少林，近来关卡盘查，暂不放行。」",
}

var teahouse_node: Node3D = null
var stall_nodes: Dictionary = {}
var road_node: Node3D = null
var lantern_lights: Array[OmniLight3D] = []
var _collision_body: StaticBody3D = null


static func sample_walkable_height_east(p: Vector2) -> float:
	var on_street := p.x >= STREET_MIN.x and p.x <= STREET_MAX.x and p.y >= STREET_MIN.y and p.y <= STREET_MAX.y
	var at_teahouse := p.x >= TEAHOUSE_MIN.x and p.x <= TEAHOUSE_MAX.x and p.y >= TEAHOUSE_MIN.y and p.y <= TEAHOUSE_MAX.y
	var on_stalls := p.x >= STALLS_MIN.x and p.x <= STALLS_MAX.x and p.y >= STALLS_MIN.y and p.y <= STALLS_MAX.y
	return 0.0 if (on_street or at_teahouse or on_stalls) else -999.0


## 按玩家 x 坐标计算市井环境声平滑权重（广场 0.30 → 东市核心 0.85）
static func compute_market_audio_level(player_pos: Vector3) -> float:
	var t := clampf((player_pos.x - 10.0) / 18.0, 0.0, 1.0)
	return lerpf(0.30, 0.85, t)


func build(col_body: StaticBody3D) -> void:
	name = "RegionLuoyangEast"
	_collision_body = col_body
	_build_road()
	_build_teahouse()
	_build_stalls()
	_build_props()
	_build_bounds()
	_build_lanterns()


func _build_road() -> void:
	var res := GlbLoader.instantiate_glb("ly_east_road.glb", self, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "EastRoad")
	road_node = res["node"] as Node3D
	# 东市平整石板地面碰撞盒（顶面严格 y=0.0）
	_add_box_col(Vector3(31.8, -0.15, 0.0), Vector3(34.6, 0.3, 6.4), "EastStreetGround")
	_add_box_col(Vector3(30.0, -0.15, -7.6), Vector3(13.2, 0.3, 10.2), "EastTeahouseGround")
	_add_box_col(Vector3(34.0, -0.15, 7.2), Vector3(27.2, 0.3, 9.6), "EastStallsGround")


func _build_teahouse() -> void:
	var res := GlbLoader.instantiate_glb("ly_teahouse.glb", self, TEAHOUSE_POS, Vector3.ZERO, Vector3.ONE, "QingmingTeahouse")
	teahouse_node = res["node"] as Node3D
	# 茶楼主体 + 东侧茶旗杆 + 门前左右露天茶桌碰撞
	_add_box_col(TEAHOUSE_POS + Vector3(0.0, 1.8, -0.10), Vector3(8.9, 3.6, 5.4), "TeahouseMain")
	_add_box_col(TEAHOUSE_POS + Vector3(4.98, 1.6, 2.60), Vector3(0.45, 3.2, 0.45), "TeahouseFlagPole")
	_add_box_col(TEAHOUSE_POS + Vector3(-2.95, 0.45, 3.88), Vector3(1.85, 0.9, 1.0), "TeahouseTableW")
	_add_box_col(TEAHOUSE_POS + Vector3(2.95, 0.45, 3.88), Vector3(1.85, 0.9, 1.0), "TeahouseTableE")


func _build_stalls() -> void:
	var root := Node3D.new()
	root.name = "MarketStalls"
	add_child(root)
	for spec: Dictionary in STALL_SPECS:
		var pos: Vector3 = spec["pos"]
		var yaw := float(spec["yaw"])
		var res := GlbLoader.instantiate_glb(str(spec["glb"]), root, pos, Vector3(0.0, yaw, 0.0), Vector3.ONE, str(spec["name"]))
		stall_nodes[str(spec["id"])] = res["node"] as Node3D
		_add_box_col(pos + Vector3(0.0, 1.15, 0.0), Vector3(2.95, 2.3, 1.85), str(spec["name"]))


func _build_props() -> void:
	var props := Node3D.new()
	props.name = "EastProps"
	add_child(props)
	# 东市街头巷尾低饱和点缀（木桶/货箱/秋柳/翠竹），全位于北侧背景外缘，绝不遮挡默认镜头
	var deco := [
		["prop_barrel.glb", Vector3(23.5, 0.0, -4.8), 18.0, 0.45],
		["prop_crate.glb", Vector3(35.8, 0.0, -5.0), -12.0, 0.55],
		["prop_barrel.glb", Vector3(46.8, 0.0, -6.4), 40.0, 0.45],
		["prop_crate.glb", Vector3(20.8, 0.0, -7.8), 10.0, 0.55],
		["willow_right.glb", Vector3(20.2, 0.0, -9.2), 25.0, -1.0],
		["willow_left.glb", Vector3(42.2, 0.0, -9.2), -35.0, -1.0],
		["bamboo_cluster.glb", Vector3(38.0, 0.0, -8.5), 14.0, -1.0],
		["shrub_kit.glb", Vector3(23.8, 0.0, -6.2), 12.0, -1.0],
		["shrub_kit.glb", Vector3(36.2, 0.0, -6.2), 160.0, -1.0],
	]
	for d: Array in deco:
		var scale_v := Vector3.ONE * (0.78 if str(d[0]) == "shrub_kit.glb" else 1.0)
		GlbLoader.instantiate_glb(str(d[0]), props, d[1] as Vector3, Vector3(0.0, float(d[2]), 0.0), scale_v)
		var r := float(d[3])
		if r > 0.0:
			var cs := CollisionShape3D.new()
			cs.name = "Col_EastProp_%d" % _collision_body.get_child_count()
			var shape := CylinderShape3D.new()
			shape.radius = r
			shape.height = 1.2
			cs.shape = shape
			cs.position = (d[1] as Vector3) + Vector3(0.0, 0.6, 0.0)
			_collision_body.add_child(cs)


func _build_bounds() -> void:
	var h := 3.0
	# 东大街北沿（茶楼前敞开 x∈[23.8,36.2]）
	_add_box_col(Vector3(19.4, h * 0.5, -2.9), Vector3(8.8, h, 0.6), "EastBoundN_W")
	_add_box_col(Vector3(41.85, h * 0.5, -2.9), Vector3(11.3, h, 0.6), "EastBoundN_E")
	# 东大街南沿西段（摊贩街入口 x∈[21.0,47.0] 敞开）
	_add_box_col(Vector3(18.0, h * 0.5, 2.9), Vector3(6.0, h, 0.6), "EastBoundS_W")
	# 东门前封口（嵩阳门暂锁）
	_add_box_col(Vector3(47.8, h * 0.5, 0.0), Vector3(0.6, h, 5.8), "EastGateLocked")
	# 茶楼坪东西边界
	_add_box_col(Vector3(23.5, h * 0.5, -4.4), Vector3(0.6, h, 3.6), "TeahouseBoundW")
	_add_box_col(Vector3(36.5, h * 0.5, -4.4), Vector3(0.6, h, 3.6), "TeahouseBoundE")
	# 摊贩街外围边界（西侧/东侧/南侧）
	_add_box_col(Vector3(20.7, h * 0.5, 7.0), Vector3(0.6, h, 8.8), "StallsBoundW")
	_add_box_col(Vector3(47.3, h * 0.5, 7.0), Vector3(0.6, h, 8.8), "StallsBoundE")
	_add_box_col(Vector3(34.0, h * 0.5, 11.7), Vector3(26.6, h, 0.6), "StallsBoundS")


func _build_lanterns() -> void:
	# 清茗茶楼与四组摊位柔和暖光点光源（克制能量避免过曝）
	var spots := [
		[TEAHOUSE_POS + Vector3(-1.85, 2.55, 2.88), 0.72, 4.2],
		[TEAHOUSE_POS + Vector3(1.85, 2.55, 2.88), 0.72, 4.2],
		[TEAHOUSE_POS + Vector3(-3.65, 5.25, 2.35), 0.55, 3.6],
		[TEAHOUSE_POS + Vector3(3.65, 5.25, 2.35), 0.55, 3.6],
		[Vector3(22.22, 1.95, -3.08), 0.50, 3.2],
		[Vector3(39.12, 1.95, -3.08), 0.50, 3.2],
		[Vector3(42.92, 1.95, -3.08), 0.50, 3.2],
		[Vector3(46.62, 1.95, -3.08), 0.50, 3.2],
	]
	for sp: Array in spots:
		var l := OmniLight3D.new()
		l.position = sp[0] as Vector3
		l.light_color = Color(1.0, 0.68, 0.36)
		l.light_energy = float(sp[1])
		l.omni_range = float(sp[2])
		l.shadow_enabled = false
		add_child(l)
		lantern_lights.append(l)


func _add_box_col(center: Vector3, size: Vector3, tag: String) -> void:
	if _collision_body == null:
		return
	var cs := CollisionShape3D.new()
	cs.name = "Col_East_%s_%d" % [tag, _collision_body.get_child_count()]
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	_collision_body.add_child(cs)


func get_all_lanterns() -> Array[OmniLight3D]:
	return lantern_lights
