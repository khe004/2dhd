class_name SaveSlotData
extends Resource

## 强类型存档槽位 Resource（SYSTEMS_PLAN.md 5.1）
## 支持 Resource (.tres) 与 JSON (.json) 无损双向序列化。

const CURRENT_SCHEMA_VERSION := 1

@export var schema_version: int = CURRENT_SCHEMA_VERSION
@export var slot_id: String = "slot_1"
@export var saved_at_iso: String = ""
@export var character_data: Dictionary = {}
@export var world_calendar: Dictionary = {}
@export var global_flags: Dictionary = {}
@export var pill_tolerance: Dictionary = {}
@export var equipment_slots: Dictionary = {}
@export var martial_meridian: Dictionary = {}
## 其他系统挂进来的状态（任务 #23）：key -> Dictionary，例如 "sect"（SectManager）、"sect_story"（门派剧情进度）
@export var system_states: Dictionary = {}


func to_dict() -> Dictionary:
	return {
		"schema_version": schema_version,
		"slot_id": slot_id,
		"saved_at_iso": saved_at_iso,
		"character_data": character_data.duplicate(true),
		"world_calendar": world_calendar.duplicate(true),
		"global_flags": global_flags.duplicate(true),
		"pill_tolerance": pill_tolerance.duplicate(true),
		"equipment_slots": equipment_slots.duplicate(true),
		"martial_meridian": martial_meridian.duplicate(true),
		"system_states": system_states.duplicate(true),
	}


static func from_dict(raw: Dictionary) -> SaveSlotData:
	var slot := SaveSlotData.new()
	slot.schema_version = int(raw.get("schema_version", CURRENT_SCHEMA_VERSION))
	slot.slot_id = str(raw.get("slot_id", "slot_1"))
	slot.saved_at_iso = str(raw.get("saved_at_iso", ""))
	if raw.get("character_data") is Dictionary:
		slot.character_data = (raw["character_data"] as Dictionary).duplicate(true)
	if raw.get("world_calendar") is Dictionary:
		slot.world_calendar = (raw["world_calendar"] as Dictionary).duplicate(true)
	if raw.get("global_flags") is Dictionary:
		slot.global_flags = (raw["global_flags"] as Dictionary).duplicate(true)
	if raw.get("pill_tolerance") is Dictionary:
		slot.pill_tolerance = (raw["pill_tolerance"] as Dictionary).duplicate(true)
	if raw.get("equipment_slots") is Dictionary:
		slot.equipment_slots = (raw["equipment_slots"] as Dictionary).duplicate(true)
	if raw.get("martial_meridian") is Dictionary:
		slot.martial_meridian = (raw["martial_meridian"] as Dictionary).duplicate(true)
	if raw.get("system_states") is Dictionary:
		slot.system_states = (raw["system_states"] as Dictionary).duplicate(true)
	return slot
