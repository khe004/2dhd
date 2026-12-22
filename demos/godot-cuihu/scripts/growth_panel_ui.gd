class_name GrowthPanelUI
extends Node

## 宣纸墨金古风角色成长与六脉经脉面板（看板 #10）
## - 物理按键 K 开关（#47 起这里是「武学」，P 和 N 归全屏的人物页、经脉页；武学页做好后替换本面板）
## - 严格遵循 SYSTEMS_PLAN.md 痛点 (f)：任意核心页签同屏关键数值 <= 8 项（本面板每页严格 6 项）
## - 战斗中自动锁定洗点/经脉加点/流派切换，防误操作并清晰提示
## - 适配 1280x720 零溢出、零重叠、零乱码（复用 CuihuHUD.CJK_FONT_NAMES）

signal panel_toggled(is_open: bool)
signal primary_vein_switched(vein_id: String, art_id: String)

const MAX_KEY_METRICS_PER_SCREEN := 8

var game_state: GameStateStore = null
var martial_system: MartialMeridianSystem = null
var player: PlayerController = null
var battle_manager: BattleManager = null
var dialogue_quest_manager: DialogueQuestManager = null
var is_in_battle_fn: Callable = Callable()

var is_open: bool = false
var active_tab: int = 0 # 0 = 侠客·心法, 1 = 六脉·流派
var _hud_hidden_external: bool = false
## 调试开关：默认关闭，仅在新档初始态允许切换出身；显式置 true 时调试期间可随时切换
var debug_allow_origin_switch: bool = false

# UI Nodes
var ui_layer: CanvasLayer
var ui_root: Control
var overlay_bg: ColorRect
var main_panel: PanelContainer
var header_vein_lbl: Label
var tab_btn_hero: Button
var tab_btn_meridian: Button
var battle_lock_banner: PanelContainer
var tab_hero_body: HBoxContainer
var tab_meridian_body: VBoxContainer
var footer_lbl: Label
var toast_lbl: Label

# Tab 0 dynamic containers & metric counters
var hero_identity_lbl: Label
var cycle_origin_btn: Button
var hero_origin_sub_lbl: Label
var hero_calendar_lbl: Label
var hero_metrics_grid: GridContainer
var hero_stance_row: HBoxContainer
var hero_pill_lbl: Label
var hero_vein_guide_lbl: Label
var primary_art_card_box: VBoxContainer
var sub_arts_row: HBoxContainer
var harmony_badge_lbl: Label
var arts_list_box: VBoxContainer

# Tab 1 dynamic containers
var presets_row: HBoxContainer
var meridian_points_lbl: Label
var reset_meridian_btn: Button
var meridians_grid: GridContainer
var derived_metrics_row: HBoxContainer

var _tab0_metric_count: int = 0
var _tab1_metric_count: int = 0
var _status_msg: String = ""


func setup(
	p_game_state: GameStateStore,
	p_martial: MartialMeridianSystem,
	p_player: PlayerController,
	p_battle_manager: BattleManager,
	p_dq: DialogueQuestManager,
	p_in_battle_fn: Callable
) -> void:
	game_state = p_game_state if p_game_state != null else GameStateStore.get_singleton(self)
	martial_system = p_martial
	player = p_player
	battle_manager = p_battle_manager
	dialogue_quest_manager = p_dq
	is_in_battle_fn = p_in_battle_fn

	_build_ui()
	if game_state != null and not game_state.state_changed.is_connected(_on_data_changed):
		game_state.state_changed.connect(_on_data_changed)
	if martial_system != null and not martial_system.growth_changed.is_connected(_on_data_changed):
		martial_system.growth_changed.connect(_on_data_changed)
	refresh_ui()


## 出身切换守卫：仅在新档初始态（未花费武学点、未推进悬赏任务、未获得奖励前）或显式开启 debug_allow_origin_switch 时允许切换
func can_switch_origin() -> bool:
	if is_in_battle():
		return false
	if debug_allow_origin_switch:
		return true
	if game_state == null:
		return false
	if not game_state.is_fresh_origin_state():
		return false
	if dialogue_quest_manager != null and dialogue_quest_manager.has_any_quest_progressed():
		return false
	return true


func is_in_battle() -> bool:
	if is_in_battle_fn.is_valid():
		return bool(is_in_battle_fn.call())
	return battle_manager != null and battle_manager.is_active


func set_hud_visible(vis: bool) -> void:
	_hud_hidden_external = not vis
	if ui_root != null:
		ui_root.visible = vis or is_open


func toggle_panel() -> void:
	set_panel_visible(not is_open)


func set_panel_visible(vis: bool) -> void:
	if vis and dialogue_quest_manager != null:
		if dialogue_quest_manager.is_dialogue_open:
			dialogue_quest_manager.close_dialogue()
		if dialogue_quest_manager.is_journal_open:
			dialogue_quest_manager.set_journal_visible(false)

	is_open = vis
	if overlay_bg != null:
		overlay_bg.visible = vis
	if ui_root != null:
		ui_root.visible = vis or (not _hud_hidden_external)
	if player != null and not is_in_battle():
		player.controls_locked = vis
	if vis:
		_status_msg = ""
		refresh_ui()
	panel_toggled.emit(is_open)


func set_tab(tab_idx: int) -> void:
	active_tab = clampi(tab_idx, 0, 1)
	refresh_ui()


func get_visible_key_metric_count() -> int:
	return _tab0_metric_count if active_tab == 0 else _tab1_metric_count


func _unhandled_input(event: InputEvent) -> void:
	if handle_input(event):
		get_viewport().set_input_as_handled()


func handle_input(event: InputEvent) -> bool:
	if not (event is InputEventKey):
		return false
	var kev := event as InputEventKey
	if not kev.pressed or kev.echo:
		return false
	# 严格使用 physical_keycode（对齐 dialogue_quest_manager.gd 与 player_controller.gd）
	var key := kev.physical_keycode if kev.physical_keycode != KEY_NONE else kev.keycode

	if key == KEY_K:
		if not is_open and dialogue_quest_manager != null and dialogue_quest_manager.is_dialogue_open:
			return false
		toggle_panel()
		return true

	if not is_open:
		return false

	if key == KEY_ESCAPE:
		set_panel_visible(false)
		return true
	if key == KEY_TAB:
		set_tab(1 - active_tab)
		return true
	if key == KEY_LEFT:
		set_tab(0)
		return true
	if key == KEY_RIGHT:
		set_tab(1)
		return true
	# 面板开启时拦截普通按键避免误触发探索技能或交互
	return true


func _on_data_changed() -> void:
	if is_open:
		refresh_ui()


