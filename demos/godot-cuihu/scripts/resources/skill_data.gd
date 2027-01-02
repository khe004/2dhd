class_name SkillData
extends Resource

## 强类型武学招式 Resource（SYSTEMS_PLAN.md 2.4 / 5.1）

@export var skill_id: String = ""
@export var display_name: String = ""
@export var weapon_type: String = "sword"
@export var vein_id: String = "" # 空串：没有五行，跟着使招的人最高的那一行
@export var neili_req: int = 0 # 要多少这一行的真气，不够就减威力
@export var tier: String = "fan"
@export var tier_label: String = "凡品"
@export var gate_meridian: String = "" # 上品以上：升四重要这条脉投够点数，升七重要圆满一个大穴。跟着招式自己的五行走，轻功是带脉
@export var max_rank: int = 10
@export var knowledge_req: int = 1
@export var base_mp_cost: int = 35
@export var battle_skill_index: int = 0
@export var qi_cost: int = 0
@export var mult_base: float = 1.0
@export var rank_mult_step: float = 0.03
@export var description: String = ""
@export var learn_hint: String = "" # 门派传授的写在这里，江湖人教的从对话数据里找
@export var source_note: String = ""
