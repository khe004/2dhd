class_name LuoyangPoints
extends CanvasLayer

## 洛阳街面上的交互点：走近出 [E] 提示，按 E 在屏幕下方说一句话；客栈、书院、武馆还能按 [1] 直接进门。
## 挂在 region_luoyang_city.gd 下面，坐标是整张洛阳图里的位置，列表见 docs/LUOYANG_MAP.md 第 3 节。
## 出城口和三扇门的传送点写在 data/world_regions.json。

signal triggered(point_id: String)
signal enter_requested(region_id: String, spawn_id: String)

const POINTS := [
	# 中央广场。能进去的三处站在台阶下说话，走到门口才是推门
	{"id": "inn", "label": "洛水客栈", "verb": "打尖住店", "pos": Vector3(-20.0, 0.0, -3.3), "radius": 1.6},
	{"id": "shuyuan", "label": "洛邑书院", "verb": "读书识字", "pos": Vector3(-9.0, 0.0, -3.9), "radius": 1.6},
	{"id": "wuguan", "label": "中州武馆", "verb": "拜师学艺", "pos": Vector3(13.2, 0.0, -3.5), "radius": 1.6},
	{"id": "notice_board", "label": "布告栏", "verb": "查看布告", "pos": Vector3(5.7, 0.0, -3.8), "radius": 1.3},
	# 北街
	{"id": "cloth_shop", "label": "织锦布庄", "verb": "挑选绸缎", "pos": Vector3(-34.0, 4.75, -30.5), "radius": 1.6},
	{"id": "apothecary", "label": "回春药铺", "verb": "问诊抓药", "pos": Vector3(-23.8, 4.75, -36.1), "radius": 1.6},
	{"id": "escort_bureau", "label": "威远镖局", "verb": "打听镖事", "pos": Vector3(-10.1, 5.35, -34.6), "radius": 1.8},
	{"id": "liushanmen", "label": "六扇门衙署", "verb": "查看卷宗", "pos": Vector3(11.0, 5.2, -31.7), "radius": 1.8},
	{"id": "blacksmith", "label": "百炼铁匠铺", "verb": "打造兵刃", "pos": Vector3(24.4, 4.3, -30.5), "radius": 1.6},
	{"id": "north_gate", "label": "北邙门", "verb": "查看城门", "pos": Vector3(0.0, 4.0, -37.7), "radius": 1.8},
	# 东市
	{"id": "stall_fruit", "label": "果蔬竹筐摊", "verb": "挑拣鲜果", "pos": Vector3(33.4, 0.0, -3.7), "radius": 1.6},
	{"id": "stall_snack", "label": "点心蒸笼摊", "verb": "买块茶点", "pos": Vector3(38.4, 0.0, -3.7), "radius": 1.6},
	{"id": "teahouse", "label": "清茗茶楼", "verb": "品茗听风", "pos": Vector3(49.3, 0.6, -6.3), "radius": 1.8},
	{"id": "stall_curio", "label": "字画古玩摊", "verb": "鉴赏古玩", "pos": Vector3(65.8, 0.0, -3.7), "radius": 1.6},
	{"id": "stall_silk", "label": "绸布香囊摊", "verb": "挑选绸缎", "pos": Vector3(88.2, 0.0, -3.7), "radius": 1.6},
	{"id": "east_gate_locked", "label": "嵩阳门", "verb": "探看城门", "pos": Vector3(81.0, 0.0, -8.3), "radius": 1.8},
	# 西坊
	{"id": "west_pawnshop", "label": "恒通当铺", "verb": "询价典当", "pos": Vector3(-35.5, 0.6, -6.0), "radius": 1.6},
	{"id": "west_grocer", "label": "西坊杂货铺", "verb": "采买日用", "pos": Vector3(-46.4, 0.3, -6.0), "radius": 1.6},
	{"id": "west_courtyard", "label": "西坊民居院门", "verb": "叩门问讯", "pos": Vector3(-67.0, 0.3, -6.0), "radius": 1.6},
	{"id": "west_lane_arch", "label": "幽巷口", "verb": "驻足观望", "pos": Vector3(-56.0, 0.0, -4.8), "radius": 1.5},
	{"id": "dark_market_gate", "label": "偏巷暗市门扉", "verb": "探询门路", "pos": Vector3(-56.0, -0.9, -21.2), "radius": 1.9},
]
const GUIDE := {"label": "暗市接引人", "verb": "探听传闻"} # 入夜门口换成人