# ------------------------------------------------------------------ 宣纸墨金古风界面构建
func _build_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "GrowthPanelLayer"
	ui_layer.layer = 25
	add_child(ui_layer)

	ui_root = Control.new()
	ui_root.name = "GrowthUIRoot"
	ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var ui_theme := Theme.new()
	ui_theme.default_font = cjk_font
	ui_root.theme = ui_theme
	ui_layer.add_child(ui_root)

	overlay_bg = ColorRect.new()
	overlay_bg.name = "GrowthOverlay"
	overlay_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_bg.color = Color(0.03, 0.05, 0.05, 0.58)
	overlay_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay_bg.visible = false
	ui_root.add_child(overlay_bg)

	# 居中主面板 980x558（1280x720 下四边留白充足，绝不撞底栏与顶栏）
	main_panel = PanelContainer.new()
	main_panel.name = "GrowthMainPanel"
	main_panel.anchor_left = 0.5
	main_panel.anchor_right = 0.5
	main_panel.anchor_top = 0.5
	main_panel.anchor_bottom = 0.5
	main_panel.offset_left = -490
	main_panel.offset_right = 490
	main_panel.offset_top = -290
	main_panel.offset_bottom = 268
	main_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var outer_st := _make_style(Color(0.10, 0.14, 0.14, 0.96), Color(0.82, 0.68, 0.38, 0.95), 2, 6)
	outer_st.content_margin_left = 12
	outer_st.content_margin_right = 12
	outer_st.content_margin_top = 10
	outer_st.content_margin_bottom = 10
	main_panel.add_theme_stylebox_override("panel", outer_st)
	overlay_bg.add_child(main_panel)

	var root_v := VBoxContainer.new()
	root_v.add_theme_constant_override("separation", 7)
	main_panel.add_child(root_v)

	# 顶栏：标题 + 当前主修五脉徽标 + 双页签 + 关闭
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	root_v.add_child(header)

	var title_lbl := Label.new()
	title_lbl.text = "武学 · 心法与流派"
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", Color(0.98, 0.88, 0.56))
	header.add_child(title_lbl)

	header_vein_lbl = Label.new()
	header_vein_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_vein_lbl.add_theme_font_size_override("font_size", 12)
	header_vein_lbl.add_theme_color_override("font_color", Color(0.86, 0.88, 0.80))
	header.add_child(header_vein_lbl)

	tab_btn_hero = _make_tab_btn("侠客 · 心法")
	tab_btn_hero.pressed.connect(func(): set_tab(0))
	header.add_child(tab_btn_hero)

	tab_btn_meridian = _make_tab_btn("六脉 · 流派")
	tab_btn_meridian.pressed.connect(func(): set_tab(1))
	header.add_child(tab_btn_meridian)

	var close_btn := _make_tab_btn("关闭 [K]")
	close_btn.pressed.connect(func(): set_panel_visible(false))
	header.add_child(close_btn)

	# 战斗锁定提示条（平时隐藏）
	battle_lock_banner = PanelContainer.new()
	battle_lock_banner.name = "BattleLockBanner"
	battle_lock_banner.visible = false
	var lock_st := _make_style(Color(0.46, 0.16, 0.14, 0.94), Color(0.92, 0.64, 0.42, 0.92), 1, 4)
	lock_st.content_margin_left = 10
	lock_st.content_margin_right = 10
	lock_st.content_margin_top = 4
	lock_st.content_margin_bottom = 4
	battle_lock_banner.add_theme_stylebox_override("panel", lock_st)
	var lock_lbl := Label.new()
	lock_lbl.text = "【战斗中锁定】非战斗状态方可洗点、调整六脉或切换流派预设，当前仅供查阅。"
	lock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lock_lbl.add_theme_font_size_override("font_size", 12)
	lock_lbl.add_theme_color_override("font_color", Color(0.99, 0.90, 0.78))
	battle_lock_banner.add_child(lock_lbl)
	root_v.add_child(battle_lock_banner)

	# 内层宣纸正文区
	var paper := PanelContainer.new()
	paper.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var paper_st := _make_style(Color(0.94, 0.90, 0.82, 0.98), Color(0.62, 0.50, 0.30, 0.85), 1, 4)
	paper_st.content_margin_left = 12
	paper_st.content_margin_right = 12
	paper_st.content_margin_top = 10
	paper_st.content_margin_bottom = 10
	paper.add_theme_stylebox_override("panel", paper_st)
	root_v.add_child(paper)

	_build_tab0_hero_internals(paper)
	_build_tab1_meridians_presets(paper)

	# 底栏状态提示
	var foot_row := HBoxContainer.new()
	foot_row.add_theme_constant_override("separation", 10)
	root_v.add_child(foot_row)

	footer_lbl = Label.new()
	footer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer_lbl.add_theme_font_size_override("font_size", 12)
	footer_lbl.add_theme_color_override("font_color", Color(0.86, 0.89, 0.82))
	foot_row.add_child(footer_lbl)

	toast_lbl = Label.new()
	toast_lbl.add_theme_font_size_override("font_size", 12)
	toast_lbl.add_theme_color_override("font_color", Color(0.98, 0.84, 0.46))
	foot_row.add_child(toast_lbl)


