class_name SectRuleData
extends Resource

## 一条门规（看板 #11，规格见 STORY_OUTLINE.md 1.1、SYSTEMS_PLAN.md 2.2）。
## severity：minor（小过）/ major（重过）/ death（死律，触犯即叛门追杀）。
## triggers 是江湖事件标签，由任务、战斗、对话等系统通过 SectManager.report_deed() 上报。

const SEVERITY_MINOR := "minor"
const SEVERITY_MAJOR := "major"
const SEVERITY_DEATH := "death"

@export var rule_id: String = ""
@export var label: String = ""
@export var severity: String = SEVERITY_MAJOR
@export var triggers: PackedStringArray = PackedStringArray()
@export var loyalty_delta: int = 0
@export var support_delta: int = 0
@export var suspend_privileges: PackedStringArray = PackedStringArray()
@export var suspend_days: int = 0
@export var confine_days: int = 0
@export var confine_place: String = ""
@export var expel_after: int = 0 # 同一条门规累计触犯次数达到该值即逐出师门，0 表示不逐出


static func from_dict(d: Dictionary) -> SectRuleData:
	var r := SectRuleData.new()
	r.rule_id = str(d.get("id", ""))
	r.label = str(d.get("label", ""))
	r.severity = str(d.get("severity", SEVERITY_MAJOR))
	r.triggers = PackedStringArray(d.get("triggers", []))
	var p: Dictionary = d.get("penalty", {})
	r.loyalty_delta = int(p.get("loyalty", 0))
	r.support_delta = int(p.get("support", 0))
	r.suspend_privileges = PackedStringArray(p.get("suspend", []))
	r.suspend_days = int(p.get("suspend_days", 0))
	r.confine_days = int(p.get("confine_days", 0))
	r.confine_place = str(p.get("confine_place", ""))
	r.expel_after = int(d.get("expel_after", 0))
	return r