## 布告栏首版文案（占位，悬赏系统接入后由数据驱动）
const NOTICE_LINES := [
	"【悬赏】黑风寨匪首「铁臂煞」雷彪劫掠官道，生擒或击退者赏银五十两。",
	"【招徒】中州武馆开馆收徒，不问出身，筋骨可教者皆收。",
	"【镖局】威远镖局招募随行护镖，往来洛阳—长安，按趟计酬。",
]
const TEXT := {
	"wuguan": "中州武馆门前：「院内木桩与教头正候少侠试手。」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"shuyuan": "洛邑书院门前：「书香满堂，学正正在讲席候教。」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"inn": "洛水客栈门前：「客官里边请，大堂备有热茶暖榻！」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"cloth_shop": "织锦布庄掌柜：「洛阳丝绸甲天下！新到的靛青云锦、茜红素罗都在架上晾着。只是掌柜的账簿尚未理清，客官且先赏赏绸色，待开张后再来选购吧。」",
	"escort_bureau": "威远镖局总镖头：「我威远镖局护送往来长安、洛阳的贵重货镖。如今黑风官道匪患未靖，正招好手随镖同行，少侠若有意护镖，待镖队整装后再来细谈。」",
	"escort_bureau_open": "威远镖局总镖头：「我威远镖局护送往来长安、洛阳的贵重货镖。黑风官道总算太平了，镖队又能出城，正招好手随镖同行。少侠若有意，待镖队整装后再来细谈。」",
	"liushanmen": "六扇门捕头：「朝廷重地，闲人止步！若少侠想揭榜捉拿要犯或洗去江湖恶名，待衙门公堂整备妥当，自会张榜开衙。」",
	"apothecary": "回春药铺伙计：「百子柜里备齐了金疮药、行气散与活血膏。今日药材刚入库，尚在炮制分拣，少侠过些时日再来抓药便是。」",
	"blacksmith": "百炼铁匠铺老铁匠：「炭炉正旺！寻常钢刀、趁手长剑都能打，少侠若有玄铁矿石，改日带来我给你开锋！」",
	"north_gate": "北邙门守卒：「此门通往丐帮聚义坪，近来关防紧闭、尚未开关放行，少侠请先留步城内或自南门定鼎门出城。」",
	"stall_curio": "古玩掌柜：「古墨旧砚、山水立轴，少侠可要仔细瞧瞧？」",
	"east_gate_locked": "守门城卒：「嵩阳门外通往嵩山少林，近来关卡盘查，暂不放行。」",
	"west_pawnshop": "当铺朝奉拨了拨算盘：「旧物估值公道，夜深落锁前还请早些打点，切莫误了更漏。」",
	"west_grocer": "杂货铺掌柜笑道：「干粮火折、麻绳灯油一应俱全，赶夜路的客官多备盏灯笼准没错。」",
	"south_guard": "守城兵丁：「进城直走就是中央广场。布告栏在牌坊边上，寻人寻活都先去那儿看看。」",
	"south_tea": "茶棚老板：「走了一天路，坐下喝口热的再进城！城里茶楼一壶的价钱，够在我这儿喝十碗。」",
	"south_cart": "赶车的脚夫：「前头盘货呢，一车一车开箱看。急也没用，歇会儿吧。」",
	"west_courtyard": "院内老妪隔门轻唤：「日暮之后莫往东边偏巷瞎逛，那青石尽头的门夜里才开。」",
}
## 跟着季节换的话：春、夏、秋、冬
const SEASON_TEXT := {
	"teahouse": [
		"清茗茶楼掌柜：「春光正好，少侠且坐檐下尝一盏今年的新茶！楼上今日叫人包了，改日再请。」",
		"清茗茶楼掌柜：「日头正毒，少侠且到檐下喝碗凉茶歇歇脚！楼上今日叫人包了，改日再请。」",
		"清茗茶楼掌柜：「秋阳正好，少侠且坐檐下饮一盏洛阳菊花茶！楼上今日叫人包了，改日再请。」",
		"清茗茶楼掌柜：「外头天寒，少侠快到檐下喝盏滚热的姜茶！楼上今日叫人包了，改日再请。」",
	],
	"stall_fruit": [
		"果蔬摊贩：「窖里存了一冬的梨，还水灵着呢！再过些日子，嵩山脚下的樱桃也该红了。」",
		"果蔬摊贩：「刚从嵩山脚下摘来的甜杏和脆李，井水里镇过的，解渴得很！」",
		"果蔬摊贩：「刚从嵩山脚下摘来的霜柿和秋梨，甜脆得很！」",
		"果蔬摊贩：「天冷鲜果少，柿饼和冻梨倒是正当时，甜得很！」",
	],
	"stall_silk": [
		"绸布摊贩：「洛阳新织的春色绸缎，附送兰草香囊，少侠瞧瞧？」",
		"绸布摊贩：「洛阳新织的薄罗，穿着不沾汗，附送艾草香囊，少侠瞧瞧？」",
		"绸布摊贩：「洛阳新织的秋色绸缎，附送桂花香囊，少侠瞧瞧？」",
		"绸布摊贩：「洛阳新织的厚锦，做冬衣正合适，附送腊梅香囊，少侠瞧瞧？」",
	],
	"stall_snack": [
		"点心摊贩：「热腾腾的青团、糖蒸酥酪，刚出笼！」",
		"点心摊贩：「刚出笼的绿豆米糕、糖蒸酥酪，凉了也好吃！」",
		"点心摊贩：「热腾腾的桂花米糕、糖蒸酥酪，刚出笼！」",
		"点心摊贩：「热腾腾的枣泥米糕、糖蒸酥酪，趁热暖暖手！」",
	],
	"west_lane_arch": [
		"两根石柱夹着巷口，石阶一级级沉下去。白日静谧无人，唯有几片落花贴在青石上。",
		"两根石柱夹着巷口，石阶一级级沉下去。白日静谧无人，外头再热，巷里也透着一股凉气。",
		"两根石柱夹着巷口，石阶一级级沉下去。白日静谧无人，唯有秋风卷着残叶掠过青石。",
		"两根石柱夹着巷口，石阶一级级沉下去。白日静谧无人，石阶上的雪连个脚印也没有。",
	],
}
const LANE_NIGHT := "巷深处隐隐浮起一抹幽青微光，似有低语随夜风传来。"
const MARKET_DAY := "厚重铁环暗门紧闭，门缝无半点光亮。听闻亥时月升之后，方有提灯人在此候客。"
const RUMORS := [
	"接引人压低斗笠：「夜雾既起，冷门图纸与江湖秘闻皆可一问，切莫多生事端。」",
	"接引人低声道：「听闻黑风官道近来镖车频失，寨中头目似乎换了新打的厚刀。」",
	"接引人轻敲竹杖：「欲换旧铁谱与古方者，待子时铃响三声，凭灯号入内便是。」",
]
## 能推门进去的：内景区域、按钮上的字
const DOORS := {
	"wuguan": ["C01_ly_wuguan_yard", "[1] 推门入内 · 中州武馆演武院"],
	"inn": ["C01_ly_inn_hall", "[1] 推门入内 · 洛水客栈大堂"],
	"shuyuan": ["C01_ly_shuyuan_hall", "[1] 推门入内 · 洛邑书院讲堂"],
}

