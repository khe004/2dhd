class_name SectPanelUI
extends Node

## 看板 #25：门派面板（G 键）。只读展示，不改任何门派状态。
## 数据全部来自 SectManager（规则层）和 SectStoryDirector（内容层），面板里不写任何具体门派。
## 三栏：身份与进境（门忠、支持度、晋升、气运）｜差事与特权｜门规与思过；底栏是门派大事与出师条件。

signal panel_toggled(is_open: bool)

const STATUS_LABELS := {
	"none": "尚未拜入",
	"member": "在籍弟子",
	"graduated": "已出师",
	"betrayed": "叛出师门",
	"expelled": "被逐出师门",
}
const FORTUNE_LABELS := {"neutral": "平稳", "prosper": "昌盛", "decline": "衰落"}
const SEVERITY_LABELS := {"minor": "轻", "major": "重", "death": "死律"}
const GOLD := Color(0.98, 0.88, 0.56)
const INK := "#2b2a24"
const MUTED := "#6f6656"
const OK_HEX := "#3f7a52"
const BAD_HEX := "#9a3a2c"
const WARN_HEX := "#9a6a1c"

var sect_manager: SectManager = null
var director: SectStoryDirector = null
var dq: DialogueQuestManager = null
var player: PlayerController = null
var growth_panel: GrowthPanelUI = null
var is_in_battle_fn: Callable = Callable()

## SectManager 的信号和各自参数个数（只为刷新面板，参数都丢掉）
const SECT_SIGNAL_ARGS := {
	"sect_joined": 1, "sect_left": 2, "rank_changed": 2, "support_changed": 2, "loyalty_changed": 2,
	"rule_violated": 3, "dailies_dispatched": 2, "daily_completed": 3, "fortune_changed": 2,
	"graduated": 1, "betrayed": 2, "atoned": 2, "hunt_ended": 2,
}

var is_open: bool = false
var _signals_bound: bool = false
var shown_sect_id: String = ""

var ui_layer: CanvasLayer
var ui_root: Control
var overlay_bg: ColorRect
var main_panel: PanelContainer
var title_lbl: Label
var status_lbl: Label
var identity_text: RichTextLabel
var loyalty_bar: ProgressBar
var loyalty_lbl: Label
var support_bar: ProgressBar
var support_lbl: Label
var support_cap_mark: ColorRect # 支持度条上被气运挡住的那一段
var tiers_text: RichTextLabel
var duties_text: RichTextLabel
var rules_text: RichTextLabel
var arc_text: RichTextLabel
var footer_lbl: Label


func setup(p_sm: SectManager, p_dir: SectStoryDirector, p_dq: DialogueQuestManager, p_player: PlayerController,
		p_growth: GrowthPanelUI = null, p_in_battle_fn: Callable = Callable()) -> void:
	sect_manager = p_sm
	director = p_dir
	dq = p_dq
	player = p_player
	growth_panel = p_growth
	is_in_battle_fn = p_in_battle_fn
	_build_ui()
	if dq != null and not dq.dialogue_opened.is_connected(_on_dialogue_opened):
		dq.dialogue_opened.connect(_on_dialogue_opened)
	if sect_manager != null and not _signals_bound:
		_signals_bound = true
		var refresh := Callable(self, "_on_data_changed")
		for sig in SECT_SIGNAL_ARGS.keys():
			sect_manager.connect(str(sig), refresh.unbind(int(SECT_SIGNAL_ARGS[sig])))
	if director != null and not director.story_event.is_connected(_on_story_event):
		director.story_event.connect(_on_story_event)


func is_in_battle() -> bool:
	return is_in_battle_fn.is_valid() and bool(is_in_battle_fn.call())


func toggle_panel() -> void:
	set_panel_visible(not is_open)


