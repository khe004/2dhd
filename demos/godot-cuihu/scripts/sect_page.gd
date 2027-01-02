class_name SectPage
extends InkPage

## 门派页（G）。只读：左边身份、今日差事、特权，中间一座山按声望五档往上爬，右边门派大事、出师条件、门规。
## 数据全部来自 SectManager（规则层）和 SectStoryDirector（内容层），页面里不写任何具体门派。

const STATUS_LABELS := {
	"none": "尚未拜入", "member": "在籍弟子", "graduated": "已出师", "betrayed": "叛出师门", "expelled": "被逐出师门",
}
const FORTUNE_LABELS := {"neutral": "平稳", "prosper": "昌盛", "decline": "衰落"}
const OK := Color("a9cf98")
const BAD := Color("f09a7c")
const WARN := Color("f3d98f")
const MUTED := Color("a9a496")

## SectManager 的信号和各自参数个数（只为刷新页面、标记存档，参数都丢掉）
const SECT_SIGNAL_ARGS := {
	"sect_joined": 1, "sect_left": 2, "rank_changed": 2, "renown_changed": 2,
	"rule_violated": 3, "dailies_dispatched": 2, "daily_completed": 3, "fortune_changed": 2,
	"graduated": 1, "betrayed": 2, "atoned": 2, "hunt_ended": 2,
}
const MOUNT := Rect2(500, 142, 900, 900)
## 山路上的五个平台和山脚起点，占山图的比例；换山图要对着改
const PEAKS: Array[Vector2] = [Vector2(0.41, 0.765), Vector2(0.64, 0.625), Vector2(0.42, 0.505), Vector2(0.605, 0.383), Vector2(0.41, 0.268)]
const FOOT := Vector2(0.27, 0.9)

var sects: SectManager
var director: SectStoryDirector
var dq: DialogueQuestManager
var shown_sect_id: String = ""


func setup(sm: SectManager, dir: SectStoryDirector, p_dq: DialogueQuestManager) -> void:
	sects = sm
	director = dir
	dq = p_dq


func _page_title() -> String:
	return "门派"


## 在籍门派优先；没有就看曾经有过往来的（出师、叛出、被逐）；都没有返回空串
func pick_sect() -> String:
	var active := sects.active_sect_id()
	if active != "":
		return active
	for sid in sects.sect_order:
		if str(sects.get_state(sid).get("status", "none")) != SectManager.STATUS_NONE:
			return sid
	return ""


func _fill(root: Control) -> void:
	shown_sect_id = pick_sect()
	if shown_sect_id == "":
		_fill_unaffiliated(root)
		return
	var sid := shown_sect_id
	var s := sects.get_sect(sid)
	var st := sects.get_state(sid)
	var status := str(st.get("status", "none"))
	_fill_mountain(root, sid, status)
	InkUI.vertical_label(root, s.display_name, 526, 176, 88, InkUI.INK)
	InkUI.seal(root, _rank_label(s, str(st.get("rank", ""))) if status == SectManager.STATUS_MEMBER else str(STATUS_LABELS.get(status, status)), 644, 178, 28, true)
	_fill_left(left_panel(root), sid, s, st, status)
	var r := right_panel(root)
	for host in director.content_order: # 出了师的人，眼下在哪一派做客
		if director.guest.is_guest(host):
			_fill_guest(r, host)
			return
	_fill_right(r, sid, s, st, status)


# ------------------------------------------------------------------ 散人

