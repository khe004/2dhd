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
	{"id": "shuyuan", "label": "洛邑书院", "verb": "读书识字", "pos": Vector3(-9.0, 0.0, -5.8), "radius": 1.6},
	{"id": "wuguan", "label": "中州武馆", "verb": "拜师学艺", "pos": Vector3(13.2, 0.0, -7.2), "radius": 1.6},
	{"id": "notice_board", "label": "布告栏", "verb": "查看布告", "pos": Vector3(5.7, 0.0, -3.8), "radius": 1.3},
	# 北街
	{"id": "cloth_shop", "label": "织锦布庄", "verb": "挑选绸缎", "pos": Vector3(-34.0, 4.75, -30.5), "radius": 1.6},
	{"id": "apothecary", "label": "回春药铺", "verb": "问诊抓药", "pos": Vector3(-23.8, 4.75, -36.1), "radius": 1.6},
	{"id": "escort_bureau", "label": "威远镖局", "verb": "打听镖事", "pos": Vector3(-10.1, 5.35, -34.6), "radius": 1.8},
	{"id": "liushanmen", "label": "六扇门衙署", "verb": "查看卷宗", "pos": Vector3(11.0, 5.2, -36.1), "radius": 1.8},
	{"id": "blacksmith", "label": "百炼铁匠铺", "verb": "打造兵刃", "pos": Vector3(24.4, 4.3, -30.5), "radius": 1.6},
	{"id": "north_gate", "label": "北邙门", "verb": "查看城门", "pos": Vector3(0.0, 4.0, -37.7), "radius": 1.8},
	# 东市
	{"id": "stall_fruit", "label": "果蔬竹筐摊", "verb": "挑拣鲜果", "pos": Vector3(33.4, 0.0, -3.7), "radius": 1.6},
	{"id": "stall_snack", "label": "点心蒸笼摊", "verb": "买块茶点", "pos": Vector3(38.7, 0.0, -6.5), "radius": 1.6},
	{"id": "teahouse", "label": "清茗茶楼", "verb": "品茗听风", "pos": Vector3(49.3, 0.6, -9.5), "radius": 1.8},
	{"id": "stall_curio", "label": "字画古玩摊", "verb": "鉴赏古玩", "pos": Vector3(65.8, 0.0, -3.7), "radius": 1.6},
	{"id": "stall_silk", "label": "绸布香囊摊", "verb": "挑选绸缎", "pos": Vector3(88.2, 0.0, -3.7), "radius": 1.6},
	{"id": "east_gate_locked", "label": "嵩阳门", "verb": "探看城门", "pos": Vector3(81.0, 0.0, -8.3), "radius": 1.8},
	# 西坊
	{"id": "west_pawnshop", "label": "恒通当铺", "verb": "询价典当", "pos": Vector3(-35.5, 1.05, -9.0), "radius": 1.6},
	{"id": "west_grocer", "label": "西坊杂货铺", "verb": "采买日用", "pos": Vector3(-46.4, 0.3, -6.0), "radius": 1.6},
	{"id": "west_courtyard", "label": "西坊民居院门", "verb": "叩门问讯", "pos": Vector3(-67.0, 0.3, -8.6), "radius": 1.6},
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
	"wuguan": "武馆弟子：「进来看看呗，木桩随便打！我们教头嗓门大，你别怕。」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"shuyuan": "书院门房：「进去脚步轻点，学正正讲课呢。他嗓子不好，火气可不小。」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"inn": "客栈伙计：「客官住店不？热水有，被子昨儿刚晒过！」（按 [1] 推门入内，或走近门扉按 [E] 进门）",
	"cloth_shop": "布庄掌柜：「您随便看，靛青的、茜红的都是新到的。今儿不卖，账对不上，差了三尺布，我得先找着！」",
	"escort_bureau": "威远镖局总镖头：「黑风官道还堵着呢，车都趴在院里，马天天白吃料。你想跟镖？过些日子再来，能出城了我叫你。」",
	"escort_bureau_open": "威远镖局总镖头：「官道总算通了！这几天车都在换轴，忙得脚打后脑勺。你想跟镖？等车修好了再来。」",
	"liushanmen": "六扇门捕头：「看什么看，这儿是衙门。要揭榜，等贴出来再说；要投案，那边排队。」",
	"apothecary": "药铺伙计：「抓药啊？今天抓不了，药刚到，还没拣完呢。金疮药过几天有，您先忍忍？」",
	"blacksmith": "老铁匠：「大点声！我耳朵让锤子震坏了！打剑？打剑得有好铁，你弄着玄铁再来！」",
	"north_gate": "北邙门守卒：「这门不开。外头是丐帮的地界，上头不让放人。出城走南边定鼎门，别磨我。」",
	"stall_curio": "古玩掌柜：「您看这方砚，前朝的！……哎别翻底下，底下那是我儿子刻着玩的。」",
	"east_gate_locked": "守门城卒：「去少林？去不了，前头设了卡，查得紧。我也不知道查什么，回去吧。」",
	"west_pawnshop": "当铺朝奉拨了拨算盘：「要当什么拿出来看看。没有？没有就别挡着门，后头有人。」",
	"west_grocer": "杂货铺掌柜：「干粮、火折、麻绳、灯油，都有！走夜路买盏灯笼吧，昨儿有个客人掉沟里了。」",
	"west_courtyard": "院里老婆婆隔着门说：「谁啊？……天黑了别往东边那条巷子去啊，那扇门半夜才开，进出的没几个好人。」",
	"south_guard": "守城兵丁：「进城直走就是中央广场。布告栏在牌坊边上，寻人寻活都先去那儿看看。」",
	"south_tea": "茶棚老板：「走了一天路，坐下喝口热的再进城！城里茶楼一壶的价钱，够在我这儿喝十碗。」",
	"south_cart": "赶车的脚夫：「前头盘货呢，一车一车开箱看。急也没用，歇会儿吧。」",
}
## 跟着季节换的话：春、夏、秋、冬
const SEASON_TEXT := {
	"teahouse": [
		"清茗茶楼掌柜：「新茶下来了，坐檐下尝一碗？楼上不行，叫人包了，一个人包一层，也不嫌冷清。」",
		"清茗茶楼掌柜：「快进来躲躲日头，凉茶刚镇好的！楼上不行，叫人包了，那上头风才大呢，可惜了。」",
		"清茗茶楼掌柜：「坐檐下晒晒，菊花茶，自己家晒的！楼上不行，叫人包了，您下回早点来。」",
		"清茗茶楼掌柜：「冻坏了吧？快来碗姜茶，趁热！楼上不行，叫人包了，炭都给他们端上去了。」",
	],
	"stall_fruit": [
		"果蔬摊贩：「梨要不要？窖里放了一冬天的，水还多着呢！樱桃？樱桃还得等，急不来。」",
		"果蔬摊贩：「杏！李子！井水里刚捞上来的，你摸摸，冰手！不甜不要钱！」",
		"果蔬摊贩：「柿子，软的！梨，脆的！哎你别捏啊，捏软了我卖给谁去！」",
		"果蔬摊贩：「柿饼来点？冻梨也有，拿回去化开了吸着吃。别咬啊，崩了牙我可不赔。」",
	],
	"stall_silk": [
		"绸布摊贩：「新织的春绸，您摸摸这手感！买一匹送个兰草香囊，送人也体面不是？」",
		"绸布摊贩：「薄罗，穿身上跟没穿一样！……我是说凉快。送艾草香囊，蚊子不咬。」",
		"绸布摊贩：「秋绸到了，这颜色衬您！送个桂花香囊，我媳妇缝的，针脚密着呢。」",
		"绸布摊贩：「厚锦，做冬衣的！您这身也太薄了，看着我都冷。送腊梅香囊啊！」",
	],
	"stall_snack": [
		"点心摊贩：「青团，刚出笼的青团！酥酪也有！慢点拿，烫手！」",
		"点心摊贩：「绿豆米糕！凉的更好吃！酥酪就剩两碗了，天热放不住，便宜给你！」",
		"点心摊贩：「桂花米糕！就剩这几块了啊，前头那位大嫂一口气买了六块，再晚可没了！」",
		"点心摊贩：「枣泥米糕！不吃拿着暖手也行！酥酪也热着呢，来一碗？」",
	],
	"west_lane_arch": [
		"巷口立着两根石柱，石阶一直往下。大白天没人走，地上落了几片花瓣。",
		"巷口立着两根石柱，石阶一直往下。大白天没人走，外头这么热，里头倒冒凉气。",
		"巷口立着两根石柱，石阶一直往下。大白天没人走，落叶积了厚厚一层。",
		"巷口立着两根石柱，石阶一直往下。雪上一个脚印都没有。",
	],
}
const LANE_NIGHT := "巷子底下亮着一点青光，好像有人在小声说话。"
const MARKET_DAY := "门关得死死的，敲了也没人应。听说要到亥时，才有人提着灯在这儿等客。"
const RUMORS := [
	"接引人压低斗笠：「头一回来？看可以，问也可以，别问东西打哪儿来的。」",
	"接引人低声说：「黑风官道又丢了一车货。那寨子的二当家换了把新刀，你猜谁给打的？」",
	"接引人敲敲竹杖：「想换旧铁谱、老方子的，等子时，铃响三声再进。来早了没人理你。」",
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