func _build_tab0_hero_internals(paper: PanelContainer) -> void:
	tab_hero_body = HBoxContainer.new()
	tab_hero_body.name = "TabHeroInternals"
	tab_hero_body.add_theme_constant_override("separation", 12)
	paper.add_child(tab_hero_body)

	# 左栏（368px）：出身、四维、善恶、立场与丹药耐受
	var left_col := VBoxContainer.new()
	left_col.custom_minimum_size = Vector2(368, 0)
	left_col.add_theme_constant_override("separation", 8)
	tab_hero_body.add_child(left_col)

	var id_card := PanelContainer.new()
	var id_st := _make_style(Color(0.89, 0.84, 0.74, 0.96), Color(0.66, 0.56, 0.38, 0.82), 1, 4)
	id_st.content_margin_left = 10
	id_st.content_margin_right = 10
	id_st.content_margin_top = 8
	id_st.content_margin_bottom = 8
	id_card.add_theme_stylebox_override("panel", id_st)
	left_col.add_child(id_card)

	var id_v := VBoxContainer.new()
	id_v.add_theme_constant_override("separation", 4)
	id_card.add_child(id_v)

	var id_top := HBoxContainer.new()
	id_top.add_theme_constant_override("separation", 6)
	id_v.add_child(id_top)

	hero_identity_lbl = Label.new()
	hero_identity_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero_identity_lbl.add_theme_font_size_override("font_size", 15)
	hero_identity_lbl.add_theme_color_override("font_color", Color(0.16, 0.11, 0.08))
	id_top.add_child(hero_identity_lbl)

	cycle_origin_btn = _make_small_btn("切换出身")
	cycle_origin_btn.name = "CycleOriginBtn"
	cycle_origin_btn.pressed.connect(_on_cycle_origin_pressed)
	id_top.add_child(cycle_origin_btn)

	hero_origin_sub_lbl = Label.new()
	hero_origin_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_origin_sub_lbl.add_theme_font_size_override("font_size", 12)
	hero_origin_sub_lbl.add_theme_color_override("font_color", Color(0.32, 0.25, 0.18))
	id_v.add_child(hero_origin_sub_lbl)

	hero_calendar_lbl = Label.new()
	hero_calendar_lbl.add_theme_font_size_override("font_size", 11)
	hero_calendar_lbl.add_theme_color_override("font_color", Color(0.46, 0.34, 0.20))
	id_v.add_child(hero_calendar_lbl)

	# 关键数值 2x3 网格（严格 6 项 <= 8！）
	var met_hdr := Label.new()
	met_hdr.text = "先天四维与江湖声望（核心 6 项）"
	met_hdr.add_theme_font_size_override("font_size", 12)
	met_hdr.add_theme_color_override("font_color", Color(0.50, 0.22, 0.16))
	left_col.add_child(met_hdr)

	hero_metrics_grid = GridContainer.new()
	hero_metrics_grid.columns = 2
	hero_metrics_grid.add_theme_constant_override("h_separation", 8)
	hero_metrics_grid.add_theme_constant_override("v_separation", 6)
	left_col.add_child(hero_metrics_grid)

	# 五大处世立场
	var stance_hdr := Label.new()
	stance_hdr.text = "五大处世立场（影响门派准入与 NPC 印象）"
	stance_hdr.add_theme_font_size_override("font_size", 12)
	stance_hdr.add_theme_color_override("font_color", Color(0.50, 0.22, 0.16))
	left_col.add_child(stance_hdr)

	hero_stance_row = HBoxContainer.new()
	hero_stance_row.add_theme_constant_override("separation", 5)
	left_col.add_child(hero_stance_row)

	# 属性丹耐受防线说明卡
	var pill_card := PanelContainer.new()
	var pst := _make_style(Color(0.89, 0.85, 0.76, 0.95), Color(0.66, 0.56, 0.38, 0.76), 1, 4)
	pst.content_margin_left = 9
	pst.content_margin_right = 9
	pst.content_margin_top = 6
	pst.content_margin_bottom = 6
	pill_card.add_theme_stylebox_override("panel", pst)
	left_col.add_child(pill_card)

	hero_pill_lbl = Label.new()
	hero_pill_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_pill_lbl.add_theme_font_size_override("font_size", 11)
	hero_pill_lbl.add_theme_color_override("font_color", Color(0.28, 0.23, 0.18))
	pill_card.add_child(hero_pill_lbl)

	# 五脉环克速查与装备外观边界说明卡（平衡左右栏视觉节奏，零额外数值过载）
	var guide_card := PanelContainer.new()
	guide_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var gst := _make_style(Color(0.90, 0.86, 0.77, 0.94), Color(0.66, 0.56, 0.38, 0.74), 1, 4)
	gst.content_margin_left = 9
	gst.content_margin_right = 9
	gst.content_margin_top = 7
	gst.content_margin_bottom = 7
	guide_card.add_theme_stylebox_override("panel", gst)
	left_col.add_child(guide_card)

	hero_vein_guide_lbl = Label.new()
	hero_vein_guide_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hero_vein_guide_lbl.add_theme_font_size_override("font_size", 11)
	hero_vein_guide_lbl.add_theme_color_override("font_color", Color(0.26, 0.22, 0.17))
	guide_card.add_child(hero_vein_guide_lbl)

	# 纵向墨线分隔
	var vsep := ColorRect.new()
	vsep.custom_minimum_size = Vector2(1, 0)
	vsep.color = Color(0.68, 0.58, 0.42, 0.65)
	tab_hero_body.add_child(vsep)

	# 右栏：1 主修 + 3 副挂心法 + 已习心法册
	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 7)
	tab_hero_body.add_child(right_col)

	var pri_hdr := Label.new()
	pri_hdr.text = "五脉心法配置（1 主修定五脉斗气 ＋ 3 副挂提供词条与经脉点）"
	pri_hdr.add_theme_font_size_override("font_size", 12)
	pri_hdr.add_theme_color_override("font_color", Color(0.50, 0.22, 0.16))
	right_col.add_child(pri_hdr)

	var pri_card := PanelContainer.new()
	var pr_st := _make_style(Color(0.88, 0.83, 0.72, 0.98), Color(0.70, 0.54, 0.28, 0.90), 1, 4)
	pr_st.content_margin_left = 10
	pr_st.content_margin_right = 10
	pr_st.content_margin_top = 7
	pr_st.content_margin_bottom = 7
	pri_card.add_theme_stylebox_override("panel", pr_st)
	right_col.add_child(pri_card)

	primary_art_card_box = VBoxContainer.new()
	primary_art_card_box.add_theme_constant_override("separation", 4)
	pri_card.add_child(primary_art_card_box)

	var sub_hdr_row := HBoxContainer.new()
	sub_hdr_row.add_theme_constant_override("separation", 8)
	right_col.add_child(sub_hdr_row)

	var sub_hdr := Label.new()
	sub_hdr.text = "副挂槽位（最多 3 槽）"
	sub_hdr.add_theme_font_size_override("font_size", 12)
	sub_hdr.add_theme_color_override("font_color", Color(0.24, 0.20, 0.15))
	sub_hdr_row.add_child(sub_hdr)

	harmony_badge_lbl = Label.new()
	harmony_badge_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	harmony_badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	harmony_badge_lbl.add_theme_font_size_override("font_size", 12)
	sub_hdr_row.add_child(harmony_badge_lbl)

	sub_arts_row = HBoxContainer.new()
	sub_arts_row.add_theme_constant_override("separation", 6)
	right_col.add_child(sub_arts_row)

	var list_hdr := Label.new()
	list_hdr.text = "已习心法册（切换主修即实时变换主角五脉斗气 · 武学点升重转化为经脉点）"
	list_hdr.add_theme_font_size_override("font_size", 11)
	list_hdr.add_theme_color_override("font_color", Color(0.36, 0.30, 0.22))
	right_col.add_child(list_hdr)

	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_col.add_child(sc)

	arts_list_box = VBoxContainer.new()
	arts_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	arts_list_box.add_theme_constant_override("separation", 5)
	sc.add_child(arts_list_box)