func set_panel_visible(vis: bool) -> void:
	if vis:
		if is_in_battle():
			return
		if dq != null and dq.is_dialogue_open:
			return
		if dq != null and dq.is_journal_open:
			dq.set_journal_visible(false)
		if growth_panel != null and growth_panel.is_open:
			growth_panel.set_panel_visible(false)
	if vis == is_open:
		return
	is_open = vis
	overlay_bg.visible = vis
	# 关面板时只在没有别的界面占着操作时才放开移动（例如关面板前刚弹出伏击对话）
	if player != null and not is_in_battle() and (vis or not _other_ui_holds_controls()):
		player.controls_locked = vis
	if vis:
		refresh_ui()
	panel_toggled.emit(is_open)


func _other_ui_holds_controls() -> bool:
	if dq != null and (dq.is_dialogue_open or dq.is_journal_open):
		return true
	return growth_panel != null and growth_panel.is_open


func _on_dialogue_opened(_npc_id: String, _dialogue_id: String) -> void:
	if is_open:
		set_panel_visible(false)


func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return false
	var key := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode
	if key == KEY_G:
		if not is_open and (is_in_battle() or (dq != null and dq.is_dialogue_open) or (growth_panel != null and growth_panel.is_open)):
			return false
		toggle_panel()
		return true
	if not is_open:
		return false
	if key == KEY_ESCAPE:
		set_panel_visible(false)
	# 面板开着时吞掉其余按键，免得误触探索操作或同时打开别的面板
	return true


func _on_data_changed() -> void:
	if is_open:
		refresh_ui()


func _on_story_event(_sid: String, _ev: String, _data: Dictionary) -> void:
	_on_data_changed()


# ------------------------------------------------------------------ 选哪个门派来展示

## 在籍门派优先；没有就看曾经有过往来的（出师 / 叛出 / 被逐）；都没有返回空串
func pick_sect() -> String:
	if sect_manager == null:
		return ""
	var active := sect_manager.active_sect_id()
	if active != "":
		return active
	for sid in sect_manager.sect_order:
		if str(sect_manager.get_state(sid).get("status", "none")) != SectManager.STATUS_NONE:
			return sid
	return ""


# ------------------------------------------------------------------ 刷新

func refresh_ui() -> void:
	if main_panel == null or sect_manager == null:
		return
	shown_sect_id = pick_sect()
	if shown_sect_id == "":
		_refresh_unaffiliated()
	else:
		_refresh_sect(shown_sect_id)
	footer_lbl.text = "第 %d 日 ｜ [G / Esc 关闭]" % sect_manager.current_day


func _refresh_unaffiliated() -> void:
	title_lbl.text = "门派 · 江湖散人"
	status_lbl.text = STATUS_LABELS["none"]
	loyalty_bar.value = 0
	loyalty_lbl.text = "门忠 —"
	support_bar.value = 0
	support_lbl.text = "支持度 —"
	support_cap_mark.visible = false
	tiers_text.text = ""
	var lines: Array[String] = ["[color=%s]你尚未拜入任何门派。[/color]" % INK, "", "[b]可拜之门[/b]"]
	for sid in sect_manager.sect_order:
		var s := sect_manager.get_sect(sid)
		var enter := sect_manager.can_enter(sid)
		var tag := "[color=%s]可入山[/color]" % OK_HEX if bool(enter.get("ok", false)) else "[color=%s]%s[/color]" % [BAD_HEX, _join_reason(sid, str(enter.get("reason", "")))]
		lines.append("· %s　%s" % [s.display_name, tag])
	identity_text.text = "\n".join(lines)
	duties_text.text = "[color=%s]拜师之后，执法弟子每日派两件差事。[/color]" % MUTED
	rules_text.text = "[color=%s]散人不受门规约束，但江湖自有公道。[/color]" % MUTED
	arc_text.text = "[color=%s]去山门找守山弟子，通过考核即可拜师。[/color]" % MUTED


