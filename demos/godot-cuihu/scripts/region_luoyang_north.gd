class_name RegionLuoyangNorth
extends Node3D
## 洛阳北街（任务 #18）：从中央广场北街牌坊通道往北一路通至北邙门前，
## 汇集织锦布庄、威远镖局、六扇门衙署、回春药铺、百炼铁匠铺 5 座门面外立面与青石板主街。
## 采用独立模块化节点挂入 RegionLuoyangCity，离开 C01_luoyang_city 时随父节点整棵释放。

## 北街专属空间边界（严禁越过 x > 20.5 侵入东市，严禁改动中央广场东边界 PLAZA_MAX.x）
const PASSAGE_MIN := Vector2(2.1, -10.4)
const PASSAGE_MAX := Vector2(5.9, -4.9)
const STREET_MIN := Vector2(1.4, -47.6)
const STREET_MAX := Vector2(6.6, -9.0)
const WEST_APRON_MIN := Vector2(-4.95, -44.6)
const WEST_APRON_MAX := Vector2(1.6, -10.4)
const EAST_APRON_MIN := Vector2(6.4, -44.6)
const EAST_APRON_MAX := Vector2(10.75, -19.4)

## 5 栋地标建筑（坐标与 rot_y 严格对齐 docs/LUOYANG_MAP.md，西侧朝 +X，东侧朝 -X）
const NORTH_LANDMARKS := [
	{
		"id": "cloth_shop",
		"glb": "ly_cloth_shop.glb",
		"name": "ClothShop",
		"pos": Vector3(-5.5, 0.0, -14.0),
		"rot_y": 90.0,
		"boxes": [
			[Vector3(-5.30, 1.5, -14.0), Vector3(5.0, 3.0, 6.4)],
			[Vector3(-2.38, 1.1, -11.90), Vector3(0.45, 2.2, 1.75)],
		],
	},
	{
		"id": "escort_bureau",
		"glb": "ly_escort_bureau.glb",
		"name": "EscortBureau",
		"pos": Vector3(-6.0, 0.0, -25.0),
		"rot_y": 90.0,
		"boxes": [
			[Vector3(-8.10, 1.8, -25.0), Vector3(6.6, 3.6, 10.2)],
			[Vector3(-4.28, 0.9, -22.95), Vector3(0.95, 1.8, 0.90)],
			[Vector3(-4.28, 0.9, -27.05), Vector3(0.95, 1.8, 0.90)],
			[Vector3(-4.35, 1.6, -29.15), Vector3(0.55, 3.2, 0.55)],
		],
	},
	{
		"id": "liushanmen",
		"glb": "ly_liushanmen.glb",
		"name": "LiushanmenYamen",
		"pos": Vector3(14.0, 0.0, -25.0),
		"rot_y": -90.0,
		"boxes": [
			[Vector3(13.80, 2.0, -25.0), Vector3(6.3, 4.0, 10.8)],
			[Vector3(9.92, 1.4, -21.45), Vector3(0.55, 2.8, 0.55)],
			[Vector3(9.92, 1.4, -28.55), Vector3(0.55, 2.8, 0.55)],
		],
	},
	{
		"id": "apothecary",
		"glb": "ly_apothecary.glb",
		"name": "Apothecary",
		"pos": Vector3(-5.5, 0.0, -40.5),
		"rot_y": 90.0,
		"boxes": [
			[Vector3(-5.35, 1.8, -40.5), Vector3(5.2, 3.6, 7.5)],
		],
	},
	{
		"id": "blacksmith",
		"glb": "ly_blacksmith.glb",
		"name": "Blacksmith",
		"pos": Vector3(13.5, 0.0, -40.5),
		"rot_y": -90.0,
		"boxes": [
			[Vector3(13.50, 1.6, -40.5), Vector3(5.4, 3.2, 7.9)],
		],
	},
]

## 5 处门口 [E] 交互占位 + 北邙门关闭提示
const NORTH_INTERACTIONS := [
	{"id": "cloth_shop", "label": "织锦布庄", "verb": "挑选绸缎", "pos": Vector3(-1.85, 0.0, -14.0), "radius": 1.65},
	{"id": "escort_bureau", "label": "威远镖局", "verb": "打听镖事", "pos": Vector3(-3.35, 0.0, -25.0), "radius": 1.75},
	{"id": "liushanmen", "label": "六扇门衙署", "verb": "查看卷宗", "pos": Vector3(9.05, 0.0, -25.0), "radius": 1.85},
	{"id": "apothecary", "label": "回春药铺", "verb": "问诊抓药", "pos": Vector3(-1.75, 0.0, -40.5), "radius": 1.65},
	{"id": "blacksmith", "label": "百炼铁匠铺", "verb": "打造兵刃", "pos": Vector3(9.85, 0.0, -40.5), "radius": 1.75},
	{"id": "north_gate", "label": "北邙门", "verb": "查看城门", "pos": Vector3(4.0, 0.0, -46.2), "radius": 2.0},
]

