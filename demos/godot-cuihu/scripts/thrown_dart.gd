class_name ThrownDart
extends RefCounted
## 飞镖出手到打中的那一段：一枚短镖带一截红绸，平着飞过去。只管样子，伤害在 BattleManager 里。

const SPEED := 13.0 # 米/秒
const PX := PlayerController.PIXEL_SIZE
const HEIGHT := 0.86 # 从胸口高度出手


## 飞到了返回 true；半路战斗没了返回 false
static func fly(bm: BattleManager, unit: BattleUnit, target: BattleUnit, gen: int) -> bool:
	var from := unit.position + Vector3(0.0, HEIGHT, 0.0)
	var to := target.position + Vector3(0.0, HEIGHT - 0.12, 0.0)
	var way := to - from
	var dart := _build()
	bm.fx_root.add_child(dart)
	dart.position = from
	dart.rotation.y = atan2(-way.z, way.x)
	var dur := maxf(0.10, way.length() / SPEED) / bm.speed_mult
	var t := 0.0
	while t < dur:
		if not is_instance_valid(dart): # 重开、撤离时 fx_root 已经清掉了
			return false
		if not bm._bandit_turn_valid(gen, unit) or not is_instance_valid(target):
			dart.queue_free()
			return false
		t += bm.get_process_delta_time()
		dart.position = from.lerp(to, clampf(t / dur, 0.0, 1.0))
		await bm.get_tree().process_frame
	if is_instance_valid(dart):
		dart.queue_free()
	return bm._bandit_turn_valid(gen, unit)


## 朝 +X 飞：前头镖尖，后头柄和红绸。长短都是像素的整数倍
static func _build() -> Node3D:
	var root := Node3D.new()
	root.name = "ThrownDart"
	_bar(root, 4, 1, 9.0, Color("f4f6f2"))
	_bar(root, 8, 3, 3.0, Color("aab6bd"))
	_bar(root, 4, 2, -3.0, Color("4b3527"))
	_bar(root, 7, 2, -8.5, Color("b8382c"), 1.0)
	_bar(root, 5, 1, -14.0, Color("d6614c"), 2.0)
	return root


static func _bar(root: Node3D, len_px: int, thick_px: int, at_px: float, color: Color, up_px: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(len_px, thick_px, thick_px) * PX
	mi.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = mat
	mi.position = Vector3(at_px, up_px, 0.0) * PX
	mi.layers = WaterSystem.LAYER_ABOVE_WATER
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
