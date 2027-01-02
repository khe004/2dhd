class_name MeridianProfile
extends Resource

## 强类型流派预设 Resource（3 槽一键切换：心法 + 6 招技能 + 六脉经脉加点 + 可选装备快照）

@export var slot_index: int = 0
@export var preset_name: String = ""
@export var primary_internal_id: String = ""
@export var sub_internal_ids: PackedStringArray = PackedStringArray()
@export var equipped_skill_ids: PackedStringArray = PackedStringArray()
@export var meridian_levels: Dictionary = {} # 同 MartialMeridianSystem.meridian_levels
@export var equipment_snapshot: Dictionary = {}


func to_dict() -> Dictionary:
	var subs: Array[String] = []
	for s in sub_internal_ids:
		subs.append(str(s))
	var sks: Array[String] = []
	for k in equipped_skill_ids:
		sks.append(str(k))
	return {
		"slot_index": slot_index,
		"preset_name": preset_name,
		"primary_internal_id": primary_internal_id,
		"sub_internal_ids": subs,
		"equipped_skill_ids": sks,
		"meridian_levels": meridian_levels.duplicate(true),
		"equipment_snapshot": equipment_snapshot.duplicate(true),
	}


static func from_dict(raw: Dictionary) -> MeridianProfile:
	var p := MeridianProfile.new()
	p.slot_index = int(raw.get("slot_index", 0))
	p.preset_name = str(raw.get("preset_name", "流派 %d" % (p.slot_index + 1)))
	p.primary_internal_id = str(raw.get("primary_internal_id", ""))
	var subs := PackedStringArray()
	for s in raw.get("sub_internal_ids", []):
		subs.append(str(s))
	p.sub_internal_ids = subs
	var sks := PackedStringArray()
	for k in raw.get("equipped_skill_ids", []):
		sks.append(str(k))
	p.equipped_skill_ids = sks
	if raw.get("meridian_levels") is Dictionary: # 经脉重做以前的预设没有这一项，穴位就空着
		p.meridian_levels = (raw["meridian_levels"] as Dictionary).duplicate(true)
	if raw.get("equipment_snapshot") is Dictionary:
		p.equipment_snapshot = (raw["equipment_snapshot"] as Dictionary).duplicate(true)
	return p