func _build_tab1_meridians_presets(paper: PanelContainer) -> void:
	tab_meridian_body = VBoxContainer.new()
	tab_meridian_body.name = "TabMeridiansPresets"
	tab_meridian_body.add_theme_constant_override("separation", 8)
	tab_meridian_body.visible = false
	paper.add_child(tab_meridian_body)

	# 顶部：3 槽一键流派预设
	var pre_hdr := Label.new()
	pre_hdr.text = "三槽一键流派预设（含主副心法 ＋ 6 招技能 ＋ 六脉加点，非战斗 1 键切换）"
	pre_hdr.add_theme_font_size_override("font_size", 12)
	pre_hdr.add_theme_color_override("font_color", Color(0.50, 0.22, 0.16))
	tab_meridian_body.add_child(pre_hdr)

	presets_row = HBoxContainer.new()
	presets_row.add_theme_constant_override("separation", 8)
	tab_meridian_body.add_child(presets_row)

	# 中间控制条：经脉点守恒统计 + 一键无损洗点（0 消耗）
	var ctrl_bar := HBoxContainer.new()
	ctrl_bar.add_theme_constant_override("separation", 10)
	tab_meridian_body.add_child(ctrl_bar)

	meridian_points_lbl = Label.new()
	meridian_points_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meridian_points_lbl.add_theme_font_size_override("font_size", 13)
	meridian_points_lbl.add_theme_color_override("font_color", Color(0.18, 0.14, 0.10))
	ctrl_bar.add_child(meridian_points_lbl)

	reset_meridian_btn = _make_small_btn("一键无损洗点（0 消耗）")
	reset_meridian_btn.pressed.connect(_on_reset_meridians_pressed)
	ctrl_bar.add_child(reset_meridian_btn)

	# 六大经脉 3 列 × 2 行网格
	meridians_grid = GridContainer.new()
	meridians_grid.columns = 3
	meridians_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	meridians_grid.add_theme_constant_override("h_separation", 8)
	meridians_grid.add_theme_constant_override("v_separation", 8)
	tab_meridian_body.add_child(meridians_grid)

	# 底部战斗派生核心 6 项数值条（严格 <= 8 项）
	var derived_panel := PanelContainer.new()
	var dst := _make_style(Color(0.88, 0.83, 0.72, 0.96), Color(0.66, 0.54, 0.34, 0.85), 1, 4)
	dst.content_margin_left = 10
	dst.content_margin_right = 10
	dst.content_margin_top = 6
	dst.content_margin_bottom = 6
	derived_panel.add_theme_stylebox_override("panel", dst)
	tab_meridian_body.add_child(derived_panel)

	derived_metrics_row = HBoxContainer.new()
	derived_metrics_row.add_theme_constant_override("separation", 10)
	derived_panel.add_child(derived_metrics_row)


# ------------------------------------------------------------------ 数据刷新渲染
func refresh_ui() -> void:
	if main_panel == null or game_state == null or martial_system == null:
		return

	var locked := is_in_battle()
	battle_lock_banner.visible = locked
	tab_hero_body.visible = (active_tab == 0)
	tab_meridian_body.visible = (active_tab == 1)

	tab_btn_hero.add_theme_color_override("font_color", Color(0.98, 0.88, 0.50) if active_tab == 0 else Color(0.82, 0.86, 0.84))
	tab_btn_meridian.add_theme_color_override("font_color", Color(0.98, 0.88, 0.50) if active_tab == 1 else Color(0.82, 0.86, 0.84))

	var p_vein := martial_system.get_primary_vein_id()
	var vinfo := martial_system.get_vein_info(p_vein)
	header_vein_lbl.text = "主脉：%s（%s）" % [str(vinfo.get("name", p_vein)), str(vinfo.get("trait", ""))]

	_refresh_tab0(locked)
	_refresh_tab1(locked)

	var earned := martial_system.get_total_meridian_points_earned()
	var avail := martial_system.get_available_meridian_points()
	footer_lbl.text = "武学点 %d ｜ 经脉点 %d / %d ｜ 银两 %d ｜ 精力 %d/%d ｜ [Tab 切页 · K/Esc 关闭]" % [
		martial_system.martial_points,
		avail,
		earned,
		game_state.silver,
		game_state.stamina,
		game_state.max_stamina,
	]
	toast_lbl.text = _status_msg