var table: Array = POINTS # 定鼎门外有自己的一份
var night := false
var road_open := false # 黑风官道打通了没有，由 EscortFate 填
var season := 0 # 春夏秋冬 0 到 3，区域每帧按眼前的季节填
var last_triggered := ""
var panel: PanelContainer
var text_lbl: Label
var enter_btn: Button
var _rumor := 0


func _init() -> void:
	name = "LuoyangPoints"


func _ready() -> void:
	# 和主 HUD 同一条中文字体回退链（macOS 的 PingFang.ttc 缺部分简体字，Linux CI 用 Noto）
	var font := SystemFont.new()
	font.font_names = PackedStringArray(CuihuHUD.CJK_FONT_NAMES)
	var theme := Theme.new()
	theme.default_font = font
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = theme
	add_child(ui)
	panel = PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -380
	panel.offset_right = 380
	panel.offset_top = -250
	panel.offset_bottom = -110
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.09, 0.08, 0.86)
	sb.border_color = Color(0.62, 0.48, 0.28)
	sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	panel.add_child(box)
	text_lbl = Label.new()
	text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text_lbl.add_theme_font_size_override("font_size", 17)
	text_lbl.add_theme_color_override("font_color", Color(0.93, 0.90, 0.82))
	box.add_child(text_lbl)
	enter_btn = Button.new()
	enter_btn.add_theme_font_size_override("font_size", 15)
	enter_btn.pressed.connect(_enter)
	box.add_child(enter_btn)
	panel.visible = false
	ui.add_child(panel)


