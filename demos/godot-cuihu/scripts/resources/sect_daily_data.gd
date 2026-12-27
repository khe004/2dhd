class_name SectDailyData
extends Resource

## 一类师门日常（看板 #11）。具体的任务步骤、对话和战斗由门派内容任务（如 #15）接到 quests.json，
## 这里只描述派发与结算：完成后加多少声望和公共奖励。

@export var daily_id: String = ""
@export var label: String = ""
@export var kind: String = "" # gather / spar / errand / escort ... 只做分类标签
@export var min_rank: String = "" # 空表示任何在籍弟子都能领
@export var walk: bool = false # 要出门走一趟的，每个月至少派一件
@export var renown_gain: int = 0
@export var silver: int = 0
@export var martial_points: int = 0
@export var study: int = 0 # 读书的次数，和书院诵读一次一样算，攒够了涨学识
@export var quest_id: String = "" # 可选：对应 quests.json 里的任务


static func from_dict(d: Dictionary) -> SectDailyData:
	var r := SectDailyData.new()
	r.daily_id = str(d.get("id", ""))
	r.label = str(d.get("label", ""))
	r.kind = str(d.get("kind", ""))
	r.min_rank = str(d.get("min_rank", ""))
	r.walk = bool(d.get("walk", false))
	r.renown_gain = int(d.get("renown", 0))
	r.silver = int(d.get("silver", 0))
	r.martial_points = int(d.get("martial_points", 0))
	r.study = int(d.get("study", 0))
	r.quest_id = str(d.get("quest_id", ""))
	return r
