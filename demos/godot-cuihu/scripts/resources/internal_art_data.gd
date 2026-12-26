class_name InternalArtData
extends Resource

## 强类型内功心法 Resource（SYSTEMS_PLAN.md 2.4 / 5.1）
## 主修决定所属五脉内力与 QiAuraVFX 斗气外观，副挂提供被动词条与经脉点。

@export var art_id: String = ""
@export var display_name: String = ""
@export var vein_id: String = "guiyuan" # jingang | jinglei | xuanyin | chunyang | houtu | guiyuan
@export var tier: String = "fan"        # fan | liang | shang | jue | zongshi
@export var tier_label: String = "凡品"
@export var meridian_pts_per_break: int = 1 # 每升两重给一次
@export var max_rank: int = 10
@export var knowledge_req: int = 1
@export var base_mp_cost: int = 40
@export var passive_summary: String = ""
@export var passive_bonuses: Dictionary = {}
@export var source_note: String = ""