func _refresh_sect(sid: String) -> void:
	var s := sect_manager.get_sect(sid)
	var st := sect_manager.get_state(sid)
	var status := str(st.get("status", "none"))
	var member := status == SectManager.STATUS_MEMBER
	title_lbl.text = "门派 · %s" % s.display_name
	status_lbl.text = STATUS_LABELS.get(status, status)

	var loyalty := sect_manager.get_loyalty(sid)
	loyalty_bar.max_value = sect_manager.max_loyalty
	loyalty_bar.value = loyalty
	loyalty_lbl.text = "门忠 %d / %d" % [loyalty, sect_manager.max_loyalty]
	var support := sect_manager.get_support(sid)
	var cap := sect_manager.get_support_cap(sid)
	support_bar.max_value = 100
	support_bar.value = support
	support_lbl.text = "支持度 %d / 100（%s）" % [support, _tier_label(sid)]
	if cap < 100:
		support_lbl.text += "　%s %d" % ["已到气运上限" if support >= cap else "气运上限", cap]
	support_cap_mark.visible = cap < 100
	support_cap_mark.anchor_left = float(cap) / 100.0

	tiers_text.text = "\n".join(_tier_lines(sid))
	identity_text.text = "\n".join(_identity_lines(sid, s, st, status))
	duties_text.text = "\n".join(_duty_lines(sid, s, st, member))
	rules_text.text = "\n".join(_rule_lines(sid, s, st, status))
	arc_text.text = "\n".join(_arc_lines(sid, s, st, status))


func _identity_lines(sid: String, s: SectData, st: Dictionary, status: String) -> Array[String]:
	var out: Array[String] = []
	var rank_label := _rank_label(s, str(st.get("rank", "")))
	if status == SectManager.STATUS_MEMBER:
		out.append("[b]身份[/b]　%s" % rank_label)
	elif status == SectManager.STATUS_GRADUATED:
		out.append("[b]身份[/b]　出师弟子（%s）" % rank_label)
	else:
		out.append("[b]身份[/b]　[color=%s]%s[/color]" % [BAD_HEX, STATUS_LABELS.get(status, status)])
	var master := _master_name(sid)
	if master != "":
		out.append("[b]师父[/b]　%s" % master)
	var fortune := sect_manager.get_fortune(sid)
	var f_hex := OK_HEX if fortune == SectManager.FORTUNE_PROSPER else (BAD_HEX if fortune == SectManager.FORTUNE_DECLINE else INK)
	out.append("[b]气运[/b]　[color=%s]%s[/color]（支持度上限 %d）" % [f_hex, FORTUNE_LABELS.get(fortune, fortune), sect_manager.get_support_cap(sid)])
	if status == SectManager.STATUS_MEMBER:
		var idx := s.rank_index(str(st.get("rank", "")))
		if idx >= 0 and idx + 1 < s.ranks.size():
			var nxt: Dictionary = s.ranks[idx + 1]
			var need_s := int(nxt.get("min_support", 0))
			var need_l := int(nxt.get("min_loyalty", 0))
			out.append("[b]晋升[/b]　%s：支持度 %s · 门忠 %s" % [
				str(nxt.get("label", "")),
				_mark(sect_manager.get_support(sid) >= need_s, str(need_s)),
				_mark(sect_manager.get_loyalty(sid) >= need_l, str(need_l)),
			])
		else:
			out.append("[b]晋升[/b]　[color=%s]已至本门最高位阶[/color]" % MUTED)
	elif status == SectManager.STATUS_BETRAYED:
		if bool(st.get("hunted", false)):
			out.append("[color=%s]执法弟子正在追杀你，可找他赎罪。[/color]" % BAD_HEX)
		else:
			out.append("[color=%s]执法堂已不再追你。[/color]" % MUTED)
	return out