func find_at(p: Vector3) -> String:
	var best := ""
	var best_d := INF
	for it: Dictionary in table:
		var d := Vector2(p.x - it["pos"].x, p.z - it["pos"].z).length()
		if d <= float(it["radius"]) and d < best_d:
			best_d = d
			best = it["id"]
	return best


## 给对话管理器仲裁用：{id, prompt, pos}，附近没有就返回空
func nearby(p: Vector3) -> Dictionary:
	var id := find_at(p)
	for it: Dictionary in table:
		if it["id"] == id:
			var say: Dictionary = GUIDE if night and id == "dark_market_gate" else it
			return {"id": id, "prompt": "%s · %s" % [say["label"], say["verb"]], "pos": it["pos"]}
	return {}


## 按 E：开着就收起，否则说这个点的话
func interact(point_id: String) -> void:
	if is_busy():
		return
	if is_open():
		close()
		return
	last_triggered = point_id
	triggered.emit(point_id)
	text_lbl.text = _text(point_id)
	enter_btn.visible = DOORS.has(point_id)
	if enter_btn.visible:
		enter_btn.text = DOORS[point_id][1]
	panel.visible = true


func _text(point_id: String) -> String:
	match point_id:
		"notice_board":
			return "\n".join(NOTICE_LINES.slice(1) if road_open else NOTICE_LINES) # 雷彪打退了，悬赏就揭掉
		"escort_bureau":
			if road_open:
				return TEXT["escort_bureau_open"]
		"west_lane_arch":
			if night:
				return LANE_NIGHT
		"dark_market_gate":
			if not night:
				return MARKET_DAY
			_rumor += 2 if road_open and _rumor % RUMORS.size() == 1 else 1 # 官道通了，第二条就不说了
			return RUMORS[(_rumor - 1) % RUMORS.size()]
	if SEASON_TEXT.has(point_id):
		return SEASON_TEXT[point_id][season]
	return str(TEXT.get(point_id, ""))


func is_open() -> bool:
	return panel != null and panel.visible


func close() -> void:
	panel.visible = false


## 走开了，或者天色变了，原来那句就收掉
func follow(p: Vector3, is_night: bool, now_season: int) -> void:
	if is_open() and (find_at(p) != last_triggered or night != is_night or season != now_season):
		close()
	night = is_night
	season = now_season


## 开打、剧情、切图时城是藏着的，或者主角不归玩家管：对白框要收掉，按键也不能抢
func is_busy() -> bool:
	var city := get_parent() as LuoyangBlock
	return city == null or not city.is_visible_in_tree() or city.player == null or city.player.controls_locked


func _enter() -> void:
	if is_busy() or not is_open() or not DOORS.has(last_triggered):
		return
	close()
	enter_requested.emit(DOORS[last_triggered][0], "from_city")


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if is_busy() or not is_open() or key == null or not key.pressed or key.echo:
		return
	var code := key.physical_keycode if key.physical_keycode != KEY_NONE else key.keycode
	if code == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()
	elif code == KEY_1 and DOORS.has(last_triggered):
		get_viewport().set_input_as_handled()
		_enter()