const NORTH_INTERACT_TEXT := {
	"cloth_shop": "织锦布庄掌柜：「洛阳丝绸甲天下！新到的靛青云锦、茜红素罗都在架上晾着，客官想要哪一匹？（商铺买卖面板后续开放）」",
	"escort_bureau": "威远镖局总镖头门口：「我威远镖局护送往来长安、洛阳的贵重货镖。如今黑风官道匪患未靖，正招好手随镖同行！（镖局内景与押镖玩法放第二批）」",
	"liushanmen": "六扇门捕头：「朝廷重地，闲人止步！若少侠想揭榜捉拿要犯或洗去江湖恶名，待衙门公堂整备妥当便会张榜开衙。（六扇门内景放第二批）」",
	"apothecary": "回春药铺伙计：「百子柜里备齐了金疮药、行气散与活血膏。走江湖伤筋动骨难免，常备几瓶总没错！（抓药买卖后续开放）」",
	"blacksmith": "百炼铁匠铺老铁匠：「炭炉正旺！寻常钢刀、趁手长剑都能打，少侠若有玄铁矿石，改日带来我给你开锋！（铁匠打造后续开放）」",
	"north_gate": "北邙门守卒：「此门通往丐帮聚义坪，眼下尚在封禁之中（Phase 4 开放），少侠请先留步城内或自南门定鼎门出城。」",
}

var landmark_nodes: Dictionary = {}
var lantern_lights: Array[OmniLight3D] = []
var forge_light: OmniLight3D
var _forge_base_energy: float = 3.8
var _flicker_time: float = 0.0


## 北街专属可走高度判定（牌坊通道 + 主街 + 两侧 5 铺门前阶坪），范围外返回 -999
static func sample_walkable_height_north(p: Vector2) -> float:
	var in_passage := p.x >= PASSAGE_MIN.x and p.x <= PASSAGE_MAX.x and p.y >= PASSAGE_MIN.y and p.y <= PASSAGE_MAX.y
	var in_street := p.x >= STREET_MIN.x and p.x <= STREET_MAX.x and p.y >= STREET_MIN.y and p.y <= STREET_MAX.y
	var in_west := p.x >= WEST_APRON_MIN.x and p.x <= WEST_APRON_MAX.x and p.y >= WEST_APRON_MIN.y and p.y <= WEST_APRON_MAX.y
	var in_east := p.x >= EAST_APRON_MIN.x and p.x <= EAST_APRON_MAX.x and p.y >= EAST_APRON_MIN.y and p.y <= EAST_APRON_MAX.y
	return 0.0 if (in_passage or in_street or in_west or in_east) else -999.0


func build(collision_body: StaticBody3D) -> void:
	name = "NorthStreet"
	_build_road_and_landmarks(collision_body)
	_build_north_bounds(collision_body)
	_build_north_lights()


func _build_road_and_landmarks(collision_body: StaticBody3D) -> void:
	GlbLoader.instantiate_glb("ly_north_road.glb", self, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "NorthRoad")
	# 地面碰撞覆盖北街全段（含牌坊北口至北邙门前与两侧门前阶坪）
	if collision_body != null:
		_add_col_box(collision_body, Vector3(3.0, -0.15, -28.0), Vector3(17.5, 0.3, 41.0), "NorthGround")

	for lm: Dictionary in NORTH_LANDMARKS:
		var res := GlbLoader.instantiate_glb(
			str(lm["glb"]),
			self,
			lm["pos"] as Vector3,
			Vector3(0.0, float(lm["rot_y"]), 0.0),
			Vector3.ONE,
			str(lm["name"])
		)
		landmark_nodes[str(lm["id"])] = res["node"]
		if collision_body != null and lm.has("boxes"):
			for b: Array in lm["boxes"]:
				_add_col_box(collision_body, b[0] as Vector3, b[1] as Vector3, "N_" + str(lm["id"]))


