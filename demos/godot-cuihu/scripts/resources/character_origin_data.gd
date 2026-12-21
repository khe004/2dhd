class_name CharacterOriginData
extends Resource

## 强类型自由出身模板（WORLDVIEW.md 第 3.1 节 / SYSTEMS_PLAN.md 2.1）
## 仅影响初始落脚城镇、先天倾向与起步资源，不限制后续入派。

@export var origin_id: String = ""
@export var display_name: String = ""
@export var start_region_id: String = ""
@export var start_town_label: String = ""
@export var bonus_strength: int = 0       # 膂力
@export var bonus_comprehension: int = 0  # 悟性
@export var bonus_constitution: int = 0   # 根骨
@export var bonus_agility: int = 0        # 身法
@export var starting_silver: int = 80
@export var starting_knowledge: int = 1
@export var starting_martial_points: int = 60
@export var starting_internal_art_id: String = "art_tuna_basic"
@export var starting_items: PackedStringArray = PackedStringArray()
@export var perk_tag: String = ""
@export var description: String = ""


func get_bonus_dict() -> Dictionary:
	return {
		"strength": bonus_strength,
		"comprehension": bonus_comprehension,
		"constitution": bonus_constitution,
		"agility": bonus_agility,
	}