func _fill_unaffiliated(root: Control) -> void:
	InkUI.image(root, "ink/sect_mountain", InkUI.rect(MOUNT.position.x, MOUNT.position.y, MOUNT.size.x, MOUNT.size.y))
	InkUI.vertical_label(root, "江湖散人", 556, 176, 88, InkUI.INK)
	var l := left_panel(root)
	heading(l, "可拜之门", 0)
	var y := 72.0
	for sid in sects.sect_order:
		var known := director.content.has(sid) # 还没做内容的门派，山门去不了
		var enter := sects.can_enter(sid)
		var ok := known and bool(enter.get("ok", false))
		InkUI.label(l, sects.get_sect(sid).display_name, InkUI.rect(0, y, 240, 52), 32)
		InkUI.label(l, "可入山" if ok else (_join_reason(sid, str(enter.get("reason", ""))) if known else "山门还没寻到"), InkUI.rect(160, y, 260, 52), 26, OK if ok else (BAD if known else MUTED), false, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 60.0
	var r := right_panel(root)
	for sid in director.content_order:
		if director.guest.is_guest(sid):
			_fill_guest(r, sid)
			return
	heading(r, "怎么拜师", 0)
	y = InkUI.paragraph(r, "你还没有拜入任何门派。去山门走一趟，过了考核就能拜师。", 0, 68, 456, 29, Color("d5cfbf"))
	InkUI.rule(r, 0, y + 24, 460)
	heading(r, "拜师以后", y + 46)
	InkUI.paragraph(r, "每月有两件差事可做，攒够声望就能升位阶、学本门武功。散人不受门规约束，江湖自有公道。", 0, y + 114, 456, 29, Color("d5cfbf"))


## 在哪一派做客：交情怎么样，能学什么、还差什么
func _fill_guest(r: Control, sid: String) -> void:
	var g := director.guest
	heading(r, "在%s做客" % sects.get_sect(sid).display_name, 0)
	InkUI.label(r, "客卿" if g.check_word(sid, "keqing") else "客人" if g.has_master() else "散人", InkUI.rect(0, 64, 200, 44), 29, InkUI.GOLD)
	InkUI.label(r, "声望 %d / %d" % [int(g.state(sid)["renown"]), g.renown_cap(sid)], InkUI.rect(160, 64, 300, 44), 29, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT)
	InkUI.rule(r, 0, 120, 460)
	var y := 136.0
	for row: Array in g.art_rows(sid):
		InkUI.label(r, str(row[0]), InkUI.rect(0, y, 220, 44), 28)
		InkUI.label(r, str(row[1]), InkUI.rect(180, y, 280, 44), 25, OK if bool(row[2]) else MUTED, false, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 50.0
	InkUI.paragraph(r, "每个月能帮两件忙。想学武功，先打赢教的人。", 0, y + 14, 456, 26, Color("d5cfbf"))


# ------------------------------------------------------------------ 山路：声望

func _peak(i: int) -> Vector2:
	return MOUNT.position + (FOOT if i < 0 else PEAKS[mini(i, PEAKS.size() - 1)]) * MOUNT.size


func _fill_mountain(root: Control, sid: String, status: String) -> void:
	InkUI.image(root, "ink/sect_mountain", InkUI.rect(MOUNT.position.x, MOUNT.position.y, MOUNT.size.x, MOUNT.size.y))
	var ren := sects.get_renown(sid)
	var cap := sects.get_renown_cap(sid)
	var tiers := sects.renown_tiers
	var nxt := -1
	for i in range(tiers.size()):
		if ren < int(tiers[i]["pct"]):
			nxt = i
			break
	for i in range(tiers.size()):
		var pct := int(tiers[i]["pct"])
		var p := _peak(i)
		var got := ren >= pct
		var col := Color("ffe08a") if got else (Color.WHITE if i == nxt else Color("b9b4a6"))
		var b := InkUI.hit_area(root, InkUI.rect(p.x - 42, p.y - 42, 84, 84), func() -> void: pass)
		b.mouse_default_cursor_shape = Control.CURSOR_HELP
		var f := InkUI.diamond(b, InkUI.rect(0, 0, 84, 84))
		if got or i == nxt:
			f.modulate = InkUI.FRAME_ON
		InkUI.label(b, str(pct), InkUI.rect(0, 0, 84, 82), 32, col, true, HORIZONTAL_ALIGNMENT_CENTER)
		var perk := _perk_text(sid, pct, str(tiers[i].get("label", "")))
		var head := perk.get_slice("：", 0).get_slice("，", 0)
		var sub := perk.substr(head.length() + 1)
		if pct > cap:
			sub = "气运昌盛才能到" if sects.get_fortune(sid) == SectManager.FORTUNE_NEUTRAL else "气运所限"
		b.tooltip_text = perk
		var right := i % 2 == 1
		var align := HORIZONTAL_ALIGNMENT_LEFT if right else HORIZONTAL_ALIGNMENT_RIGHT
		var x := p.x + 54 if right else p.x - 54 - 300
		InkUI.label(root, head, InkUI.rect(x, p.y - (44 if sub != "" else 24), 300, 48), 36, col, true, align, 10)
		if sub != "":
			InkUI.label(root, sub, InkUI.rect(x, p.y + 2, 300, 36), 24, InkUI.PAPER, false, align, 9)
	if status != SectManager.STATUS_MEMBER and status != SectManager.STATUS_GRADUATED:
		return
	var at := runner_at(ren)
	InkUI.glow(root, InkUI.rect(at.x - 70, at.y - 110, 140, 140), Color(1.0, 0.92, 0.66, 0.55))
	var man := InkUI.image(root, "silhouettes/dai", InkUI.rect(at.x - 52, at.y - 98, 104, 104))
	man.name = "Runner"
	InkUI.label(root, "声望", InkUI.rect(760, 990, 120, 50), 28, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_RIGHT, 9)
	InkUI.label(root, str(ren), InkUI.rect(888, 982, 80, 60), 42, InkUI.BRIGHT_GOLD, false, HORIZONTAL_ALIGNMENT_LEFT, 9)
	InkUI.label(root, next_text(sid), InkUI.rect(960, 990, 400, 50), 28, InkUI.PAPER, false, HORIZONTAL_ALIGNMENT_LEFT, 9)


## 小人在山路上的位置：每两档之间按声望走直线
func runner_at(ren: int) -> Vector2:
	var tiers := sects.renown_tiers
	var from_pct := 0
	for i in range(tiers.size()):
		var pct := int(tiers[i]["pct"])
		if ren < pct:
			return _peak(i - 1).lerp(_peak(i), float(ren - from_pct) / float(pct - from_pct))
		from_pct = pct
	return _peak(tiers.size() - 1)


func next_text(sid: String) -> String:
	var ren := sects.get_renown(sid)
	var cap := sects.get_renown_cap(sid)
	if ren >= cap and cap < 100:
		return "已到气运上限 %d" % cap
	if str(sects.get_state(sid).get("status", "")) != SectManager.STATUS_MEMBER:
		return ""
	var nxt := sects.get_next_rank(sid)
	if nxt.is_empty():
		return "已是本门最高位阶"
	var gap := int(nxt.get("min_renown", 0)) - ren
	return "再攒 %d 点升%s" % [gap, str(nxt.get("label", "")).trim_suffix("弟子")] if gap > 0 else "可升%s，去见师父" % str(nxt.get("label", "")).trim_suffix("弟子")


## 这一档实际给的东西，写在门派内容里；没写就用档位名
func _perk_text(sid: String, pct: int, fallback: String) -> String:
	if director.content.has(sid):
		return str((director.content[sid].get("renown_perks", {}) as Dictionary).get(str(pct), fallback))
	return fallback


# ------------------------------------------------------------------ 左：身份、差事、特权

func _fill_left(l: Control, sid: String, s: SectData, st: Dictionary, status: String) -> void:
	var fortune := sects.get_fortune(sid)
	heading(l, "身份", 0)
	var rows: Array[Array] = [["位阶", _rank_label(s, str(st.get("rank", ""))), InkUI.PAPER]]
	if status == SectManager.STATUS_GRADUATED:
		rows[0][1] = "出师弟子"
	elif status != SectManager.STATUS_MEMBER:
		rows[0] = ["位阶", str(STATUS_LABELS.get(status, status)), BAD]
	rows.append(["师父", _master_name(sid), InkUI.PAPER])
	rows.append(["气运", str(FORTUNE_LABELS.get(fortune, fortune)), OK if fortune == SectManager.FORTUNE_PROSPER else (BAD if fortune == SectManager.FORTUNE_DECLINE else InkUI.PAPER)])
	var y := 66.0
	for row in rows:
		InkUI.label(l, str(row[0]), InkUI.rect(0, y, 80, 46), 28, InkUI.GOLD)
		InkUI.label(l, str(row[1]), InkUI.rect(84, y, 336, 46), 28, row[2])
		y += 46.0
	InkUI.rule(l, 0, y + 18, 420)
	y += 38.0
	heading(l, "本月差事", y)
	y = _duties(l, sid, s, st, status, y + 68)
	InkUI.rule(l, 0, y + 14, 420)
	y += 34.0
	heading(l, "门派特权", y)
	y += 66.0
	if s.privileges.is_empty():
		InkUI.label(l, "本门没有额外特权", InkUI.rect(0, y, 420, 46), 27, MUTED)
	for priv: String in s.privileges:
		var text := "声望 %d" % int(s.privileges[priv])
		var col := MUTED
		if status == SectManager.STATUS_BETRAYED or status == SectManager.STATUS_EXPELLED:
			text = "已失资格"
		elif sects.is_suspended(sid, priv):
			text = "还停%s" % SectManager.months_text(int((st.get("suspensions", {}) as Dictionary).get(priv, 0)) - sects.current_day)
			col = BAD
		elif sects.is_privilege_available(sid, priv):
			text = "可用"
			col = OK
		InkUI.label(l, _privilege_label(sid, priv), InkUI.rect(0, y, 240, 48), 29)
		InkUI.label(l, text, InkUI.rect(200, y, 220, 48), 27, col, false, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 50.0


func _duties(l: Control, sid: String, s: SectData, st: Dictionary, status: String, y: float) -> float:
	if status == SectManager.STATUS_BETRAYED:
		return InkUI.paragraph(l, "执法弟子正在追杀你，可找他赎罪。" if bool(st.get("hunted", false)) else "执法堂已不再追你。", 0, y, 420, 28, BAD if bool(st.get("hunted", false)) else MUTED)
	if status != SectManager.STATUS_MEMBER:
		return InkUI.paragraph(l, "不在籍，没有差事。", 0, y, 420, 28, MUTED)
	if sects.is_confined(sid):
		var left := int(st.get("confined_until", 0)) - sects.current_day
		return InkUI.paragraph(l, "正在%s思过，还剩%s，不派差事。" % [_confine_place(s), SectManager.months_text(left)], 0, y, 420, 28, WARN)
	var today: Array = st.get("dailies_today", [])
	if not sects.in_this_month(int(st.get("dispatch_day", -1))) or today.is_empty():
		if director._arc_running(sid): # 大典跨了月，派差的人不在
			return InkUI.paragraph(l, "大典期间停办差事。", 0, y, 420, 28, MUTED)
		return InkUI.paragraph(l, "去找执法弟子领这个月的差事。", 0, y, 420, 28, WARN)
	var done: Array = st.get("dailies_done", [])
	var open := director._undone_dailies(sid)
	for did: String in today:
		var dd := s.get_daily(did)
		var note := "已办完"
		var col := OK
		var art := "icons/node_open"
		if not done.has(did):
			if director._daily_failed_today(sid, did):
				note = "这个月办砸了"
				col = BAD
				art = "icons/node_locked"
			elif not open.has(did):
				note = "大典期间停办" if director._arc_running(sid) else ("先办完手上那件" if director._dailies_left(sid) > 0 else "这个月不用办了")
				col = MUTED
				art = "icons/node_locked"
			else:
				var place := director.daily_place(sid, did)
				note = "待办" if place == "" else "去" + place
				col = WARN
				art = "icons/node_next"
		InkUI.image(l, art, InkUI.rect(0, y + 20, 42, 42))
		InkUI.label(l, dd.label if dd != null else did, InkUI.rect(58, y, 362, 46), 31, MUTED if done.has(did) else InkUI.PAPER)
		InkUI.label(l, note, InkUI.rect(58, y + 42, 362, 34), 23, col)
		y += 84.0
	return y


# ------------------------------------------------------------------ 右：大事、出师、门规

func _fill_right(r: Control, sid: String, s: SectData, st: Dictionary, status: String) -> void:
	heading(r, "门派大事", 0)
	var y := InkUI.paragraph(r, s.arc_label if s.arc_label != "" else "近来无事", 0, 66, 456, 31)
	var arc := _arc_progress(sid, s, st)
	y = InkUI.paragraph(r, str(arc[0]), 0, y + 8, 456, 25, arc[1])
	InkUI.rule(r, 0, y + 20, 460)
	y += 40.0
	heading(r, "出师", y)
	y += 66.0
	if status == SectManager.STATUS_GRADUATED:
		y = InkUI.paragraph(r, "已合法出师，本门特权照旧保留。", 0, y, 456, 28, OK)
	elif status == SectManager.STATUS_MEMBER:
		var checks: Array[Array] = [
			["升为" + _rank_label(s, s.graduation_min_rank), s.rank_index(str(st.get("rank", ""))) >= s.rank_index(s.graduation_min_rank)],
			["声望到 %d" % s.graduation_min_renown, sects.get_renown(sid) >= s.graduation_min_renown],
		]
		if s.graduation_requires_arc:
			checks.append(["办完门派大事", bool(st.get("arc_resolved", false))])
		if s.graduation_art != "":
			checks.append(["%s练到%s重" % [director.martial.display_name_of(s.graduation_art), SectStoryDirector._num(s.graduation_art_rank)], sects.graduation_art_ready(sid)])
		for c in checks:
			InkUI.image(r, "icons/node_open" if c[1] else "icons/node_locked", InkUI.rect(0, y + 8, 32, 32))
			InkUI.label(r, str(c[0]), InkUI.rect(46, y, 410, 48), 28, InkUI.PAPER if c[1] else InkUI.DIM)
			y += 48.0
		if bool(sects.check_graduation(sid).get("ok", false)):
			InkUI.label(r, "可以找师父请求出师", InkUI.rect(0, y, 456, 44), 26, OK)
			y += 44.0
	else:
		y = InkUI.paragraph(r, "已无缘出师。", 0, y, 456, 28, MUTED)
	InkUI.rule(r, 0, y + 18, 460)
	y += 38.0
	heading(r, "门规", y)
	y += 66.0
	var counts: Dictionary = st.get("offense_counts", {})
	for rule: SectRuleData in s.rules:
		var n := int(counts.get(rule.rule_id, 0))
		y = InkUI.paragraph(r, rule.label, 0, y, 456, 29)
		var line := "犯了：" + _penalty_text(rule)
		if n > 0:
			line = "已犯 %d 次" % n + ("，满 %d 次逐出" % rule.expel_after if rule.expel_after > 0 else "")
		y = InkUI.paragraph(r, line, 0, y + 2, 456, 23, BAD if n > 0 else Color("d0a08e")) + 14


func _arc_progress(sid: String, s: SectData, st: Dictionary) -> Array:
	if bool(st.get("arc_resolved", false)):
		var f := sects.get_fortune(sid)
		return ["已落定，门派气运%s" % FORTUNE_LABELS.get(f, f), OK if f == SectManager.FORTUNE_PROSPER else BAD]
	var story: Dictionary = director.get_story(sid) if director.story.has(sid) else {}
	match int(story.get("arc_stage", SectStoryDirector.ARC_NONE)):
		SectStoryDirector.ARC_PREP:
			return ["已经登册，次日早上开擂", WARN]
		SectStoryDirector.ARC_VERDICT:
			return ["擂台打完，胜 %d 场，等着当堂对质" % int(story.get("arena_wins", 0)), WARN]
		SectStoryDirector.ARC_ARENA:
			var bouts := (director._arena_cfg(sid).get("bouts", []) as Array).size()
			return ["擂台已打 %d / %d 场，胜 %d 场" % [int(story.get("arena_bout", 0)), bouts, int(story.get("arena_wins", 0))], WARN]
	if str(st.get("status", "")) != SectManager.STATUS_MEMBER:
		return ["没有参与", MUTED]
	if director.can_sign_up(sid):
		return ["可以开启，去找执法弟子", OK]
	if sects.can_trigger_arc(sid)["ok"]:
		return ["声望已够，歇一夜再去登册", WARN]
	if sects.can_trigger_arc(sid)["reason"] == "too_soon":
		return ["声望已够，入门满%s才办" % SectManager.months_text(s.arc_min_months * SectManager.DAYS_PER_MONTH), MUTED]
	return ["%s、声望 %d 才能开启" % [_rank_label(s, s.arc_min_rank), s.arc_min_renown], MUTED]


# ------------------------------------------------------------------ 文字小工具

func _rank_label(s: SectData, rank_id: String) -> String:
	for rk: Dictionary in s.ranks:
		if str(rk.get("id", "")) == rank_id:
			return str(rk.get("label", rank_id))
	return "无"


func _master_name(sid: String) -> String:
	return str((dq.npcs_by_id.get(director._npc_of(sid, "master"), {}) as Dictionary).get("name", "无"))


func _privilege_label(sid: String, priv: String) -> String:
	if director.content.has(sid):
		return str((director.content[sid].get("privilege_labels", {}) as Dictionary).get(priv, priv))
	return priv


func _join_reason(sid: String, reason: String) -> String:
	if director.content.has(sid):
		return str((director.content[sid].get("join_reason_lines", {}) as Dictionary).get(reason, "暂不可入山"))
	return "暂不可入山"


func _confine_place(s: SectData) -> String:
	for r: SectRuleData in s.rules:
		if r.confine_place != "":
			return r.confine_place
	return "静室"


func _penalty_text(r: SectRuleData) -> String:
	var parts := PackedStringArray()
	if r.renown_delta != 0:
		parts.append("声望 %d" % r.renown_delta)
	if r.suspend_days > 0 and not r.suspend_privileges.is_empty():
		parts.append("停特权%s" % SectManager.months_text(r.suspend_days))
	if r.confine_days > 0:
		parts.append("思过%s" % SectManager.months_text(r.confine_days))
	if r.severity == SectRuleData.SEVERITY_DEATH:
		parts.append("视同叛门")
	return "，".join(parts)