## 支持度档位阶梯：已到的标绿，被气运上限挡住的标灰
func _tier_lines(sid: String) -> Array[String]:
	var out: Array[String] = ["[b]支持度档位[/b]"]
	var sup := sect_manager.get_support(sid)
	var cap := sect_manager.get_support_cap(sid)
	for t in sect_manager.support_tiers:
		var pct := int(t.get("pct", 0))
		var label := str(t.get("label", ""))
		if pct > cap:
			out.append("[color=%s]· %d　%s（气运所限）[/color]" % [MUTED, pct, label])
		elif sup >= pct:
			out.append("[color=%s]· %d　%s　已达[/color]" % [OK_HEX, pct, label])
		else:
			out.append("· %d　%s　[color=%s]还差 %d[/color]" % [pct, label, MUTED, pct - sup])
	var in_sect := str(sect_manager.get_state(sid).get("status", "none")) == SectManager.STATUS_MEMBER
	var cap_hint := _cap_hint(sid, cap) if in_sect else ""
	if cap_hint != "":
		out.append("[color=%s]%s[/color]" % [WARN_HEX, cap_hint])
	return out


## 气运上限从哪来、能不能再提高
func _cap_hint(sid: String, cap: int) -> String:
	match sect_manager.get_fortune(sid):
		SectManager.FORTUNE_NEUTRAL:
			var best := int(sect_manager.support_cap_by_fortune[SectManager.FORTUNE_PROSPER])
			return "办成门派大事、气运昌盛后，上限升到 %d。" % best
		SectManager.FORTUNE_DECLINE:
			return "门派气运衰落，支持度最多到 %d。" % cap
	return ""


func _duty_lines(sid: String, s: SectData, st: Dictionary, member: bool) -> Array[String]:
	var out: Array[String] = ["[b]今日差事[/b]"]
	if not member:
		out.append("[color=%s]不在籍，没有差事。[/color]" % MUTED)
	elif sect_manager.is_confined(sid):
		out.append("[color=%s]思过期间不派差事。[/color]" % WARN_HEX)
	else:
		var today: Array = st.get("dailies_today", [])
		if int(st.get("dispatch_day", -1)) != sect_manager.current_day or today.is_empty():
			out.append("[color=%s]去找执法弟子领今日差事。[/color]" % MUTED)
		else:
			var done: Array = st.get("dailies_done", [])
			for did in today:
				var dd := s.get_daily(str(did))
				var label := dd.label if dd != null else str(did)
				if done.has(did):
					out.append("· %s　[color=%s]已毕[/color]" % [label, OK_HEX])
				elif director != null and director._daily_failed_today(sid, str(did)):
					out.append("· %s　[color=%s]今日已办砸[/color]" % [label, BAD_HEX])
				else:
					out.append("· %s　[color=%s]待办[/color]" % [label, WARN_HEX])
	out.append("")
	out.append("[b]门派特权[/b]")
	if s.privileges.is_empty():
		out.append("[color=%s]本门没有额外特权。[/color]" % MUTED)
	for priv in s.privileges.keys():
		var label := _privilege_label(sid, str(priv))
		var need := int(s.privileges[priv])
		if str(st.get("status", "")) in [SectManager.STATUS_BETRAYED, SectManager.STATUS_EXPELLED]:
			out.append("· %s　[color=%s]已失资格[/color]" % [label, MUTED])
		elif sect_manager.is_suspended(sid, str(priv)):
			var until := int((st.get("suspensions", {}) as Dictionary).get(priv, 0))
			out.append("· %s　[color=%s]停用至第 %d 日[/color]" % [label, BAD_HEX, until])
		elif sect_manager.is_privilege_available(sid, str(priv)):
			out.append("· %s　[color=%s]可用[/color]" % [label, OK_HEX])
		else:
			out.append("· %s　[color=%s]需支持度 %d[/color]" % [label, MUTED, need])
	return out


