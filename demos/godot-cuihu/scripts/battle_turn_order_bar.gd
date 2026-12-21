class_name TurnOrderBar
extends Control

## 战斗顶部行动顺序条（任务 #3）：从左到右是接下来的行动顺序，第一格是正在行动的单位。
## 头像直接裁精灵表正面第 0 帧的头部（BattleUnit.get_portrait_texture），Nearest 采样保持像素锐利。
## 我方玉青描边，敌方朱红描边，铁臂架招中的单位右上角加一个"架"字角标。

const SLOT_W := 46.0
const SLOT_H := 46.0
const ACTIVE_W := 56.0
const ACTIVE_H := 56.0
const GAP := 6.0
const LABEL_W := 58.0
const MAX_SLOTS := 8
const BAR_W := LABEL_W + ACTIVE_W + (SLOT_W + GAP) * (MAX_SLOTS - 1) + 22.0
const BAR_H := 80.0

const COL_HERO := Color(0.36, 0.86, 0.68)
const COL_ENEMY := Color(0.88, 0.30, 0.24)
const COL_GOLD := Color(1.0, 0.86, 0.46)

var entries: Array[Dictionary] = []
var font: Font


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func get_slot_ids() -> Array[String]:
	var out: Array[String] = []
	for e in entries:
		out.append(str(e["id"]))
	return out


func _draw() -> void:
	if entries.is_empty():
		return
	var f: Font = font if font != null else ThemeDB.fallback_font
	var n := mini(entries.size(), MAX_SLOTS)
	var used_w := LABEL_W + ACTIVE_W + (SLOT_W + GAP) * float(n - 1) + 18.0
	var x0 := (size.x - used_w) * 0.5
	# 底板：半透明墨色长条 + 细金边
	var panel := Rect2(x0, 4.0, used_w, ACTIVE_H + 18.0)
	draw_rect(panel, Color(0.05, 0.07, 0.08, 0.62), true)
	draw_rect(panel, Color(0.74, 0.60, 0.34, 0.55), false, 1.0)
	draw_string(f, Vector2(x0 + 10.0, panel.position.y + 26.0), "行动", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_GOLD)
	draw_string(f, Vector2(x0 + 10.0, panel.position.y + 44.0), "顺序", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COL_GOLD)

	var x := x0 + LABEL_W
	for i in range(n):
		var e: Dictionary = entries[i]
		var first := i == 0
		var w := ACTIVE_W if first else SLOT_W
		var h := ACTIVE_H if first else SLOT_H
		var y := panel.position.y + 6.0 + (ACTIVE_H - h) * 0.5
		var r := Rect2(x, y, w, h)
		var side_col: Color = COL_HERO if bool(e["is_player"]) else COL_ENEMY
		draw_rect(r, Color(0.10, 0.12, 0.13, 0.92), true)
		var tex: Texture2D = e.get("tex")
		if tex != null:
			draw_texture_rect(tex, r.grow(-2.0), false)
		var border_col: Color = COL_GOLD if (first and bool(e["is_active"])) else side_col
		draw_rect(r, border_col, false, 2.5 if first else 1.6)
		if bool(e.get("guard", false)):
			var br := Rect2(r.position.x + r.size.x - 15.0, r.position.y + 1.0, 14.0, 14.0)
			draw_rect(br, Color(0.80, 0.56, 0.24, 0.95), true)
			draw_string(f, Vector2(br.position.x + 1.0, br.position.y + 12.0), "架", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.10, 0.08, 0.06))
		# 名字取最后两个字（"铁臂煞·雷彪" → "雷彪"），放在头像下方
		var nm := str(e["name"])
		var short := nm.substr(maxi(0, nm.length() - 2), 2)
		var name_col: Color = COL_GOLD if first else Color(0.90, 0.90, 0.86)
		draw_string(f, Vector2(r.position.x, panel.position.y + ACTIVE_H + 15.0), short, HORIZONTAL_ALIGNMENT_CENTER, w, 11, name_col)
		x += w + GAP
