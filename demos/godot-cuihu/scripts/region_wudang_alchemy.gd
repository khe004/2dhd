class_name RegionWudangAlchemy
extends InteriorRoom

## 丹房室内（区域 S05_wudang_alchemy）：从后院丹房正门进来。
## 正中八角石台上一座三足鼎炉，炉火是主光源；北墙两面药柜，东边药架和案几，西边风箱和柴堆。南面敞开给镜头。

const HALF_W := 6.8
const Z_NORTH := -5.0
const Z_SOUTH := 4.9
const DAIS := Vector3(0.0, 0.0, -2.0)
const DAIS_Y := 0.40
const DAIS_R := 2.62
const DAIS_FOOT := 3.05
const CABINETS := [Vector3(-4.7, 0.0, -5.12), Vector3(4.7, 0.0, -5.12)]
const SHELVES := [Vector3(6.92, 0.0, -2.9), Vector3(6.92, 0.0, 0.1)]
const BELLOWS_POS := Vector3(-3.5, 0.0, -1.9)
const DESK_POS := Vector3(4.5, 0.0, 1.9)
const LAMPS := [Vector3(-3.3, 0.0, 2.9), Vector3(2.5, 0.0, -4.5), Vector3(-2.5, 0.0, -4.5), Vector3(6.1, 0.0, 2.5)]

var fire_light: OmniLight3D
var fire_mat: StandardMaterial3D


static func sample_walkable_height(p: Vector2, _is_upper: bool = false) -> float:
	if absf(p.x) > HALF_W or p.y < Z_NORTH or p.y > Z_SOUTH or p.y > 4.5 and absf(p.x) > 1.45:
		return -999.0
	var d := p.distance_to(Vector2(DAIS.x, DAIS.z))
	return DAIS_Y * (1.0 - smoothstep(DAIS_R, DAIS_FOOT, d))


func build() -> Dictionary:
	begin("Region_S05_WudangAlchemy", "RegionS05AlchemyCollisions", [])
	kit_glb = "wd_alchemy.glb"
	var root := group("AlchemyRoom")
	_part(root, "WA_Shell", Vector3.ZERO)
	var dais := _part(root, "WA_Dais", DAIS)
	dais.rotation_degrees.y = 22.5
	_part(root, "WA_Furnace", DAIS + Vector3(0.0, DAIS_Y, 0.0))
	for i in range(2):
		_part(root, "WA_Cabinet", CABINETS[i], 0.0, "WA_Cabinet_%d" % i)
		_part(root, "WA_Shelf", SHELVES[i], -90.0, "WA_Shelf_%d" % i)
	_part(root, "WA_Bellows", BELLOWS_POS)
	_part(root, "WA_Desk", DESK_POS)
	_part(root, "WT_Cushion", Vector3(-1.5, 0.0, 2.4), 0.0, "WA_Cushion_0", "wd_taiji.glb")
	_part(root, "WT_Cushion", Vector3(1.5, 0.0, 2.4), 0.0, "WA_Cushion_1", "wd_taiji.glb")
	_part(root, "WT_Cushion", DESK_POS + Vector3(0.0, 0.0, 1.0), 0.0, "WA_Cushion_2", "wd_taiji.glb")
	_part(root, "WB_Firewood", Vector3(-6.2, 0.0, 0.0), 90.0, "WA_Firewood_0", "wd_back.glb")
	_part(root, "WB_Firewood", Vector3(-6.2, 0.0, -2.3), 90.0, "WA_Firewood_1", "wd_back.glb")
	_part(root, "WB_Jar", Vector3(-6.2, 0.0, 2.0), 0.0, "WA_Jar_0", "wd_back.glb")
	_part(root, "WB_Jar", Vector3(-6.0, 0.0, 3.2), 0.0, "WA_Jar_1", "wd_back.glb")
	var kit := MountainKit.new(root, collision_root, 77)
	add_idle_figure("WA_Stoker", "npc_wudang_disciple", Vector3(-4.3, 0.0, -0.95), 3)
	kit.pave_brick(-6.98, 6.98, -5.18, 4.7, 0.0)
	_forecourt(kit, 7.0, 4.7)
	_build_fire(root)
	_lamp_stands(root, "WA_LampStand", LAMPS)
	_build_collisions()
	return enclosed_result()


## 火门、炉阁的窗格里透出火光；火星往上飘，炉顶冒烟
func _build_fire(root: Node3D) -> void:
	var foot := DAIS + Vector3(0.0, DAIS_Y, 0.0)
	fire_mat = _glow_mat(Color(1.0, 0.46, 0.12), 3.2)
	_glow_box(root, "FireMouth", foot + Vector3(0.0, 1.47, 1.50), Vector3(0.82, 0.80, 0.06), fire_mat)
	for k in range(8):
		var t := TAU * (float(k) + 0.5) / 8.0
		_glow_box(root, "FireWindow_%d" % k, foot + Vector3(sin(t) * 0.95, 2.87, cos(t) * 0.95), Vector3(0.42, 0.34, 0.04), fire_mat, t)
	fire_light = _omni(root, foot + Vector3(0.0, 1.5, 2.3), Color(1.0, 0.58, 0.26), 5.0, 9.5, true)
	_omni(root, foot + Vector3(0.0, 4.3, 1.9), Color(1.0, 0.62, 0.32), 1.6, 6.0)
	root.add_child(puff("Embers", foot + Vector3(0.0, 1.7, 1.75), 26, 2.6, 0.035, Color(1.0, 0.55, 0.18), 0.55, Vector3(0.45, 0.2, 0.1)))
	root.add_child(puff("FurnaceSmoke", foot + Vector3(0.0, 5.1, 0.0), 34, 4.2, 0.14, Color(0.72, 0.70, 0.68, 0.30), 0.42, Vector3(0.14, 0.05, 0.14)))


func _build_collisions() -> void:
	_wall_cols(7.0, -5.2, 4.7, 1.5)
	cyl_col(DAIS, 1.72, 3.0)
	box_col(Vector3(0.0, 1.5, -4.3), Vector3(3.2, 3.0, 1.8)) # 炉后不留人：站过去整个人都被炉子挡住
	for c: Vector3 in CABINETS:
		box_col(c + Vector3(0.0, 1.5, 0.30), Vector3(3.9, 3.0, 0.64))
	for s: Vector3 in SHELVES:
		box_col(s + Vector3(-0.26, 1.3, 0.0), Vector3(0.56, 2.6, 2.7))
	box_col(BELLOWS_POS + Vector3(-0.1, 0.5, 0.0), Vector3(3.0, 1.0, 0.9))
	box_col(DESK_POS + Vector3(0.0, 0.5, 0.0), Vector3(2.1, 1.0, 0.86))
	box_col(Vector3(-6.3, 0.6, -1.15), Vector3(0.9, 1.2, 4.2))
	cyl_col(Vector3(-6.2, 0.0, 2.0), 0.5, 1.2)
	cyl_col(Vector3(-6.0, 0.0, 3.2), 0.5, 1.2)


func _process(delta: float) -> void:
	super._process(delta)
	if fire_light != null:
		var f := 0.82 + 0.12 * sin(_time * 7.3) + 0.08 * sin(_time * 12.7 + 1.1)
		fire_light.light_energy = 5.0 * f
		fire_mat.emission_energy_multiplier = 3.2 * f