func _refresh_tab0(locked: bool) -> void:
	var od := game_state.get_origin_data()
	var allow_origin := can_switch_origin()
	if cycle_origin_btn != null:
		cycle_origin_btn.disabled = not allow_origin
		if allow_origin:
			cycle_origin_btn.text = "切换出身[调试]" if debug_allow_origin_switch else "切换出身"
			cycle_origin_btn.tooltip_text = "新档初始态可切换自由出身模板"
		else:
			cycle_origin_btn.text = "出身已定"
			cycle_origin_btn.tooltip_text = "出身仅限开局选定"
	hero_identity_lbl.text = "%s（%s） · %s" % [
		game_state.character_name,
		game_state.get_gender_label(),
		od.display_name if od != null else game_state.origin_id,
	]
	if allow_origin:
		hero_origin_sub_lbl.text = "起行：%s ｜ %s（不限后续入派 · 装备不改外观）" % [
			od.start_town_label if od != null else "",
			od.perk_tag if od != null else "",
		]
	else:
		hero_origin_sub_lbl.text = "起行：%s ｜ 出身仅限开局选定（不限后续入派 · 装备不改外观）" % [
			od.start_town_label if od != null else "",
		]
	hero_calendar_lbl.text = game_state.get_calendar_text()

	# 刷新核心 6 项数值（膂力/悟性/根骨/身法/善恶/学识）
	_clear_children(hero_metrics_grid)
	var mor_tier := game_state.get_morality_tier()
	var metrics: Array[Dictionary] = [
		{"label": "膂力", "val": str(game_state.get_attr("strength")), "col": Color(0.46, 0.22, 0.14)},
		{"label": "悟性", "val": str(game_state.get_attr("comprehension")), "col": Color(0.18, 0.36, 0.52)},
		{"label": "根骨", "val": str(game_state.get_attr("constitution")), "col": Color(0.20, 0.44, 0.28)},
		{"label": "身法", "val": str(game_state.get_attr("agility")), "col": Color(0.42, 0.28, 0.52)},
		{"label": "善恶", "val": "%+d · %s" % [game_state.morality, str(mor_tier["title"])], "col": mor_tier["color"]},
		{"label": "学识", "val": "Lv.%d" % game_state.knowledge_level, "col": Color(0.34, 0.26, 0.16)},
	]
	_tab0_metric_count = metrics.size()
	for m in metrics:
		hero_metrics_grid.add_child(_make_metric_chip(str(m["label"]), str(m["val"]), m["col"]))

	# 五大处世立场按钮
	_clear_children(hero_stance_row)
	for sid in GameStateStore.STANCE_ORDER:
		var lbl := game_state.get_stance_label(sid)
		var is_sel := (game_state.stance_id == sid)
		var btn := _make_small_btn(lbl)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if is_sel:
			var sst := _make_style(Color(0.56, 0.22, 0.17, 0.96), Color(0.94, 0.78, 0.42, 0.98), 2, 4)
			sst.content_margin_left = 6
			sst.content_margin_right = 6
			sst.content_margin_top = 4
			sst.content_margin_bottom = 4
			btn.add_theme_stylebox_override("normal", sst)
			btn.add_theme_color_override("font_color", Color(0.99, 0.94, 0.80))
		var target_sid := sid
		btn.pressed.connect(func():
			game_state.set_stance(target_sid)
			_status_msg = "处世立场已转为「%s」" % game_state.get_stance_label()
			refresh_ui()
		)
		hero_stance_row.add_child(btn)

	# 丹药耐受提示
	hero_pill_lbl.text = "属性丹生涯耐受防线：单种前 5 颗 100%%、6-%d 颗 50%%、满 %d 颗锁定（累计已服 %d 颗）" % [
		game_state.get_pill_career_cap(),
		game_state.get_pill_career_cap(),
		game_state.get_total_pills_consumed(),
	]

	# 五脉环克速查与 5 槽装备简览
	if hero_vein_guide_lbl != null:
		var eq_w := str(game_state.equipment_slots.get("weapon", "未佩"))
		var eq_r := str(game_state.equipment_slots.get("robe", "未佩"))
		var eq_b := str(game_state.equipment_slots.get("boots", "未佩"))
		hero_vein_guide_lbl.text = "五脉四象环克：金刚 → 惊雷 → 玄阴 → 纯阳 → 金刚\n（克制伤 +12%% · 受克减伤 -8%%；归元免疫克制并调和跨脉）\n行囊装备（5 槽不改 2D 纸娃娃外观）：\n兵刃：%s ｜ 衣袍：%s ｜ 履：%s" % [eq_w, eq_r, eq_b]

	# 主修心法卡
	_clear_children(primary_art_card_box)
	var p_art := martial_system.get_primary_art()
	if p_art != null:
		var vinfo := martial_system.get_vein_info(p_art.vein_id)
		var rank := martial_system.get_internal_rank(p_art.art_id)
		var up_cost := martial_system.get_upgrade_cost_internal(p_art.art_id)
		var p_top := HBoxContainer.new()
		p_top.add_theme_constant_override("separation", 8)
		primary_art_card_box.add_child(p_top)

		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(10, 18)
		swatch.color = Color.html(str(vinfo.get("color_hex", "#888888")))
		p_top.add_child(swatch)

		var p_name := Label.new()
		p_name.text = "主修：《%s》 %s · 第 %d/%d 重 · %s" % [
			p_art.display_name,
			p_art.tier_label,
			rank,
			p_art.max_rank,
			str(vinfo.get("name", p_art.vein_id)),
		]
		p_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p_name.add_theme_font_size_override("font_size", 13)
		p_name.add_theme_color_override("font_color", Color(0.16, 0.11, 0.08))
		p_top.add_child(p_name)

		var up_btn := _make_small_btn("升重 (-%d武学点→+%d脉)" % [up_cost, p_art.meridian_pts_per_rank] if up_cost > 0 else "已臻圆满")
		up_btn.disabled = locked or up_cost <= 0 or martial_system.martial_points < up_cost
		var aid_cap := p_art.art_id
		up_btn.pressed.connect(func(): _on_upgrade_internal(aid_cap))
		p_top.add_child(up_btn)

		var p_desc := Label.new()
		p_desc.text = "%s（%s · 实时映射主角 3D 斗气）" % [p_art.passive_summary, str(vinfo.get("trait", ""))]
		p_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		p_desc.add_theme_font_size_override("font_size", 11)
		p_desc.add_theme_color_override("font_color", Color(0.34, 0.27, 0.20))
		primary_art_card_box.add_child(p_desc)

	else:
		var none_l := Label.new()
		none_l.text = "主修：还没学过心法"
		none_l.add_theme_font_size_override("font_size", 13)
		none_l.add_theme_color_override("font_color", Color(0.34, 0.27, 0.20))
		primary_art_card_box.add_child(none_l)

	# 副挂 3 槽 + 归元调和状态
	var harmony := martial_system.compute_internal_harmony()
	harmony_badge_lbl.text = str(harmony["label"])
	var h_status := str(harmony["status"])
	if h_status == "conflict":
		harmony_badge_lbl.add_theme_color_override("font_color", Color(0.70, 0.20, 0.16))
	elif h_status == "harmonized":
		harmony_badge_lbl.add_theme_color_override("font_color", Color(0.16, 0.48, 0.36))
	else:
		harmony_badge_lbl.add_theme_color_override("font_color", Color(0.24, 0.44, 0.32))

	_clear_children(sub_arts_row)
	for slot_i in range(MartialMeridianSystem.MAX_SUB_INTERNALS):
		var slot_card := PanelContainer.new()
		slot_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sc_st := _make_style(Color(0.90, 0.86, 0.77, 0.96), Color(0.66, 0.56, 0.38, 0.80), 1, 4)
		sc_st.content_margin_left = 7
		sc_st.content_margin_right = 7
		sc_st.content_margin_top = 5
		sc_st.content_margin_bottom = 5
		slot_card.add_theme_stylebox_override("panel", sc_st)
		var sv := VBoxContainer.new()
		sv.add_theme_constant_override("separation", 3)
		slot_card.add_child(sv)

		if slot_i < martial_system.sub_internal_ids.size():
			var sub_id: String = martial_system.sub_internal_ids[slot_i]
			var s_art := martial_system.internal_arts_by_id.get(sub_id) as InternalArtData
			var sv_info := martial_system.get_vein_info(s_art.vein_id)
			var sl := Label.new()
			sl.text = "副槽 %d · %s" % [slot_i + 1, s_art.display_name]
			sl.add_theme_font_size_override("font_size", 11)
			sl.add_theme_color_override("font_color", Color(0.18, 0.13, 0.09))
			sv.add_child(sl)

			var sb_row := HBoxContainer.new()
			sb_row.add_theme_constant_override("separation", 4)
			sv.add_child(sb_row)

			var vtag := Label.new()
			vtag.text = "%s·%d重" % [str(sv_info.get("short_name", "")), martial_system.get_internal_rank(sub_id)]
			vtag.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			vtag.add_theme_font_size_override("font_size", 10)
			vtag.add_theme_color_override("font_color", Color.html(str(sv_info.get("color_hex", "#555555"))).darkened(0.18))
			sb_row.add_child(vtag)

			var rm_btn := _make_small_btn("卸下")
			rm_btn.disabled = locked
			var rm_id := sub_id
			rm_btn.pressed.connect(func():
				martial_system.remove_sub_internal(rm_id, is_in_battle())
				_status_msg = "已卸下副挂心法"
				refresh_ui()
			)
			sb_row.add_child(rm_btn)
		else:
			var empty_l := Label.new()
			empty_l.text = "副槽 %d · 空置" % (slot_i + 1)
			empty_l.add_theme_font_size_override("font_size", 11)
			empty_l.add_theme_color_override("font_color", Color(0.48, 0.44, 0.38))
			sv.add_child(empty_l)
			var hint_l := Label.new()
			hint_l.text = "下方心法册可副挂"
			hint_l.add_theme_font_size_override("font_size", 10)
			hint_l.add_theme_color_override("font_color", Color(0.54, 0.48, 0.40))
			sv.add_child(hint_l)

		sub_arts_row.add_child(slot_card)

	# 已习心法册列表
	_clear_children(arts_list_box)
	for aid in martial_system.internal_art_order:
		var rank := martial_system.get_internal_rank(aid)
		if rank <= 0:
			continue
		var art: InternalArtData = martial_system.internal_arts_by_id[aid]
		var vinfo := martial_system.get_vein_info(art.vein_id)
		var is_pri := (martial_system.primary_internal_id == aid)
		var is_sub := martial_system.sub_internal_ids.has(aid)

		var row_card := PanelContainer.new()
		var rc_st := _make_style(
			Color(0.87, 0.82, 0.71, 0.96) if is_pri else Color(0.92, 0.88, 0.79, 0.95),
			Color(0.76, 0.56, 0.24, 0.92) if is_pri else Color(0.70, 0.62, 0.46, 0.72),
			1, 4
		)
		rc_st.content_margin_left = 8
		rc_st.content_margin_right = 8
		rc_st.content_margin_top = 4
		rc_st.content_margin_bottom = 4
		row_card.add_theme_stylebox_override("panel", rc_st)

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row_card.add_child(hb)

		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(8, 16)
		dot.color = Color.html(str(vinfo.get("color_hex", "#777777")))
		hb.add_child(dot)

		var info_l := Label.new()
		info_l.text = "%s（%s·%s·%d重）" % [art.display_name, art.tier_label, str(vinfo.get("short_name", "")), rank]
		info_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_l.add_theme_font_size_override("font_size", 12)
		info_l.add_theme_color_override("font_color", Color(0.16, 0.12, 0.09))
		hb.add_child(info_l)

		var btn_pri := _make_small_btn("主修中" if is_pri else "设主修")
		btn_pri.disabled = locked or is_pri
		var target_aid := aid
		btn_pri.pressed.connect(func(): _on_set_primary_internal(target_aid))
		hb.add_child(btn_pri)

		var btn_sub := _make_small_btn("已副挂" if is_sub else "副挂")
		btn_sub.disabled = locked or is_pri or is_sub or martial_system.sub_internal_ids.size() >= MartialMeridianSystem.MAX_SUB_INTERNALS
		btn_sub.pressed.connect(func():
			var r := martial_system.add_sub_internal(target_aid, is_in_battle())
			if bool(r.get("ok", false)):
				_status_msg = "已副挂《%s》" % art.display_name
			refresh_ui()
		)
		hb.add_child(btn_sub)

		var up_cost := martial_system.get_upgrade_cost_internal(aid)
		var btn_up := _make_small_btn("升重" if up_cost > 0 else "满重")
		btn_up.disabled = locked or up_cost <= 0 or martial_system.martial_points < up_cost
		btn_up.pressed.connect(func(): _on_upgrade_internal(target_aid))
		hb.add_child(btn_up)

		arts_list_box.add_child(row_card)