func _build_north_bounds(collision_body: StaticBody3D) -> void:
	if collision_body == null:
		return
	var h := 3.2
	# 北邙门前封挡（城门南立面在 z = -47.85，停在门前阶坪）
	_add_col_box(collision_body, Vector3(4.0, h * 0.5, -47.65), Vector3(9.6, h, 0.7), "NorthBoundGate")
	# 牌坊北口衔接处东西翼墙（引导玩家从牌坊正中通道穿过）
	_add_col_box(collision_body, Vector3(1.55, h * 0.5, -8.5), Vector3(0.8, h, 4.0), "NorthBoundPassW")
	_add_col_box(collision_body, Vector3(6.45, h * 0.5, -8.5), Vector3(0.8, h, 4.0), "NorthBoundPassE")
	# 东侧：武馆北侧至六扇门南侧之间的街边围挡（z ∈ [-19.4, -10.4]）
	_add_col_box(collision_body, Vector3(7.0, h * 0.5, -14.9), Vector3(0.8, h, 9.2), "NorthBoundEastGap")
	# 东侧外缘总界（绝不侵入东市）
	_add_col_box(collision_body, Vector3(11.1, h * 0.5, -32.0), Vector3(0.7, h, 26.0), "NorthBoundEastEdge")
	# 东侧北角（铁匠铺北侧至城墙）
	_add_col_box(collision_body, Vector3(8.7, h * 0.5, -45.6), Vector3(4.4, h, 2.2), "NorthBoundNE")
	# 西侧总界（建筑背后 + 巷口缝隙）
	_add_col_box(collision_body, Vector3(-5.25, h * 0.5, -27.5), Vector3(0.7, h, 35.0), "NorthBoundWestEdge")
	# 西侧建筑之间巷道封挡（布庄与威远镖局、威远镖局与回春药铺）
	_add_col_box(collision_body, Vector3(-3.3, h * 0.5, -18.6), Vector3(3.4, h, 2.4), "NorthBoundWestGap1")
	_add_col_box(collision_body, Vector3(-3.3, h * 0.5, -33.4), Vector3(3.4, h, 6.2), "NorthBoundWestGap2")
	# 西侧北角（回春药铺北侧至城墙）
	_add_col_box(collision_body, Vector3(-1.3, h * 0.5, -45.6), Vector3(4.4, h, 2.2), "NorthBoundNW")


func _build_north_lights() -> void:
	# 5 铺门前暖色灯笼点光
	var spots := [
		Vector3(-2.6, 2.45, -14.0),   # 织锦布庄
		Vector3(-4.2, 3.30, -22.9),   # 威远镖局南灯
		Vector3(-4.2, 3.30, -27.1),   # 威远镖局北灯
		Vector3(9.8, 3.25, -22.95),   # 六扇门南灯
		Vector3(9.8, 3.25, -27.05),   # 六扇门北灯
		Vector3(-2.4, 2.85, -40.5),   # 回春药铺
		Vector3(10.6, 2.65, -38.7),   # 百炼铁匠铺南灯
		Vector3(10.6, 2.65, -42.3),   # 百炼铁匠铺北灯
	]
	for p: Vector3 in spots:
		var l := OmniLight3D.new()
		l.position = p
		l.light_color = Color(1.0, 0.64, 0.32)
		l.light_energy = 0.72
		l.omni_range = 3.8
		l.shadow_enabled = false
		add_child(l)
		lantern_lights.append(l)

	# 铁匠铺炭炉暖橘强点光（与南侧敞口 ly_ember_emissive 炉膛位置严格对齐，火光外溢至青石板坪）
	forge_light = OmniLight3D.new()
	forge_light.name = "ForgeEmberLight"
	forge_light.position = Vector3(12.25, 1.48, -39.05)
	forge_light.light_color = Color(1.0, 0.46, 0.14)
	forge_light.light_energy = _forge_base_energy
	forge_light.omni_range = 7.4
	forge_light.shadow_enabled = false
	add_child(forge_light)


func _process(delta: float) -> void:
	if forge_light == null:
		return
	_flicker_time += delta
	forge_light.light_energy = _forge_base_energy + sin(_flicker_time * 7.3) * 0.28 + cos(_flicker_time * 13.1) * 0.14


func _add_col_box(body: StaticBody3D, center: Vector3, size: Vector3, tag: String) -> void:
	var cs := CollisionShape3D.new()
	cs.name = "Col_%s_%d" % [tag, body.get_child_count()]
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)


static func find_interaction_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for it: Dictionary in NORTH_INTERACTIONS:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = str(it["id"])
	return best


static func interaction_def(point_id: String) -> Dictionary:
	for it: Dictionary in NORTH_INTERACTIONS:
		if str(it["id"]) == point_id:
			return it
	return {}


static func has_interaction(point_id: String) -> bool:
	return NORTH_INTERACT_TEXT.has(point_id)


static func interaction_text(point_id: String) -> String:
	return str(NORTH_INTERACT_TEXT.get(point_id, ""))
