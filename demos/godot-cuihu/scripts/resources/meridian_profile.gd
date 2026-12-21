class_name MeridianProfile
extends Resource

## 强类型流派预设 Resource（3 槽一键切换：心法 + 6 招技能 + 六脉经脉加点 + 可选装备快照）

@export var slot_index: int = 0
@export var preset_name: String = ""
@export var primary_internal_id: String = ""
@export var sub_internal_ids: PackedStringArray = PackedStringArray()
@export var equipped_skill_ids: PackedStringArray = PackedStringArray()
@export var meridian_allocations: Dictionary = {}
@export var equipment_snapshot: Dictionary = {}


func to_dict() -> Dictionary:
	var subs: Array[String] = []
	for s in sub_internal_ids:
		subs.append(str(s))
	var sks: Array[String] = []
	for k in equipped_skill_ids:
		sks.append(str(k))
	var alloc_copy := {}
	for m_id in meridian_allocations.keys():
		alloc_copy[str(m_id)] = int(meridian_allocations[m_id])
	return {
		"slot_index": slot_index,
		"preset_name": preset_name,
		"primary_internal_id": primary_internal_id,
		"sub_internal_ids": subs,
		"equipped_skill_ids": sks,
		"meridian_allocations": alloc_copy,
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
	var alloc := {}
	if raw.get("meridian_allocations") is Dictionary:
		var src: Dictionary = raw["meridian_allocations"]
		for m_id in src.keys():
			alloc[str(m_id)] = int(src[m_id])
	p.meridian_allocations = alloc
	if raw.get("equipment_snapshot") is Dictionary:
		p.equipment_snapshot = (raw["equipment_snapshot"] as Dictionary).duplicate(true)
	return p