func _rule_lines(sid: String, s: SectData, st: Dictionary, status: String) -> Array[String]:
	var out: Array[String] = ["[b]门规[/b]"]
	var counts: Dictionary = st.get("offense_counts", {})
	for r in s.rules:
		var n := int(counts.get(r.rule_id, 0))
		var sev := str(SEVERITY_LABELS.get(r.severity, r.severity))
		var line := "· %s［%s］" % [r.label, sev]
		if n > 0:
			var hex := BAD_HEX
			line += "　[color=%s]已犯 %d 次[/color]" % [hex, n]
			if r.expel_after > 0:
				line += "[color=%s]（满 %d 次逐出）[/color]" % [MUTED, r.expel_after]
		out.append(line)
		out.append("　[color=%s]%s[/color]" % [MUTED, _penalty_text(r)])
	if status == SectManager.STATUS_MEMBER and sect_manager.is_confined(sid):
		var left := int(st.get("confined_until", 0)) - sect_manager.current_day
		var place := _confine_place(s)
		out.append("")
		out.append("[color=%s]正在%s思过，还剩 %d 日。[/color]" % [WARN_HEX, place, left])
	return out


func _arc_lines(sid: String, s: SectData, st: Dictionary, status: String) -> Array[String]:
	var out: Array[String] = []
	var title := s.arc_label if s.arc_label != "" else "门派大事"
	out.append("[b]门派大事[/b]　%s　%s" % [title, _arc_progress(sid, s, st)])
	if status == SectManager.STATUS_MEMBER:
		var chk := sect_manager.check_graduation(sid)
		var parts: Array[String] = []
		parts.append(_mark(s.rank_index(str(st.get("rank", ""))) >= s.rank_index(s.graduation_min_rank), _rank_label(s, s.graduation_min_rank)))
		parts.append(_mark(sect_manager.get_support(sid) >= s.graduation_min_support, "支持度 %d" % s.graduation_min_support))
		if s.graduation_requires_arc:
			parts.append(_mark(bool(st.get("arc_resolved", false)), "大事落定"))
		var tail := "[color=%s]可找师父请求出师[/color]" % OK_HEX if bool(chk.get("ok", false)) else ""
		out.append("[b]出师条件[/b]　%s　%s" % ["　".join(parts), tail])
	elif status == SectManager.STATUS_GRADUATED:
		out.append("[b]出师[/b]　[color=%s]已合法出师，本门特权照旧保留。[/color]" % OK_HEX)
	return out


func _arc_progress(sid: String, s: SectData, st: Dictionary) -> String:
	if bool(st.get("arc_resolved", false)):
		var f := sect_manager.get_fortune(sid)
		return "[color=%s]已落定 · %s[/color]" % [OK_HEX if f == SectManager.FORTUNE_PROSPER else BAD_HEX, FORTUNE_LABELS.get(f, f)]
	var stage := SectStoryDirector.ARC_NONE
	var story: Dictionary = {}
	if director != null and director.story.has(sid):
		story = director.get_story(sid)
		stage = int(story.get("arc_stage", 0))
	match stage:
		SectStoryDirector.ARC_INVESTIGATING:
			var total := ((director.content[sid].get("arc", {}) as Dictionary).get("investigation", {}) as Dictionary).get("clues", []) as Array
			return "[color=%s]查案中 · 线索 %d / %d[/color]" % [WARN_HEX, (story.get("clues", []) as Array).size(), total.size()]
		SectStoryDirector.ARC_ARENA:
			var bouts := (director._arena_cfg(sid).get("bouts", []) as Array).size()
			return "[color=%s]擂台 · 已打 %d / %d 场，胜 %d[/color]" % [WARN_HEX, int(story.get("arena_bout", 0)), bouts, int(story.get("arena_wins", 0))]
	if sect_manager.get_state(sid).get("status", "") != SectManager.STATUS_MEMBER:
		return "[color=%s]未参与[/color]" % MUTED
	if bool(sect_manager.can_trigger_arc(sid).get("ok", false)):
		return "[color=%s]可开启，去找执法弟子[/color]" % OK_HEX
	return "[color=%s]未开启（需%s · 支持度 %d）[/color]" % [MUTED, _rank_label(s, s.arc_min_rank), s.arc_min_support]