func _refresh_tab1(locked: bool) -> void:
	# 1. 3 槽一键流派预设
	_clear_children(presets_row)
	for i in range(MartialMeridianSystem.PRESET_SLOT_COUNT):
		var prof: MeridianProfile = martial_system.presets[i] if i < martial_system.presets.size() else null
		var is_act := (martial_system.active_preset_index == i)
		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cst := _make_style(
			Color(0.86, 0.81, 0.69, 0.98) if is_act else Color(0.90, 0.86, 0.77, 0.96),
			Color(0.78, 0.56, 0.24, 0.96) if is_act else Color(0.66, 0.56, 0.38, 0.78),
			2 if is_act else 1, 4
		)
		cst.content_margin_left = 8
		cst.content_margin_right = 8
		cst.content_margin_top = 6
		cst.content_margin_bottom = 6
		card.add_theme_stylebox_override("panel", cst)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 4)
		card.add_child(vb)

		var pname := prof.preset_name if prof != null else ("流派 %d" % (i + 1))
		var p_art := martial_system.internal_arts_by_id.get(prof.primary_internal_id) as InternalArtData if prof != null else null
		var v_lbl := str(martial_system.get_vein_info(p_art.vein_id).get("name", "")) if p_art != null else ""

		var title_l := Label.new()
		title_l.text = pname
		title_l.add_theme_font_size_override("font_size", 12)
		title_l.add_theme_color_override("font_color", Color(0.16, 0.11, 0.08))
		vb.add_child(title_l)

		var sub_l := Label.new()
		sub_l.text = "空槽 · 可存入当前搭配" if p_art == null else "主脉：%s · 副心法 %d" % [v_lbl, prof.sub_internal_ids.size()]
		sub_l.add_theme_font_size_override("font_size", 11)
		sub_l.add_theme_color_override("font_color", Color(0.36, 0.29, 0.20))
		vb.add_child(sub_l)

		var b_row := HBoxContainer.new()
		b_row.add_theme_constant_override("separation", 5)
		vb.add_child(b_row)

		var slot_idx := i
		var btn_apply := _make_small_btn("一键切换")
		btn_apply.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_apply.disabled = locked
		btn_apply.pressed.connect(func(): _on_apply_preset(slot_idx))
		b_row.add_child(btn_apply)

		var btn_save := _make_small_btn("存入当前")
		btn_save.disabled = locked
		btn_save.pressed.connect(func():
			var r := martial_system.save_preset(slot_idx, "", game_state.equipment_slots)
			if bool(r.get("ok", false)):
				_status_msg = "已将当前心法与六脉存入「%s」" % str(r["preset_name"])
			refresh_ui()
		)
		b_row.add_child(btn_save)

		presets_row.add_child(card)

	# 2. 经脉点守恒统计与洗点按钮
	var earned := martial_system.get_total_meridian_points_earned()
	var spent := martial_system.get_meridian_spent_points()
	var avail := martial_system.get_available_meridian_points()
	meridian_points_lbl.text = "六大经脉穴位加点 ｜ 可用经脉点：%d ｜ 已用：%d ｜ 总计：%d（非战斗随时 0 消耗无损洗点）" % [avail, spent, earned]
	reset_meridian_btn.disabled = locked or spent <= 0

	# 3. 六大经脉 2x3 卡片
	_clear_children(meridians_grid)
	for mid in MartialMeridianSystem.MERIDIAN_ORDER:
		var md: Dictionary = martial_system.meridians_by_id.get(mid, {})
		var nodes: Array = md.get("nodes", [])
		var unlocked := martial_system.get_meridian_unlocked_count(mid)
		var nxt := martial_system.get_meridian_next_node(mid)

		var mcard := PanelContainer.new()
		mcard.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var mst := _make_style(Color(0.90, 0.86, 0.77, 0.96), Color(0.66, 0.56, 0.38, 0.82), 1, 4)
		mst.content_margin_left = 9
		mst.content_margin_right = 9
		mst.content_margin_top = 7
		mst.content_margin_bottom = 7
		mcard.add_theme_stylebox_override("panel", mst)

		var mv := VBoxContainer.new()
		mv.add_theme_constant_override("separation", 4)
		mcard.add_child(mv)

		var mh := HBoxContainer.new()
		mv.add_child(mh)

		var mn := Label.new()
		mn.text = "%s · %s" % [str(md.get("name", mid)), str(md.get("focus", ""))]
		mn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mn.add_theme_font_size_override("font_size", 13)
		mn.add_theme_color_override("font_color", Color(0.18, 0.13, 0.09))
		mh.add_child(mn)

		var mc := Label.new()
		mc.text = "%d / %d 穴" % [unlocked, nodes.size()]
		mc.add_theme_font_size_override("font_size", 12)
		mc.add_theme_color_override("font_color", Color(0.54, 0.24, 0.14) if unlocked > 0 else Color(0.45, 0.40, 0.34))
		mh.add_child(mc)

		# 穴位进展示意图（● 已通 / ○ 未通）
		var dots_parts: Array[String] = []
		for ni in range(nodes.size()):
			var nd: Dictionary = nodes[ni]
			var mark := "●" if ni < unlocked else "○"
			dots_parts.append(mark + str(nd.get("name", "")))
		var dots_l := Label.new()
		dots_l.text = " ".join(dots_parts)
		dots_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		dots_l.add_theme_font_size_override("font_size", 11)
		dots_l.add_theme_color_override("font_color", Color(0.24, 0.42, 0.32) if unlocked > 0 else Color(0.42, 0.38, 0.32))
		mv.add_child(dots_l)

		var desc_l := Label.new()
		desc_l.text = _format_meridian_preview(md, nxt)
		desc_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		desc_l.add_theme_font_size_override("font_size", 11)
		desc_l.add_theme_color_override("font_color", Color(0.36, 0.30, 0.22))
		mv.add_child(desc_l)

		var act_row := HBoxContainer.new()
		act_row.add_theme_constant_override("separation", 5)
		mv.add_child(act_row)

		var target_mid := mid
		var add_txt := "已贯通"
		var add_cost := 999
		if not nxt.is_empty():
			add_cost = int(nxt.get("cost", 1))
			add_txt = "通「%s」-%d点" % [str(nxt.get("name", "")), add_cost]
		var btn_add := _make_small_btn(add_txt)
		btn_add.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn_add.disabled = locked or nxt.is_empty() or avail < add_cost
		btn_add.pressed.connect(func():
			var r := martial_system.allocate_meridian_node(target_mid, is_in_battle())
			if bool(r.get("ok", false)):
				_status_msg = "已打通%s·「%s」" % [str(md.get("name", target_mid)), str(r["node_name"])]
			refresh_ui()
		)
		act_row.add_child(btn_add)

		var btn_sub := _make_small_btn("退穴")
		btn_sub.disabled = locked or unlocked <= 0
		btn_sub.pressed.connect(func():
			var r := martial_system.deallocate_meridian_node(target_mid, is_in_battle())
			if bool(r.get("ok", false)):
				_status_msg = "无损退回 %d 经脉点" % int(r["refunded"])
			refresh_ui()
		)
		act_row.add_child(btn_sub)

		meridians_grid.add_child(mcard)

	# 4. 底部派生核心 6 项战斗属性（严格 <= 8 项）
	_clear_children(derived_metrics_row)
	var dstats := martial_system.compute_derived_stats(game_state)
	var derived_items: Array[Dictionary] = [
		{"label": "气血", "val": str(int(dstats["max_hp"])), "col": Color(0.56, 0.20, 0.18)},
		{"label": "真气", "val": str(int(dstats["max_qi"])), "col": Color(0.16, 0.42, 0.56)},
		{"label": "攻击", "val": str(int(dstats["atk"])), "col": Color(0.58, 0.30, 0.12)},
		{"label": "防御", "val": str(int(dstats["def_stat"])), "col": Color(0.24, 0.44, 0.32)},
		{"label": "身速", "val": str(int(dstats["spd"])), "col": Color(0.42, 0.28, 0.54)},
		{"label": "移动", "val": "%d格" % int(dstats["base_move"]), "col": Color(0.24, 0.36, 0.42)},
	]
	_tab1_metric_count = derived_items.size()
	for dm in derived_items:
		var chip := _make_metric_chip(str(dm["label"]), str(dm["val"]), dm["col"])
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		derived_metrics_row.add_child(chip)


# ------------------------------------------------------------------ 交互动作回调
func _on_cycle_origin_pressed() -> void:
	if is_in_battle():
		_status_msg = "战斗中不可切换出身模板"
		refresh_ui()
		return
	if not can_switch_origin():
		_status_msg = "出身仅限开局选定"
		refresh_ui()
		return
	var idx := game_state.origin_order.find(game_state.origin_id)
	var next_id: String = game_state.origin_order[(idx + 1) % game_state.origin_order.size()]
	game_state.apply_origin(next_id, game_state.character_name, game_state.gender)
	var od := game_state.get_origin_data()
	_status_msg = "已切换出身：%s（%s）" % [od.display_name, od.start_town_label]
	refresh_ui()


func _on_set_primary_internal(art_id: String) -> void:
	var res := martial_system.set_primary_internal(art_id, is_in_battle())
	if bool(res.get("ok", false)):
		var vein_id := str(res["vein_id"])
		var vinfo := martial_system.get_vein_info(vein_id)
		_status_msg = "主修切换为「%s」· 斗气同步更新" % str(vinfo.get("name", vein_id))
		primary_vein_switched.emit(vein_id, art_id)
	refresh_ui()


func _on_upgrade_internal(art_id: String) -> void:
	var res := martial_system.upgrade_internal_art(art_id, game_state.knowledge_level)
	if bool(res.get("ok", false)):
		_status_msg = "升至第 %d 重！获得 +%d 经脉点" % [int(res["new_rank"]), int(res["meridian_pts_gained"])]
	else:
		_status_msg = "武学点或学识不足，暂不可升重"
	refresh_ui()