# ------------------------------------------------------------------ 文字小工具

func _mark(ok: bool, text: String) -> String:
	return "[color=%s]%s%s[/color]" % [OK_HEX if ok else BAD_HEX, "✓" if ok else "✗", text]


func _rank_label(s: SectData, rank_id: String) -> String:
	for rk in s.ranks:
		if str((rk as Dictionary).get("id", "")) == rank_id:
			return str((rk as Dictionary).get("label", rank_id))
	return rank_id if rank_id != "" else "—"


func _tier_label(sid: String) -> String:
	var label := "未入档"
	var unlocked := sect_manager.get_unlocked_tiers(sid)
	for t in sect_manager.support_tiers:
		if unlocked.has(int(t.get("pct", 0))):
			label = str(t.get("label", label))
	return label


func _master_name(sid: String) -> String:
	if director == null or dq == null:
		return ""
	var npc := director._npc_of(sid, "master")
	return str((dq.npcs_by_id.get(npc, {}) as Dictionary).get("name", ""))


func _privilege_label(sid: String, priv: String) -> String:
	if director != null and director.content.has(sid):
		var labels: Dictionary = director.content[sid].get("privilege_labels", {})
		if labels.has(priv):
			return str(labels[priv])
	return priv


func _join_reason(sid: String, reason: String) -> String:
	if director != null and director.content.has(sid):
		var map: Dictionary = director.content[sid].get("join_reason_lines", {})
		if map.has(reason):
			return str(map[reason])
	return "暂不可入山"


func _confine_place(s: SectData) -> String:
	for r in s.rules:
		if r.confine_place != "":
			return r.confine_place
	return "静室"


func _penalty_text(r: SectRuleData) -> String:
	var parts: Array[String] = []
	if r.loyalty_delta != 0:
		parts.append("门忠 %d" % r.loyalty_delta)
	if r.support_delta != 0:
		parts.append("支持度 %d" % r.support_delta)
	if r.suspend_days > 0 and not r.suspend_privileges.is_empty():
		parts.append("停特权 %d 日" % r.suspend_days)
	if r.confine_days > 0:
		parts.append("思过 %d 日" % r.confine_days)
	if r.severity == SectRuleData.SEVERITY_DEATH:
		parts.append("视同叛门")
	return "犯则：" + "，".join(parts) if not parts.is_empty() else ""


# ------------------------------------------------------------------ 界面（与成长面板同一套宣纸墨金）