func _on_reset_meridians_pressed() -> void:
	var res := martial_system.reset_all_meridians(is_in_battle())
	if bool(res.get("ok", false)):
		_status_msg = "无损洗点完成！返还 %d 经脉点（0 银两消耗）" % int(res["refunded"])
	else:
		_status_msg = "战斗中禁止洗点！"
	refresh_ui()


func _on_apply_preset(slot_idx: int) -> void:
	var res := martial_system.apply_preset(slot_idx, is_in_battle())
	if bool(res.get("ok", false)):
		var vein_id := str(res["primary_vein"])
		_status_msg = "已一键切换至「%s」" % str(res["preset_name"])
		primary_vein_switched.emit(vein_id, str(res["primary_internal_id"]))
	else:
		_status_msg = "这一槽还没存过搭配" if str(res.get("reason", "")) == "empty_preset" else "战斗中禁止切换流派预设！"
	refresh_ui()


# ------------------------------------------------------------------ UI 控件工具函数
func _clear_children(container: Node) -> void:
	for c in container.get_children():
		c.queue_free()


func _format_meridian_preview(md: Dictionary, nxt: Dictionary) -> String:
	var summary := str(md.get("summary", ""))
	if nxt.is_empty():
		return "%s\n全脉五穴已贯通圆满！" % summary
	var b: Dictionary = nxt.get("bonuses", {})
	var tags: Array[String] = []
	if int(b.get("atk", 0)) > 0:
		tags.append("攻+%d" % int(b["atk"]))
	if int(b.get("def", 0)) > 0:
		tags.append("防+%d" % int(b["def"]))
	if int(b.get("max_hp", 0)) > 0:
		tags.append("血+%d" % int(b["max_hp"]))
	if int(b.get("max_qi", 0)) > 0:
		tags.append("气+%d" % int(b["max_qi"]))
	if int(b.get("spd", 0)) > 0:
		tags.append("速+%d" % int(b["spd"]))
	if int(b.get("base_move", 0)) > 0:
		tags.append("移+%d格" % int(b["base_move"]))
	if float(b.get("crit_rate", 0.0)) > 0.0:
		tags.append("暴+%d%%" % int(round(float(b["crit_rate"]) * 100.0)))
	if float(b.get("dodge_rate", 0.0)) > 0.0:
		tags.append("闪+%d%%" % int(round(float(b["dodge_rate"]) * 100.0)))
	if float(b.get("combo_rate", 0.0)) > 0.0:
		tags.append("连+%d%%" % int(round(float(b["combo_rate"]) * 100.0)))
	if float(b.get("skill_mult_bonus", 0.0)) > 0.0:
		tags.append("外功+%d%%" % int(round(float(b["skill_mult_bonus"]) * 100.0)))
	if float(b.get("front_dr_bonus", 0.0)) > 0.0:
		tags.append("正免+%d%%" % int(round(float(b["front_dr_bonus"]) * 100.0)))
	if float(b.get("qi_cost_reduction", 0.0)) > 0.0:
		tags.append("耗气-%d%%" % int(round(float(b["qi_cost_reduction"]) * 100.0)))
	if int(b.get("crit_atb_bonus", 0)) > 0:
		tags.append("暴击+%d集气" % int(b["crit_atb_bonus"]))
	if int(b.get("kill_atb_refund", 0)) > 0:
		tags.append("击杀返%d集气" % int(b["kill_atb_refund"]))
	var major_tag := "【大穴】" if bool(nxt.get("is_major", false)) else ""
	return "%s\n下穴%s「%s」：%s" % [summary, major_tag, str(nxt.get("name", "")), " · ".join(tags)]


func _make_metric_chip(label_text: String, value_text: String, accent: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var st := _make_style(Color(0.91, 0.87, 0.79, 0.96), Color(0.68, 0.58, 0.40, 0.78), 1, 4)
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", st)

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 6)
	p.add_child(hb)

	var kl := Label.new()
	kl.text = label_text
	kl.add_theme_font_size_override("font_size", 12)
	kl.add_theme_color_override("font_color", Color(0.32, 0.27, 0.21))
	hb.add_child(kl)

	var vl := Label.new()
	vl.text = value_text
	vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	vl.add_theme_font_size_override("font_size", 13)
	vl.add_theme_color_override("font_color", accent)
	hb.add_child(vl)
	return p


func _make_style(bg: Color, border: Color, bw: int = 1, radius: int = 4) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	return sb


func _make_tab_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.90, 0.92, 0.88))
	var sn := _make_style(Color(0.14, 0.19, 0.19, 0.92), Color(0.68, 0.56, 0.34, 0.80), 1, 4)
	sn.content_margin_left = 10
	sn.content_margin_right = 10
	sn.content_margin_top = 4
	sn.content_margin_bottom = 4
	var sh := _make_style(Color(0.22, 0.28, 0.26, 0.96), Color(0.94, 0.78, 0.42, 0.96), 1, 4)
	sh.content_margin_left = 10
	sh.content_margin_right = 10
	sh.content_margin_top = 4
	sh.content_margin_bottom = 4
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	return b


func _make_small_btn(label_text: String) -> Button:
	var b := Button.new()
	b.text = label_text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_filter = Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", Color(0.95, 0.92, 0.82))
	b.add_theme_color_override("font_disabled_color", Color(0.58, 0.56, 0.52))
	var sn := _make_style(Color(0.18, 0.23, 0.22, 0.92), Color(0.66, 0.54, 0.32, 0.82), 1, 3)
	sn.content_margin_left = 7
	sn.content_margin_right = 7
	sn.content_margin_top = 3
	sn.content_margin_bottom = 3
	var sh := _make_style(Color(0.26, 0.33, 0.30, 0.96), Color(0.92, 0.76, 0.42, 0.96), 1, 3)
	sh.content_margin_left = 7
	sh.content_margin_right = 7
	sh.content_margin_top = 3
	sh.content_margin_bottom = 3
	var sd := _make_style(Color(0.76, 0.72, 0.65, 0.78), Color(0.60, 0.56, 0.48, 0.55), 1, 3)
	sd.content_margin_left = 7
	sd.content_margin_right = 7
	sd.content_margin_top = 3
	sd.content_margin_bottom = 3
	b.add_theme_stylebox_override("normal", sn)
	b.add_theme_stylebox_override("hover", sh)
	b.add_theme_stylebox_override("pressed", sh)
	b.add_theme_stylebox_override("disabled", sd)
	return b