func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "SectPanelLayer"
	ui_layer.layer = 26
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.name = "SectUIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var th := Theme.new()
	th.default_font = cjk_font
	ui_root.theme = th
	ui_layer.add_child(ui_root)

	overlay_bg = ColorRect.new()
	overlay_bg.name = "SectOverlay"
	overlay_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_bg.color = Color(0.03, 0.05, 0.05, 0.58)
	overlay_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_bg.visible = false
	ui_root.add_child(overlay_bg)

	main_panel = PanelContainer.new()
	main_panel.name = "SectMainPanel"
	main_panel.anchor_left = 0.5
	main_panel.anchor_right = 0.5
	main_panel.anchor_top = 0.5
	main_panel.anchor_bottom = 0.5
	main_panel.offset_left = -490
	main_panel.offset_right = 490
	main_panel.offset_top = -290
	main_panel.offset_bottom = 268
	var outer := _style(Color(0.10, 0.14, 0.14, 0.96), Color(0.82, 0.68, 0.38, 0.95), 2, 6)
	outer.content_margin_left = 12
	outer.content_margin_right = 12
	outer.content_margin_top = 10
	outer.content_margin_bottom = 10
	main_panel.add_theme_stylebox_override("panel", outer)
	overlay_bg.add_child(main_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 7)
	main_panel.add_child(root_v)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root_v.add_child(header)
	title_lbl = Label.new()
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", GOLD)
	header.add_child(title_lbl)
	status_lbl = Label.new()
	status_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_lbl.add_theme_font_size_override("font_size", 12)
	status_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.80))
	header.add_child(status_lbl)
	var close_btn := Button.new()
	close_btn.text = "关闭 [G]"
	close_btn.focus_mode = Control.FOCUS_NONE
	close_btn.add_theme_font_size_override("font_size", 12)
	close_btn.pressed.connect(func(): set_panel_visible(false))
	header.add_child(close_btn)

	var paper := PanelContainer.new()
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var paper_st := _style(Color(0.94, 0.90, 0.82, 0.98), Color(0.62, 0.50, 0.30, 0.85), 1, 4)
	paper_st.content_margin_left = 14
	paper_st.content_margin_right = 14
	paper_st.content_margin_top = 10
	paper_st.content_margin_bottom = 10
	paper.add_theme_stylebox_override("panel", paper_st)
	root_v.add_child(paper)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	paper.add_child(body)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	body.add_child(cols)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	left.add_theme_constant_override("separation", 5)
	cols.add_child(left)
	identity_text = _rich(left, "SectIdentity")
	identity_text.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	left.add_child(gap)
	loyalty_lbl = _small_label(left)
	loyalty_bar = _bar(left, Color(0.55, 0.32, 0.24))
	support_lbl = _small_label(left)
	support_bar = _bar(left, Color(0.28, 0.46, 0.40))
	support_cap_mark = ColorRect.new()
	support_cap_mark.name = "SupportCapMark"
	support_cap_mark.color = Color(0.20, 0.17, 0.13, 0.55)
	support_cap_mark.set_anchors_preset(Control.PRESET_FULL_RECT)
	support_cap_mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
	support_cap_mark.visible = false
	support_bar.add_child(support_cap_mark)
	tiers_text = _rich(left, "SectTiers")

	cols.add_child(_vsep())
	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(250, 0)
	cols.add_child(mid)
	duties_text = _rich(mid, "SectDuties")

	cols.add_child(_vsep())
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	rules_text = _rich(right, "SectRules")

	var hsep := HSeparator.new()
	body.add_child(hsep)
	arc_text = _rich(body, "SectArc")
	arc_text.size_flags_vertical = Control.SIZE_SHRINK_END
	arc_text.custom_minimum_size = Vector2(0, 52)

	footer_lbl = Label.new()
	footer_lbl.add_theme_font_size_override("font_size", 12)
	footer_lbl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.82))
	root_v.add_child(footer_lbl)


func _rich(parent: Control, node_name: String) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.name = node_name
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.size_flags_vertical = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_font_size_override("normal_font_size", 13)
	r.add_theme_font_size_override("bold_font_size", 13)
	r.add_theme_color_override("default_color", Color.html(INK))
	r.add_theme_constant_override("line_separation", 3)
	parent.add_child(r)
	return r


func _small_label(parent: Control) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color.html(INK))
	parent.add_child(l)
	return l


func _bar(parent: Control, fill: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.custom_minimum_size = Vector2(0, 10)
	b.add_theme_stylebox_override("background", _style(Color(0.80, 0.75, 0.66), Color(0.55, 0.45, 0.30), 1, 3))
	b.add_theme_stylebox_override("fill", _style(fill, fill.darkened(0.2), 1, 3))
	parent.add_child(b)
	return b


func _vsep() -> VSeparator:
	var v := VSeparator.new()
	v.add_theme_stylebox_override("separator", _style(Color(0.62, 0.50, 0.30, 0.5), Color(0, 0, 0, 0), 0, 0))
	return v


func _style(bg: Color, border: Color, bw: int, radius: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	return sb
