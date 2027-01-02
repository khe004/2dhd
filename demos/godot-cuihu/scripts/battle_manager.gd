class_name BattleManager
extends Node3D

# v8 《逸剑风云决》级棋盘回合制演武战斗总控 (ATB + 15x11 Grid + 6 Skills + Directional Flanking + VFX)

signal curtain_finished # 进出战斗的墨幕拉完
signal battle_entered()
signal stage_changed(stage_id: String)
signal battle_exited()
signal battle_restarted()
signal battle_closed() # 真正收场（battle_exited 是请求退出，幕布还没拉）
signal hero_turn_began()
signal hero_turn_ended() # 这一回合用了什么招、打中谁，看 last_skill_summary
signal atmosphere_cycle_season_requested()
signal atmosphere_cycle_weather_requested()
signal atmosphere_toggle_dusk_requested()

enum Phase {
	INACTIVE,
	ATB_TICK,
	PLAYER_TURN,
	ANIMATING,
	VICTORY,
	DEFEAT,
}

const ATB_BASE_RATE := 2.65
const HERO_START_CELL := Vector2i(4, 5)
const STAMINA_PER_TURN := 8
const INNER_COLOR := Color("b58ad8")
const COMBO_FOLLOWUP_MULT := 0.45

# 遭遇（任务 #3）：默认仍是翠湖演武木桩；黑风寨劫匪数据在 data/encounter_tables.json
const WHEEL_TILT := 3.0 # 滚轮一格镜头转几度
const TRACKPAD_TILT := 1.6 # 触控板滑一格转几度
const PINCH_ZOOM := 1.2
const ZOOM_KEY_SPEED := 0.75 # 按住 Q / E 每秒拉多少，1 是从最近到最远
const ENCOUNTER_TRAINING := "training"
const ENCOUNTER_BANDITS := "heifeng_bandits"
## 战斗棋盘（任务 #30）：遭遇表的 `stage` 字段取这里的键，没填就是翠湖；除翠湖外第一次用到才搭建
const DEFAULT_STAGE := "cuihu"
const STAGE_SCRIPTS := {
	"cuihu": preload("res://scripts/battle_stage.gd"),
	"wudang_arena": preload("res://scripts/battle_stage_wudang.gd"),
	"wild_road": preload("res://scripts/battle_stage_wild_road.gd"),
	"houshan_forest": preload("res://scripts/battle_stage_houshan_forest.gd"),
	"houshan_pool": preload("res://scripts/battle_stage_houshan_pool.gd"),
	"houshan_pines": preload("res://scripts/battle_stage_houshan_pines.gd"),
}
const ENCOUNTER_ORDER: Array[String] = [ENCOUNTER_TRAINING, ENCOUNTER_BANDITS]
const TURN_ORDER_SLOTS := 8

# 6 Martial Arts Skill Definitions (matches Wandering Sword 6-slot bottom bar & 5x5 AOE diagram)
const SKILLS: Array[Dictionary] = [
	{
		"index": 0,
		"key": "1",
		"id": "basic_thrust",
		"name": "基础剑法",
		"short_name": "基础剑",
		"tag": "单体 · 回气",
		"icon": "icon_skill_1_basic.png",
		"qi_cost": 0,
		"qi_gain": 25,
		"cd": 0,
		"range": 1,
		"target_mode": "CARDINAL_DIR",
		"aoe_type": "SINGLE",
		"mult": 1.00,
		"ends_turn": true,
		"desc": "基础剑法第一式「青锋直刺」：疾刺前方 1 格目标，造成 100% 剑伤，并回复 25 点真气；护体状态下继承三色剑气。",
		"mini_aoe": [[2, 1]],
		"mini_origin": [2, 2],
	},
	{
		"index": 1,
		"key": "2",
		"id": "dragon_pierce",
		"name": "游龙穿云",
		"short_name": "游龙穿",
		"tag": "直线3格穿透",
		"icon": "icon_skill_2_pierce.png",
		"qi_cost": 35,
		"qi_gain": 0,
		"cd": 1,
		"range": 3,
		"target_mode": "CARDINAL_DIR",
		"aoe_type": "LINE_3",
		"mult": 1.32,
		"ends_turn": true,
		"desc": "剑势如龙破空直刺，穿透前方直线 3 格全部木桩造成 132% 伤害，无视部分防御。",
		"mini_aoe": [[2, 1], [2, 0], [2, 2]],
		"mini_origin": [2, 3],
	},
	{
		"index": 2,
		"key": "3",
		"id": "cuihu_sweep",
		"name": "翠湖横扫",
		"short_name": "翠湖扫",
		"tag": "前方3×2扇面",
		"icon": "icon_skill_3_sweep.png",
		"qi_cost": 50,
		"qi_gain": 0,
		"cd": 2,
		"range": 2,
		"target_mode": "CARDINAL_DIR",
		"aoe_type": "FAN_3X2",
		"mult": 1.45,
		"ends_turn": true,
		"desc": "挥出强化翠湖月牙剑气，横扫前方宽 3 格×深 2 格共 6 格扇面，造成 145% 剑伤。",
		"mini_aoe": [[1, 1], [2, 1], [3, 1], [1, 2], [2, 2], [3, 2]],
		"mini_origin": [2, 3],
	},
	{
		"index": 3,
		"key": "4",
		"id": "sword_array_ult",
		"name": "翠湖剑阵",
		"short_name": "翠湖阵",
		"tag": "绝式 · 3×3九宫",
		"icon": "icon_skill_4_ult.png",
		"qi_cost": 90,
		"qi_gain": 0,
		"cd": 3,
		"range": 3,
		"target_mode": "GROUND_CELL",
		"aoe_type": "SQUARE_3X3",
		"mult": 1.95,
		"ends_turn": true,
		"desc": "于 3 格射程内布下八卦剑阵，五柄灵剑从天齐落轰击 3×3 九宫格，造成 195% 绝式重伤！",
		"mini_aoe": [[1, 1], [2, 1], [3, 1], [1, 2], [2, 2], [3, 2], [1, 3], [2, 3], [3, 3]],
		"mini_origin": [2, 2],
	},
	{
		"index": 4,
		"key": "5",
		"id": "snow_qinggong",
		"name": "踏雪无痕",
		"short_name": "踏雪跃",
		"tag": "轻功 · 不耗行动",
		"icon": "icon_skill_5_qinggong.png",
		"qi_cost": 0,
		"stamina_cost": 25,
		"qi_gain": 0,
		"cd": 2,
		"range": 4,
		"target_mode": "EMPTY_CELL",
		"aoe_type": "QINGGONG",
		"mult": 0.0,
		"ends_turn": false,
		"desc": "残影瞬跃至 4 格内任意空地绕后背击，获「轻身」移速+2(2回合)，且不结束本回合行动！",
		"mini_aoe": [[2, 0], [1, 1], [2, 1], [3, 1], [0, 2], [1, 2], [3, 2], [4, 2], [1, 3], [2, 3], [3, 3], [2, 4]],
		"mini_origin": [2, 2],
	},
	{
		"index": 5,
		"key": "6",
		"id": "qi_channel",
		"name": "运功聚气",
		"short_name": "运功气",
		"tag": "心法 · 护体增伤",
		"icon": "icon_skill_6_qi.png",
		"qi_cost": 40,
		"qi_gain": 0,
		"cd": 4,
		"range": 0,
		"target_mode": "SELF",
		"aoe_type": "SELF",
		"mult": 0.0,
		"ends_turn": true,
		"desc": "催动前台内功，回血 120，换三回合增益。",
		"notes": ["气血 +120", "出招增伤 25%", "持续三回合"],
		"mini_aoe": [[2, 2]],
		"mini_origin": [2, 2],
	},
]

# Triangle ("品字阵") Wooden Dummy Roster
## 可以放进出招格的武当武功（任务 #89，太极剑是样板；数值先占位）
const WUDANG_SKILLS: Dictionary = {
	"taiyi_sword": {
		"index": 0, "key": "1", "id": "taiyi_sword", "name": "太乙剑", "short_name": "太乙剑",
		"tag": "单体 · 回气 · 剑气", "icon": "icon_skill_1_basic.png",
		"qi_cost": 0, "qi_gain": 25, "cd": 0, "range": 1,
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 1.00, "ends_turn": true, "sword_qi": 1,
		"desc": "一剑点出，回真气 25，打中叠 1 层剑气。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
	"liuyun_sword": {
		"index": 1, "key": "2", "id": "liuyun_sword", "name": "流云剑", "short_name": "流云剑",
		"tag": "直线 2 格 · 剑气", "icon": "icon_skill_2_pierce.png",
		"qi_cost": 30, "qi_gain": 0, "cd": 1, "range": 2,
		"target_mode": "CARDINAL_DIR", "aoe_type": "LINE_2", "mult": 1.15, "ends_turn": true, "sword_qi": 2,
		"desc": "剑如流云，刺穿身前 2 格，打中叠 2 层剑气。",
		"mini_aoe": [[2, 1], [2, 2]], "mini_origin": [2, 3],
	},
	"liangyi_sword": {
		"index": 2, "key": "3", "id": "liangyi_sword", "name": "两仪剑", "short_name": "两仪剑",
		"tag": "身前 3×2 · 两连击", "icon": "icon_skill_3_sweep.png",
		"qi_cost": 55, "qi_gain": 0, "cd": 3, "range": 2,
		"target_mode": "CARDINAL_DIR", "aoe_type": "FAN_3X2", "mult": 1.45, "ends_turn": true, "sword_qi": 2, "guiyuan": 2, "apply": {"burn": 1, "slack": 1},
		"desc": "一赤一蓝两剑交叉斩过身前 6 格，每一剑叠 1 层剑气。赤剑灼烧，蓝剑卸劲，自己攒 2 层归元。",
		"mini_aoe": [[1, 1], [2, 1], [3, 1], [1, 2], [2, 2], [3, 2]], "mini_origin": [2, 3],
	},
	"taiji_sword": {
		"index": 3, "key": "4", "id": "taiji_sword", "name": "太极剑", "short_name": "太极剑",
		"tag": "周身一圈 8 格", "icon": "icon_skill_4_ult.png",
		"qi_cost": 80, "qi_gain": 0, "cd": 4, "range": 1,
		"target_mode": "SELF", "aoe_type": "RING_1", "mult": 1.80, "ends_turn": true, "detonate": true, "taiji": true,
		"desc": "剑走圆圈，先把周身一圈的敌人带近，再一剑震开，引爆攒下的剑气。太极用掉几层，就化成几层无极。",
		"mini_aoe": [[1, 1], [2, 1], [3, 1], [1, 2], [3, 2], [1, 3], [2, 3], [3, 3]],
		"mini_origin": [2, 2],
	},
	"zhenwu_sword": {
		"index": 3, "key": "4", "id": "zhenwu_sword", "name": "真武荡魔剑", "short_name": "荡魔剑",
		"tag": "远处 3×3", "icon": "icon_skill_4_ult.png",
		"qi_cost": 100, "qi_gain": 0, "cd": 6, "range": 3,
		"target_mode": "GROUND_CELL", "aoe_type": "SQUARE_3X3", "mult": 2.30, "ends_turn": true, "detonate": true, "wuji_deal": 0.20,
		"desc": "北斗亮起，一剑从天而落，打远处 3×3 一片，引爆攒下的剑气，无极一次打光。",
		"mini_aoe": [[1, 1], [2, 1], [3, 1], [1, 2], [2, 2], [3, 2], [1, 3], [2, 3], [3, 3]], "mini_origin": [2, 2],
	},
	"heyun_step": {
		"index": 4, "key": "5", "id": "heyun_step", "name": "鹤云步", "short_name": "鹤云步",
		"tag": "轻功 · 不耗行动", "icon": "icon_skill_5_qinggong.png",
		"qi_cost": 0, "stamina_cost": 20, "qi_gain": 0, "cd": 2, "range": 3,
		"target_mode": "EMPTY_CELL", "aoe_type": "QINGGONG", "mult": 0.0, "ends_turn": false, "next_hit": 0.25, "land_guiyuan": 2,
		"desc": "掠出 3 格，落地后的下一招打得更重。落在敌人身边，攒归元。",
		"mini_aoe": [[2, 0], [1, 1], [2, 1], [3, 1], [0, 2], [1, 2], [3, 2], [4, 2], [1, 3], [2, 3], [3, 3], [2, 4]], "mini_origin": [2, 2],
	},
	"tiyun_zong": {
		"index": 4, "key": "5", "id": "tiyun_zong", "name": "梯云纵", "short_name": "梯云纵",
		"tag": "轻功 · 不耗行动", "icon": "icon_skill_5_qinggong.png",
		"qi_cost": 0, "stamina_cost": 35, "qi_gain": 0, "cd": 3, "range": 5,
		"target_mode": "EMPTY_CELL", "aoe_type": "QINGGONG", "mult": 0.0, "ends_turn": false,
		"desc": "半空连踏三朵云，越过敌人，落到远处的空地。",
		"mini_aoe": [[2, 0], [1, 1], [2, 1], [3, 1], [0, 2], [1, 2], [3, 2], [4, 2], [1, 3], [2, 3], [3, 3], [2, 4]], "mini_origin": [2, 2],
	},
	"wudang_fist": {
		"index": 0, "key": "1", "id": "wudang_fist", "name": "武当长拳", "short_name": "长拳",
		"tag": "单体 · 回气 · 击退", "icon": "icon_skill_1_basic.png",
		"qi_cost": 0, "qi_gain": 25, "cd": 0, "range": 1, "knockback": 1,
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 1.00, "ends_turn": true, "guiyuan": 1,
		"desc": "一拳打实，回真气 25，把人打退 1 格，自己攒 1 层归元。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
	"cotton_palm": {
		"index": 1, "key": "2", "id": "cotton_palm", "name": "绵掌", "short_name": "绵掌",
		"tag": "单体 · 绵劲", "icon": "icon_skill_2_pierce.png",
		"qi_cost": 25, "qi_gain": 0, "cd": 1, "range": 1, "mianjin": 1, "guiyuan": 1, "apply": {"slack": 1},
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 0.90, "ends_turn": true,
		"desc": "三掌叠成一掌，打进 1 层绵劲、1 层卸劲，自己攒 1 层归元。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
	"tiger_claw": {
		"index": 1, "key": "2", "id": "tiger_claw", "name": "虎爪手", "short_name": "虎爪手",
		"tag": "单体 · 扣脉", "icon": "icon_skill_2_pierce.png",
		"qi_cost": 35, "qi_gain": 0, "cd": 2, "range": 1, "pulse": 1,
		"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 0.80, "ends_turn": true,
		"desc": "两爪撕开，再扣住筋脉，扣脉 1 层；满 2 层，对手停一回合。",
		"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
	},
	"iron_palm": {
		"index": 2, "key": "3", "id": "iron_palm", "name": "震山铁掌", "short_name": "震山铁掌",
		"tag": "身前 3×2 · 引爆绵劲", "icon": "icon_skill_3_sweep.png",
		"qi_cost": 60, "qi_gain": 0, "cd": 3, "range": 2, "knockback": 2, "burst_mianjin": true, "wuji_deal": 0.10,
		"target_mode": "CARDINAL_DIR", "aoe_type": "BLOCK_3X2", "mult": 1.50, "ends_turn": true, "cinematic": 1.50,
		"desc": "一掌拍在身前 6 格，打退两格；对手身上的绵劲全部引爆，一层多三成劲。无极一次打光。",
		"mini_aoe": [[1, 1], [2, 1], [3, 1], [1, 2], [2, 2], [3, 2]], "mini_origin": [2, 3],
	},
	"taiji_fist": {
		"index": 3, "key": "4", "id": "taiji_fist", "name": "太极拳", "short_name": "太极拳",
		"tag": "远处 · 一大圈 21 格", "icon": "icon_skill_4_ult.png",
		"qi_cost": 90, "qi_gain": 0, "cd": 5, "range": 3,
		"target_mode": "GROUND_CELL", "aoe_type": "DISC_5X5", "mult": 1.90, "ends_turn": true, "cinematic": 3.10, "taiji": true, "taiji_deal": 0.07,
		"desc": "推出一轮太极，在远处的地上飞旋，连磨带甩，打一大圈 21 格。太极用掉几层，就化成几层无极。",
		"mini_aoe": [[1, 0], [2, 0], [3, 0], [0, 1], [1, 1], [2, 1], [3, 1], [4, 1], [0, 2], [1, 2], [2, 2], [3, 2], [4, 2], [0, 3], [1, 3], [2, 3], [3, 3], [4, 3], [1, 4], [2, 4], [3, 4]], "mini_origin": [2, 2],
	},
}

## 没佩剑时顶替剑法普攻：会武当长拳就用长拳，不会就空手打
const BARE_FIST: Dictionary = {
	"index": 0, "key": "1", "id": "bare_fist", "name": "空拳", "short_name": "空拳", "glyph": "wudang_fist",
	"tag": "单体 · 回气", "icon": "icon_skill_1_basic.png",
	"qi_cost": 0, "qi_gain": 25, "cd": 0, "range": 1, "fist": true,
	"target_mode": "CARDINAL_DIR", "aoe_type": "SINGLE", "mult": 0.80, "ends_turn": true,
	"desc": "没带剑，赤手一拳，回真气 25。",
	"mini_aoe": [[2, 1]], "mini_origin": [2, 2],
}

const AUTO_GUIYUAN := 0.12 # 自动战斗：一层归元当几成攻击看
const AUTO_LEAP_GAIN := 1.15 # 自动战斗：跳过去比走过去多打一成半才用轻功
const GENTLE_AURA := 0.38 # 护体气的浓淡，1 是平常
const MIANJIN_MULT := 0.20 # 绵劲每层每回合掉血，按主角攻击算
const MIANJIN_TURNS := 3
const IRON_MIANJIN_MULT := 0.30 # 震山铁掌引爆绵劲，每层多加的倍率
const SWORD_QI_MULT := 0.15 # 绝式引爆时每层剑气多加的威力

## 运功光柱按脉系上色（比护体斗气 VEIN_PRESETS 浓一些，压暗的场景里才看得清）
const VEIN_PILLARS: Dictionary = {
	"jingang": {"core": Color(1.00, 0.93, 0.72), "mid": Color(0.80, 0.52, 0.16), "outer": Color(0.40, 0.20, 0.05)},
	"jinglei": {"core": Color(0.94, 0.92, 1.00), "mid": Color(0.50, 0.36, 0.92), "outer": Color(0.18, 0.12, 0.56)},
	"xuanyin": {"core": Color(0.88, 0.98, 1.00), "mid": Color(0.16, 0.66, 0.82), "outer": Color(0.05, 0.26, 0.48)},
	"chunyang": {"core": Color(1.00, 0.84, 0.46), "mid": Color(0.94, 0.52, 0.11), "outer": Color(0.70, 0.22, 0.03)},
	"houtu": {"core": Color(0.98, 0.90, 0.72), "mid": Color(0.70, 0.48, 0.20), "outer": Color(0.34, 0.20, 0.07)},
	"guiyuan": {"core": Color(1.00, 1.00, 0.97), "mid": Color(0.72, 0.88, 0.80), "outer": Color(0.32, 0.50, 0.46)},
}

const DUMMY_PRESETS: Array[Dictionary] = [
	{
		"id": "dummy_green",
		"name": "青木练功桩",
		"subtitle": "中坚木人",
		"cell": Vector2i(8, 5),
		"facing": Vector2i(-1, 0),
		"hp": 600,
		"atk": 85,
		"def": 32,
		"spd": 96,
		"init_atb": 420.0,
		"scale": 1.00,
		"rim_strength": 0.0,
		"rim_color": Color(0.75, 0.85, 0.72),
	},
	{
		"id": "dummy_iron",
		"name": "铁箍重木桩",
		"subtitle": "高防重桩",
		"cell": Vector2i(10, 3),
		"facing": Vector2i(-1, 0),
		"hp": 950,
		"atk": 108,
		"def": 66,
		"spd": 72,
		"init_atb": 280.0,
		"scale": 1.08,
		"rim_strength": 0.22,
		"rim_color": Color(0.55, 0.76, 0.94),
	},
	{
		"id": "dummy_wind",
		"name": "疾风转木桩",
		"subtitle": "高速旋桩",
		"cell": Vector2i(10, 7),
		"facing": Vector2i(-1, 0),
		"hp": 520,
		"atk": 94,
		"def": 28,
		"spd": 144,
		"init_atb": 560.0,
		"scale": 0.96,
		"rim_strength": 0.22,
		"rim_color": Color(0.42, 0.94, 0.74),
	},
]

# External references wired by main.gd
var camera: Camera3D
var water_system: WaterSystem
var atmosphere_system: AtmosphereSystem
var game_state: GameStateStore = null
var martial_system: MartialMeridianSystem = null
## 只给战斗规则门禁用：主角按原型白值（气血 1200 等）开打，不套四维、心法和经脉
var use_prototype_hero_stats: bool = false

# Owned subsystems
var stage: BattleStage
var grid: BattleGrid
var hud: BattleHUD
var battle_sword_vfx: SwordVFX
var battle_cinematic_vfx: BattleCinematicVFX
var wudang_vfx: WudangSkillVFX
var skills: Array[Dictionary] = SKILLS.duplicate() # 六个出招格里现在放着的招
var units_root: Node3D
var fx_root: Node3D

# Ink-curtain transition CanvasLayer (0.40s top/bottom vignette sweep)
var _curtain_layer: CanvasLayer
var _curtain_top: ColorRect
var _curtain_bottom: ColorRect
var _curtain_vignette: ColorRect
var _transition_busy: bool = false

# Combat runtime state
var is_active: bool = false
var phase: Phase = Phase.INACTIVE
var round_number: int = 1
var hero: BattleUnit
var dummies: Array[BattleUnit] = [] # 当前遭遇的全部敌方单位（木桩或劫匪）
var allies: Array[BattleUnit] = [] # 帮主角打的人
var _stage_roofs: Dictionary = {} # 棋盘 -> RoofMap，同一座只扫一次
var conditions: StoryConditions = null # 遭遇表里 allies 写的 cond，由 main.gd 接上
var last_skill_summary: Dictionary = {} # 主角这一回合最近一次出招的结果，带 skill_id
var enemy_target: BattleUnit = null # 正在出手的敌人（或友方）打的是谁
var all_units: Array[BattleUnit] = []
var current_encounter: String = ENCOUNTER_TRAINING
var _stages: Dictionary = {} # stage_id -> BattleStage
var _stage_ctxs: Dictionary = {} # stage_id -> build() 返回的气氛挂接上下文
## 剧情 / 野外遭遇进行中时锁住遭遇切换（N 键），否则能把对手换成木桩再领胜利
var encounter_locked: bool = false
## 门派擂台等外部系统可临时调低（或调高）敌方气血，例如“借力打力”的立场；退出战斗时由 main 复位为 1.0
var enemy_hp_scale: float = 1.0
var hero_hp_pct: float = 100.0 # 连着打几场时，主角带着几成气血上场
var last_enemy_plan: Dictionary = {} # 最近一次敌方 AI 决策，供门禁读取
var active_unit: BattleUnit = null

var has_moved_this_turn: bool = false
var has_cast_this_turn: bool = false # 用过轻功，这一回合还没完
var _front_to_restore: String = "" # 战斗里换过前台内功：记着原来那门和后台的顺序，打完换回来
var _backs_to_restore: Array[String] = []
var selected_skill_idx: int = -1 # -1 = Move Mode, 0..5 = Skill Aiming Mode
var skill_cooldowns: Array[int] = [0, 0, 0, 0, 0, 0]
var hovered_cell: Vector2i = BattleGrid.INVALID_CELL
var aim_dir: Vector2i = Vector2i(1, 0)
var aim_center_cell: Vector2i = Vector2i(8, 5)
var reachable_cells: Array[Vector2i] = []
var valid_range_cells: Array[Vector2i] = []
var current_aoe_cells: Array[Vector2i] = []

var auto_mode: bool = false
var speed_mult: float = 1.0: # 1.0 or 2.0
	set(v):
		speed_mult = maxf(0.1, v)
		if wudang_vfx != null:
			wudang_vfx.set_speed(speed_mult)
var dummy_counter_mode: bool = false # false = 站桩演武, true = 木人反击
var hero_qi_style: int = QiAuraVFX.QiStyle.CYAN_LOTUS
var dof_enabled: bool = true

var _is_dragging_pan: bool = false
var _cam_by_player: bool = false # 玩家刚动过镜头，还在滑
var _auto_think_timer: float = 0.0
var _ult_vfx_nodes: Array[Node3D] = []
var _fx_tweens: Array[Tween] = []
var _deterministic_frozen: bool = false
var _cast_generation: int = 0
var hitstop_active: bool = false
var _hitstop_count: int = 0

# v8.1 Real-Time Telemetry for automated cinematic & impact verification
var last_skill_id: String = ""
var last_skill_duration_sec: float = 0.0
var last_skill_used_cinematic_cam: bool = false
var last_skill_min_cam_pitch_deg: float = 90.0
var last_skill_min_cam_y: float = 99.0
var last_skill_grid_was_hidden: bool = false
var last_skill_max_dim: float = 0.0
var last_skill_banner_shown: bool = false
const SLOW_SCALE := 0.16 # 绝式打中后慢放到原速的几成
const SLOW_SEC := 1.5 # 一倍速下慢放多久
var _slowing := false
var _slow_base := 1.0
var last_skill_slow_sec: float = 0.0 # 上一招慢放了多久，检查用
var last_skill_hitstop_count: int = 0
var last_skill_wave_damage_sum: int = 0
var last_skill_expected_damage_sum: int = 0
var last_skill_peak_hit_flash: float = 0.0
var last_skill_peak_knockback_dist: float = 0.0

# 经脉战斗判定确定性测试钩子（-1.0 走正常随机 randf()；[0,1] 或 Callable 用于无头门禁 100% 确定复现）
var combat_rng_override: float = -1.0
var combat_rng_hook: Callable = Callable()
var _hero_pending_atb_refund: float = 0.0
var _kill_atb_refund_used_this_turn: bool = false
var _crit_atb_awarded_this_cast: bool = false
var last_skill_crit_atb_gain: float = 0.0
var last_skill_kill_atb_refund: float = 0.0
var last_skill_combo_damage: int = 0
var last_enemy_hit_dodged: bool = false

# 招式特效要记的事（#114）
var _cast_before: Dictionary = {} # 出手前：哪些人在灼烧、有灼烧或卸劲、破体，各有几层太极和无极
var last_qi_gain: int = 0 # 刚出的这一招回了多少真气
var _crowd: int = 0 # 这一招罩住几个敌人
var _auto_opens: bool = false # 自动战斗刚算的这一招能不能打出全额伤害
var _slip_this_turn: bool = false # 梯云纵七重：这回合走路不受贴身牵制
var _light_used: bool = false # 这场用过轻功了
var _ult_used: bool = false


func setup(p_camera: Camera3D, p_water: WaterSystem, p_atmo: AtmosphereSystem) -> void:
	camera = p_camera
	water_system = p_water
	atmosphere_system = p_atmo

	stage = _get_or_build_stage(DEFAULT_STAGE)

	grid = BattleGrid.new()
	grid.name = "BattleGrid"
	grid.visible = false
	add_child(grid)

	units_root = Node3D.new()
	units_root.name = "BattleUnits"
	units_root.visible = false
	add_child(units_root)

	fx_root = Node3D.new()
	fx_root.name = "BattleFX"
	fx_root.visible = false
	add_child(fx_root)

	battle_sword_vfx = SwordVFX.new()
	battle_sword_vfx.name = "BattleSwordVFX"
	fx_root.add_child(battle_sword_vfx)

	battle_cinematic_vfx = BattleCinematicVFX.new()
	battle_cinematic_vfx.name = "BattleCinematicVFX"
	fx_root.add_child(battle_cinematic_vfx)

	wudang_vfx = WudangSkillVFX.new()
	wudang_vfx.name = "WudangSkillVFX"
	fx_root.add_child(wudang_vfx)
	wudang_vfx.set_speed(speed_mult)

	# Build units once & reuse cleanly across resets
	hero = BattleUnit.new()
	hero.name = "BattleHero"
	units_root.add_child(hero)
	hero.setup_hero(HERO_START_CELL, hero_qi_style)

	_build_enemy_units()

	# Register battle stage & VFX with shared AtmosphereSystem (zero regression to explore verify suites!)
	if atmosphere_system != null:
		atmosphere_system.register_battle_stage(_stage_ctxs[DEFAULT_STAGE])
		atmosphere_system.register_battle_vfx(battle_sword_vfx, hero.qi_aura_vfx)

	hud = BattleHUD.new()
	hud.name = "BattleHUD"
	hud.layer = 10
	add_child(hud)
	hud.setup(skills, func(i: int) -> int: return get_stamina_cost(i) if skills[i].has("stamina_cost") else get_effective_skill_qi_cost(i))
	hud.set_battle_visible(false)

	# Wire HUD interactive callbacks
	hud.skill_clicked.connect(_on_hud_skill_clicked)
	hud.skill_hovered.connect(_on_hud_skill_hovered)
	hud.rest_pressed.connect(action_rest)
	hud.inspect_pressed.connect(func() -> void: open_inspect(hero))
	hud.art_front_requested.connect(switch_front_art)
	hud.restart_pressed.connect(request_restart)
	hud.retreat_pressed.connect(func(): request_exit_battle(false))
	hud.auto_toggled.connect(toggle_auto_mode)
	hud.speed_toggled.connect(toggle_speed_mult)
	hud.dummy_mode_toggled.connect(toggle_dummy_counter_mode)
	hud.encounter_cycled.connect(cycle_encounter)
	hud.qi_style_cycled.connect(cycle_qi_style)
	hud.season_cycled.connect(func(): atmosphere_cycle_season_requested.emit())
	hud.weather_cycled.connect(func(): atmosphere_cycle_weather_requested.emit())
	hud.dusk_toggled.connect(func(): atmosphere_toggle_dusk_requested.emit())

	_build_ink_curtain()


## 绑定角色成长底座（看板 #10），供派生属性、五脉斗气与战斗结算挂钩
func bind_growth_systems(p_game_state: GameStateStore, p_martial: MartialMeridianSystem) -> void:
	game_state = p_game_state
	martial_system = p_martial


## 将当前四维/心法/经脉派生属性同步至战斗主角单位（每次开战都套用，保证和人物面板上的数一致）
func apply_hero_growth_stats() -> Dictionary:
	if hero == null or martial_system == null:
		return {}
	var gs := game_state if game_state != null else GameStateStore.get_singleton(self)
	var stats := martial_system.apply_to_battle_unit(hero, gs)
	var ranks := {}
	for art_id: String in [martial_system.primary_internal_id] + martial_system.sub_internal_ids:
		if art_id != "":
			ranks[art_id] = martial_system.get_internal_rank(art_id)
	InnerArts.setup(hero, martial_system.primary_internal_id, ranks)
	if hero.qi_aura_vfx != null:
		martial_system.sync_qi_aura_vfx(hero.qi_aura_vfx, true)
	return stats


## 确定性战斗判定注入（供无头门禁精确复现暴击 / 闪避 / 冲脉追击）
func set_combat_rng_override(val: float = -1.0) -> void:
	combat_rng_override = val


func clear_combat_rng_hooks() -> void:
	combat_rng_override = -1.0
	combat_rng_hook = Callable()


func _roll_combat_chance(kind: String, chance: float, attacker: BattleUnit, defender: BattleUnit) -> bool:
	if chance <= 0.0:
		return false
	var r := randf()
	if combat_rng_hook.is_valid():
		r = float(combat_rng_hook.call(kind, attacker, defender))
	elif combat_rng_override >= 0.0:
		r = combat_rng_override
	return r < chance


func _resolve_hero_hit_damage(skill_idx: int, target_u: BattleUnit) -> Dictionary:
	var est := estimate_damage(hero, target_u, skill_idx, hero.grid_cell)
	var base_dmg := int(est["raw"]) # 没算护体的伤害，暴击和追击都从它起算
	if _roll_combat_chance("dodge", target_u.dodge_rate, hero, target_u):
		return {
			"damage": 0,
			"base_damage": base_dmg,
			"dodged": true,
			"crit": false,
			"crit_mult": 1.0,
			"relation": est["relation"],
		}
	var is_crit := _roll_combat_chance("crit", hero.crit_rate, hero, target_u)
	var final_dmg := base_dmg
	var crit_mult := 1.0
	if is_crit:
		crit_mult = maxf(1.0, hero.crit_damage_mult)
		final_dmg = maxi(1, int(round(float(base_dmg) * crit_mult)))
	final_dmg = WudangTriad.strike(target_u, int(est["break_power"]), final_dmg)
	final_dmg = InnerInjury.strike(target_u, final_dmg, float(est["inner_share"]))
	return {
		"damage": final_dmg,
		"base_damage": base_dmg,
		"dodged": false,
		"crit": is_crit,
		"crit_mult": crit_mult,
		"relation": est["relation"],
	}


func _try_award_crit_atb_bonus(summary: Dictionary) -> void:
	if hero == null or hero.crit_atb_bonus <= 0.0 or _crit_atb_awarded_this_cast:
		return
	_crit_atb_awarded_this_cast = true
	_hero_pending_atb_refund = minf(BattleUnit.ATB_MAX - 1.0, _hero_pending_atb_refund + hero.crit_atb_bonus)
	summary["crit_atb_gain"] = float(summary.get("crit_atb_gain", 0.0)) + hero.crit_atb_bonus
	last_skill_crit_atb_gain += hero.crit_atb_bonus
	hud.spawn_floating_text(
		hero.get_head_world_pos() + Vector3(0.0, 0.30, 0.0),
		camera,
		"阳脉暴击 +%d ATB" % int(round(hero.crit_atb_bonus)),
		Color(1.00, 0.76, 0.28),
		true,
		false,
		1
	)


func _try_award_kill_atb_refund(summary: Dictionary) -> void:
	if hero == null or hero.kill_atb_refund <= 0.0 or _kill_atb_refund_used_this_turn:
		return
	_kill_atb_refund_used_this_turn = true
	_hero_pending_atb_refund = minf(BattleUnit.ATB_MAX - 1.0, _hero_pending_atb_refund + hero.kill_atb_refund)
	summary["kill_atb_refund"] = float(summary.get("kill_atb_refund", 0.0)) + hero.kill_atb_refund
	last_skill_kill_atb_refund += hero.kill_atb_refund
	hud.spawn_floating_text(
		hero.get_head_world_pos() + Vector3(0.0, 0.54, 0.0),
		camera,
		"冲脉击杀 +%d ATB" % int(round(hero.kill_atb_refund)),
		Color(0.98, 0.88, 0.36),
		true,
		false,
		1
	)


func _try_resolve_single_combo_followup(skill_idx: int, target_u: BattleUnit, base_dmg: int, hit_entry: Dictionary, summary: Dictionary) -> void:
	if hero == null or target_u == null or not target_u.is_alive:
		return
	var sk := skills[skill_idx]
	if str(sk.get("aoe_type", "")) != "SINGLE":
		return
	if not _roll_combat_chance("combo", hero.combo_rate, hero, target_u):
		return
	var combo_dmg := maxi(1, int(round(float(base_dmg) * COMBO_FOLLOWUP_MULT)))
	combo_dmg = WudangTriad.strike(target_u, roundi(Ward.skill_power(hero, str(sk["id"]), target_u) * COMBO_FOLLOWUP_MULT), combo_dmg)
	combo_dmg = InnerInjury.strike(target_u, combo_dmg, float(InnerInjury.SHARE.get(str(sk["id"]), 0.0)))
	var combo_defeated := target_u.apply_damage(combo_dmg, false, hero.position, 0.16)
	hit_entry["combo_triggered"] = true
	hit_entry["combo_damage"] = combo_dmg
	hit_entry["damage"] = int(hit_entry["damage"]) + combo_dmg
	if combo_defeated:
		hit_entry["defeated"] = true
	summary["total_damage"] = int(summary["total_damage"]) + combo_dmg
	summary["combo_damage"] = int(summary.get("combo_damage", 0)) + combo_dmg
	last_skill_combo_damage += combo_dmg
	last_skill_wave_damage_sum += combo_dmg
	hud.spawn_floating_text(
		target_u.get_head_world_pos(),
		camera,
		"追击 -%d" % combo_dmg,
		Color(1.00, 0.80, 0.28),
		true,
		false,
		2,
		Vector2(24.0, -28.0),
		3.0
	)
	if combo_defeated:
		hud.spawn_floating_text(target_u.get_head_world_pos() + Vector3(0.0, 0.42, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
		_try_award_kill_atb_refund(summary)


## 防御保底 25% 精确公式（SYSTEMS_PLAN.md 2.3 痛点 a）：
## effective_def = max(base_def * 0.25, base_def * (1.0 - armor_shred_pct) - flat_shred)
static func compute_effective_def(base_def: float, armor_shred_pct: float = 0.0, flat_shred: float = 0.0) -> float:
	return BattleUnit.compute_effective_def(base_def, armor_shred_pct, flat_shred)


func get_effective_skill_qi_cost(skill_idx: int) -> int:
	if skill_idx < 0 or skill_idx >= skills.size():
		return 0
	var base_cost := int(skills[skill_idx]["qi_cost"])
	if base_cost <= 0 or hero == null:
		return base_cost
	var k := hero.qi_cost_mult
	if skill_idx < 4:
		k *= float(InnerArts.buff(hero, "cost_mult", 1.0))
	if skill_idx == 3 and InnerArts.knows(hero, InnerArts.DANDING, 7):
		k *= 0.8
		if not _ult_used and InnerArts.knows(hero, InnerArts.DANDING, 10):
			return 0
	return maxi(1, int(round(float(base_cost) * k)))


## 轻功耗精力，别的招耗真气
func get_stamina_cost(skill_idx: int) -> int:
	var base := int(skills[skill_idx].get("stamina_cost", 0))
	if skills[skill_idx].has("first_free") and not _light_used:
		return 0
	return martial_system.stamina_cost(str(skills[skill_idx]["id"]), base) if martial_system != null else base


func can_afford(skill_idx: int) -> bool:
	return hero.qi >= get_effective_skill_qi_cost(skill_idx) and hero.stamina >= get_stamina_cost(skill_idx)


func _build_ink_curtain() -> void:
	_curtain_layer = CanvasLayer.new()
	_curtain_layer.name = "InkTransitionCurtain"
	_curtain_layer.layer = 100
	add_child(_curtain_layer)

	_curtain_vignette = ColorRect.new()
	_curtain_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_curtain_vignette.color = Color(0.03, 0.04, 0.05, 0.0)
	_curtain_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_vignette.visible = false
	_curtain_layer.add_child(_curtain_vignette)

	_curtain_top = ColorRect.new()
	_curtain_top.anchor_left = 0.0
	_curtain_top.anchor_right = 1.0
	_curtain_top.anchor_top = 0.0
	_curtain_top.anchor_bottom = 0.0
	_curtain_top.offset_bottom = 0.0
	_curtain_top.color = Color(0.04, 0.05, 0.06, 0.98)
	_curtain_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_top.visible = false
	_curtain_layer.add_child(_curtain_top)

	_curtain_bottom = ColorRect.new()
	_curtain_bottom.anchor_left = 0.0
	_curtain_bottom.anchor_right = 1.0
	_curtain_bottom.anchor_top = 1.0
	_curtain_bottom.anchor_bottom = 1.0
	_curtain_bottom.offset_top = 0.0
	_curtain_bottom.color = Color(0.04, 0.05, 0.06, 0.98)
	_curtain_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_curtain_bottom.visible = false
	_curtain_layer.add_child(_curtain_bottom)


func is_transition_busy() -> bool:
	return _transition_busy


func play_ink_curtain_transition(on_midpoint: Callable, immediate: bool = false) -> void:
	if immediate:
		on_midpoint.call()
		return
	if _transition_busy:
		return
	_end_slow() # 从哪个键撤离都走这里，幕布要按原速合上
	_transition_busy = true

	var vp_h := 720.0
	if get_viewport() != null:
		vp_h = maxf(360.0, get_viewport().get_visible_rect().size.y)
	var half_h := vp_h * 0.54

	_curtain_vignette.visible = true
	_curtain_top.visible = true
	_curtain_bottom.visible = true
	_curtain_top.offset_bottom = 0.0
	_curtain_bottom.offset_top = 0.0
	_curtain_vignette.color = Color(0.03, 0.04, 0.05, 0.0)

	var tw := create_tween()
	tw.tween_property(_curtain_top, "offset_bottom", half_h, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_curtain_bottom, "offset_top", -half_h, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(_curtain_vignette, "color:a", 0.72, 0.18)
	tw.tween_callback(on_midpoint)
	tw.tween_interval(0.04)
	tw.tween_property(_curtain_top, "offset_bottom", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_curtain_bottom, "offset_top", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(_curtain_vignette, "color:a", 0.0, 0.18)
	tw.tween_callback(func():
		_curtain_vignette.visible = false
		_curtain_top.visible = false
		_curtain_bottom.visible = false
		_transition_busy = false
		curtain_finished.emit()
	)


func enter_battle(initial_qi_style: int = -1, start_immediately_player_turn: bool = false) -> void:
	if initial_qi_style >= 0:
		hero_qi_style = posmod(initial_qi_style, QiAuraVFX.STYLES.size())
	is_active = true
	_deterministic_frozen = false
	if hud != null:
		hud.set_story_locked(encounter_locked)
	stage.set_stage_active(true)
	grid.visible = true
	units_root.visible = true
	fx_root.visible = true
	if atmosphere_system != null:
		atmosphere_system.battle_roofs = _roofs_of(stage)
		atmosphere_system.set_battle_mode(true)
	hud.set_battle_visible(true)
	stage.reset_camera()
	_sync_figure_stretch() # 上一场镜头可能抬着，开场飘的字要按新机位算高低
	restart_battle(start_immediately_player_turn)
	stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	sync_atmosphere_hud()
	if not start_immediately_player_turn: # 门禁和截图直接进玩家回合，不放片头
		hud.play_intro()
	battle_entered.emit()


func request_exit_battle(immediate: bool = false) -> void:
	if not is_active:
		return
	battle_exited.emit()
	if immediate:
		exit_battle_immediate()


func exit_battle_immediate() -> void:
	_cast_generation += 1
	_end_slow()
	_set_hitstop_state(false)
	is_active = false
	phase = Phase.INACTIVE
	enemy_target = null
	for u in all_units:
		u.coiled_by = null
	_restore_front_art()
	_deterministic_frozen = false
	_clear_transient_fx()
	battle_closed.emit()
	if battle_sword_vfx != null:
		battle_sword_vfx.clear_all()
	if battle_cinematic_vfx != null:
		battle_cinematic_vfx.clear_all()
	if wudang_vfx != null:
		wudang_vfx.clear_all()
	for u: BattleUnit in all_units: # 招式演到一半退出：姿势、位移都收回来
		u.reset_impact_state()
		u.drop_aura(true)
	if hero != null:
		_stand_up()
		hero.set_facing_dir(hero.facing_dir)
	if hero != null and hero.qi_aura_vfx != null:
		hero.qi_aura_vfx.deactivate(0.0, true)
	if stage != null:
		stage.exit_cinematic_camera(0.1, true)
		stage.set_stage_active(false)
	grid.set_cinematic_hidden(false)
	grid.visible = false
	grid.clear_all_tiles()
	units_root.visible = false
	fx_root.visible = false
	hud.set_battle_visible(false)
	hud.stop_intro()
	hud.set_selected_skill(-1)
	hud.clear_floating_texts()
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, true)
		atmosphere_system.set_battle_mode(false)


## 玩家要求重开（R 键 / 按钮）。剧情遭遇不许重开，否则输了也能满血再来；切场过渡中也不响应
func request_restart() -> void:
	if encounter_locked or _transition_busy:
		return
	restart_battle(false)


func restart_battle(immediate_hero_turn: bool = false) -> void:
	hud.inspect_page.close()
	_cast_generation += 1
	_end_slow()
	_set_hitstop_state(false)
	_clear_transient_fx()
	if battle_sword_vfx != null:
		battle_sword_vfx.clear_all()
	if battle_cinematic_vfx != null:
		battle_cinematic_vfx.clear_all()
	if wudang_vfx != null:
		wudang_vfx.clear_all()
	if stage != null:
		stage.exit_cinematic_camera(0.1, true)
	if grid != null:
		grid.set_cinematic_hidden(false)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, true)

	round_number = 1
	has_moved_this_turn = false
	has_cast_this_turn = false
	selected_skill_idx = -1
	skill_cooldowns = [0, 0, 0, 0, 0, 0]
	hovered_cell = BattleGrid.INVALID_CELL
	aim_dir = Vector2i(1, 0)
	aim_center_cell = Vector2i(8, 5)
	active_unit = null
	_auto_think_timer = 0.0
	_hero_pending_atb_refund = 0.0
	_kill_atb_refund_used_this_turn = false
	_crit_atb_awarded_this_cast = false
	last_skill_crit_atb_gain = 0.0
	last_skill_kill_atb_refund = 0.0
	last_skill_combo_damage = 0
	last_enemy_hit_dodged = false

	_restore_front_art()
	hero.setup_hero(HERO_START_CELL, hero_qi_style)
	_watch_ward(hero)
	var gs := martial_system.get_game_state() if martial_system != null else null
	hero.set_stance("fist" if gs != null and not gs.has_sword_equipped() else "combat", 1) # 佩剑持剑，没剑抱拳架
	if martial_system != null and not use_prototype_hero_stats:
		apply_hero_growth_stats()
	if hero_hp_pct < 100.0:
		hero.hp = clampi(roundi(hero.max_hp * hero_hp_pct / 100.0), 1, hero.max_hp)
	_reset_enemy_units()
	get_tree().call_group(StatusFx.GROUP, "reset") # 上一局身上的效果不带进来
	_slip_this_turn = false
	_light_used = false
	_ult_used = false
	_sync_loadout()
	InnerArts.open_battle(hero)

	grid.sync_unit_facing_markers(all_units)
	hud.hide_result_banner()
	hud.hide_cast_banner()
	hud.clear_floating_texts()
	hud.stop_intro()
	hud.set_selected_skill(-1)
	hud.set_tooltip_skill(-1)
	hud.update_enemy_card(null)

	enemy_target = null
	battle_restarted.emit()
	if immediate_hero_turn:
		hero.atb = BattleUnit.ATB_MAX
		_begin_hero_turn()
	else:
		phase = Phase.ATB_TICK
		grid.clear_all_tiles()
		_refresh_hud_all()


func get_occupied_cells(exclude_unit: BattleUnit = null) -> Dictionary:
	var occ := {}
	for u in all_units:
		if u == null or not u.is_alive or u == exclude_unit:
			continue
		occ[u.grid_cell] = u
	return occ


## 被对手贴身盯着的格子：从这些格子走开要多花行动力（轻功是跳过去的，不受限）
func get_pressed_cells(mover: BattleUnit) -> Dictionary:
	var cells := {}
	if mover.is_player and _slip_this_turn:
		return cells
	for u in all_units:
		if u != null and u.is_friend() != mover.is_friend() and Ward.can_block(u):
			for d in BattleGrid.CARDINAL_DIRS:
				cells[u.grid_cell + d] = true
	return cells


## u 的对手里还站着的
func get_foes(u: BattleUnit) -> Array[BattleUnit]:
	return all_units.filter(func(o: BattleUnit) -> bool: return o != null and o.is_alive and o.is_friend() != u.is_friend())


## 护体挨了一下：没破只闪一下护体条，打破才飘字
func _on_ward_struck(u: BattleUnit, event: String) -> void:
	hud.play_ward_hit(u.unit_id, event)
	var head := u.get_head_world_pos() + Vector3(0.0, 0.72, 0.0)
	if event == "break":
		_sync_aura(u)
		hud.spawn_floating_text(head, camera, "破体!", Color(1.00, 0.90, 0.62), true, false, 2, Vector2(-46.0, 0.0))


## 内伤重的那几下跳个字，零碎的看真气条就够了
func _on_inner_struck(u: BattleUnit, amount: int) -> void:
	if amount * 100 >= InnerInjury.full_qi(u) * 6:
		hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.30, 0.0), camera, "内伤 -%d" % amount, INNER_COLOR, false, false, 1, Vector2(58.0, 30.0))


func _watch_ward(u: BattleUnit) -> void:
	if not u.ward_struck.is_connected(_on_ward_struck):
		u.ward_struck.connect(_on_ward_struck)
		u.inner_struck.connect(_on_inner_struck)


func get_unit_at_cell(cell: Vector2i) -> BattleUnit:
	for u in all_units:
		if u != null and u.is_alive and u.grid_cell == cell:
			return u
	return null


func _begin_hero_turn() -> void:
	# 「撑过几回合」的遭遇（拜师试剑）：打满回合数、又轮到主角时算过关
	var survive := int(_encounter_rule("survive_rounds"))
	if survive > 0 and round_number > survive:
		_declare_victory(str(EnemyAI.get_encounter(current_encounter).get("survive_text", _get_victory_text())))
		return
	if survive > 0:
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "第 %d 回合 / 撑过 %d 回合" % [round_number, survive], Color(0.92, 0.84, 0.58))
	for d in dummies:
		if d.scripted and d.is_alive and not d.script_done():
			hud.spawn_floating_text(hero.get_head_world_pos(), camera, "已接 %d 招 / 共 %d 招" % [d.script_step, d.enemy_skill_ids.size()], Color(0.92, 0.84, 0.58))
	active_unit = hero
	phase = Phase.PLAYER_TURN
	last_skill_summary = {}
	has_moved_this_turn = false
	selected_skill_idx = -1
	_hero_pending_atb_refund = 0.0
	_kill_atb_refund_used_this_turn = false
	_crit_atb_awarded_this_cast = false
	has_cast_this_turn = false
	hero.stamina = mini(hero.max_stamina, hero.stamina + STAMINA_PER_TURN)

	_slip_this_turn = false
	InnerArts.begin_turn(hero)
	hero.move_bonus = hero.next_move_bonus
	hero.next_move_bonus = 0
	_tick_statuses(hero)
	if not Statuses.is_frozen(hero): # 寒霜叠满，冷却停转
		for i in range(skill_cooldowns.size()):
			if skill_cooldowns[i] > 0:
				skill_cooldowns[i] -= 1
	if hero.qinggong_buff_turns > 0:
		hero.qinggong_buff_turns -= 1

	_enter_move_mode()
	_auto_think_timer = 0.28
	_refresh_hud_all()
	hero_turn_began.emit()


func _enter_move_mode() -> void:
	selected_skill_idx = -1
	valid_range_cells.clear()
	current_aoe_cells.clear()
	grid.clear_path_preview()
	hud.set_selected_skill(-1)
	hud.set_hit_preview({})

	if has_moved_this_turn:
		reachable_cells.clear()
		grid.clear_all_tiles()
	else:
		var occ := get_occupied_cells(hero)
		# Hero's own cell is NOT shaded blue (clean Wandering Sword look)
		reachable_cells = grid.compute_reachable_cells(hero.grid_cell, hero.get_effective_move_range(), occ, get_pressed_cells(hero))
		var tmap := {}
		for c in reachable_cells:
			tmap[c] = BattleGrid.TileState.MOVE_BLUE
		grid.set_tiles(tmap, hero.grid_cell, hovered_cell)
	_refresh_hover_feedback()


## 武学面板里学过才能在战斗里用；没接成长系统时（孤立测试）视为全会
func is_skill_learned(skill_idx: int) -> bool:
	if skill_idx < 0 or skill_idx >= skills.size():
		return false
	var sid := str(skills[skill_idx]["id"])
	return martial_system == null or sid == "bare_fist" or martial_system.learned_skill_ranks.has(sid)


## 会这一招但没佩剑
func is_sword_missing(skill_idx: int) -> bool:
	return martial_system != null and is_skill_learned(skill_idx) and martial_system.is_sword_missing(str(skills[skill_idx]["id"]))


func select_skill(skill_idx: int) -> bool:
	if phase != Phase.PLAYER_TURN:
		return false
	if skill_idx < 0 or skill_idx >= skills.size():
		return false
	if not is_skill_learned(skill_idx):
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "尚未学会", Color(0.82, 0.80, 0.74))
		return false
	if is_sword_missing(skill_idx):
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "没佩剑，用不了", Color(0.94, 0.60, 0.49))
		return false
	var sk := skills[skill_idx]
	if skill_cooldowns[skill_idx] > 0:
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "冷却中(%d)" % skill_cooldowns[skill_idx], Color(0.95, 0.72, 0.35))
		return false
	if not can_afford(skill_idx):
		var tired := hero.stamina < get_stamina_cost(skill_idx)
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "精力不足" if tired else "真气不足", Color(0.66, 0.86, 0.52) if tired else Color(0.45, 0.85, 1.0))
		return false

	selected_skill_idx = skill_idx
	hud.set_selected_skill(skill_idx)
	grid.clear_path_preview()

	# Default aim toward nearest alive dummy so aiming feedback shows immediately even before moving mouse!
	var nearest := _find_nearest_alive_dummy(hero.grid_cell)
	if nearest != null:
		aim_dir = _dominant_cardinal(nearest.grid_cell - hero.grid_cell)
		aim_center_cell = nearest.grid_cell
		# Clamp ult center inside range if needed
		if str(sk["target_mode"]) == "GROUND_CELL" and BattleGrid.manhattan(hero.grid_cell, aim_center_cell) > int(sk["range"]):
			aim_center_cell = _clamp_cell_to_range(hero.grid_cell, nearest.grid_cell, int(sk["range"]))
	else:
		aim_dir = hero.facing_dir
		aim_center_cell = hero.grid_cell

	_recompute_skill_preview()
	return true


func cancel_skill_selection() -> void:
	if phase != Phase.PLAYER_TURN:
		return
	if selected_skill_idx != -1:
		hud.set_tooltip_skill(-1)
		_enter_move_mode()


func get_skill_range_cells(skill_idx: int, caster_cell: Vector2i) -> Array[Vector2i]:
	var sk := skills[skill_idx]
	var mode := str(sk["target_mode"])
	var rng := int(sk["range"])
	var cells: Array[Vector2i] = []

	if mode == "SELF":
		cells.append(caster_cell)
		return cells

	if mode == "CARDINAL_DIR":
		var seen := {}
		for d in BattleGrid.CARDINAL_DIRS:
			for c in compute_skill_aoe_cells(skill_idx, caster_cell, d, caster_cell + d):
				if not seen.has(c):
					seen[c] = true
					cells.append(c)
		return cells

	var occ := get_occupied_cells(hero)
	for r in range(BattleStage.ROWS):
		for c in range(BattleStage.COLS):
			var cell := Vector2i(c, r)
			var dist := BattleGrid.manhattan(caster_cell, cell)
			if dist == 0 or dist > rng:
				continue
			if mode == "EMPTY_CELL" and occ.has(cell):
				continue
			cells.append(cell)
	return cells


func compute_skill_aoe_cells(skill_idx: int, caster_cell: Vector2i, dir: Vector2i, target_cell: Vector2i) -> Array[Vector2i]:
	var sk := skills[skill_idx]
	var aoe_type := str(sk["aoe_type"])
	var out: Array[Vector2i] = []
	var d := _dominant_cardinal(dir)
	var perp := Vector2i(-d.y, d.x)

	match aoe_type:
		"SINGLE":
			var c := caster_cell + d
			if BattleStage.is_in_bounds(c):
				out.append(c)
		"LINE_2", "LINE_3":
			for step in range(1, 3 if aoe_type == "LINE_2" else 4):
				var c := caster_cell + d * step
				if BattleStage.is_in_bounds(c):
					out.append(c)
		"FAN_3X2":
			for depth: int in range(1, 3):
				for lat: int in [-1, 0, 1]:
					var c: Vector2i = caster_cell + d * depth + perp * lat
					if BattleStage.is_in_bounds(c):
						out.append(c)
		"BLOCK_3X2": # 从远到近，打退的时候前面的人先让开
			for depth: int in [2, 1]:
				for lat: int in [-1, 0, 1]:
					var c: Vector2i = caster_cell + d * depth + perp * lat
					if BattleStage.is_in_bounds(c):
						out.append(c)
		"SQUARE_3X3":
			for dz: int in [-1, 0, 1]:
				for dx: int in [-1, 0, 1]:
					var c: Vector2i = target_cell + Vector2i(dx, dz)
					if BattleStage.is_in_bounds(c):
						out.append(c)
		"DISC_5X5": # 5×5 去掉四个角
			for dz: int in range(-2, 3):
				for dx: int in range(-2, 3):
					var c: Vector2i = target_cell + Vector2i(dx, dz)
					if absi(dx) + absi(dz) < 4 and c != caster_cell and BattleStage.is_in_bounds(c):
						out.append(c)
		"QINGGONG":
			if BattleStage.is_in_bounds(target_cell) and target_cell != caster_cell:
				out.append(target_cell)
		"SELF":
			out.append(caster_cell)
		"RING_1":
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					var c: Vector2i = caster_cell + Vector2i(dx, dz)
					if c != caster_cell and BattleStage.is_in_bounds(c):
						out.append(c)
	return out


## 这一招的威力倍率：重数、装着就有的加成、要引爆和用光的层数、五行真气够不够都算进去
static func power_mult(attacker: BattleUnit, sk: Dictionary, defender: BattleUnit = null, crowd: int = 0) -> float:
	var sid := str(sk["id"])
	var m := float(sk["mult"]) * float(attacker.rank_mults.get(sid, 1.0)) + (attacker.skill_mult_bonus if attacker.is_player else 0.0)
	if bool(sk.get("detonate", false)):
		m += (SWORD_QI_MULT + float(sk.get("detonate_bonus", 0.0))) * attacker.sword_qi
	if defender != null and bool(sk.get("burst_mianjin", false)):
		m += (IRON_MIANJIN_MULT + float(sk.get("mianjin_bonus", 0.0))) * defender.mianjin
	m *= WudangTriad.spend_mult(attacker, sk)
	if defender != null and Statuses.layers(defender, "bleed") > 0:
		m *= 1.0 + float(sk.get("bleed_bonus", 0.0))
	if crowd >= 3:
		m *= 1.0 + float(sk.get("crowd_bonus", 0.0))
	return m * (1.0 + MovePerks.worn_bonus(attacker.worn_perks, sid)) * Wuxing.fulfil(attacker, sid)


## 罩住几个敌人
func _count_foes(cells: Array[Vector2i]) -> int:
	var n := 0
	for c in cells:
		var u := get_unit_at_cell(c)
		n += int(u != null and not u.is_friend())
	return n


func estimate_damage(attacker: BattleUnit, defender: BattleUnit, skill_idx: int, from_cell: Vector2i) -> Dictionary:
	var sk := skills[skill_idx]
	var mult := float(sk["mult"])
	var rel := BattleUnit.compute_attack_relation(from_cell, defender.grid_cell, defender.facing_dir)
	if mult <= 0.0:
		return {"damage": 0, "raw": 0, "break_power": 0, "ward": "none", "relation": rel}
	# Pierce uses 0.42 defense coefficient; defender defense strictly obeys 25% floor formula
	var def_coeff := 0.42 if str(sk["id"]) == "dragon_pierce" else 0.55
	var eff_def := defender.get_effective_def()
	var def_eff := eff_def * def_coeff
	var eff_mult := power_mult(attacker, sk, defender, _crowd)
	var base := maxf(28.0, float(attacker.atk) * eff_mult - def_eff)
	var qi_mult := InnerArts.deal_mult(attacker, Wuxing.skill_vein(attacker, str(sk["id"]))) * (1.0 + attacker.next_hit_bonus)
	# 铁臂架招与督脉正面减伤协调叠加（上限 <= 0.70）：正面 ×(1 - front_dr)，侧/背照常 1.15 / 1.30
	var rel_type := str(rel["type"])
	var total := EnemyAI.apply_guard_reduction(defender, rel_type, base * qi_mult * InnerArts.take_mult(defender), float(rel["mult"]))
	var front_dr := defender.get_effective_front_dr() if rel_type == "FRONT" else 0.0
	var power := Ward.skill_power(attacker, str(sk["id"]), defender)
	var warded := Ward.preview(defender, power, total)
	var share := float(InnerInjury.SHARE.get(str(sk["id"]), 0.0))
	var blocked := WudangTriad.preview_block(defender, defender.guiyuan, int(warded["damage"]))
	var split := InnerInjury.preview(defender, int(blocked["damage"]), share)
	return {
		"damage": int(split["outer"]),
		"wound": int(split["wound"]),
		"inner_share": share,
		"raw": total,
		"break_power": power,
		"ward": str(warded["state"]),
		"relation": rel,
		"guarded": defender.guard_turns > 0 and rel_type == "FRONT",
		"front_dr": front_dr,
		"effective_def": eff_def,
		"matchup": Wuxing.matchup(Wuxing.skill_vein(attacker, str(sk["id"])), defender.vein) if defender.ward > 0 else 1.0,
		"crit_rate": attacker.crit_rate,
		"crit_damage_mult": attacker.crit_damage_mult,
		"dodge_rate": defender.dodge_rate,
		"combo_rate": attacker.combo_rate,
	}


func _recompute_skill_preview() -> void:
	if selected_skill_idx < 0:
		return
	var sk := skills[selected_skill_idx]
	var mode := str(sk["target_mode"])
	valid_range_cells = get_skill_range_cells(selected_skill_idx, hero.grid_cell)

	if hovered_cell != BattleGrid.INVALID_CELL:
		if mode == "CARDINAL_DIR" and hovered_cell != hero.grid_cell:
			aim_dir = _dominant_cardinal(hovered_cell - hero.grid_cell)
		elif mode == "GROUND_CELL" and valid_range_cells.has(hovered_cell):
			aim_center_cell = hovered_cell
		elif mode == "EMPTY_CELL" and valid_range_cells.has(hovered_cell):
			aim_center_cell = hovered_cell

	if mode == "SELF":
		aim_center_cell = hero.grid_cell
	elif mode == "EMPTY_CELL" and not valid_range_cells.has(aim_center_cell):
		if not valid_range_cells.is_empty():
			aim_center_cell = valid_range_cells[0]

	current_aoe_cells = compute_skill_aoe_cells(selected_skill_idx, hero.grid_cell, aim_dir, aim_center_cell)

	var tmap := {}
	var range_state := BattleGrid.TileState.QINGGONG_CYAN if mode == "EMPTY_CELL" else (BattleGrid.TileState.SELF_JADE if mode == "SELF" else BattleGrid.TileState.RANGE_GOLD)
	for rc in valid_range_cells:
		tmap[rc] = range_state

	if mode == "CARDINAL_DIR" or mode == "GROUND_CELL":
		for ac in current_aoe_cells:
			tmap[ac] = BattleGrid.TileState.AOE_CRIMSON
	elif mode == "SELF":
		if float(sk["mult"]) > 0.0:
			for ac in current_aoe_cells:
				tmap[ac] = BattleGrid.TileState.AOE_CRIMSON
		tmap[hero.grid_cell] = BattleGrid.TileState.SELF_JADE

	var focus_cell := hovered_cell if hovered_cell != BattleGrid.INVALID_CELL else aim_center_cell
	grid.set_tiles(tmap, hero.grid_cell, focus_cell)

	if mode == "EMPTY_CELL" and valid_range_cells.has(aim_center_cell):
		grid.show_path_preview(hero.grid_cell, [aim_center_cell], true)
	else:
		grid.clear_path_preview()

	# 会被打到的敌人头顶写预计伤害和方位；右侧竖幅写其中一个（鼠标指着谁就写谁）
	var hits := {}
	_crowd = _count_foes(current_aoe_cells)
	if float(sk["mult"]) > 0.0:
		for ac in current_aoe_cells:
			var tu := get_unit_at_cell(ac)
			if tu != null and not tu.is_friend():
				hits[tu.unit_id] = estimate_damage(hero, tu, selected_skill_idx, hero.grid_cell)
	hud.set_hit_preview(hits)
	var preview_target: BattleUnit = null
	if hovered_cell != BattleGrid.INVALID_CELL:
		var hu := get_unit_at_cell(hovered_cell)
		if hu != null and not hu.is_friend():
			preview_target = hu
	if preview_target == null:
		for ac in current_aoe_cells:
			var au := get_unit_at_cell(ac)
			if au != null and not au.is_friend():
				preview_target = au
				break
	hud.update_enemy_card(preview_target)


func _refresh_hover_feedback() -> void:
	if phase != Phase.PLAYER_TURN:
		return
	if selected_skill_idx >= 0:
		_recompute_skill_preview()
		return

	grid.set_hovered_cell(hovered_cell)
	if hovered_cell != BattleGrid.INVALID_CELL and reachable_cells.has(hovered_cell):
		var occ := get_occupied_cells(hero)
		var path := grid.find_astar_path(hero.grid_cell, hovered_cell, occ, hero.get_effective_move_range(), get_pressed_cells(hero))
		grid.show_path_preview(hero.grid_cell, path, false)
	else:
		grid.clear_path_preview()

	# 鼠标指着敌人时，右侧竖幅写他的气血和状态
	var hu := get_unit_at_cell(hovered_cell) if hovered_cell != BattleGrid.INVALID_CELL else null
	if hu != null and not hu.is_friend():
		hud.update_enemy_card(hu)
	else:
		hud.update_enemy_card(null)


func execute_hero_move(dest_cell: Vector2i, instant: bool = false) -> bool:
	if phase != Phase.PLAYER_TURN or has_moved_this_turn:
		return false
	if not reachable_cells.has(dest_cell):
		return false
	var occ := get_occupied_cells(hero)
	var path := grid.find_astar_path(hero.grid_cell, dest_cell, occ, hero.get_effective_move_range(), get_pressed_cells(hero))
	if path.is_empty():
		return false

	has_moved_this_turn = true
	selected_skill_idx = -1
	hud.set_selected_skill(-1)
	grid.clear_path_preview()
	grid.clear_all_tiles()

	if instant:
		var last_dir := path[path.size() - 1] - (path[path.size() - 2] if path.size() >= 2 else hero.grid_cell)
		hero.set_grid_cell(dest_cell, true)
		_pay_bleed(hero, path.size())
		hero.set_facing_dir(last_dir)
		hero.set_sheet("walk")
		hero.set_frame(0)
		grid.sync_unit_facing_markers(all_units)
		_enter_move_mode()
		_refresh_hud_all()
		return true

	phase = Phase.ANIMATING
	_animate_hero_path(path)
	return true


func _animate_hero_path(path: Array[Vector2i]) -> void:
	hero.set_sheet("run")
	hero.set_dust_emitting(true)
	var step_dur := 0.16 / speed_mult
	var steps := 0.0

	for step_cell in path:
		var d := step_cell - hero.grid_cell
		hero.set_facing_dir(d)
		var start_w := hero.position
		var end_w := BattleStage.grid_to_world(step_cell)
		var t := 0.0
		while t < step_dur:
			if not is_active:
				return
			t += get_process_delta_time()
			var frac := clampf(t / step_dur, 0.0, 1.0)
			hero.position = start_w.lerp(end_w, frac)
			hero.set_frame(PlayerController.gait_col((steps + frac) * 5.0, true)) # 一格五帧，两格半跑完一轮
			await get_tree().process_frame
		steps += 1.0
		hero.set_grid_cell(step_cell, true)
		grid.sync_unit_facing_markers(all_units)

	hero.set_dust_emitting(false)
	hero.set_sheet("walk")
	hero.set_frame(0)
	_pay_bleed(hero, path.size())
	phase = Phase.PLAYER_TURN
	_enter_move_mode()
	_refresh_hud_all()


func execute_hero_skill(skill_idx: int, target_cell: Vector2i, dir_override: Vector2i = Vector2i.ZERO, instant: bool = false) -> Dictionary:
	var summary := {"executed": false, "hits": [], "total_damage": 0}
	if phase != Phase.PLAYER_TURN:
		return summary
	if not is_skill_learned(skill_idx) or is_sword_missing(skill_idx):
		return summary

	var sk := skills[skill_idx]
	var cost := get_effective_skill_qi_cost(skill_idx)
	if skill_cooldowns[skill_idx] > 0 or not can_afford(skill_idx):
		return summary

	var mode := str(sk["target_mode"])
	var range_cells := get_skill_range_cells(skill_idx, hero.grid_cell)
	var use_dir := dir_override if dir_override != Vector2i.ZERO else (
		_dominant_cardinal(target_cell - hero.grid_cell) if target_cell != hero.grid_cell else aim_dir
	)
	var use_target := target_cell

	if mode == "EMPTY_CELL":
		if not range_cells.has(use_target):
			return summary
	elif mode == "GROUND_CELL":
		if not range_cells.has(use_target):
			return summary
	elif mode == "SELF":
		use_target = hero.grid_cell

	var aoe_cells := compute_skill_aoe_cells(skill_idx, hero.grid_cell, use_dir, use_target)
	if aoe_cells.is_empty():
		return summary

	# Deduct Qi & start cooldown
	has_cast_this_turn = true
	last_qi_gain = roundi(int(sk["qi_gain"]) * Statuses.qi_mult(hero))
	if str(sk["id"]) == "qi_channel" and hero.front_art != "":
		last_qi_gain = InnerArts.channel_qi(hero, cost, last_qi_gain)
	else:
		hero.qi = clampi(hero.qi - cost + last_qi_gain, 0, hero.max_qi)
	hero.stamina -= get_stamina_cost(skill_idx)
	skill_cooldowns[skill_idx] = int(sk["cd"])
	_light_used = _light_used or skill_idx == 4
	_ult_used = _ult_used or skill_idx == 3
	_crowd = _count_foes(aoe_cells)
	_cast_before = {"burning": [], "marked": [], "broken": [], "held": {}}
	for foe in get_foes(hero):
		if Statuses.layers(foe, "burn") > 0:
			_cast_before["burning"].append(foe.unit_id)
		if Statuses.layers(foe, "burn") + Statuses.layers(foe, "slack") > 0:
			_cast_before["marked"].append(foe.unit_id)
		if foe.ward_broken > 0:
			_cast_before["broken"].append(foe.unit_id)
		_cast_before["held"][foe.unit_id] = _held_layers(foe, hero, 0.0)
	if mode == "CARDINAL_DIR": # 打哪边就朝哪边，击退也按这个方向
		hero.set_facing_dir(use_dir)
	elif use_target != hero.grid_cell:
		hero.face_toward_cell(use_target)

	var skill_id := str(sk["id"])
	summary["executed"] = true
	summary["skill_id"] = skill_id
	last_skill_summary = summary

	hud.set_tooltip_skill(-1)
	hud.set_selected_skill(-1)
	hud.set_hit_preview({})
	hud.update_enemy_card(null)
	grid.clear_path_preview()

	# Reset per-skill telemetry before execution
	last_skill_id = skill_id
	last_skill_duration_sec = 0.0
	last_skill_used_cinematic_cam = false
	last_skill_min_cam_pitch_deg = stage.get_current_pitch_deg()
	last_skill_min_cam_y = stage.get_camera_y()
	last_skill_grid_was_hidden = false
	last_skill_max_dim = atmosphere_system.get_cinematic_dim() if atmosphere_system != null else 0.0
	last_skill_banner_shown = false
	last_skill_hitstop_count = 0
	last_skill_slow_sec = 0.0
	last_skill_wave_damage_sum = 0
	last_skill_expected_damage_sum = 0
	last_skill_peak_hit_flash = 0.0
	last_skill_peak_knockback_dist = 0.0
	_crit_atb_awarded_this_cast = false
	last_skill_crit_atb_gain = 0.0
	last_skill_kill_atb_refund = 0.0
	last_skill_combo_damage = 0

	# v8.1 Cinematic rules:
	# - Skill 1 (basic_thrust): STRICTLY stays top-down, NO right ink banner, NO dimming!
	# - Skills 2/3/4/6: Immediately hide ALL grid tiles/paths/chevrons, show splashed-ink banner!
	var is_cinematic_skill := skill_id in ["dragon_pierce", "cuihu_sweep", "sword_array_ult", "qi_channel", "taiji_sword", "zhenwu_sword", "liangyi_sword"] or sk.has("cinematic")
	if is_cinematic_skill:
		grid.clear_all_tiles()
		grid.set_cinematic_hidden(true)
		last_skill_grid_was_hidden = true
		var banner_title := str(sk["name"])
		var banner_accent := _get_skill_accent_color(skill_id)
		var hold_s := 1.15
		if skill_id == "qi_channel":
			banner_title = _qi_channel_title(banner_title)
			banner_accent = hero.qi_aura_vfx.get_style_accent_color() if hero.qi_aura_vfx != null else banner_accent
			hold_s = 1.48 / speed_mult
		elif skill_id == "dragon_pierce":
			hold_s = 1.05 / speed_mult
		elif skill_id == "cuihu_sweep":
			hold_s = 1.42 / speed_mult
		elif skill_id == "sword_array_ult":
			hold_s = 2.55 / speed_mult
		elif skill_id == "taiji_sword":
			hold_s = 2.20 / speed_mult
		elif skill_id == "zhenwu_sword":
			hold_s = 2.70 / speed_mult
		elif skill_id == "liangyi_sword":
			hold_s = 1.60 / speed_mult
		elif sk.has("cinematic"):
			hold_s = float(sk["cinematic"]) / speed_mult
		hud.show_cast_banner(banner_title, banner_accent, false, hold_s)
		last_skill_banner_shown = true
	elif skill_id in ["snow_qinggong", "heyun_step", "tiyun_zong", "liuyun_sword", "cotton_palm", "tiger_claw"]:
		grid.clear_all_tiles()
		hud.show_cast_banner(str(sk["name"]), _get_skill_accent_color(skill_id), false, 0.72 / speed_mult)
		last_skill_banner_shown = true
	else:
		# Basic thrust: clear tactical tiles without cinematic hide or ink banner
		grid.clear_all_tiles()
		hud.hide_cast_banner()

	# Apply immediate state mutations for deterministic verification or animated execution
	if instant:
		_resolve_skill_effects(skill_idx, use_dir, use_target, aoe_cells, summary)
		if is_cinematic_skill:
			grid.set_cinematic_hidden(false)
		_finish_cast(sk, summary)
		if bool(sk["ends_turn"]):
			_finish_hero_turn()
		else:
			selected_skill_idx = -1
			_enter_move_mode()
			_refresh_hud_all()
		return summary

	phase = Phase.ANIMATING
	_animate_skill_cast(skill_idx, use_dir, use_target, aoe_cells, summary)
	return summary


func _resolve_skill_effects(skill_idx: int, use_dir: Vector2i, use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary) -> void:
	var sk := skills[skill_idx]
	var skill_id := str(sk["id"])
	var qi_ov := _get_sword_qi_override()

	if skill_id == "snow_qinggong":
		# Vault instantly to empty destination with 3 frost-cyan afterimages & +2 move buff without ending turn!
		var old_w := hero.position
		var new_w := BattleStage.grid_to_world(use_target)
		for frac in [0.15, 0.45, 0.75]:
			var gp := old_w.lerp(new_w, frac)
			gp.y += sin(frac * PI) * 0.48
			hero.spawn_afterimage(fx_root, gp)
		hero.set_grid_cell(use_target, true)
		hero.qinggong_buff_turns = 2
		# After vaulting, automatically face nearest dummy so follow-up strike feels intuitive!
		var near_d := _find_nearest_alive_dummy(hero.grid_cell)
		if near_d != null:
			hero.face_toward_cell(near_d.grid_cell)
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "轻身 移+2", Color(0.54, 0.96, 1.00))
		_after_landing()
		grid.sync_unit_facing_markers(all_units)
		return

	if skill_id in ["heyun_step", "tiyun_zong"]:
		_land_qinggong(use_target)
		return

	if skill_id == "qi_channel":
		_start_hero_channel()
		if hero.qi_aura_vfx != null:
			hero.qi_aura_vfx.set_guard_mode(true)
		if not _is_gentle_channel():
			if atmosphere_system != null:
				atmosphere_system.trigger_qi_gust(1.30)
			stage.trigger_camera_shake(0.08, 0.25)
		return

	# Offensive martial skills: spawn appropriate 3D VFX
	if skill_id == "basic_thrust":
		battle_sword_vfx.trigger_slash(hero.position, hero.facing_row, 0, qi_ov)
	elif skill_id == "dragon_pierce":
		battle_sword_vfx.trigger_slash(hero.position, hero.facing_row, 1, qi_ov)
		_spawn_pierce_beam_vfx(hero.grid_cell, use_dir, qi_ov)
	elif skill_id == "cuihu_sweep":
		battle_sword_vfx.trigger_slash(hero.position, hero.facing_row, 0, qi_ov)
		var fwd_v := Vector3(float(use_dir.x), 0.0, float(use_dir.y))
		battle_sword_vfx.trigger_slash(hero.position + fwd_v * 0.65, hero.facing_row, 1, qi_ov)
	elif skill_id == "sword_array_ult":
		_spawn_sword_array_ult_vfx(BattleStage.grid_to_world(use_target), qi_ov, false)
		stage.trigger_camera_shake(0.18, 0.42)
		if atmosphere_system != null:
			atmosphere_system.trigger_qi_gust(1.50)

	# Compute & apply directional + meridian damage (crit / dodge / combo / kill ATB) to every alive enemy inside AOE
	var is_heavy := skill_id in ["cuihu_sweep", "sword_array_ult", "dragon_pierce", "taiji_sword", "zhenwu_sword", "liangyi_sword", "iron_palm", "taiji_fist"]
	for cell in aoe_cells:
		var target_u := get_unit_at_cell(cell)
		if target_u == null or target_u.is_friend():
			continue
		var res := _resolve_hero_hit_damage(skill_idx, target_u)
		var rel: Dictionary = res["relation"]
		if bool(res["dodged"]):
			(summary["hits"] as Array).append({
				"unit_id": target_u.unit_id,
				"damage": 0,
				"base_damage": int(res["base_damage"]),
				"relation": str(rel["type"]),
				"mult": float(rel["mult"]),
				"crit": false,
				"dodged": true,
				"combo_triggered": false,
				"combo_damage": 0,
				"defeated": false,
			})
			hud.spawn_floating_text(target_u.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
			continue

		var dmg: int = int(res["damage"])
		var base_dmg: int = int(res["base_damage"])
		var is_crit: bool = bool(res["crit"])
		var defeated := target_u.apply_damage(dmg, is_heavy or is_crit or str(rel["type"]) == "BACK", hero.position)
		if is_crit:
			_try_award_crit_atb_bonus(summary)

		summary["total_damage"] = int(summary["total_damage"]) + dmg
		var hit_entry := {
			"unit_id": target_u.unit_id,
			"damage": dmg,
			"base_damage": base_dmg,
			"relation": str(rel["type"]),
			"mult": float(rel["mult"]),
			"crit": is_crit,
			"dodged": false,
			"combo_triggered": false,
			"combo_damage": 0,
			"defeated": defeated,
		}
		(summary["hits"] as Array).append(hit_entry)

		# Bold outlined floating combat text scaled by skill tier & crit
		var ftxt := "-%d" % dmg
		var fcol := Color(1.00, 0.94, 0.72)
		var f_tier := 1 if skill_id == "basic_thrust" else (3 if skill_id == "sword_array_ult" else 2)
		if str(rel["type"]) == "BACK":
			ftxt = ("背击暴击! -%d" % dmg) if is_crit else ("背击! -%d" % dmg)
			fcol = Color(1.00, 0.30, 0.18)
		elif str(rel["type"]) == "SIDE":
			ftxt = ("侧击暴击! -%d" % dmg) if is_crit else ("侧击 -%d" % dmg)
			fcol = Color(1.00, 0.62, 0.16) if is_crit else Color(1.00, 0.78, 0.24)
		elif is_crit:
			ftxt = "暴击! -%d" % dmg
			fcol = Color(1.00, 0.56, 0.18)
			f_tier = maxi(f_tier, 2)
		hud.spawn_floating_text(target_u.get_head_world_pos(), camera, ftxt, fcol, f_tier >= 2 or is_crit, false, f_tier)
		if defeated:
			hud.spawn_floating_text(target_u.get_head_world_pos() + Vector3(0.0, 0.42, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
			_try_award_kill_atb_refund(summary)
		else:
			_try_resolve_single_combo_followup(skill_idx, target_u, base_dmg, hit_entry, summary)
		_apply_hit_effects(sk, target_u, true)

	if skill_id in ["basic_thrust", "taiyi_sword", "wudang_fist", "bare_fist"]:
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "+%d 真气" % last_qi_gain, Color(0.40, 0.90, 1.00), false, false, 0)
	if (summary["hits"] as Array).any(func(h: Dictionary) -> bool: return not bool(h["dodged"])):
		_settle_sword_qi(sk, int(sk.get("sword_qi", 0)))

	grid.sync_unit_facing_markers(all_units)


# ==============================================================================
# v8.1 Real Hit-Stop & Cinematic Choreographed Skill Coroutines
# ==============================================================================
func _set_hitstop_state(paused: bool) -> void:
	hitstop_active = paused
	for u in all_units:
		if is_instance_valid(u):
			u.set_hitstop_frozen(paused)
	if battle_sword_vfx != null:
		battle_sword_vfx.set_paused(paused)
	if battle_cinematic_vfx != null:
		battle_cinematic_vfx.set_paused(paused)
	if wudang_vfx != null:
		wudang_vfx.set_paused(paused)


func _do_hitstop(duration_sec: float, gen: int) -> bool:
	if not is_active or _cast_generation != gen:
		return false
	var real_dur := duration_sec / (1.0 if speed_mult < 1.5 else 1.45)
	_hitstop_count += 1
	last_skill_hitstop_count += 1
	_set_hitstop_state(true)
	var elapsed := 0.0
	while elapsed < real_dur:
		await get_tree().process_frame
		if not is_active or _cast_generation != gen:
			_set_hitstop_state(false)
			return false
		elapsed += get_process_delta_time()
	_set_hitstop_state(false)
	return true


## 绝式打中之后的慢放：全场一起慢下来，最后一小段再缓缓放回原速。sec 是一倍速下慢放占多少真实时间，
## 二倍速按比例缩短。中途退出战斗也会把时间放回去
func _slow_beat(sec: float, gen: int) -> bool:
	if not is_active or _cast_generation != gen:
		return false
	if _transition_busy: # 打中那一刻正好在撤离，幕布已经在合，不再慢
		return true
	_slow_base = Engine.time_scale
	_slowing = true
	last_skill_slow_sec = 0.0
	var elapsed := 0.0
	while elapsed < sec: # 按当下的倍速累计，慢到一半切倍速也对得上
		Engine.time_scale = _slow_base * lerpf(SLOW_SCALE, 1.0, smoothstep(0.72, 1.0, elapsed / sec))
		await get_tree().process_frame
		if not is_active or _cast_generation != gen: # 退出和重开那边已经放回原速，这里不能再动，可能又开了一场
			return false
		if not _slowing: # 正在撤离，幕布要按原速合上
			return true
		var real := get_process_delta_time() * _slow_base / Engine.time_scale
		last_skill_slow_sec += real
		elapsed += real * speed_mult
	_end_slow()
	return true


## 时间马上放回原速。退出、重开、换遭遇、撤离都要叫，不能等慢放自己醒来
func _end_slow() -> void:
	if _slowing:
		_slowing = false
		Engine.time_scale = _slow_base


func _exit_tree() -> void:
	_end_slow()


## 绝式收尾：打中后让招式先冲出去一点，再慢放，然后直接切回俯视，余波接着散。没打中人就不慢放
func _slow_finish(landed: bool, gen: int) -> bool:
	if not await _wait_scaled(0.14 if landed else 0.45, gen): return false
	if landed and not await _slow_beat(SLOW_SEC, gen): return false
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 3.2)
	stage.exit_cinematic_camera(0.08, true)
	return true


func _wait_scaled(sec: float, gen: int) -> bool:
	var elapsed := 0.0
	while elapsed < sec: # 按当下的倍速累计，演到一半切倍速也对得上
		await get_tree().process_frame
		if not is_active or _cast_generation != gen:
			return false
		elapsed += get_process_delta_time() * speed_mult
	return true


## 运功后剑光染成斗气色；主修了心法就不染，和 _get_cinematic_palette 一致
func _get_sword_qi_override() -> Dictionary:
	if hero == null or hero.qi_buff_turns <= 0 or hero.qi_aura_vfx == null or hero.qi_aura_vfx.active_vein_id != "":
		return {}
	return hero.qi_aura_vfx.get_sword_qi_override()


## 运功时右侧大字：写主修心法的名字，还没学心法就写招式名；
## 演示战斗和按 V 换过的经典斗气（没有脉系）写斗气名
func _qi_channel_title(skill_name: String) -> String:
	if hero.qi_aura_vfx == null:
		return "碧海青莲"
	if hero.qi_aura_vfx.active_vein_id == "":
		return hero.qi_aura_vfx.get_style_name()
	var art := martial_system.get_primary_art() if martial_system != null else null
	return art.display_name if art != null else skill_name


func _get_cinematic_palette(skill_id: String) -> Dictionary:
	var use_qi_style := hero_qi_style
	var qi_buffed := hero != null and hero.qi_buff_turns > 0
	# 主修了心法就按心法的脉系上色；没有脉系（演示战斗、按 V 换过斗气）才用三套经典色
	var vein_id := hero.qi_aura_vfx.active_vein_id if hero != null and hero.qi_aura_vfx != null else ""
	if skill_id == "qi_channel" and VEIN_PILLARS.has(vein_id):
		return VEIN_PILLARS[vein_id]
	if vein_id != "":
		qi_buffed = false # 每一招留着自己的颜色，运功后也不统一染色
	if skill_id == "qi_channel":
		match use_qi_style:
			QiAuraVFX.QiStyle.SOLAR_YANG:
				return {
					"core": Color(1.00, 0.98, 0.84),
					"mid": Color(1.00, 0.44, 0.08),
					"outer": Color(0.88, 0.10, 0.02),
				}
			QiAuraVFX.QiStyle.VIOLET_THUNDER:
				return {
					"core": Color(1.00, 0.92, 1.00),
					"mid": Color(0.82, 0.22, 1.00),
					"outer": Color(0.36, 0.04, 0.92),
				}
			_:
				return {
					"core": Color(0.92, 1.00, 1.00),
					"mid": Color(0.10, 0.86, 1.00),
					"outer": Color(0.02, 0.34, 0.96),
				}

	if skill_id == "sword_array_ult":
		if qi_buffed and use_qi_style == QiAuraVFX.QiStyle.CYAN_LOTUS:
			return {
				"core": Color(0.96, 1.00, 1.00),
				"mid": Color(0.18, 0.92, 1.00),
				"outer": Color(0.06, 0.42, 0.98),
				"disc_mid": Color(0.14, 0.86, 0.98),
				"disc_outer": Color(0.04, 0.36, 0.86),
			}
		elif qi_buffed and use_qi_style == QiAuraVFX.QiStyle.SOLAR_YANG:
			return {
				"core": Color(1.00, 0.98, 0.86),
				"mid": Color(1.00, 0.66, 0.14),
				"outer": Color(0.92, 0.20, 0.04),
				"disc_mid": Color(1.00, 0.42, 0.14),
				"disc_outer": Color(0.84, 0.10, 0.04),
			}
		# Signature 紫庭七元剑 violet-white sky lightning + deep crimson-magenta 6.8m shockwave disc!
		return {
			"core": Color(1.00, 0.98, 1.00),
			"mid": Color(0.92, 0.36, 0.98),
			"outer": Color(0.56, 0.08, 0.94),
			"disc_mid": Color(0.90, 0.09, 0.36),
			"disc_outer": Color(0.56, 0.02, 0.20),
		}

	if qi_buffed and hero.qi_aura_vfx != null:
		var st := QiAuraVFX.STYLES[use_qi_style]
		return {
			"core": st["sword_core"],
			"mid": st["sword_mid"],
			"outer": st["sword_edge"],
		}

	if skill_id == "dragon_pierce":
		return {
			"core": Color(0.96, 1.00, 1.00),
			"mid": Color(0.14, 0.94, 0.96),
			"outer": Color(0.05, 0.44, 0.96),
		}
	# Default cuihu_sweep jade-gold crescent wave
	return {
		"core": Color(0.96, 1.00, 0.96),
		"mid": Color(0.16, 0.94, 0.72),
		"outer": Color(0.05, 0.50, 0.86),
	}


func _collect_aoe_targets(aoe_cells: Array[Vector2i], sort_by_dist_from: Vector2i) -> Array[BattleUnit]:
	var targets: Array[BattleUnit] = []
	for c in aoe_cells:
		var u := get_unit_at_cell(c)
		if u != null and not u.is_friend() and not targets.has(u):
			targets.append(u)
	targets.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool:
		return BattleGrid.manhattan(sort_by_dist_from, a.grid_cell) < BattleGrid.manhattan(sort_by_dist_from, b.grid_cell)
	)
	return targets


func _animate_skill_cast(skill_idx: int, use_dir: Vector2i, use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary) -> void:
	var gen := _cast_generation
	var sk := skills[skill_idx]
	var skill_id := str(sk["id"])
	var t_start_ms := Time.get_ticks_msec()

	match skill_id:
		"basic_thrust":
			await _animate_basic_thrust(skill_idx, use_dir, use_target, aoe_cells, summary, gen)
		"dragon_pierce":
			await _animate_dragon_pierce(skill_idx, use_dir, use_target, aoe_cells, summary, gen)
		"cuihu_sweep":
			await _animate_cuihu_sweep(skill_idx, use_dir, use_target, aoe_cells, summary, gen)
		"qi_channel":
			await _animate_qi_channel(skill_idx, use_dir, use_target, aoe_cells, summary, gen)
		"sword_array_ult":
			await _animate_sword_array_ult(skill_idx, use_dir, use_target, aoe_cells, summary, gen)
		"taiyi_sword":
			await _animate_taiyi_sword(skill_idx, use_dir, aoe_cells, summary, gen)
		"liuyun_sword":
			await _animate_liuyun_sword(skill_idx, use_dir, aoe_cells, summary, gen)
		"liangyi_sword":
			await _animate_liangyi_sword(skill_idx, use_dir, aoe_cells, summary, gen)
		"taiji_sword":
			await _animate_taiji_sword(skill_idx, aoe_cells, summary, gen)
		"zhenwu_sword":
			await _animate_zhenwu_sword(skill_idx, use_target, aoe_cells, summary, gen)
		"heyun_step":
			await _animate_heyun_step(use_target, gen)
		"tiyun_zong":
			await _animate_tiyun_zong(use_target, gen)
		"wudang_fist", "bare_fist":
			await _animate_wudang_fist(skill_idx, use_dir, aoe_cells, summary, gen)
		"cotton_palm":
			await _animate_cotton_palm(skill_idx, use_dir, aoe_cells, summary, gen)
		"tiger_claw":
			await _animate_tiger_claw(skill_idx, use_dir, aoe_cells, summary, gen)
		"iron_palm":
			await _animate_iron_palm(skill_idx, use_dir, aoe_cells, summary, gen)
		"taiji_fist":
			await _animate_taiji_fist(skill_idx, use_target, aoe_cells, summary, gen)
		"snow_qinggong":
			await _animate_snow_qinggong(skill_idx, use_dir, use_target, aoe_cells, summary, gen)

	if not is_active or _cast_generation != gen:
		return
	if skill_id in ["basic_thrust", "dragon_pierce", "cuihu_sweep", "sword_array_ult"]: # 这四招的演出自己扣血，状态在这里补上
		for h: Dictionary in summary["hits"]:
			var struck := _unit_by_id(str(h["unit_id"]))
			if struck != null and not bool(h.get("dodged", false)):
				_apply_hit_effects(sk, struck, false)
	_finish_cast(sk, summary)

	# Ensure clean restoration of ambient dim, grid visibility, hero lunge & camera!
	hero.set_lunge_offset(Vector3.ZERO)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 4.5)
	if grid != null:
		grid.set_cinematic_hidden(false)
	last_skill_duration_sec = float(Time.get_ticks_msec() - t_start_ms) / 1000.0

	if _check_battle_end():
		return

	if bool(sk["ends_turn"]):
		_finish_hero_turn()
	else:
		phase = Phase.PLAYER_TURN
		selected_skill_idx = -1
		_enter_move_mode()
		_refresh_hud_all()


## 横扫打中那一下往镜头挪一点，剑才画在同一排的敌人前面
const SWEEP_NEAR := Vector3(0.0, 0.0, 0.12)


## 按拍子换帧：每拍是 [第几帧, 往前探多少米, 停几秒]，中途战斗没了返回 false
func _play_beats(beats: Array, fwd: Vector3, gen: int) -> bool:
	for b: Array in beats:
		hero.set_frame(int(b[0]))
		hero.set_lunge_offset(fwd * float(b[1]))
		if not await _wait_scaled(float(b[2]), gen): return false
	return true


# ------------------------------------------------------------------------------
# Skill 1: 青锋直刺 (Basic Thrust) — ~0.65s crisp top-down strike, NO eye-level cut!
# ------------------------------------------------------------------------------
func _animate_basic_thrust(skill_idx: int, use_dir: Vector2i, _use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	var qi_ov := _get_sword_qi_override()

	# 主角有六帧：收剑、蓄力、蹬地、刺出、下压、收回。没有的人还用出招表的四列
	var six := hero.has_sword_sheet("thrust")
	var windup: Array = [[0, 0.0, 0.07], [1, -0.06, 0.13], [2, 0.10, 0.03]] if six else [[0, 0.16, 0.05], [1, 0.38, 0.05]] # 帧、往前探多少、停多久
	hero.set_sheet("thrust" if six else "combat")
	if not await _play_beats(windup, fwd, gen): return

	# Impact frame: swift slash + pure-white flash + 0.05s Hit-Stop + 0.18m knockback + 24px text!
	hero.set_frame(3 if six else 2)
	hero.set_lunge_offset(fwd * (0.20 if six else 0.38)) # 六帧的弓步自己就往前送了，再探就穿到对手身后
	battle_sword_vfx.trigger_slash(hero.position + fwd * 0.25, hero.facing_row, 0, qi_ov)

	var targets := _collect_aoe_targets(aoe_cells, hero.grid_cell)
	var hit_any := false
	for u in targets:
		var res := _resolve_hero_hit_damage(skill_idx, u)
		var rel: Dictionary = res["relation"]
		if bool(res["dodged"]):
			(summary["hits"] as Array).append({
				"unit_id": u.unit_id, "damage": 0, "base_damage": int(res["base_damage"]),
				"relation": str(rel["type"]), "mult": float(rel["mult"]),
				"crit": false, "dodged": true, "combo_triggered": false, "combo_damage": 0, "defeated": false,
			})
			hud.spawn_floating_text(u.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
			continue
		hit_any = true
		var dmg: int = int(res["damage"])
		var base_dmg: int = int(res["base_damage"])
		var is_crit: bool = bool(res["crit"])
		var is_back := str(rel["type"]) == "BACK"
		var defeated := u.apply_damage(dmg, is_back or is_crit, hero.position, 0.22 if (is_back or is_crit) else 0.19)
		if is_crit:
			_try_award_crit_atb_bonus(summary)
		last_skill_expected_damage_sum += dmg
		last_skill_wave_damage_sum += dmg
		summary["total_damage"] = int(summary["total_damage"]) + dmg
		var hit_entry := {
			"unit_id": u.unit_id, "damage": dmg, "base_damage": base_dmg,
			"relation": str(rel["type"]), "mult": float(rel["mult"]),
			"crit": is_crit, "dodged": false, "combo_triggered": false, "combo_damage": 0, "defeated": defeated,
		}
		(summary["hits"] as Array).append(hit_entry)
		var ftxt := ("背击暴击! -%d" % dmg) if (is_back and is_crit) else (("背击! -%d" % dmg) if is_back else (("侧击暴击! -%d" % dmg) if (str(rel["type"]) == "SIDE" and is_crit) else (("侧击 -%d" % dmg) if str(rel["type"]) == "SIDE" else (("暴击! -%d" % dmg) if is_crit else "-%d" % dmg))))
		var fcol := Color(1.00, 0.30, 0.18) if is_back else (Color(1.00, 0.58, 0.18) if is_crit else (Color(1.00, 0.78, 0.26) if str(rel["type"]) == "SIDE" else Color(1.00, 0.94, 0.72)))
		hud.spawn_floating_text(u.get_head_world_pos(), camera, ftxt, fcol, is_crit, false, 2 if is_crit else 1)
		if defeated:
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.38, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
			_try_award_kill_atb_refund(summary)
		else:
			_try_resolve_single_combo_followup(skill_idx, u, base_dmg, hit_entry, summary)

	hud.spawn_floating_text(hero.get_head_world_pos(), camera, "+%d 真气" % last_qi_gain, Color(0.40, 0.90, 1.00), false, false, 0)
	grid.sync_unit_facing_markers(all_units)

	if hit_any:
		stage.trigger_camera_shake(0.10, 0.18, fwd)
		if not await _do_hitstop(0.05, gen): return

	if not await _wait_scaled(0.16, gen): return
	hero.set_frame(4 if six else 3)
	hero.set_lunge_offset(fwd * (0.16 if six else 0.12))
	if not await _wait_scaled(0.09 if six else 0.11, gen): return
	if six:
		hero.set_frame(5)
		hero.set_lunge_offset(fwd * 0.06)
		if not await _wait_scaled(0.08, gen): return
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.05, gen)


# ------------------------------------------------------------------------------
# Skill 2: 游龙穿云 (Dragon Pierce) — ~1.55s eye-level cut + 0.28s slow-mo + dragon lance!
# ------------------------------------------------------------------------------
func _animate_dragon_pierce(skill_idx: int, use_dir: Vector2i, _use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	var mid_focus := hero.position + fwd * 1.65
	var pal := _get_cinematic_palette("dragon_pierce")
	var qi_ov := _get_sword_qi_override()

	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(mid_focus, 10.0, 9.4, 31.0, 0.35 / speed_mult, 0.0, 1.08, 0.21)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.38, false, 3.6)

	# 0.28s slow-mo sword-tip star gather windup
	hero.set_sheet("thrust")
	battle_cinematic_vfx.spawn_pierce_windup(hero.position, fwd, pal, 0.32 / speed_mult, false)
	if not await _play_beats([[0, -0.04, 0.08], [1, -0.12, 0.18], [2, 0.08, 0.04]], fwd, gen): return

	# Launch giant spiraling dragon-flame lance + 3 penetration shock rings!
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.22)
	battle_sword_vfx.trigger_slash(hero.position + fwd * 0.20, hero.facing_row, 1, qi_ov)
	battle_cinematic_vfx.spawn_dragon_pierce_beam(hero.position, fwd, pal, 0.78 / speed_mult, false)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(1.25)
	stage.trigger_camera_shake(0.19, 0.32, fwd)

	var targets := _collect_aoe_targets(aoe_cells, hero.grid_cell)
	for ti in range(targets.size()):
		var u := targets[ti]
		var res := _resolve_hero_hit_damage(skill_idx, u)
		var rel: Dictionary = res["relation"]
		if bool(res["dodged"]):
			(summary["hits"] as Array).append({
				"unit_id": u.unit_id, "damage": 0, "relation": str(rel["type"]),
				"mult": float(rel["mult"]), "crit": false, "dodged": true, "defeated": false,
			})
			hud.spawn_floating_text(u.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
			continue
		var dmg: int = int(res["damage"])
		var is_crit: bool = bool(res["crit"])
		var defeated := u.apply_damage(dmg, true, hero.position, 0.25)
		if is_crit:
			_try_award_crit_atb_bonus(summary)
		last_skill_expected_damage_sum += dmg
		last_skill_wave_damage_sum += dmg
		summary["total_damage"] = int(summary["total_damage"]) + dmg
		(summary["hits"] as Array).append({
			"unit_id": u.unit_id, "damage": dmg, "relation": str(rel["type"]),
			"mult": float(rel["mult"]), "crit": is_crit, "dodged": false, "defeated": defeated,
		})
		var ftxt := ("背击暴击! -%d" % dmg) if (str(rel["type"]) == "BACK" and is_crit) else (("背击! -%d" % dmg) if str(rel["type"]) == "BACK" else (("侧击 -%d" % dmg) if str(rel["type"]) == "SIDE" else (("暴击! -%d" % dmg) if is_crit else "-%d" % dmg)))
		var fcol := Color(1.00, 0.36, 0.20) if (str(rel["type"]) == "BACK" or is_crit) else Color(1.00, 0.84, 0.28)
		hud.spawn_floating_text(u.get_head_world_pos(), camera, ftxt, fcol, true, false, 2)
		if defeated:
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.44, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
			_try_award_kill_atb_refund(summary)
		if ti == 0:
			if not await _do_hitstop(0.07, gen): return
		else:
			if not await _wait_scaled(0.07, gen): return

	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.46, gen): return
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 3.8)
	if not await _play_beats([[4, 0.12, 0.09], [5, 0.04, 0.09]], fwd, gen): return
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_sheet("walk")
	hero.set_frame(0)

	# Smooth 0.45s camera lift back to tactical top-down!
	stage.exit_cinematic_camera(0.45 / speed_mult)
	await _wait_scaled(0.45, gen)


# ------------------------------------------------------------------------------
# Skill 3: 翠湖横扫 (Cuihu Sweep) — ~1.95s eye-level + 0.45s windup + 4.8m dual wave 2-hit!
# ------------------------------------------------------------------------------
func _animate_cuihu_sweep(skill_idx: int, use_dir: Vector2i, _use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	var mid_focus := hero.position + fwd * 1.35
	var pal := _get_cinematic_palette("cuihu_sweep")
	var qi_ov := _get_sword_qi_override()

	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(mid_focus, 9.8, 9.6, 31.5, 0.35 / speed_mult, 0.0, 1.08, 0.22)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.42, false, 3.2)

	# 0.45s dramatic slow-mo windup charge
	hero.set_sheet("sweep")
	hero.set_frame(0)
	battle_cinematic_vfx.spawn_pierce_windup(hero.position, fwd, pal, 0.46 / speed_mult, false)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(1.25)
	if not await _play_beats([[0, -0.05, 0.20], [1, -0.12, 0.21], [2, 0.06, 0.04]], fwd, gen): return

	# Precompute conserved 2-stage damage per target (55% + 45% = exact total!)
	var targets := _collect_aoe_targets(aoe_cells, hero.grid_cell)
	var plan: Array[Dictionary] = []
	for u in targets:
		var res := _resolve_hero_hit_damage(skill_idx, u)
		if bool(res["dodged"]):
			(summary["hits"] as Array).append({
				"unit_id": u.unit_id, "damage": 0, "relation": str((res["relation"] as Dictionary)["type"]),
				"mult": float((res["relation"] as Dictionary)["mult"]), "crit": false, "dodged": true, "defeated": false,
			})
			hud.spawn_floating_text(u.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
			continue
		var total_d: int = int(res["damage"])
		var d1 := int(round(float(total_d) * 0.55))
		var d2 := total_d - d1
		last_skill_expected_damage_sum += total_d
		plan.append({"unit": u, "total": total_d, "d1": d1, "d2": d2, "rel": res["relation"], "crit": bool(res["crit"]), "defeated": false})

	# Hit 1: Massive 4.8m dual-layered crescent tidal sword wave!
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.18 + SWEEP_NEAR)
	battle_sword_vfx.trigger_slash(hero.position + fwd * 0.15, hero.facing_row, 0, qi_ov)
	battle_cinematic_vfx.spawn_cuihu_sweep_wave(hero.position, fwd, pal, 0, 0.85 / speed_mult, false)
	stage.trigger_camera_shake(0.22, 0.30, fwd)

	for entry in plan:
		var u: BattleUnit = entry["unit"]
		var d1: int = int(entry["d1"])
		var rel: Dictionary = entry["rel"]
		var def1 := u.apply_damage(d1, true, hero.position, 0.25)
		if def1:
			entry["defeated"] = true
		if bool(entry.get("crit", false)):
			_try_award_crit_atb_bonus(summary)
		last_skill_wave_damage_sum += d1
		var crit_tag := "暴击! " if bool(entry.get("crit", false)) else ""
		var ftxt := ("%s背击! -%d" % [crit_tag, d1]) if str(rel["type"]) == "BACK" else (("%s侧击 -%d" % [crit_tag, d1]) if str(rel["type"]) == "SIDE" else "%s-%d" % [crit_tag, d1])
		var fcol := Color(1.00, 0.38, 0.20) if str(rel["type"]) == "BACK" else Color(1.00, 0.84, 0.26)
		hud.spawn_floating_text(u.get_head_world_pos(), camera, ftxt, fcol, true, false, 2, Vector2(-18.0, 0.0), -3.0)

	if not plan.is_empty():
		if not await _do_hitstop(0.07, gen): return
	if not await _wait_scaled(0.11, gen): return
	if not await _play_beats([[4, 0.14, 0.07]], fwd, gen): return # 剑抡过了头，再反手扫回来
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.20 + SWEEP_NEAR)

	# Hit 2 (+0.18s): Secondary backhand crescent detonation!
	battle_sword_vfx.trigger_slash(hero.position + fwd * 0.65, hero.facing_row, 1, qi_ov)
	battle_cinematic_vfx.spawn_cuihu_sweep_wave(hero.position + fwd * 0.35, fwd, pal, 1, 0.72 / speed_mult, false)
	stage.trigger_camera_shake(0.26, 0.34, fwd)
	for entry in plan:
		var u: BattleUnit = entry["unit"]
		var d2: int = int(entry["d2"])
		var def2 := u.apply_damage(d2, true, hero.position, 0.29)
		if def2:
			entry["defeated"] = true
		last_skill_wave_damage_sum += d2
		summary["total_damage"] = int(summary["total_damage"]) + int(entry["total"])
		(summary["hits"] as Array).append({
			"unit_id": u.unit_id, "damage": int(entry["total"]),
			"relation": str((entry["rel"] as Dictionary)["type"]),
			"mult": float((entry["rel"] as Dictionary)["mult"]),
			"defeated": bool(entry["defeated"]),
		})
		hud.spawn_floating_text(u.get_head_world_pos(), camera, "-%d" % d2, Color(1.00, 0.62, 0.16), true, false, 2, Vector2(24.0, -24.0), 4.0)
		if bool(entry["defeated"]):
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.44, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
			_try_award_kill_atb_refund(summary)

	if not plan.is_empty():
		if not await _do_hitstop(0.07, gen): return

	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.42, gen): return
	hero.set_frame(5)
	hero.set_lunge_offset(Vector3.ZERO)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 3.6)
	if not await _wait_scaled(0.16, gen): return
	hero.set_sheet("walk")
	hero.set_frame(0)

	stage.exit_cinematic_camera(0.45 / speed_mult)
	await _wait_scaled(0.45, gen)


# ------------------------------------------------------------------------------
# Skill 6: 心法 · 运功聚气 — ~1.95s 1:1 达摩武经 Sky-Piercing Energy Pillar!
# ------------------------------------------------------------------------------
func _animate_qi_channel(_skill_idx: int, _use_dir: Vector2i, _use_target: Vector2i, _aoe_cells: Array[Vector2i], _summary: Dictionary, gen: int) -> void:
	var pal := _get_cinematic_palette("qi_channel")
	var taiji := hero.front_art == InnerArts.TAIJI
	var gentle := _is_gentle_channel()
	last_skill_used_cinematic_cam = true
	# Dramatic low eye-level framing ~9° showing hero + sky pillar bursting past top edge + Teahouse backdrop!
	stage.enter_cinematic_camera(hero.position + Vector3(0.45, 0.0, 0.0), 9.0, 9.6, 32.0, 0.35 / speed_mult, 0.0, 1.05, 0.22)
	if atmosphere_system != null and not gentle:
		atmosphere_system.set_cinematic_dim(0.36 if taiji else 0.44, false, 3.2)

	hero.set_sheet("channel")
	hero.set_frame(0)
	if not await _wait_scaled(0.18, gen): return
	hero.set_frame(1)
	if not await _wait_scaled(0.20, gen): return

	# Erupt 7.8m+ sky-piercing swirling pillar + 5.8m ground storm ring + flying embers + v7 5-layer Qi aura!
	hero.set_frame(2)
	_start_hero_channel()
	if gentle:
		pass
	elif taiji: # 太极功不冲光柱，只有黑白两股气绕身
		wudang_vfx.spawn_two_breaths(hero.position, 1.90)
	else:
		battle_cinematic_vfx.spawn_qi_sky_pillar(hero.position, pal, 1.32 / speed_mult, false)
	if not gentle:
		if atmosphere_system != null:
			atmosphere_system.trigger_qi_gust(1.75)
		stage.trigger_camera_shake(0.15, 0.55, Vector3.UP)

	if not await _wait_scaled(0.44, gen): return
	hero.set_frame(3)
	if not await _wait_scaled(1.45 if taiji else 0.46, gen): return

	# Settle into 5-layer guard aura & lift smoothly back to tactical top-down
	if hero.qi_aura_vfx != null:
		hero.qi_aura_vfx.set_guard_mode(true)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 3.6)
	hero.set_sheet("walk")
	hero.set_frame(0)
	if not await _wait_scaled(0.16, gen): return

	stage.exit_cinematic_camera(0.45 / speed_mult)
	await _wait_scaled(0.45, gen)


# ------------------------------------------------------------------------------
# Skill 4: 绝式 · 翠湖剑阵 — ~3.30s Four-Act 1:1 Bilibili 1:31-1:34 紫庭七元剑!
#   Act 1 (0.00-1.05s): Drop to ~8.5° eye-level + splashed ink + slow-mo raised sword pillar & dome
#   Act 2 (1.05-1.85s): Dim 0.62 + 7x 10m sky-sword pillars + 24 full-screen lightning arcs + Wave 1 (52px gold-orange)
#   Act 3 (1.85-2.65s): 6.8m spinning horizontal shockwave disc + dome + Waves 2/3 staggered fiery chase (46px)
#   Act 4 (2.65-3.30s): Embers fade, dim restores, ink dissolves, 0.48s smooth camera lift back to top-down
# ------------------------------------------------------------------------------
func _animate_sword_array_ult(skill_idx: int, _use_dir: Vector2i, use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var target_world := BattleStage.grid_to_world(use_target)
	var mid_focus := hero.position.lerp(target_world, 0.56)
	var pal := _get_cinematic_palette("sword_array_ult")
	var strike_dir := (target_world - hero.position)
	strike_dir.y = 0.0
	strike_dir = strike_dir.normalized() if strike_dir.length_squared() > 0.001 else Vector3(1, 0, 0)

	# Precompute exact 3-wave conserved damage split per target (w1 + w2 + w3 == resolved dmg!)
	var targets := _collect_aoe_targets(aoe_cells, hero.grid_cell)
	var plan: Array[Dictionary] = []
	for u in targets:
		var res := _resolve_hero_hit_damage(skill_idx, u)
		if bool(res["dodged"]):
			(summary["hits"] as Array).append({
				"unit_id": u.unit_id, "damage": 0, "relation": str((res["relation"] as Dictionary)["type"]),
				"mult": float((res["relation"] as Dictionary)["mult"]), "crit": false, "dodged": true, "defeated": false,
			})
			hud.spawn_floating_text(u.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
			continue
		var total_d: int = int(res["damage"])
		var w1 := int(round(float(total_d) * 0.46))
		var w2 := int(round(float(total_d) * 0.30))
		var w3 := total_d - w1 - w2
		last_skill_expected_damage_sum += total_d
		plan.append({
			"unit": u, "total": total_d,
			"w1": w1, "w2": w2, "w3": w3,
			"rel": res["relation"], "crit": bool(res["crit"]), "defeated": false,
		})

	# === ACT 1 (0.00 - 1.05s): Low eye-level drop + slow-mo raised sword white-gold pillar & dome ===
	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(mid_focus, 8.5, 9.7, 32.5, 0.35 / speed_mult, -0.15, 1.08, 0.23)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.32, false, 1.8)
		atmosphere_system.trigger_qi_gust(1.35)

	hero.set_sheet("form")
	hero.set_frame(0)
	battle_cinematic_vfx.spawn_ult_act1_windup(hero.position, pal, 1.08 / speed_mult, false)
	if not await _wait_scaled(0.28, gen): return
	hero.set_frame(1) # Poised sword-raise slow-motion hold inside blinding light pillar!
	if not await _wait_scaled(0.77, gen): return

	# === ACT 2 (1.05 - 1.85s): Dim 0.62 + 7 Sky-Sword Pillars + Full-Screen Sword-Lightning + Wave 1 ===
	hero.set_frame(3)
	hero.set_lunge_offset(strike_dir * 0.20)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.62, false, 4.8)
		atmosphere_system.trigger_qi_gust(1.90)
	stage.update_cinematic_focus(target_world.lerp(hero.position, 0.28), 8.4, 9.8, 33.5, 1.20)

	battle_cinematic_vfx.spawn_ult_act2_sky_lightning(target_world, pal, 1.65 / speed_mult, false)
	stage.trigger_camera_shake(0.28, 0.40, Vector3(0.0, -1.0, 0.0))
	if not await _wait_scaled(0.17, gen): return

	# Wave 1 Main Impact (52px MASSIVE bold gold-orange outlined numbers!)
	for idx in range(plan.size()):
		var entry := plan[idx]
		var u: BattleUnit = entry["unit"]
		var d1: int = int(entry["w1"])
		var rel: Dictionary = entry["rel"]
		var def1 := u.apply_damage(d1, true, hero.position, 0.30)
		if def1:
			entry["defeated"] = true
		if bool(entry.get("crit", false)):
			_try_award_crit_atb_bonus(summary)
		last_skill_wave_damage_sum += d1
		var crit_pfx := "暴击 " if bool(entry.get("crit", false)) else ""
		var prefix := "背击 " if str(rel["type"]) == "BACK" else ("侧击 " if str(rel["type"]) == "SIDE" else "")
		var off := Vector2(-24.0 + float(idx) * 20.0, -12.0 - float(idx % 2) * 18.0)
		hud.spawn_floating_text(u.get_head_world_pos(), camera, "%s%s%d" % [crit_pfx, prefix, d1], Color(1.00, 0.84, 0.24), true, false, 3, off, -3.5 + float(idx) * 2.5, true)

	if not plan.is_empty():
		if not await _do_hitstop(0.08, gen): return
	if not await _wait_scaled(0.55, gen): return

	# === ACT 3 (1.85 - 2.65s): 6.8m Spinning Horizontal Shockwave Disc + Dome + Waves 2 & 3 Chase! ===
	battle_cinematic_vfx.spawn_ult_act3_shockwave_disc(target_world, pal, 1.55 / speed_mult, false)
	stage.trigger_camera_shake(0.26, 0.35, strike_dir)
	if not await _wait_scaled(0.09, gen): return

	# Wave 2 Staggered Fiery Chase (46px orange-red bold burst!)
	for idx in range(plan.size()):
		var entry := plan[idx]
		var u: BattleUnit = entry["unit"]
		var d2: int = int(entry["w2"])
		var def2 := u.apply_damage(d2, true, hero.position, 0.26)
		if def2:
			entry["defeated"] = true
		last_skill_wave_damage_sum += d2
		var off := Vector2(28.0 + float(idx) * 16.0, -34.0 + float(idx % 2) * 14.0)
		hud.spawn_floating_text(u.get_head_world_pos(), camera, "%d" % d2, Color(1.00, 0.62, 0.16), true, false, 4, off, 3.0 - float(idx) * 2.0, true)

	if not plan.is_empty():
		if not await _do_hitstop(0.06, gen): return
	if not await _wait_scaled(0.28, gen): return

	# Wave 3 Final Finisher Burst (46px vermilion-orange + conserved remainder!)
	hud.retire_part_numbers()
	stage.trigger_camera_shake(0.32, 0.38, strike_dir)
	for idx in range(plan.size()):
		var entry := plan[idx]
		var u: BattleUnit = entry["unit"]
		var d3: int = int(entry["w3"])
		var def3 := u.apply_damage(d3, true, hero.position, 0.32)
		if def3:
			entry["defeated"] = true
		last_skill_wave_damage_sum += d3
		summary["total_damage"] = int(summary["total_damage"]) + int(entry["total"])
		(summary["hits"] as Array).append({
			"unit_id": u.unit_id, "damage": int(entry["total"]),
			"relation": str((entry["rel"] as Dictionary)["type"]),
			"mult": float((entry["rel"] as Dictionary)["mult"]),
			"defeated": bool(entry["defeated"]),
		})
		var off := Vector2(-6.0 + float(idx) * 22.0, -58.0)
		hud.spawn_floating_text(u.get_head_world_pos(), camera, "%d" % d3, Color(1.00, 0.44, 0.14), true, false, 4, off, -2.5)
		if bool(entry["defeated"]):
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.50, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
			_try_award_kill_atb_refund(summary)

	if not plan.is_empty():
		if not await _do_hitstop(0.07, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _slow_finish(not plan.is_empty(), gen): return

	# === ACT 4: 切回俯视，余烬散掉 ===
	if not await _play_beats([[4, 0.0, 0.20], [5, 0.0, 0.20]], Vector3.ZERO, gen): return
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.10, gen)


# ------------------------------------------------------------------------------
# Skill 5: 踏雪无痕 (Qinggong) — snappy tactical vault without ending turn!
# ------------------------------------------------------------------------------
func _animate_snow_qinggong(skill_idx: int, use_dir: Vector2i, use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	hero.set_sheet("run")
	hero.set_frame(6)
	if not await _wait_scaled(0.08, gen): return
	_resolve_skill_effects(skill_idx, use_dir, use_target, aoe_cells, summary)
	if not await _wait_scaled(0.22, gen): return
	hero.set_sheet("walk")
	hero.set_frame(0)


# ------------------------------------------------------------------------------
# 武当·太极剑（绝式）：约 4.4 秒。俯视铺开太极图 → 平视、全场压暗，三人高的阳鱼剑气扫出来，
# 剑圈往里收（带近）→ 阴鱼合上来成一个整太极 → 一剑震开，剑气铺满半个画面
# ------------------------------------------------------------------------------
func _animate_taiji_sword(skill_idx: int, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged, 0.35)

	# 起：还在俯视，脚下沿圆周画出太极图，罩住周身一圈
	var face0 := hero.facing_dir
	hero.set_sheet("form")
	hero.set_frame(0)
	wudang_vfx.spawn_taiji_disc(hero.position, 0.60, 3.10)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.40, false, 1.5)
	if not await _wait_scaled(0.38, gen): return
	hero.set_frame(1)
	if not await _wait_scaled(0.34, gen): return

	# 收：镜头落到平视，全场压暗，半边太极从身后扫出来，剑圈往里收，人转一圈
	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(hero.position, 8.5, 11.9, 34.5, 0.35 / speed_mult, 0.0, 2.12, 0.18)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.74, false, 3.6)
		atmosphere_system.trigger_qi_gust(1.40)
	wudang_vfx.spawn_taiji_half(hero.position, true, 0.85)
	wudang_vfx.spawn_sword_rings(hero.position, 0.95, true, 1.35)
	hero.set_frame(2)
	var turn: Array[Vector2i] = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)]
	for i in range(8):
		hero.set_facing_dir(turn[i % 4])
		if i == 6:
			for e in plan:
				_apply_taiji_hit(e, true, summary)
			stage.trigger_camera_shake(0.14, 0.22)
		if not await _wait_scaled(0.11, gen): return

	# 定：亮相，半边太极立在身后
	hero.set_facing_dir(face0)
	hero.set_frame(1)
	if not await _wait_scaled(0.28, gen): return

	# 合：阴鱼从外面合上来，成一个整太极
	wudang_vfx.spawn_taiji_half(hero.position, false, 0.32)
	if not await _wait_scaled(0.32, gen): return
	stage.trigger_camera_shake(0.16, 0.18)
	if not await _wait_scaled(0.20, gen): return

	# 放：一剑震开
	hero.set_frame(3)
	wudang_vfx.spawn_sword_rings(hero.position, 0.85, false, 1.5)
	wudang_vfx.release_taiji_halves(0.90)
	wudang_vfx.spawn_release_burst(hero.position, 1.10)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(2.20)
	stage.trigger_camera_shake(0.42, 0.50)
	hud.retire_part_numbers()
	for e in plan:
		_apply_taiji_hit(e, false, summary)
	_show_dodges(dodged) # 等剑气到了才躲
	if not plan.is_empty():
		_settle_sword_qi(skills[skill_idx], 0)
	if not plan.is_empty():
		if not await _do_hitstop(0.08, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _slow_finish(not plan.is_empty(), gen): return

	if not await _play_beats([[4, 0.0, 0.25], [5, 0.0, 0.20]], Vector3.ZERO, gen): return
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.10, gen)


## 太极剑两段伤害：先往里带（35%，不会打死人），再往外震（余数，两段加起来等于预估）
func _apply_taiji_hit(e: Dictionary, pull: bool, summary: Dictionary) -> void:
	var u: BattleUnit = e["unit"]
	if pull:
		_apply_part(u, int(e["d1"]), u.position * 2.0 - hero.position, 0.22, Vector2(-16, 0))
	else:
		_apply_last_part(e, int(e["total"]) - int(e["d1"]), 0.34, 3, summary)


## 先算好每个敌人挨多少：total 是全部伤害，d1 是第一段（first_part 占几成，不会打死人）
func _plan_hits(skill_idx: int, aoe_cells: Array[Vector2i], summary: Dictionary, dodged: Array[BattleUnit], first_part: float = 0.0) -> Array[Dictionary]:
	var plan: Array[Dictionary] = []
	for u in _collect_aoe_targets(aoe_cells, hero.grid_cell):
		var res := _resolve_hero_hit_damage(skill_idx, u)
		var rel: Dictionary = res["relation"]
		if bool(res["dodged"]):
			(summary["hits"] as Array).append({
				"unit_id": u.unit_id, "damage": 0, "relation": str(rel["type"]),
				"mult": float(rel["mult"]), "crit": false, "dodged": true, "defeated": false,
			})
			dodged.append(u)
			continue
		var total := int(res["damage"])
		last_skill_expected_damage_sum += total
		plan.append({
			"unit": u, "skill": skill_idx, "total": total, "base": int(res["base_damage"]), "rel": rel, "crit": bool(res["crit"]),
			"d1": clampi(int(round(total * first_part)), 0, maxi(0, u.hp - 1)),
		})
	return plan


func _show_dodges(dodged: Array[BattleUnit]) -> void:
	for u in dodged:
		hud.spawn_floating_text(u.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)


## 多段招式前面的一段：只掉血、跳字
func _apply_part(u: BattleUnit, dmg: int, from: Vector3, knock: float, offset: Vector2) -> void:
	if dmg <= 0:
		return
	u.apply_damage(dmg, false, from, knock)
	last_skill_wave_damage_sum += dmg
	hud.spawn_floating_text(u.get_head_world_pos(), camera, "-%d" % dmg, Color(0.96, 0.96, 0.92), true, false, 2, offset, 0.0, true)


## 最后一段（单段招式就是全部）：掉血、写方位和暴击、记账、击破和追击
func _apply_last_part(e: Dictionary, dmg: int, knock: float, tier: int, summary: Dictionary) -> void:
	var u: BattleUnit = e["unit"]
	var rel := str((e["rel"] as Dictionary)["type"])
	var crit := bool(e["crit"])
	var defeated := u.apply_damage(dmg, tier >= 2 or crit or rel == "BACK", hero.position, knock)
	last_skill_wave_damage_sum += dmg
	var tag := "背击暴击! " if crit and rel == "BACK" else ("暴击! " if crit else ("背击! " if rel == "BACK" else ("侧击 " if rel == "SIDE" else "")))
	hud.spawn_floating_text(u.get_head_world_pos(), camera, "%s-%d" % [tag, dmg], Color(1.00, 0.84, 0.28), tier >= 2 or crit, false, tier, Vector2(18, -22) if tier >= 2 else Vector2.ZERO)
	if crit:
		_try_award_crit_atb_bonus(summary)
	summary["total_damage"] = int(summary["total_damage"]) + int(e["total"])
	var entry := {
		"unit_id": u.unit_id, "damage": int(e["total"]), "base_damage": int(e["base"]), "relation": rel,
		"mult": float((e["rel"] as Dictionary)["mult"]), "crit": crit, "dodged": false,
		"combo_triggered": false, "combo_damage": 0, "defeated": defeated,
	}
	(summary["hits"] as Array).append(entry)
	if defeated:
		hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.44, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
		_try_award_kill_atb_refund(summary)
	else:
		_try_resolve_single_combo_followup(int(e["skill"]), u, int(e["base"]), entry, summary)
	_apply_hit_effects(skills[int(e["skill"])], u, false)


## 打中以后结算剑气：绝式把攒下的全部引爆，别的招往上叠
func _settle_sword_qi(sk: Dictionary, gain: int) -> void:
	if bool(sk.get("detonate", false)):
		if hero.sword_qi > 0:
			hud.spawn_floating_text(hero.get_head_world_pos() + Vector3(0.0, 0.62, 0.0), camera, "引爆 %d 层剑气" % hero.sword_qi, Color(0.72, 0.95, 1.00), true, false, 2)
		hero.sword_qi = 0
	elif gain > 0:
		hero.sword_qi = mini(hero.max_sword_qi, hero.sword_qi + gain)
		hud.spawn_floating_text(hero.get_head_world_pos() + Vector3(0.0, 0.62, 0.0), camera, "剑气 %d 层" % hero.sword_qi, Color(0.62, 0.92, 1.00), false, false, 1)
	_refresh_hud_all()


## 一招打完：用光太极、下一招加成，结算这一招和内功各重的好处，挨反震
func _finish_cast(sk: Dictionary, summary: Dictionary) -> void:
	if float(sk["mult"]) <= 0.0:
		return
	hero.next_hit_bonus = 0.0
	WudangTriad.spend(hero, sk)
	var hits: Array = (summary["hits"] as Array).filter(func(h: Dictionary) -> bool: return not bool(h.get("dodged", false)))
	hero.fist_used = hero.fist_used or Ward.FISTS.has(str(sk["id"])) # 被闪开也算用过，只是不往上攒
	if hits.is_empty():
		return
	if Ward.FISTS.has(str(sk["id"])):
		if hero.neili > 0 and hero.fist_force < Ward.MAX_FIST_FORCE:
			hero.fist_force += 1
			hud.spawn_floating_text(hero.get_head_world_pos() + Vector3(0.0, 0.62, 0.0), camera, "拳劲 %d 层" % hero.fist_force, Color(1.00, 0.80, 0.52), false, false, 1)
	var struck := func(key: String) -> bool: return hits.any(func(h: Dictionary) -> bool: return (_cast_before[key] as Array).has(h["unit_id"]))
	if struck.call("burning") and InnerArts.knows(hero, InnerArts.CHUNYANG, 10):
		hero.apply_heal(0, 10)
	if struck.call("broken") and sk.has("broken_sword_qi"):
		hero.sword_qi = mini(hero.max_sword_qi, hero.sword_qi + int(sk["broken_sword_qi"]))
	if hero.sword_qi >= hero.max_sword_qi and sk.has("full_cd"):
		skill_cooldowns[int(sk["index"])] = maxi(0, skill_cooldowns[int(sk["index"])] - int(sk["full_cd"]))
	if sk.has("hit_ward") and hero.ward_broken == 0:
		hero.ward = mini(hero.max_ward, hero.ward + roundi(hero.max_ward * float(sk["hit_ward"]) * hits.size()))
		hero.ward_shown = hero.ward
	hero.next_move_bonus = maxi(hero.next_move_bonus, int(sk.get("next_move", 0)))
	WudangTriad.add_guiyuan(hero, WudangTriad.gain_of(sk, Wuxing.skill_vein(hero, str(sk["id"])), struck.call("marked")))
	var outer := 1.0 - float(InnerInjury.SHARE.get(str(sk["id"]), 0.0))
	for h: Dictionary in hits:
		var foe := _unit_by_id(str(h["unit_id"]))
		var held: Dictionary = (_cast_before["held"] as Dictionary).get(h["unit_id"], {})
		if foe != null and foe.is_alive and not held.is_empty():
			held["force"] = int(h.get("base_damage", h["damage"])) * outer * (hero.crit_damage_mult if bool(h.get("crit", false)) else 1.0)
			_answer_hit(foe, hero, held, Ward.skill_power(hero, str(sk["id"])))


## 挨打之前手里有什么。force 是打来的外伤；打退以后就不挨着了，所以要先记
func _held_layers(u: BattleUnit, attacker: BattleUnit, force: float) -> Dictionary:
	return {"taiji": u.taiji if WudangTriad.is_near(u, attacker) else 0, "wuji": u.wuji, "force": force}


## 挨完一下还手：太极把力道还给贴身打来的人，无极震伤身边一圈，然后转层。
## 还回去的不会再被还回来，也不会把人打倒。power 是打来那一招不带生克的摧破
func _answer_hit(u: BattleUnit, attacker: BattleUnit, held: Dictionary, power: int) -> void:
	if not u.is_alive:
		return
	var layers := int(held["taiji"])
	var back := WudangTriad.reflect_damage(layers, float(held["force"]))
	if back > 0 and attacker.is_alive and attacker.hp > 1:
		back = mini(attacker.hp - 1, Ward.strike(attacker, WudangTriad.reflect_break(layers, power), back))
		attacker.apply_damage(back, false, attacker.position, 0.0)
		hud.spawn_floating_text(attacker.get_head_world_pos() + Vector3(0.0, 0.30, 0.0), camera, "反震 -%d" % back, Wuxing.COLORS["guiyuan"], true, false, 1)
		if InnerArts.reflect_slacks(u):
			_mark(attacker, {"slack": 1})
	if int(held["wuji"]) > 0 and not u.wuji_burst:
		u.wuji_burst = true
		u.wuji -= 1
		for foe in get_foes(u):
			if not foe.is_alive or foe.hp <= 1 or not WudangTriad.is_near(u, foe):
				continue
			var hurt := mini(foe.hp - 1, WudangTriad.burst_damage(foe))
			foe.apply_damage(hurt, false, u.position, 0.12)
			hud.spawn_floating_text(foe.get_head_world_pos() + Vector3(0.0, 0.60, 0.0), camera, "无极 -%d" % hurt, Wuxing.COLORS["guiyuan"], true, false, 1)
	WudangTriad.after_hit(u)


func _unit_by_id(id: String) -> BattleUnit:
	for u in all_units:
		if u.unit_id == id:
			return u
	return null


## 基础吐纳诀是入门功夫，运功时只有一层淡淡的气，不冲光柱、不压暗、不震屏
func _is_gentle_channel() -> bool:
	return hero.front_art == InnerArts.TUNA


func _start_hero_channel() -> void:
	_channel(hero, last_qi_gain)
	if hero.qi_aura_vfx != null:
		var gentle := _is_gentle_channel()
		hero.qi_aura_vfx.power = GENTLE_AURA if gentle else 1.0
		hero.qi_aura_vfx.rest_power = QiOrbFx.aura_share(hero)
		hero.qi_aura_vfx.activate(hero_qi_style, not gentle)


## 主角和对手都走这里：起增益，跳字
func _channel(u: BattleUnit, qi_gain: int) -> void:
	var ring: Array[BattleUnit] = []
	var before := {}
	for foe in get_foes(u):
		var d := (foe.grid_cell - u.grid_cell).abs()
		if maxi(d.x, d.y) == 1:
			ring.append(foe)
			before[foe] = foe.statuses.duplicate()
	var hp := u.hp
	InnerArts.start_channel(u, ring)
	var head := u.get_head_world_pos()
	if u.hp > hp:
		hud.spawn_floating_text(head, camera, "+%d 气血" % (u.hp - hp), Color(0.32, 0.98, 0.54), true, false, 1, Vector2(-14.0, -8.0))
	var note := str(InnerArts.channel(u).get("note", ""))
	if InnerArts.is_nourish(u.front_art) and qi_gain > 0:
		note = "+%d 真气" % qi_gain + (" · " + note if note != "" else "")
	if note != "":
		hud.spawn_floating_text(head + Vector3(0.0, 0.42, 0.0), camera, note, Color(0.42, 0.94, 1.00), false, false, 1, Vector2(18.0, -28.0))
	for foe in ring:
		_show_statuses(foe, before[foe])


## 增益没了，身上的气也收掉
func _sync_aura(u: BattleUnit) -> void:
	if u.qi_aura_vfx != null and u.qi_buff_turns == 0:
		u.qi_aura_vfx.deactivate(0.35, false)


## 比 before 多出来的状态跳个字
func _show_statuses(u: BattleUnit, before: Dictionary) -> void:
	var y := 1.0
	for id: String in Statuses.ORDER:
		var n := Statuses.layers(u, id)
		if n > int(before.get(id, 0)):
			var info: Dictionary = Statuses.INFO[id]
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, y, 0.0), camera, "%s %d 层" % [info["name"], n], Wuxing.COLORS[info["vein"]], false, false, 1)
			y += 0.34


## 流血的人走路掉血，不会因此倒下
func _pay_bleed(u: BattleUnit, cells: int) -> void:
	var lost := mini(u.hp - 1, Statuses.bleed_cost(u, cells))
	if lost <= 0:
		return
	u.apply_damage(lost, false, u.position, 0.0)
	hud.spawn_floating_text(u.get_head_world_pos(), camera, "流血 -%d" % lost, Wuxing.COLORS["jingang"], false, false, 1)


## 回合开始时灼烧、中毒发作，返回是不是倒了。主角和友方不会死在这上头
func _tick_statuses(u: BattleUnit) -> bool:
	var due := Statuses.upkeep(u)
	if int(due["ward"]) > 0:
		u.ward -= int(due["ward"])
		u.ward_shown = u.ward
		hud.play_ward_hit(u.unit_id, "held")
	var lost := int(due["hp"])
	if u.is_friend():
		lost = mini(lost, u.hp - 1)
	if lost <= 0:
		return false
	var coiled := mini(lost, int(due["coil_hp"]))
	var burned := mini(lost - coiled, int(due["burn_hp"]))
	var dead := u.apply_damage(lost, false, u.position, 0.0)
	for part: Array in [["缠身", coiled, "xuanyin", 0.60], ["灼烧", burned, "chunyang", 0.0], ["中毒", lost - burned - coiled, "jinglei", 0.30]]:
		if int(part[1]) > 0:
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, part[3], 0.0), camera, "%s -%d" % [part[0], part[1]], Wuxing.COLORS[part[2]], false, false, 1)
	if dead:
		hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.44, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
	return dead


## 谁的回合结束都走这里：护体、运功增益、状态各算一次
func _end_unit_turn(u: BattleUnit) -> void:
	Ward.end_turn(u)
	InnerArts.end_turn(u)
	if not u.fist_used:
		u.fist_force = maxi(0, u.fist_force - 1)
	u.fist_used = false
	Statuses.fade(u)
	u.move_bonus = 0
	_sync_aura(u)


## 轻功落地：换格子，转向最近的敌人，结算这门轻功的好处
func _land_qinggong(cell: Vector2i) -> void:
	hero.set_grid_cell(cell, true)
	var near := _find_nearest_alive_dummy(cell)
	if near != null:
		hero.face_toward_cell(near.grid_cell)
	_after_landing()
	grid.sync_unit_facing_markers(all_units)


## 三门轻功落地后的好处
func _after_landing() -> void:
	var sk := skills[4]
	if sk.has("next_hit"):
		hero.next_hit_bonus = maxf(hero.next_hit_bonus, float(sk["next_hit"]))
		hud.spawn_floating_text(hero.get_head_world_pos(), camera, "下一招 +%d%%" % roundi(hero.next_hit_bonus * 100.0), Color(0.70, 0.88, 1.00))
	if sk.has("land_guiyuan"):
		var near := get_foes(hero).filter(func(f: BattleUnit) -> bool: return WudangTriad.is_near(hero, f)).size()
		WudangTriad.add_guiyuan(hero, mini(near, int(sk["land_guiyuan"])))
	hero.next_move_bonus = maxi(hero.next_move_bonus, int(sk.get("next_move", 0)))
	Statuses.cleanse(hero, int(sk.get("cleanse", 0)))
	_slip_this_turn = _slip_this_turn or sk.has("slip")
	BeastMoves.slip(hero, self)
	if sk.has("behind_cd") and get_foes(hero).any(func(f: BattleUnit) -> bool: return f.grid_cell - f.facing_dir == hero.grid_cell):
		skill_cooldowns[4] = maxi(0, skill_cooldowns[4] - int(sk["behind_cd"]))


# ------------------------------------------------------------------------------
# 武当·真武荡魔剑（绝式）：约 4.8 秒。俯视，地上亮起北斗 → 平视压黑，天上七星逐颗亮、
# 龟蛇巨影升起 → 七道星光先打下来 → 巨剑从天而落，金浪铺开
# ------------------------------------------------------------------------------
func _animate_zhenwu_sword(skill_idx: int, use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var center := BattleStage.grid_to_world(use_target)
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged, 0.30)

	hero.face_toward_cell(use_target)
	hero.set_sheet("form")
	hero.set_frame(0)
	wudang_vfx.spawn_dipper(center, true, 0.62, 1.30)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.50, false, 1.6)
	if not await _wait_scaled(0.42, gen): return
	hero.set_frame(1)
	if not await _wait_scaled(0.42, gen): return

	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(center.lerp(hero.position, 0.30), 8.5, 12.6, 35.5, 0.38 / speed_mult, 0.0, 2.35, 0.18)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.80, false, 3.4)
		atmosphere_system.trigger_qi_gust(1.50)
	wudang_vfx.spawn_dipper(center, false, 0.85, 2.35)
	if not await _wait_scaled(0.30, gen): return
	wudang_vfx.spawn_xuanwu(center, 0.85, 0.72)
	stage.trigger_camera_shake(0.10, 0.80)
	if not await _wait_scaled(0.80, gen): return

	# 星光先落
	hero.set_frame(3)
	wudang_vfx.spawn_star_fall(center, 0.62)
	if not await _wait_scaled(0.26, gen): return
	for e in plan:
		_apply_part(e["unit"], int(e["d1"]), hero.position, 0.12, Vector2(-16, 0))
	stage.trigger_camera_shake(0.16, 0.22)
	if not await _wait_scaled(0.18, gen): return

	# 一剑落下
	wudang_vfx.spawn_zhenwu_sword(center, 0.30, 0.75)
	if not await _wait_scaled(0.30, gen): return
	wudang_vfx.spawn_zhenwu_impact(center, 1.10)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(2.40)
	stage.trigger_camera_shake(0.50, 0.60, Vector3.DOWN)
	hud.retire_part_numbers()
	for e in plan:
		_apply_last_part(e, int(e["total"]) - int(e["d1"]), 0.32, 3, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		_settle_sword_qi(skills[skill_idx], 0)
		if not await _do_hitstop(0.10, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _slow_finish(not plan.is_empty(), gen): return

	if not await _play_beats([[4, 0.0, 0.25], [5, 0.0, 0.20]], Vector3.ZERO, gen): return
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.10, gen)


# ------------------------------------------------------------------------------
# 武当·鹤云步（轻功）：约 0.8 秒，白羽散落，人已到了另一处
# ------------------------------------------------------------------------------
func _animate_heyun_step(use_target: Vector2i, gen: int) -> void:
	var from := hero.position
	var to := BattleStage.grid_to_world(use_target)
	hero.face_toward_cell(use_target)
	hero.set_sheet("run")
	hero.set_frame(6)
	if not await _wait_scaled(0.10, gen): return
	wudang_vfx.spawn_feathers(from, 1.0, 22)
	wudang_vfx.spawn_crane_streak(from, to, 0.42)
	hero.visible = false
	var alive := await _wait_scaled(0.24, gen)
	hero.visible = true # 中途退出战斗也要把人放出来
	if not alive: return
	_land_qinggong(use_target)
	wudang_vfx.spawn_feathers(to, 0.9, 16)
	if not await _wait_scaled(0.30, gen): return
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.12, gen)


# ------------------------------------------------------------------------------
# 武当·梯云纵（轻功）：约 1 秒，半空连踏三朵霞云，一步比一步高，再落下来
# ------------------------------------------------------------------------------
func _animate_tiyun_zong(use_target: Vector2i, gen: int) -> void:
	var from := hero.position
	var to := BattleStage.grid_to_world(use_target)
	hero.face_toward_cell(use_target)
	hero.set_sheet("run")
	var heights: Array[float] = [0.0, 0.65, 1.25, 1.85, 0.0]
	var spans: Array[float] = [0.17, 0.17, 0.17, 0.27]
	for i in range(4):
		hero.set_frame(0 if i % 2 == 0 else 6) # 左右腿轮流跨到最大
		var t := 0.0
		while t < spans[i]:
			await get_tree().process_frame
			if not is_active or _cast_generation != gen: return
			t += get_process_delta_time() * speed_mult
			var u := clampf(t / spans[i], 0.0, 1.0)
			var p := from.lerp(to, (i + u) / 4.0)
			p.y += lerpf(heights[i], heights[i + 1], u * u if i == 3 else u) + sin(u * PI) * (0.22 if i < 3 else 0.0)
			hero.position = p
		if i < 3:
			wudang_vfx.spawn_step_cloud(hero.position + Vector3(0.0, 0.0, -0.05), 0.75, 0.85 + 0.15 * i)
	_land_qinggong(use_target)
	hero.set_dust_emitting(true)
	stage.trigger_camera_shake(0.07, 0.14, Vector3.DOWN)
	var ok := await _wait_scaled(0.14, gen)
	hero.set_dust_emitting(false)
	if not ok: return
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.08, gen)


# ------------------------------------------------------------------------------
# 武当·太乙剑（普攻）：约 0.6 秒，不切镜，剑尖绽开一朵小剑花
# ------------------------------------------------------------------------------
func _animate_taiyi_sword(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	hero.set_sheet("thrust") # 和青锋直刺同一套动作：不沉腰蓄力，抬手就点，点完就收
	if not await _play_beats([[0, 0.02, 0.07], [2, 0.05, 0.05]], fwd, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.12)
	wudang_vfx.spawn_taiyi_flower(hero.position, fwd, 0.50)
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged)
	for e in plan:
		_apply_last_part(e, int(e["total"]), 0.19, 1, summary)
	_show_dodges(dodged)
	hud.spawn_floating_text(hero.get_head_world_pos(), camera, "+%d 真气" % last_qi_gain, Color(0.40, 0.90, 1.00), false, false, 0)
	if not plan.is_empty():
		_settle_sword_qi(skills[skill_idx], int(skills[skill_idx]["sword_qi"]))
		stage.trigger_camera_shake(0.08, 0.16, fwd)
		if not await _do_hitstop(0.05, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.24, gen): return
	if not await _play_beats([[5, 0.03, 0.14]], fwd, gen): return
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.05, gen)


# ------------------------------------------------------------------------------
# 武当·流云剑（二式）：约 1.2 秒，不切镜，剑尖拖出流云穿过两格
# ------------------------------------------------------------------------------
func _animate_liuyun_sword(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	hero.set_sheet("thrust") # 和青锋直刺同一套动作：沉得久，滑得远，收得慢
	if not await _play_beats([[0, -0.06, 0.08], [1, -0.14, 0.18], [2, 0.08, 0.05]], fwd, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.22)
	wudang_vfx.spawn_liuyun_cloud(hero.position, fwd, 0.95)
	if not await _wait_scaled(0.14, gen): return # 云走到了再掉血
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged)
	for e in plan:
		_apply_last_part(e, int(e["total"]), 0.24, 2, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		_settle_sword_qi(skills[skill_idx], int(skills[skill_idx]["sword_qi"]))
		stage.trigger_camera_shake(0.12, 0.22, fwd)
		if not await _do_hitstop(0.06, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.42, gen): return
	if not await _play_beats([[4, 0.14, 0.12], [5, 0.06, 0.14]], fwd, gen): return
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.10, gen)


# ------------------------------------------------------------------------------
# 武当·两仪剑（三式）：约 2.2 秒，切到平视、稍微压暗，一赤一蓝两剑交叉
# ------------------------------------------------------------------------------
func _animate_liangyi_sword(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	var center := hero.position + fwd * BattleStage.CELL_SIZE * 1.5
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged, 0.5)

	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(hero.position + fwd * 1.3, 10.0, 10.4, 32.0, 0.35 / speed_mult, 0.0, 1.45, 0.20)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.42, false, 3.6)
	hero.set_sheet("sweep")
	if not await _play_beats([[0, -0.05, 0.16], [1, -0.12, 0.22], [2, 0.06, 0.04]], fwd, gen): return

	# 第一剑，赤
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.16 + SWEEP_NEAR)
	wudang_vfx.spawn_liangyi_slash(center, true, 1.35)
	if not await _wait_scaled(0.14, gen): return
	for e in plan:
		_apply_part(e["unit"], int(e["d1"]), hero.position, 0.18, Vector2(-44, 6))
	if not plan.is_empty():
		_settle_sword_qi(skills[skill_idx], int(skills[skill_idx]["sword_qi"]) / 2)
	stage.trigger_camera_shake(0.16, 0.22, fwd)
	if not plan.is_empty():
		if not await _do_hitstop(0.05, gen): return
	if not await _wait_scaled(0.16, gen): return
	if not await _play_beats([[4, 0.12, 0.10]], fwd, gen): return # 剑抡过了头，再反手扫回来

	# 第二剑，蓝，反着交叉过去
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.22 + SWEEP_NEAR)
	wudang_vfx.spawn_liangyi_slash(center, false, 1.15)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(1.30)
	if not await _wait_scaled(0.14, gen): return
	for e in plan:
		_apply_last_part(e, int(e["total"]) - int(e["d1"]), 0.30, 2, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		_settle_sword_qi(skills[skill_idx], int(skills[skill_idx]["sword_qi"]) / 2)
	stage.trigger_camera_shake(0.24, 0.32, fwd)
	if not plan.is_empty():
		if not await _do_hitstop(0.08, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.55, gen): return

	hero.set_frame(5)
	hero.set_lunge_offset(fwd * 0.08)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 3.6)
	stage.exit_cinematic_camera(0.38 / speed_mult)
	if not await _wait_scaled(0.30, gen): return
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_sheet("walk")
	hero.set_frame(0)
	await _wait_scaled(0.10, gen)


# ------------------------------------------------------------------------------
# 武当拳掌（任务 #94）：绵劲、扣脉和击退
# ------------------------------------------------------------------------------

## 打中以后留在对手身上的东西
func _apply_hit_effects(sk: Dictionary, u: BattleUnit, instant: bool) -> void:
	var head := u.get_head_world_pos() + Vector3(0.0, 1.0, 0.0) # 让开伤害数字
	if bool(sk.get("burst_mianjin", false)) and u.mianjin > 0:
		hud.spawn_floating_text(head, camera, "引爆 %d 层绵劲" % u.mianjin, Color(0.78, 0.96, 1.00), true, false, 2)
		if not instant:
			wudang_vfx.spawn_cotton_burst(u.position, 0.70, 0.45 + 0.12 * u.mianjin)
		u.mianjin = 0
		u.mianjin_turns = 0
	if not u.is_alive: # 打死了也要引爆绵劲，别的就不用留了
		return
	var marks: Dictionary = (sk.get("apply", {}) as Dictionary).duplicate()
	if hero.wuji > 0 and Wuxing.skill_vein(hero, str(sk["id"])) == "chunyang": # 带着无极，火行招打中就烧
		marks["burn"] = int(marks.get("burn", 0)) + 1
	if sk.has("back_apply") and str(BattleUnit.compute_attack_relation(hero.grid_cell, u.grid_cell, u.facing_dir)["type"]) == "BACK":
		for id: String in sk["back_apply"]:
			marks[id] = int(marks.get(id, 0)) + int(sk["back_apply"][id])
	_mark(u, marks)
	if int(sk.get("mianjin", 0)) > 0:
		u.mianjin = mini(BattleUnit.MAX_MIANJIN, u.mianjin + int(sk["mianjin"]))
		u.mianjin_turns = MIANJIN_TURNS + int(sk.get("mianjin_turns", 0))
		hud.spawn_floating_text(head, camera, "绵劲 %d 层" % u.mianjin, Color(0.78, 0.96, 1.00), false, false, 1)
	if int(sk.get("pulse", 0)) > 0:
		u.pulse_locks += BattleUnit.PULSE_LOCK if sk.has("broken_lock") and u.ward_broken > 0 else int(sk["pulse"])
		if u.pulse_locks >= BattleUnit.PULSE_LOCK * (2 if u.is_boss else 1):
			u.pulse_locks = 0
			u.stun_turns = 1
			hud.spawn_floating_text(head, camera, "筋脉扣死了！", Color(1.00, 0.66, 0.30), true, false, 2)
		else:
			hud.spawn_floating_text(head, camera, "扣脉 %d 层" % u.pulse_locks, Color(1.00, 0.72, 0.40), false, false, 1)
	if int(sk.get("knockback", 0)) > 0:
		var occ := get_occupied_cells(u)
		var dest := u.grid_cell
		for i in range(int(sk["knockback"])): # 一格一格退，撞到人或墙就停
			var next := dest + hero.facing_dir
			if not BattleStage.is_in_bounds(next) or occ.has(next):
				_mark(u, {"root": int(sk.get("wall_root", 0))})
				break
			dest = next
		if dest != u.grid_cell:
			u.set_grid_cell(dest, instant)
			if not instant:
				var tw := u.create_tween()
				_fx_tweens.append(tw)
				tw.tween_property(u, "position", BattleStage.grid_to_world(dest), 0.20 / speed_mult).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)


## 给人叠状态，跳字。marks：状态 id -> 层数
func _mark(u: BattleUnit, marks: Dictionary) -> void:
	var y := 0.62
	for id: String in marks:
		if Statuses.add(u, id, int(marks[id])) > 0:
			var info: Dictionary = Statuses.INFO[id]
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, y, 0.0), camera, "%s %d 层" % [info["name"], Statuses.layers(u, id)], Wuxing.COLORS[info["vein"]], false, false, 1)
			y += 0.34


## 敌人回合开始：绵劲掉血、扣死的停手。返回 true 就是这一回合没了
func _tick_ailments(u: BattleUnit, instant: bool) -> bool:
	if u.mianjin_turns > 0:
		var dmg := maxi(1, roundi(hero.atk * MIANJIN_MULT * u.mianjin))
		u.mianjin_turns -= 1
		if u.mianjin_turns == 0:
			u.mianjin = 0
		dmg = InnerInjury.strike(u, dmg, 1.0) # 绵劲往里钻，练内功的人伤的是真气
		var wound := InnerInjury.settle(u)
		var dead := u.apply_damage(dmg, false, hero.position, 0.06)
		hud.spawn_floating_text(u.get_head_world_pos(), camera, "绵劲 -%d" % dmg if wound == 0 else ("绵劲 内伤 -%d" % wound + (" 气血 -%d" % dmg if dmg > 1 else "")), INNER_COLOR if wound > 0 else Color(0.74, 0.94, 1.00), false, false, 1)
		if not instant:
			wudang_vfx.spawn_cotton_burst(u.position, 0.55, 0.6)
		if dead:
			hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.44, 0.0), camera, "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
			return true
		if _encounter_rule("yield_hp_pct") > 0.0 and float(u.hp) <= float(u.max_hp) * _encounter_rule("yield_hp_pct") / 100.0:
			return true # 已经该认输了，不再出手
	if _tick_statuses(u) or (_encounter_rule("yield_hp_pct") > 0.0 and not u.is_ally and float(u.hp) <= float(u.max_hp) * _encounter_rule("yield_hp_pct") / 100.0):
		return true
	if u.stun_turns > 0:
		u.stun_turns -= 1
		hud.spawn_floating_text(u.get_head_world_pos() + Vector3(0.0, 0.30, 0.0), camera, "动弹不得", Color(1.00, 0.72, 0.40), true, false, 1)
		if not instant:
			wudang_vfx.spawn_claw_grip(u.position, 0.22, 0.75)
		return true
	return false


## 没动成的回合：停一下让人看清，再接着走行动条
func _end_skipped_turn(u: BattleUnit, instant: bool) -> void:
	var gen := _cast_generation
	if not instant:
		phase = Phase.ANIMATING
		_refresh_hud_all()
		if not await _wait_scaled(0.55, gen): return
	u.atb = 0.0
	_end_unit_turn(u)
	active_unit = null
	grid.sync_unit_facing_markers(all_units)
	if not _check_battle_end():
		phase = Phase.ATB_TICK
		_refresh_hud_all()


# 武当长拳（普攻）：约 0.6 秒，不切镜，一拳带起一圈土黄拳风
func _animate_wudang_fist(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	hero.set_sheet("fist")
	hero.set_frame(0)
	if not await _wait_scaled(0.07, gen): return
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * -0.10)
	if not await _wait_scaled(0.09, gen): return
	hero.set_frame(2)
	hero.set_lunge_offset(fwd * 0.34)
	wudang_vfx.spawn_fist_wind(hero.position, fwd, 0.50)
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged)
	for e in plan:
		_apply_last_part(e, int(e["total"]), 0.19, 1, summary)
	_show_dodges(dodged)
	hud.spawn_floating_text(hero.get_head_world_pos(), camera, "+%d 真气" % last_qi_gain, Color(0.40, 0.90, 1.00), false, false, 0)
	if not plan.is_empty():
		stage.trigger_camera_shake(0.10, 0.18, fwd)
		if not await _do_hitstop(0.06, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.24, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.10)
	if not await _wait_scaled(0.16, gen): return
	_stand_up()
	await _wait_scaled(0.05, gen)


## 收招站好
func _stand_up() -> void:
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_sheet("walk")
	hero.set_frame(0)


# 绵掌（二式）：约 1.3 秒，三道月白掌影先后印上去，叠到一处才炸开
func _animate_cotton_palm(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	hero.set_sheet("palm")
	hero.set_frame(0)
	if not await _wait_scaled(0.14, gen): return
	hero.set_frame(1)
	hero.set_lunge_offset(fwd * -0.08)
	if not await _wait_scaled(0.12, gen): return
	hero.set_frame(2)
	hero.set_lunge_offset(fwd * 0.30)
	wudang_vfx.spawn_cotton_palms(hero.position, fwd, 0.60)
	if not await _wait_scaled(0.60, gen): return
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged)
	for e in plan:
		wudang_vfx.spawn_cotton_burst((e["unit"] as BattleUnit).position, 0.70, 1.0)
		_apply_last_part(e, int(e["total"]), 0.22, 2, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		stage.trigger_camera_shake(0.12, 0.22, fwd)
		if not await _do_hitstop(0.06, gen): return
	if not await _wait_scaled(0.30, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.10)
	if not await _wait_scaled(0.22, gen): return
	grid.sync_unit_facing_markers(all_units)
	_stand_up()
	await _wait_scaled(0.08, gen)


# 虎爪手（二式）：约 1.6 秒，左右两爪撕开，再扑上去扣住筋脉往回一拽
func _animate_tiger_claw(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	hero.set_sheet("claw")
	hero.set_frame(0)
	if not await _wait_scaled(0.14, gen): return
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged, 0.45)
	var spot := hero.position + fwd * BattleStage.CELL_SIZE
	for i in range(2):
		hero.set_frame(1)
		hero.set_lunge_offset(fwd * (0.02 + 0.10 * i))
		if not await _wait_scaled(0.13, gen): return
		hero.set_frame(2)
		hero.set_lunge_offset(fwd * (0.30 + 0.06 * i))
		wudang_vfx.spawn_claw_slash(spot, 1.0 if i == 0 else -1.0, 0.50)
		if not await _wait_scaled(0.05, gen): return
		for e in plan:
			_apply_part(e["unit"], int(e["d1"]) / 2, hero.position, 0.06, Vector2(-20 + 40 * i, 0))
		stage.trigger_camera_shake(0.07, 0.12, fwd)
		if not await _wait_scaled(0.13, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.44)
	wudang_vfx.spawn_claw_grip(spot, 0.16, 0.85)
	if not await _wait_scaled(0.16, gen): return
	for e in plan:
		_apply_last_part(e, int(e["total"]) - int(e["d1"]) / 2 * 2, 0.10, 2, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		stage.trigger_camera_shake(0.14, 0.22, fwd)
		if not await _do_hitstop(0.09, gen): return
	hero.set_lunge_offset(fwd * 0.26) # 扣住往回拽
	for e in plan:
		if (e["unit"] as BattleUnit).is_alive:
			(e["unit"] as BattleUnit).set_lunge_offset(fwd * -0.20)
	if not await _wait_scaled(0.34, gen): return
	for e in plan:
		(e["unit"] as BattleUnit).set_lunge_offset(Vector3.ZERO)
	hero.set_frame(0)
	hero.set_lunge_offset(fwd * 0.08)
	if not await _wait_scaled(0.14, gen): return
	grid.sync_unit_facing_markers(all_units)
	_stand_up()
	await _wait_scaled(0.08, gen)


# 太极拳（绝式）：约 4.4 秒。人只起个手；身后竖着一轮太极慢慢绕出来，推出去的时候放平，
# 贴着地飞到敌人脚下，越转越快，外圈的墨甩得到处都是，最后散开
func _animate_taiji_fist(skill_idx: int, use_target: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var center := BattleStage.grid_to_world(use_target)
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged, 0.45)
	hero.face_toward_cell(use_target)
	var row := hero.facing_row
	var side := Vector2i(-1 if center.x < hero.position.x - 0.1 else 1, 0) # 起手总是侧身，不正对镜头

	# 起手：两手浮起来，再左右打开，太极在身后一笔笔绕出来
	last_skill_used_cinematic_cam = true
	stage.enter_cinematic_camera(hero.position, 9.0, 10.6, 34.0, 0.35 / speed_mult, 0.0, 1.62, 0.18)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.62, false, 3.0)
	hero.facing_row = BattleUnit.facing_dir_to_row(side)
	hero.set_sheet("taiji_a")
	hero.set_frame(0)
	wudang_vfx.spawn_taiji_wheel(hero.position, center, 1.45, 0.62, 1.35, 0.75)
	if not await _wait_scaled(0.55, gen): return
	hero.set_sheet("taiji_b")
	hero.set_frame(2)
	if not await _wait_scaled(0.90, gen): return

	# 推：镜头抬起来，太极放平了飞过去
	hero.facing_row = row
	hero.set_frame(1)
	hero.set_lunge_offset((center - hero.position).normalized() * 0.22)
	stage.exit_cinematic_camera(0.45 / speed_mult)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(1.60)
	if not await _wait_scaled(0.62, gen): return

	# 转：贴着地飞旋，磨三下
	stage.trigger_camera_shake(0.16, 1.10)
	for i in range(3):
		if not await _wait_scaled(0.26, gen): return
		for e in plan:
			_apply_part(e["unit"], int(e["d1"]) / 3, hero.position, 0.04, Vector2(-46 + 46 * i, -6 * i))
	if not await _wait_scaled(0.42, gen): return

	# 散：墨往外一甩
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(2.40)
	stage.trigger_camera_shake(0.42, 0.50)
	hud.retire_part_numbers()
	for e in plan:
		_apply_last_part(e, int(e["total"]) - int(e["d1"]) / 3 * 3, 0.30, 3, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		if not await _do_hitstop(0.12, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _slow_finish(not plan.is_empty(), gen): return # 这一招推出去时镜头已经抬回来了，只慢放
	hero.set_lunge_offset(Vector3.ZERO)
	hero.set_frame(3)
	if not await _wait_scaled(0.40, gen): return
	_stand_up()
	await _wait_scaled(0.15, gen)


# 震山铁掌（三式）：约 2.2 秒，不切平视。举掌，半空现出一只铁手，一掌拍下，地上留一个掌印
func _animate_iron_palm(skill_idx: int, use_dir: Vector2i, aoe_cells: Array[Vector2i], summary: Dictionary, gen: int) -> void:
	var fwd := Vector3(float(use_dir.x), 0.0, float(use_dir.y)).normalized()
	var center := hero.position + fwd * BattleStage.CELL_SIZE * 1.5
	var dodged: Array[BattleUnit] = []
	var plan := _plan_hits(skill_idx, aoe_cells, summary, dodged)
	plan.reverse() # 远的先退，近的才有地方退
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.45, false, 3.6)
	hero.set_sheet("iron")
	hero.set_frame(0)
	wudang_vfx.spawn_iron_gather(hero.position, 0.55)
	if not await _wait_scaled(0.22, gen): return
	hero.set_frame(1)
	hero.set_lunge_offset(Vector3.UP * 0.10 - fwd * 0.08)
	wudang_vfx.spawn_iron_hand(center, fwd, 0.42, 0.16, 0.40)
	if not await _wait_scaled(0.40, gen): return

	hero.set_frame(2)
	hero.set_lunge_offset(fwd * 0.36)
	if not await _wait_scaled(0.18, gen): return
	wudang_vfx.spawn_iron_impact(center, fwd, 1.30)
	if atmosphere_system != null:
		atmosphere_system.trigger_qi_gust(1.60)
	stage.trigger_camera_shake(0.34, 0.42, Vector3.DOWN)
	for e in plan:
		_apply_last_part(e, int(e["total"]), 0.30, 3, summary)
	_show_dodges(dodged)
	if not plan.is_empty():
		if not await _do_hitstop(0.10, gen): return
	grid.sync_unit_facing_markers(all_units)
	if not await _wait_scaled(0.62, gen): return
	hero.set_frame(3)
	hero.set_lunge_offset(fwd * 0.10)
	if atmosphere_system != null:
		atmosphere_system.set_cinematic_dim(0.0, false, 3.2)
	if not await _wait_scaled(0.25, gen): return
	_stand_up()
	await _wait_scaled(0.12, gen)


func action_rest() -> bool:
	if phase != Phase.PLAYER_TURN:
		return false
	hud.show_cast_banner("调息吐纳", Color(0.38, 0.88, 0.72))
	_rest(hero)
	_finish_hero_turn()
	return true


func _rest(u: BattleUnit) -> void:
	var got := InnerArts.rest(u)
	hud.spawn_floating_text(u.get_head_world_pos(), camera, "+%d 气血  +%d 真气" % [got["hp"], got["qi"]], Color(0.40, 0.96, 0.66))


## 换哪门内功在前台。代价是整个回合：走过、用过轻功就不能再换
func can_switch_front() -> bool:
	return phase == Phase.PLAYER_TURN and not has_moved_this_turn and not has_cast_this_turn and not use_prototype_hero_stats


func switch_front_art(art_id: String) -> bool:
	if martial_system == null or not can_switch_front() or not martial_system.sub_internal_ids.has(art_id):
		return false
	cancel_skill_selection()
	if _front_to_restore == "":
		_front_to_restore = martial_system.primary_internal_id
		_backs_to_restore = martial_system.sub_internal_ids.duplicate()
	martial_system.set_primary_internal(art_id)
	InnerArts.end_buff(hero) # 运着的功散掉
	# 属性跟着换，气血、真气、护体按原来的百分比换算，集气和破体照旧
	var hp := float(hero.hp) / hero.max_hp
	var qi := float(hero.qi) / maxi(1, hero.max_qi)
	var ward := float(hero.ward) / maxi(1, hero.max_ward)
	var broken := hero.ward_broken
	var hurt := InnerInjury.severity(hero)
	var atb := hero.atb
	var stamina := hero.stamina
	apply_hero_growth_stats()
	hero.hp = maxi(1, roundi(hero.max_hp * hp))
	InnerInjury.reapply(hero, hurt)
	hero.qi = roundi(hero.max_qi * qi)
	hero.ward = roundi(hero.max_ward * ward)
	hero.ward_broken = broken
	hero.ward_shown = hero.ward
	hero.atb = atb
	hero.stamina = mini(stamina, hero.max_stamina)
	_sync_loadout()
	var art := martial_system.get_primary_art()
	hud.show_cast_banner(art.display_name, Wuxing.COLORS[art.vein_id], false, 0.9 / speed_mult)
	_finish_hero_turn()
	return true


## 打完、重开、战斗中关窗口存档前都要走这里，临时换的内功不进存档
func _restore_front_art() -> void:
	if _front_to_restore != "":
		martial_system.set_primary_internal(_front_to_restore)
		martial_system.sub_internal_ids = _backs_to_restore.duplicate()
	_front_to_restore = ""


func _finish_hero_turn() -> void:
	hero.atb = clampf(_hero_pending_atb_refund, 0.0, BattleUnit.ATB_MAX - 1.0)
	_hero_pending_atb_refund = 0.0
	_end_unit_turn(hero)
	if hero.armor_shred_turns > 0:
		hero.armor_shred_turns -= 1
	selected_skill_idx = -1
	active_unit = null
	grid.clear_all_tiles()
	hud.set_selected_skill(-1)
	hud.update_enemy_card(null)
	hero_turn_ended.emit()
	if not _check_battle_end():
		round_number += 1
		phase = Phase.ATB_TICK
		_refresh_hud_all()


func _execute_dummy_turn(dummy: BattleUnit, instant: bool = false) -> void:
	active_unit = dummy
	grid.clear_all_tiles()
	_refresh_hud_all()

	if _tick_ailments(dummy, instant):
		_end_skipped_turn(dummy, instant)
		return

	if not dummy_counter_mode:
		# Practice mode ("站桩演武"): wooden dummy simply creaks in place without hurting player
		dummy.atb = 0.0
		_end_unit_turn(dummy)
		active_unit = null
		phase = Phase.ATB_TICK
		_refresh_hud_all()
		return

	# Counter mode ("木人反击"): turn toward hero & strike if within reach (or rush wind gust!)
	dummy.face_toward_cell(hero.grid_cell)
	grid.sync_unit_facing_markers(all_units)

	var dist := BattleGrid.manhattan(dummy.grid_cell, hero.grid_cell)
	var reach := 3 if dummy.unit_id == "dummy_wind" else 2
	if dist <= reach:
		var rel := BattleUnit.compute_attack_relation(dummy.grid_cell, hero.grid_cell, hero.facing_dir)
		var raw := maxf(24.0, float(dummy.atk) * 0.92 - float(hero.get_effective_def()) * 0.45)
		var dmg := EnemyAI.apply_guard_reduction(hero, str(rel["type"]), raw, float(rel["mult"]))
		var move_name := "疾风旋击" if dummy.unit_id == "dummy_wind" else ("铁箍重撞" if dummy.unit_id == "dummy_iron" else "木臂横扫")
		hud.show_cast_banner(move_name, Color(0.95, 0.45, 0.28))

		if not instant:
			phase = Phase.ANIMATING
			var dir_v := (hero.position - dummy.position).normalized() * 0.28
			dummy.set_lunge_offset(dir_v)
			await get_tree().create_timer(0.14 / speed_mult).timeout
			if not is_active: return
			dummy.set_lunge_offset(Vector3.ZERO)

		if _roll_combat_chance("dodge", hero.dodge_rate, dummy, hero):
			last_enemy_hit_dodged = true
			hud.spawn_floating_text(hero.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
		else:
			last_enemy_hit_dodged = false
			dmg = maxi(1, roundi(dmg * InnerArts.deal_mult(dummy, dummy.vein) * InnerArts.take_mult(hero)))
			var held := _held_layers(hero, dummy, dmg)
			dmg = WudangTriad.strike(hero, roundi(hero.max_ward * 0.25), dmg) # 木桩没有内力，按四下打破算
			hero.apply_damage(dmg, dist <= 1, dummy.position)
			stage.trigger_camera_shake(0.08, 0.20)
			hud.spawn_floating_text(hero.get_head_world_pos(), camera, "-%d" % dmg, Color(1.00, 0.36, 0.28), true)
			_answer_hit(hero, dummy, held, 0)

		if not instant:
			await get_tree().create_timer(0.24 / speed_mult).timeout
			if not is_active: return
	else:
		hud.spawn_floating_text(dummy.get_head_world_pos(), camera, "严阵以待", Color(0.92, 0.84, 0.58))

	dummy.atb = 0.0
	_end_unit_turn(dummy)
	active_unit = null
	if not _check_battle_end():
		phase = Phase.ATB_TICK
		_refresh_hud_all()


func _declare_victory(text: String) -> void:
	phase = Phase.VICTORY
	active_unit = null
	grid.clear_all_tiles()
	hud.show_result_banner(true, text, str(EnemyAI.get_encounter(current_encounter).get("victory_title", "")))
	_refresh_hud_all()


## 遭遇表里的特殊胜负条件：survive_rounds（撑过几回合算过）、yield_hp_pct（对手气血打到这个百分比就认输）
func _encounter_rule(key: String) -> float:
	return float(EnemyAI.get_encounter(current_encounter).get(key, 0.0)) if is_table_encounter() else 0.0


func _check_battle_end() -> bool:
	BeastMoves.react(self)
	var any_dummy_alive := false
	var yielded: Array[BattleUnit] = []
	var yield_pct := _encounter_rule("yield_hp_pct")
	for d in dummies:
		if not d.is_alive:
			continue
		if d.script_done() and hero.is_alive: # 招都接完了，人还站着
			_declare_victory(str(EnemyAI.get_encounter(current_encounter).get("survive_text", _get_victory_text())))
			return true
		if yield_pct > 0.0 and float(d.hp) <= float(d.max_hp) * yield_pct / 100.0:
			d.is_alive = false
			d.drop_aura()
			yielded.append(d)
		else:
			any_dummy_alive = true
	if not any_dummy_alive:
		_declare_victory(_get_victory_text())
		return true
	for d in yielded: # 还有别人在打：认输的先退到场外
		hud.spawn_floating_text(d.get_head_world_pos(), camera, "收剑认输", Color(0.92, 0.84, 0.58))
		d.visible = false
	if not yielded.is_empty():
		grid.sync_unit_facing_markers(all_units)
	if not hero.is_alive:
		phase = Phase.DEFEAT
		grid.clear_all_tiles()
		hud.show_result_banner(false, str(EnemyAI.get_encounter(current_encounter).get("defeat_text", "气血耗尽 · 暂且调息")))
		_refresh_hud_all()
		return true
	return false


func toggle_auto_mode() -> void:
	auto_mode = not auto_mode
	_auto_think_timer = 0.20
	_refresh_hud_all()


func toggle_speed_mult() -> void:
	speed_mult = 2.0 if speed_mult < 1.5 else 1.0
	_refresh_hud_all()


func toggle_dummy_counter_mode() -> void:
	dummy_counter_mode = not dummy_counter_mode
	_refresh_hud_all()


func cycle_qi_style() -> int:
	hero_qi_style = posmod(hero_qi_style + 1, QiAuraVFX.STYLES.size())
	if hero != null and hero.qi_aura_vfx != null:
		hero.qi_aura_vfx.set_style(hero_qi_style, not hero.qi_aura_vfx.is_active)
	_refresh_hud_all()
	return hero_qi_style


func sync_atmosphere_hud() -> void:
	if hud == null or atmosphere_system == null:
		return
	hud.sync_atmosphere_labels(
		atmosphere_system.get_season_button_text(),
		atmosphere_system.get_weather_button_text(),
		atmosphere_system.is_dusk
	)
	var snow := 1.0 if atmosphere_system.current_season == AtmosphereSystem.Season.WINTER else 0.0
	grid.sync_atmosphere(atmosphere_system.is_dusk, snow)
	stage.sync_dusk_fill(atmosphere_system.is_dusk, atmosphere_system.current_season == AtmosphereSystem.Season.WINTER)


## 开战时把武学页面里装的六招放进出招格；没学会的格子放回默认的，照样锁着
func _sync_loadout() -> void:
	if martial_system == null:
		return
	for i in range(skills.size()):
		var sid := martial_system.equipped_in_slot(i)
		var def := skill_def(sid)
		if def.is_empty():
			def = SKILLS[i]
		if i == 0 and martial_system.is_sword_missing(sid):
			def = skill_def("wudang_fist") if martial_system.learned_skill_ranks.has("wudang_fist") else BARE_FIST
		if not use_prototype_hero_stats:
			def = MovePerks.apply(def, martial_system.effective_skill_rank(str(def["id"])))
		if i == 5:
			def = def.duplicate()
			def.merge(InnerArts.channel_def(hero.front_art, int(hero.art_ranks.get(hero.front_art, 0))), true)
			var art := martial_system.get_primary_art() # 这一格写主修心法的名字
			if art != null:
				def["name"] = art.display_name
		if skills[i] != def:
			set_skill_slot(def)
	hero.worn_perks = MovePerks.worn(skills)
	hero.max_sword_qi = BattleUnit.MAX_SWORD_QI + int(hero.worn_perks.get("sword_qi_cap", 0))


## 一招在战斗里的数据
static func skill_def(skill_id: String) -> Dictionary:
	if WUDANG_SKILLS.has(skill_id):
		return WUDANG_SKILLS[skill_id]
	for sk in SKILLS:
		if str(sk["id"]) == skill_id:
			return sk
	return {}


## 换掉一个出招格里的招式，底部招式栏跟着换
func set_skill_slot(def: Dictionary) -> void:
	var i := int(def["index"])
	if i < 0 or i >= skills.size():
		return
	if selected_skill_idx == i: # 正瞄着的是旧招式，先取消
		cancel_skill_selection()
		selected_skill_idx = -1
	skills[i] = def
	if hud != null:
		hud.set_tooltip_skill(-1)
		hud.skill_slots[i].set_skill(def)
	_refresh_hud_all()


## instant 给门禁跑模拟战用：不播动画，当场结算
func _run_auto_ai_step(instant: bool = false) -> void:
	if phase != Phase.PLAYER_TURN:
		return
	var candidate_cells: Array[Vector2i] = [hero.grid_cell]
	if not has_moved_this_turn:
		candidate_cells.append_array(reachable_cells)
	var best := _best_auto_attack(candidate_cells)
	# 1. 打不出全额伤害的时候先顾自己：负面状态多了就调息，增益没了就运功
	if not bool(best.get("opens", false)):
		if Statuses.wants_rest(hero):
			action_rest()
			return
		if is_skill_learned(5) and hero.qi_buff_turns == 0 and skill_cooldowns[5] == 0 and can_afford(5) and _wants_channel():
			execute_hero_skill(5, hero.grid_cell, Vector2i.ZERO, instant)
			return
	# 2. 轻功：落过去比走过去打得狠得多，才跳；被缠住了、又一下打不开护体，就跳出来
	if is_skill_learned(4) and skill_cooldowns[4] == 0 and can_afford(4):
		var landings: Array[Vector2i] = get_skill_range_cells(4, hero.grid_cell).filter(func(c: Vector2i) -> bool:
			return get_foes(hero).any(func(f: BattleUnit) -> bool: return BattleGrid.manhattan(f.grid_cell, c) <= 2))
		var leap := _best_auto_attack(landings)
		if float(leap["score"]) > float(best["score"]) * AUTO_LEAP_GAIN or (BeastMoves.coiled(hero) and not bool(best["opens"]) and float(leap["score"]) > 0.0):
			execute_hero_skill(4, leap["from"], Vector2i.ZERO, instant)
			return
	if float(best["score"]) > 0.0:
		if best["from"] != hero.grid_cell:
			execute_hero_move(best["from"], instant)
			return
		execute_hero_skill(best["skill"], best["target"], best["dir"], instant)
		return

	# 3. 够不着就往最近的敌人走，走到了原地调息
	var nearest := _find_nearest_alive_dummy(hero.grid_cell)
	if nearest != null and not has_moved_this_turn and not reachable_cells.is_empty():
		var closest_c := reachable_cells[0]
		var closest_d := 999
		for c in reachable_cells:
			var d := BattleGrid.manhattan(c, nearest.grid_cell)
			if d < closest_d:
				closest_d = d
				closest_c = c
		execute_hero_move(closest_c, instant)
		return

	action_rest()


## 太极功是守势，护体剩一半以下再用；养气的，真气差得多了才用；其余随时能用
func _wants_channel() -> bool:
	if hero.front_art == InnerArts.TAIJI:
		return hero.ward_broken == 0 and hero.ward * 2 < hero.max_ward
	if hero.front_art == InnerArts.YIJIN: # 当场修护体，满着就不用
		return hero.ward_broken > 0 or hero.ward * 2 < hero.max_ward
	return not InnerArts.is_nourish(hero.front_art) or InnerArts.needs_nourish(hero, InnerArts.NOURISH_QI) or (InnerArts.channel(hero).has("next") and hero.next_hit_bonus == 0.0)


## 从这些格子里挑一格、一招、一个方向，打得最狠的那个。score 是 0 就是都够不着
func _best_auto_attack(from_cells: Array[Vector2i]) -> Dictionary:
	var best := {"score": 0.0, "from": hero.grid_cell, "skill": -1, "target": Vector2i.ZERO, "dir": Vector2i(1, 0), "opens": false}
	for s_idx in [3, 2, 1, 0]:
		if not is_skill_learned(s_idx) or is_sword_missing(s_idx) or skill_cooldowns[s_idx] > 0 or not can_afford(s_idx):
			continue
		var sk := skills[s_idx]
		for from in from_cells:
			var aims: Array = [] # [目标格, 方向]
			match str(sk["target_mode"]):
				"CARDINAL_DIR":
					for d in BattleGrid.CARDINAL_DIRS:
						aims.append([from + d, d])
				"SELF":
					aims.append([from, hero.facing_dir])
				"GROUND_CELL":
					for rc in get_skill_range_cells(s_idx, from):
						aims.append([rc, _dominant_cardinal(rc - from)])
			for aim: Array in aims:
				var aoe := compute_skill_aoe_cells(s_idx, from, aim[1], aim[0])
				var sc := _score_aoe(s_idx, from, aoe)
				if sc > float(best["score"]):
					best = {"score": sc, "from": from, "skill": s_idx, "target": aim[0], "dir": aim[1], "opens": _auto_opens}
	_crowd = 0
	return best


func _score_aoe(skill_idx: int, from_cell: Vector2i, aoe: Array[Vector2i]) -> float:
	var total := 0.0
	var marked := false
	_auto_opens = false
	_crowd = _count_foes(aoe) if skills[skill_idx].has("crowd_bonus") else 0
	for c in aoe:
		var u := get_unit_at_cell(c)
		if u != null and not u.is_friend():
			var est := estimate_damage(hero, u, skill_idx, from_cell)
			total += float(est["damage"])
			_auto_opens = _auto_opens or est["ward"] != "held"
			if str((est["relation"] as Dictionary)["type"]) == "BACK":
				total += 45.0
			total += float(est["wound"]) * u.max_hp / maxi(1, InnerInjury.full_qi(u)) / InnerInjury.RATE * 0.6 # 内伤折成气血，按六成看
			if est["ward"] == "held": # 打不破也算磨掉了一截护体
				total += float(est["raw"]) * 0.35 * float(est["break_power"]) / float(u.ward)
			marked = marked or Statuses.layers(u, "burn") + Statuses.layers(u, "slack") > 0
	if total > 0.0: # 归元没满时，能攒的招高看一点
		var gain := WudangTriad.gain_of(skills[skill_idx], Wuxing.skill_vein(hero, str(skills[skill_idx]["id"])), marked)
		total += hero.atk * AUTO_GUIYUAN * mini(gain, WudangTriad.MAX_GUIYUAN - hero.guiyuan)
	return total


func _process(delta: float) -> void:
	if not is_active:
		return

	# Sync grid tint & stage dusk front fill light with live atmosphere
	if atmosphere_system != null:
		var is_win := atmosphere_system.current_season == AtmosphereSystem.Season.WINTER
		grid.sync_atmosphere(atmosphere_system.is_dusk, 1.0 if is_win else 0.0)
		stage.sync_dusk_fill(atmosphere_system.is_dusk, is_win)

	# WASD 平移，Q / E 按住拉近拉远；查看页开着时镜头不动
	if not _deterministic_frozen and not is_inspecting():
		var zoom_dir := float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
		if zoom_dir != 0.0:
			_turn_camera(0.0, zoom_dir * ZOOM_KEY_SPEED * delta)
		var pan_v := Vector2.ZERO
		if Input.is_action_pressed("move_left"):
			pan_v.x -= 1.0
		if Input.is_action_pressed("move_right"):
			pan_v.x += 1.0
		if Input.is_action_pressed("move_up"):
			pan_v.y -= 1.0
		if Input.is_action_pressed("move_down"):
			pan_v.y += 1.0
		if pan_v.length_squared() > 0.001:
			stage.pan_camera(pan_v.normalized(), delta)
			_cam_by_player = true

	stage.apply_camera(camera, water_system, delta, _deterministic_frozen, dof_enabled)
	_sync_figure_stretch()
	if _cam_by_player: # 鼠标没动镜头在动，指着的格子也变了
		_cam_by_player = stage.is_camera_moving()
		if get_viewport().gui_get_hovered_control() == null:
			_hover_at(get_viewport().get_mouse_position())

	# Continuous v8.1 animation telemetry capture (camera pitch/Y, ambient dim, hit_flash & knockback!)
	if phase == Phase.ANIMATING:
		last_skill_min_cam_pitch_deg = minf(last_skill_min_cam_pitch_deg, stage.get_current_pitch_deg())
		last_skill_min_cam_y = minf(last_skill_min_cam_y, stage.get_camera_y())
		if atmosphere_system != null:
			last_skill_max_dim = maxf(last_skill_max_dim, atmosphere_system.get_cinematic_dim())
		for d in dummies:
			if d != null:
				last_skill_peak_hit_flash = maxf(last_skill_peak_hit_flash, d.get_hit_flash_value())
				last_skill_peak_knockback_dist = maxf(last_skill_peak_knockback_dist, d.get_current_knockback_offset().length())

	# Keep overhead HP + ATB bars & white diamond pointer locked cleanly to unit screen positions
	hud.update_unit_overlays(all_units, active_unit, camera)

	if _deterministic_frozen:
		return

	if is_inspecting(): # 看面板时停住：正在出的招演完，行动条和自动战斗都不走
		return

	# ATB Tick Loop
	if phase == Phase.ATB_TICK:
		var ready_unit: BattleUnit = null
		var best_atb := -1.0
		for u in all_units:
			if not u.is_alive:
				continue
			u.atb = minf(BattleUnit.ATB_MAX, u.atb + float(u.spd) * ATB_BASE_RATE * speed_mult * delta)
			if u.atb >= BattleUnit.ATB_MAX and u.atb > best_atb:
				best_atb = u.atb
				ready_unit = u
		if ready_unit != null:
			if ready_unit.is_player:
				_begin_hero_turn()
			elif ready_unit.unit_kind == "bandit":
				_execute_bandit_turn(ready_unit, false)
			else:
				_execute_dummy_turn(ready_unit, false)
	elif phase == Phase.PLAYER_TURN and auto_mode:
		_auto_think_timer -= delta * speed_mult
		if _auto_think_timer <= 0.0:
			_auto_think_timer = 0.26
			_run_auto_ai_step()


func handle_input(event: InputEvent) -> bool:
	if not is_active:
		return false

	if is_inspecting(): # 查看页开着，键都归它，别漏给棋盘
		if event is InputEventKey and event.pressed:
			if not event.echo or event.keycode in [KEY_UP, KEY_DOWN, KEY_W, KEY_S]: # 按住 Tab 不会开了又关
				hud.inspect_page.handle_key(event.keycode)
		_is_dragging_pan = false
		return true

	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_TAB:
				var pointed := get_unit_at_cell(hovered_cell) if hovered_cell != BattleGrid.INVALID_CELL else null
				open_inspect(pointed)
				return true
			KEY_SPACE:
				if not stage.is_cinematic_active():
					stage.recenter_camera()
					_cam_by_player = true
				return true
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6:
				var idx: int = int(event.keycode) - int(KEY_1)
				select_skill(idx)
				return true
			KEY_ESCAPE:
				if selected_skill_idx != -1:
					cancel_skill_selection()
					return true
			KEY_Z:
				action_rest()
				return true
			KEY_R:
				request_restart()
				return true
			KEY_X:
				request_exit_battle(false)
				return true
			KEY_V, KEY_N, KEY_F: # 换功法、换遭遇、景深开关只在演示模式响应（#50）
				if not hud.demo_controls:
					return false
				match event.keycode:
					KEY_V:
						cycle_qi_style()
					KEY_N:
						cycle_encounter()
					KEY_F:
						dof_enabled = not dof_enabled
				return true

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			_turn_camera(WHEEL_TILT, 0.0)
			return true
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			_turn_camera(-WHEEL_TILT, 0.0)
			return true
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_is_dragging_pan = mb.pressed
			return true
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.pressed:
			if selected_skill_idx != -1:
				cancel_skill_selection()
				return true
			_is_dragging_pan = true
			return true
		elif mb.button_index == MOUSE_BUTTON_RIGHT and not mb.pressed:
			_is_dragging_pan = false
			return true
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if get_viewport().gui_get_hovered_control() != null:
				return false
			_handle_board_left_click(mb.position)
			return true

	elif event is InputEventPanGesture: # 触控板两指上下滑，和滚轮一样
		_turn_camera(-(event as InputEventPanGesture).delta.y * TRACKPAD_TILT, 0.0)
		return true

	elif event is InputEventMagnifyGesture: # 触控板两指张开拉近
		_turn_camera(0.0, (1.0 - (event as InputEventMagnifyGesture).factor) * PINCH_ZOOM)
		return true

	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _is_dragging_pan:
			stage.cam_pan.x = clampf(stage.cam_pan.x - mm.relative.x * 0.018, BattleStage.CAM_PAN_MIN.x, BattleStage.CAM_PAN_MAX.x)
			stage.cam_pan.y = clampf(stage.cam_pan.y - mm.relative.y * 0.018, BattleStage.CAM_PAN_MIN.y, BattleStage.CAM_PAN_MAX.y)
			return true
		if get_viewport().gui_get_hovered_control() == null:
			_hover_at(mm.position)
		return false

	return false


func _hover_at(screen_pos: Vector2) -> void:
	var picked := grid.pick_cell_from_camera(camera, screen_pos)
	if picked != hovered_cell:
		hovered_cell = picked
		_refresh_hover_feedback()


## 镜头抬高时把人补高，不然看着像压扁的纸片
func _sync_figure_stretch() -> void:
	for u in units_root.get_children():
		if u is BattleUnit:
			u.scale.y = stage.figure_stretch(u.position)
	stage.stretch_figures()


## 玩家转镜头：tilt 是抬高几度，zoom 是拉远多少
func _turn_camera(tilt: float, zoom: float) -> void:
	if stage.is_cinematic_active(): # 出招切镜时不响应
		return
	stage.tilt_camera(tilt)
	stage.zoom_camera(zoom)
	_cam_by_player = true


func is_inspecting() -> bool:
	return hud != null and hud.inspect_page.visible


## 打开查看页，先看 unit；没给就看正要动手的人
func open_inspect(unit: BattleUnit = null) -> void:
	if phase in [Phase.INACTIVE, Phase.VICTORY, Phase.DEFEAT] or _transition_busy:
		return
	_is_dragging_pan = false # 松手的事件会被页面收走
	for u: BattleUnit in [unit, active_unit, hero]:
		if u != null and u.is_alive:
			hud.inspect_page.open(self, u)
			return


func _handle_board_left_click(screen_pos: Vector2) -> void:
	if phase != Phase.PLAYER_TURN:
		return
	var cell := grid.pick_cell_from_camera(camera, screen_pos)
	if cell == BattleGrid.INVALID_CELL:
		return
	hovered_cell = cell

	if selected_skill_idx >= 0:
		var sk := skills[selected_skill_idx]
		var mode := str(sk["target_mode"])
		if mode == "SELF":
			execute_hero_skill(selected_skill_idx, hero.grid_cell)
		elif mode == "CARDINAL_DIR":
			if cell != hero.grid_cell:
				var d := _dominant_cardinal(cell - hero.grid_cell)
				execute_hero_skill(selected_skill_idx, cell, d)
		else:
			if valid_range_cells.has(cell):
				execute_hero_skill(selected_skill_idx, cell)
	else:
		if not has_moved_this_turn and reachable_cells.has(cell):
			execute_hero_move(cell)
		elif get_unit_at_cell(cell) != null: # 点人就看他
			open_inspect(get_unit_at_cell(cell))


func _on_hud_skill_clicked(idx: int) -> void:
	if phase != Phase.PLAYER_TURN:
		return
	if selected_skill_idx == idx:
		# Second click on SELF skill immediately casts!
		if str(skills[idx]["target_mode"]) == "SELF":
			execute_hero_skill(idx, hero.grid_cell)
		else:
			cancel_skill_selection()
	else:
		select_skill(idx)


func _on_hud_skill_hovered(idx: int) -> void:
	hud.set_tooltip_skill(idx if is_skill_learned(idx) else -1)


func _refresh_hud_all() -> void:
	if hud == null:
		return
	var qi_label := hero.qi_aura_vfx.get_style_hud_label() if hero.qi_aura_vfx != null else "V 碧海青莲"
	hud.set_encounter_info(_get_stage_title(), _get_encounter_label(), is_table_encounter())
	hud.set_objective(str(EnemyAI.get_encounter(current_encounter).get("objective", "")) if is_table_encounter() else "")
	for i in range(skills.size()):
		hud.set_skill_learned(i, is_skill_learned(i))
		hud.skill_slots[i].blocked_text = "缺剑" if is_sword_missing(i) else ""
	if martial_system != null:
		hud.update_arts(martial_system.get_primary_art(), martial_system.sub_internal_ids.map(func(id: String) -> InternalArtData: return martial_system.internal_arts_by_id[id]), can_switch_front())
	hud.update_battle_state(hero, skill_cooldowns, -1 if phase == Phase.ANIMATING else selected_skill_idx, round_number, auto_mode, speed_mult, dummy_counter_mode, qi_label)
	hud.update_turn_order(compute_turn_order(TURN_ORDER_SLOTS), active_unit)
	if phase in [Phase.INACTIVE, Phase.VICTORY, Phase.DEFEAT]:
		hud.inspect_page.close()
	hud.update_unit_overlays(all_units, active_unit, camera)


# ==============================================================================
# 3D Martial Skill VFX (Strictly Layer 1 so Cuihu Lake reflects every sword & array!)
# ==============================================================================
func _clear_transient_fx() -> void:
	for tw in _fx_tweens:
		if tw != null and tw.is_valid():
			tw.kill()
	_fx_tweens.clear()
	for n in _ult_vfx_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_ult_vfx_nodes.clear()
	if battle_cinematic_vfx != null:
		battle_cinematic_vfx.clear_all()
	if wudang_vfx != null:
		wudang_vfx.clear_all()
	if fx_root != null:
		for c in fx_root.get_children():
			if c != battle_sword_vfx and c != battle_cinematic_vfx and c != wudang_vfx:
				c.queue_free()


func _spawn_pierce_beam_vfx(caster_cell: Vector2i, dir: Vector2i, qi_ov: Dictionary) -> void:
	var beam_root := Node3D.new()
	beam_root.name = "DragonPierceVFX"
	var start_w := BattleStage.grid_to_world(caster_cell) + Vector3(0.0, 0.72, 0.0)
	var fwd := Vector3(float(dir.x), 0.0, float(dir.y)).normalized()
	beam_root.position = start_w + fwd * 1.75
	beam_root.rotation_degrees = Vector3(0.0, BattleGrid._facing_dir_to_yaw_deg(dir), 0.0)
	fx_root.add_child(beam_root)
	_ult_vfx_nodes.append(beam_root)

	var core_c: Color = qi_ov.get("core_color", Color(0.92, 1.00, 1.00))
	var mid_c: Color = qi_ov.get("mid_color", Color(0.16, 0.92, 0.84))

	var lance := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 0.16
	cm.height = 3.25
	lance.mesh = cm
	lance.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	lance.layers = WaterSystem.LAYER_ABOVE_WATER
	lance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(mid_c.r, mid_c.g, mid_c.b, 0.90)
	mat.emission_enabled = true
	mat.emission = core_c
	mat.emission_energy_multiplier = 2.6
	lance.material_override = mat
	beam_root.add_child(lance)

	var tw := create_tween()
	_fx_tweens.append(tw)
	var wr_root: WeakRef = weakref(beam_root)
	tw.tween_property(lance, "scale", Vector3(1.5, 1.08, 1.5), 0.22)
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, 0.30)
	tw.tween_callback(func():
		var nr: Object = wr_root.get_ref()
		if nr != null and is_instance_valid(nr):
			(nr as Node).queue_free()
	)


func _spawn_sword_array_ult_vfx(center_world: Vector3, qi_ov: Dictionary, frozen_peak: bool = false) -> void:
	var ult_root := Node3D.new()
	ult_root.name = "CuihuSwordArrayUltVFX"
	ult_root.position = Vector3(center_world.x, BattleStage.GRID_Y + 0.032, center_world.z)
	fx_root.add_child(ult_root)
	_ult_vfx_nodes.append(ult_root)

	var core_c: Color = qi_ov.get("core_color", Color(1.00, 0.96, 0.76))
	var mid_c: Color = qi_ov.get("mid_color", Color(0.95, 0.74, 0.18))
	var edge_c: Color = qi_ov.get("edge_color", Color(0.14, 0.82, 0.72))

	# 1. Glowing Golden-Jade Bagua Ground Array + Expanding Shockwave Ring (Layer 1!)
	var arr_sh := Shader.new()
	arr_sh.code = """
shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;
uniform vec3 core_col : source_color = vec3(1.0, 0.96, 0.78);
uniform vec3 mid_col : source_color = vec3(0.96, 0.74, 0.20);
uniform vec3 edge_col : source_color = vec3(0.16, 0.85, 0.76);
uniform float progress = 0.55;
uniform float alpha_scale = 1.0;
void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float r = length(p);
	if (r > 0.98) discard;
	float a = atan(p.y, p.x);
	float rot = a + progress * 2.4;
	// Octagonal Bagua rings & 8 radial rune spokes
	float oct_r = r * (0.94 + 0.06 * cos(rot * 8.0));
	float ring_outer = smoothstep(0.055, 0.0, abs(oct_r - 0.84));
	float ring_mid = smoothstep(0.045, 0.0, abs(oct_r - 0.56));
	float ring_inner = smoothstep(0.040, 0.0, abs(r - 0.24));
	float spokes = smoothstep(0.93, 0.99, abs(cos(rot * 4.0))) * smoothstep(0.22, 0.30, r) * (1.0 - smoothstep(0.80, 0.88, r));
	float runes = step(0.35, fract((rot + 3.14159) / 0.3927)) * smoothstep(0.07, 0.0, abs(r - 0.70));
	float shock = smoothstep(0.11, 0.0, abs(r - clamp(progress * 1.15, 0.08, 0.95))) * (1.0 - progress * 0.45);
	float energy = ring_outer * 1.25 + ring_mid * 0.95 + ring_inner * 1.10 + spokes * 0.75 + runes * 0.65 + shock * 1.45;
	float core_glow = exp(-r * r * 5.2) * 0.68;
	vec3 col = mix(edge_col, mid_col, clamp(ring_outer + ring_mid + runes, 0.0, 1.0));
	col = mix(col, core_col, clamp(shock * 0.85 + core_glow + ring_inner * 0.7, 0.0, 1.0));
	float al = clamp((energy + core_glow) * alpha_scale, 0.0, 0.94);
	if (al < 0.02) discard;
	ALBEDO = col * 1.18;
	ALPHA = al;
}
"""
	var arr_mat := ShaderMaterial.new()
	arr_mat.shader = arr_sh
	arr_mat.render_priority = 4
	arr_mat.set_shader_parameter("core_col", core_c)
	arr_mat.set_shader_parameter("mid_col", mid_c)
	arr_mat.set_shader_parameter("edge_col", edge_c)
	arr_mat.set_shader_parameter("progress", 0.58 if frozen_peak else 0.08)
	arr_mat.set_shader_parameter("alpha_scale", 1.0)

	var arr_mi := MeshInstance3D.new()
	arr_mi.name = "BaguaSwordArray"
	var aq := QuadMesh.new()
	aq.size = Vector2(3.85, 3.85)
	arr_mi.mesh = aq
	arr_mi.material_override = arr_mat
	arr_mi.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	arr_mi.layers = WaterSystem.LAYER_ABOVE_WATER
	arr_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ult_root.add_child(arr_mi)

	# 2. Five Falling Spirit Swords (五柄灵剑从天齐落!) — sleek tapered Wuxia Jian proportions kept 100% inside viewport!
	var sword_offsets := [
		Vector3(0.0, 0.0, 0.0),
		Vector3(-1.05, 0.0, -0.78),
		Vector3(1.05, 0.0, -0.78),
		Vector3(-0.98, 0.0, 0.86),
		Vector3(0.98, 0.0, 0.86),
	]
	var sword_mesh := _build_spirit_sword_mesh()
	var guard_mesh := _build_spirit_sword_guard_mesh()
	var blade_mat := StandardMaterial3D.new()
	blade_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	blade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blade_mat.albedo_color = core_c.lerp(mid_c, 0.32)
	blade_mat.emission_enabled = true
	blade_mat.emission = mid_c.lerp(core_c, 0.42)
	blade_mat.emission_energy_multiplier = 1.75

	var guard_mat := StandardMaterial3D.new()
	guard_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	guard_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	guard_mat.albedo_color = Color(0.96, 0.72, 0.20, 0.98)
	guard_mat.emission_enabled = true
	guard_mat.emission = Color(1.0, 0.68, 0.16)
	guard_mat.emission_energy_multiplier = 1.35

	var pillar_mat := StandardMaterial3D.new()
	pillar_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pillar_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pillar_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	pillar_mat.albedo_color = Color(edge_c.r, edge_c.g, edge_c.b, 0.28)
	pillar_mat.emission_enabled = true
	pillar_mat.emission = mid_c
	pillar_mat.emission_energy_multiplier = 1.15

	for idx in range(sword_offsets.size()):
		var off: Vector3 = sword_offsets[idx]
		var sw_pivot := Node3D.new()
		sw_pivot.name = "SpiritSword_%d" % idx
		var is_center := (idx == 0)
		var land_y := 0.0
		var start_y := 5.2
		# In frozen peak capture, show center & inner swords planted blazing while outer blades descend cleanly inside frame!
		var cur_y := (0.0 if idx < 3 else 0.42) if frozen_peak else start_y
		sw_pivot.position = Vector3(off.x, cur_y, off.z)
		sw_pivot.scale = Vector3(1.18, 1.18, 1.18) if is_center else Vector3(0.92, 0.94, 0.92)
		sw_pivot.rotation_degrees = Vector3(0.0, float(idx) * 28.0, -5.0 if off.x < 0.0 else (5.0 if off.x > 0.0 else 0.0))
		ult_root.add_child(sw_pivot)

		var blade := MeshInstance3D.new()
		blade.mesh = sword_mesh
		blade.material_override = blade_mat
		blade.layers = WaterSystem.LAYER_ABOVE_WATER
		blade.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sw_pivot.add_child(blade)

		var guard := MeshInstance3D.new()
		guard.mesh = guard_mesh
		guard.material_override = guard_mat
		guard.layers = WaterSystem.LAYER_ABOVE_WATER
		guard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sw_pivot.add_child(guard)

		var pillar := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.025
		pm.bottom_radius = 0.095
		pm.height = 3.2
		pillar.mesh = pm
		pillar.position = Vector3(0.0, 1.6, 0.0)
		pillar.material_override = pillar_mat
		pillar.layers = WaterSystem.LAYER_ABOVE_WATER
		pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sw_pivot.add_child(pillar)

		if not frozen_peak:
			var delay := float(idx) * 0.045 / speed_mult
			var tw_s := create_tween()
			_fx_tweens.append(tw_s)
			tw_s.tween_interval(delay)
			tw_s.tween_property(sw_pivot, "position:y", land_y, 0.14 / speed_mult).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)

	# 3. Impact Light Flash & Rising Golden-Jade Sword Sparks (Layer 1!)
	var ult_light := OmniLight3D.new()
	ult_light.light_color = mid_c.lerp(core_c, 0.45)
	ult_light.light_energy = 4.2
	ult_light.omni_range = 8.5
	ult_light.position = Vector3(0.0, 1.25, 0.0)
	ult_root.add_child(ult_light)

	var sparks := CPUParticles3D.new()
	sparks.name = "UltSparks"
	sparks.amount = 48
	sparks.lifetime = 0.65
	sparks.one_shot = not frozen_peak
	sparks.explosiveness = 0.85 if not frozen_peak else 0.25
	sparks.local_coords = false
	sparks.position = Vector3(0.0, 0.25, 0.0)
	sparks.layers = WaterSystem.LAYER_ABOVE_WATER
	var sq := QuadMesh.new()
	sq.size = Vector2(0.09, 0.09)
	var smat := StandardMaterial3D.new()
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	smat.albedo_color = core_c
	smat.emission_enabled = true
	smat.emission = mid_c
	smat.emission_energy_multiplier = 2.4
	sq.material = smat
	sparks.mesh = sq
	sparks.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	sparks.emission_ring_radius = 1.65
	sparks.emission_ring_inner_radius = 0.25
	sparks.emission_ring_axis = Vector3.UP
	sparks.direction = Vector3(0.0, 1.0, 0.0)
	sparks.spread = 42.0
	sparks.initial_velocity_min = 1.8
	sparks.initial_velocity_max = 4.5
	sparks.gravity = Vector3(0.0, -2.5, 0.0)
	sparks.emitting = true
	ult_root.add_child(sparks)

	if not frozen_peak:
		var tw := create_tween()
		_fx_tweens.append(tw)
		var wr_arr: WeakRef = weakref(arr_mat)
		var wr_blade: WeakRef = weakref(blade_mat)
		var wr_guard: WeakRef = weakref(guard_mat)
		var wr_pillar: WeakRef = weakref(pillar_mat)
		var wr_ult: WeakRef = weakref(ult_root)
		tw.tween_method(func(v: float):
			var m: Object = wr_arr.get_ref()
			if m != null:
				(m as ShaderMaterial).set_shader_parameter("progress", v)
		, 0.05, 1.0, 0.78 / speed_mult)
		tw.parallel().tween_property(ult_light, "light_energy", 0.0, 0.78 / speed_mult)
		tw.tween_method(func(v: float):
			var ma: Object = wr_arr.get_ref()
			if ma != null:
				(ma as ShaderMaterial).set_shader_parameter("alpha_scale", v)
			var mb: Object = wr_blade.get_ref()
			if mb != null:
				(mb as StandardMaterial3D).albedo_color.a = v
			var mg: Object = wr_guard.get_ref()
			if mg != null:
				(mg as StandardMaterial3D).albedo_color.a = v
			var mp: Object = wr_pillar.get_ref()
			if mp != null:
				(mp as StandardMaterial3D).albedo_color.a = v * 0.28
		, 1.0, 0.0, 0.28 / speed_mult)
		tw.tween_callback(func():
			var ur: Object = wr_ult.get_ref()
			if ur != null and is_instance_valid(ur):
				(ur as Node).queue_free()
		)


func _build_spirit_sword_mesh() -> ArrayMesh:
	# Sleek upright Wuxia Jian spirit blade (needle point at Y=0.0 planted in stone, guard base at Y=1.42)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var n := (b - a).cross(c - a).normalized()
		st.set_normal(n); st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.set_normal(n); st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
		st.set_normal(-n); st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
		st.set_normal(-n); st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)

	for yaw in [0.0, PI * 0.5]:
		var cs := cos(yaw)
		var sn := sin(yaw)
		var xform := func(x: float, y: float) -> Vector3:
			return Vector3(x * cs, y, x * sn)
		# Razor-slim double-edged Jian blade tapering cleanly from 0.065m to needle point
		add_quad.call(xform.call(0.0, 0.0), xform.call(0.062, 0.30), xform.call(0.068, 1.42), xform.call(-0.068, 1.42))
		add_quad.call(xform.call(0.0, 0.0), xform.call(-0.068, 1.42), xform.call(-0.062, 0.30), xform.call(0.0, 0.0))

	return st.commit()


func _build_spirit_sword_guard_mesh() -> ArrayMesh:
	# Ornate golden winged Jian crossguard, slim hilt & pommel (Y in [1.40, 1.92])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var add_quad := func(a: Vector3, b: Vector3, c: Vector3, d: Vector3) -> void:
		var n := (b - a).cross(c - a).normalized()
		st.set_normal(n); st.add_vertex(a); st.add_vertex(b); st.add_vertex(c)
		st.set_normal(n); st.add_vertex(a); st.add_vertex(c); st.add_vertex(d)
		st.set_normal(-n); st.add_vertex(a); st.add_vertex(c); st.add_vertex(b)
		st.set_normal(-n); st.add_vertex(a); st.add_vertex(d); st.add_vertex(c)

	for yaw in [0.0, PI * 0.5]:
		var cs := cos(yaw)
		var sn := sin(yaw)
		var xform := func(x: float, y: float) -> Vector3:
			return Vector3(x * cs, y, x * sn)
		# Classic lotus-winged bronze-gold crossguard
		add_quad.call(xform.call(-0.24, 1.40), xform.call(0.24, 1.40), xform.call(0.18, 1.52), xform.call(-0.18, 1.52))
		# Slim wrapped grip
		add_quad.call(xform.call(-0.038, 1.52), xform.call(0.038, 1.52), xform.call(0.042, 1.84), xform.call(-0.042, 1.84))
		# Diamond pommel ornament
		add_quad.call(xform.call(-0.072, 1.84), xform.call(0.072, 1.84), xform.call(0.0, 1.94), xform.call(0.0, 1.94))

	return st.commit()


# ==============================================================================
# Deterministic CLI Capture Presets for v8 Visual Verification Screenshots
# ==============================================================================
func setup_capture_scene(mode: String) -> void:
	# 旧的演武截图都按三木桩摆位；黑风寨截图单独走 setup_bandit_capture_scene()
	set_encounter(ENCOUNTER_TRAINING)
	enter_battle(QiAuraVFX.QiStyle.CYAN_LOTUS, true)
	_deterministic_frozen = true
	stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

	match mode:
		"cinematic_windup":
			# 1:1 Ref 3 (final_step_586.png): Ult Act 1 low eye-level ~8.6°, grid hidden, hero clearly readable holding raised sword inside slim white-gold pillar + gossamer Fresnel dome + splashed-ink 翠湖剑阵!
			hero.set_grid_cell(Vector2i(6, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.set_sheet("combat")
			hero.set_frame(1)
			grid.clear_all_tiles()
			grid.set_cinematic_hidden(true)
			var mid_focus := hero.position.lerp(BattleStage.grid_to_world(Vector2i(9, 5)), 0.42)
			if atmosphere_system != null:
				atmosphere_system.set_cinematic_dim(0.24, true)
			stage.enter_cinematic_camera(mid_focus, 8.6, 9.8, 32.0, 0.35, -0.10, 1.08, 0.22, true)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

			var pal := _get_cinematic_palette("sword_array_ult")
			battle_cinematic_vfx.spawn_ult_act1_windup(hero.position, pal, 1.2, true)
			hud.show_cast_banner("翠湖剑阵", Color(1.00, 0.86, 0.38), true)
			hud.update_enemy_card(null)
			_refresh_hud_all()

		"cinematic_ult_peak":
			# 1:1 Ref 2 (紫庭七元剑高潮): Low eye-level ~8.4°, dim 0.56, 7 slim 10m sky-sword beams + 28 razor-crisp upper lightning arcs + 6.8m vivid crimson-magenta spinning horizontal disc + pure-white hit-flashed dummies + MASSIVE staggered gold-orange damage numbers!
			hero.set_grid_cell(Vector2i(5, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.set_sheet("combat")
			hero.set_frame(2)
			hero.set_lunge_offset(Vector3(0.36, 0.0, 0.0))
			grid.clear_all_tiles()
			grid.set_cinematic_hidden(true)

			var target_center := Vector2i(9, 5)
			var target_w := BattleStage.grid_to_world(target_center)
			if atmosphere_system != null:
				atmosphere_system.set_cinematic_dim(0.56, true)
			stage.enter_cinematic_camera(target_w.lerp(hero.position, 0.34), 8.4, 10.2, 33.8, 0.35, -0.10, 1.26, 0.23, true)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

			var pal := _get_cinematic_palette("sword_array_ult")
			battle_cinematic_vfx.spawn_ult_act2_sky_lightning(target_w, pal, 2.0, true)
			battle_cinematic_vfx.spawn_ult_act3_shockwave_disc(target_w, pal, 2.0, true)

			dummies[0].hp = 236
			dummies[0].set_deterministic_hit_state(1.0, Vector3(0.28, 0.05, 0.0), 2)
			dummies[1].hp = 682
			dummies[1].set_deterministic_hit_state(0.45, Vector3(0.24, 0.04, -0.08), 2)
			dummies[2].hp = 198
			dummies[2].set_deterministic_hit_state(0.35, Vector3(0.26, 0.04, 0.08), 2)

			hud.show_cast_banner("翠湖剑阵", Color(0.95, 0.38, 0.96), true)
			hud.spawn_floating_text(dummies[0].get_head_world_pos(), camera, "重击 -198", Color(1.00, 0.86, 0.24), true, true, 3, Vector2(-68.0, -20.0), -4.0)
			hud.spawn_floating_text(dummies[0].get_head_world_pos(), camera, "-129", Color(1.00, 0.64, 0.16), true, true, 4, Vector2(56.0, -48.0), 3.0)
			hud.spawn_floating_text(dummies[1].get_head_world_pos(), camera, "侧击 -164", Color(1.00, 0.84, 0.22), true, true, 3, Vector2(12.0, -14.0), -2.0)
			hud.spawn_floating_text(dummies[2].get_head_world_pos(), camera, "-106", Color(1.00, 0.48, 0.14), true, true, 4, Vector2(-28.0, -36.0), 4.0)
			hud.update_enemy_card(null)
			_refresh_hud_all()

		"cinematic_qi_pillar":
			# 1:1 Ref 1 (达摩武经): Low eye-level ~8.8°, grid hidden, rich fiery crimson-orange 8m sky-piercing swirling energy pillar + sweeping storm rings + crisp right-ground embers + green heal & splashed-ink 纯阳金罡!
			hero_qi_style = QiAuraVFX.QiStyle.SOLAR_YANG
			hero.set_grid_cell(Vector2i(6, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.qi_buff_turns = 3
			hero.set_sheet("channel")
			hero.set_frame(2)
			hero.qi_aura_vfx.set_deterministic_pose(QiAuraVFX.QiStyle.SOLAR_YANG, false, 1.55, 0.38)
			grid.clear_all_tiles()
			grid.set_cinematic_hidden(true)

			if atmosphere_system != null:
				atmosphere_system.set_cinematic_dim(0.38, true)
			stage.enter_cinematic_camera(hero.position + Vector3(0.55, 0.0, 0.0), 8.8, 10.0, 32.5, 0.35, 0.0, 1.10, 0.22, true)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

			var pal := _get_cinematic_palette("qi_channel")
			battle_cinematic_vfx.spawn_qi_sky_pillar(hero.position, pal, 2.0, true)
			hud.show_cast_banner("纯阳金罡", Color(1.00, 0.72, 0.22), true)
			hud.spawn_floating_text(hero.get_head_world_pos(), camera, "+120 气血", Color(0.32, 0.98, 0.54), true, true, 2, Vector2(-78.0, -24.0))
			hud.spawn_floating_text(hero.get_head_world_pos() + Vector3(0.0, 0.36, 0.0), camera, "出招增伤 25%", Color(0.42, 0.94, 1.00), false, true, 1, Vector2(92.0, -40.0))
			hud.update_enemy_card(null)
			_refresh_hud_all()

		"cinematic_sweep":
			# Skill 3 翠湖横扫: Low eye-level ~9.6°, grid hidden, 4.8m wide dual-layered thick jade-gold crescent tidal wave + pure-white hit-flash & knockback + splinters/sparks + 34px popups + splashed-ink 翠湖横扫!
			hero.set_grid_cell(Vector2i(7, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.set_sheet("combat")
			hero.set_frame(2)
			hero.set_lunge_offset(Vector3(0.36, 0.0, 0.0))
			grid.clear_all_tiles()
			grid.set_cinematic_hidden(true)

			if atmosphere_system != null:
				atmosphere_system.set_cinematic_dim(0.36, true)
			stage.enter_cinematic_camera(hero.position + Vector3(1.15, 0.0, 0.0), 9.6, 9.5, 31.5, 0.35, 0.0, 1.08, 0.22, true)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

			var pal := _get_cinematic_palette("cuihu_sweep")
			battle_cinematic_vfx.spawn_cuihu_sweep_wave(hero.position, Vector3(1, 0, 0), pal, 0, 1.5, true)
			battle_sword_vfx.freeze_at_peak(hero.position + Vector3(0.25, 0.0, 0.0), hero.facing_row, 0.28, 0)

			dummies[0].hp = 368
			dummies[0].set_deterministic_hit_state(1.0, Vector3(0.28, 0.05, 0.0), 2)
			dummies[1].hp = 762
			dummies[1].set_deterministic_hit_state(0.75, Vector3(0.22, 0.04, -0.06), 1)

			hud.show_cast_banner("翠湖横扫", Color(0.24, 0.94, 0.72), true)
			hud.spawn_floating_text(dummies[0].get_head_world_pos(), camera, "-136", Color(1.00, 0.86, 0.28), true, true, 2, Vector2(-28.0, -14.0), -3.0)
			hud.spawn_floating_text(dummies[0].get_head_world_pos(), camera, "-112", Color(1.00, 0.58, 0.16), true, true, 2, Vector2(36.0, -44.0), 4.0)
			hud.update_enemy_card(null)
			_refresh_hud_all()

		"battle_basic_topdown":
			# Skill 1 青锋直刺: STRICTLY stays original ~37° tactical top-down, NO eye-level cut, NO ambient dim, NO right ink banner! Crisp lunge + SwordVFX + pure-white hit-flash + 0.19m knockback + splinters/sparks + 24px popup!
			hero.set_grid_cell(Vector2i(7, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.set_sheet("combat")
			hero.set_frame(2)
			hero.set_lunge_offset(Vector3(0.36, 0.0, 0.0))
			grid.clear_all_tiles()
			grid.set_cinematic_hidden(false)
			grid.sync_unit_facing_markers(all_units)

			if atmosphere_system != null:
				atmosphere_system.set_cinematic_dim(0.0, true)
			stage.exit_cinematic_camera(0.1, true)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

			battle_sword_vfx.freeze_at_peak(hero.position + Vector3(0.24, 0.0, 0.0), hero.facing_row, 0.26, 0)
			dummies[0].hp = 470
			dummies[0].set_deterministic_hit_state(1.0, Vector3(0.19, 0.03, 0.0), 1)
			hud.hide_cast_banner()
			hud.spawn_floating_text(dummies[0].get_head_world_pos(), camera, "-130", Color(1.00, 0.94, 0.72), false, true, 1)
			hud.spawn_floating_text(hero.get_head_world_pos(), camera, "+%d 真气" % int(skills[0]["qi_gain"]), Color(0.40, 0.90, 1.00), false, true, 0)
			hud.update_enemy_card(dummies[0])
			_refresh_hud_all()

		"battle_move":
			# Clean move phase: misty-blue BFS diamond with enemy/hero occupation cutout + A* glowing path dots + facing triangles!
			hovered_cell = Vector2i(7, 4)
			_refresh_hover_feedback()
			hud.update_enemy_card(dummies[0])
			hud.update_unit_overlays(all_units, active_unit, camera)

		"battle_aim_hover":
			# Hero stepped to flank (7, 2) or behind (8, 3), aiming Skill 3 (翠湖横扫) at 青木练功桩 while hovering Skill 3 card -> shows gold range, crimson 3x2 AOE, hover tooltip with 5x5 red mini AOE diagram, AND mirrored enemy card with 侧击/背击 preview!
			hero.set_grid_cell(Vector2i(9, 5), true)
			hero.set_facing_dir(Vector2i(-1, 0))
			hero.qi_buff_turns = 3
			hero.qi_aura_vfx.set_deterministic_pose(QiAuraVFX.QiStyle.CYAN_LOTUS, true, 1.45, 0.90)
			has_moved_this_turn = true
			grid.sync_unit_facing_markers(all_units)
			select_skill(2) # 翠湖横扫
			hovered_cell = Vector2i(8, 5)
			aim_dir = Vector2i(-1, 0)
			_recompute_skill_preview()
			hud.set_tooltip_skill(2)
			hud.update_enemy_card(dummies[0])
			_refresh_hud_all()

		"battle_ult_cast":
			# Dramatic Ultimate 翠湖剑阵: Hero in combat slash pose with Pure Solar Yang / Cyan Qi guard, 5 falling spirit swords + Bagua array + crimson 3x3 AOE + vertical calligraphy banner + hit dummies + outlined floating damage numbers!
			hero.set_grid_cell(Vector2i(6, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.qi_buff_turns = 3
			hero.qi_aura_vfx.set_deterministic_pose(QiAuraVFX.QiStyle.SOLAR_YANG, true, 1.80, 0.85)
			hero.set_sheet("combat")
			hero.set_frame(2)
			hero_qi_style = QiAuraVFX.QiStyle.SOLAR_YANG
			var target_center := Vector2i(9, 5)
			var aoe := compute_skill_aoe_cells(3, hero.grid_cell, Vector2i(1, 0), target_center)
			var tmap := {}
			for ac in aoe:
				tmap[ac] = BattleGrid.TileState.AOE_CRIMSON
			grid.set_tiles(tmap, hero.grid_cell, target_center)
			grid.sync_unit_facing_markers(all_units)

			var qi_ov := hero.qi_aura_vfx.get_sword_qi_override()
			_spawn_sword_array_ult_vfx(BattleStage.grid_to_world(target_center), qi_ov, true)
			battle_sword_vfx.freeze_at_peak(hero.position, hero.facing_row, 0.28, 0, qi_ov)
			stage.set_focus_closeup(true, BattleStage.grid_to_world(Vector2i(8, 5)) + Vector3(0.0, 0.25, -0.35), -0.06, -0.8)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)

			# Apply visible damage & hit frames to vanguard dummy
			dummies[0].apply_damage(312, true, hero.position)
			dummies[0].set_frame(2) # hit_heavy recoil pose
			dummies[1].apply_damage(246, true, hero.position)
			dummies[1].set_frame(1)
			hud.show_cast_banner("翠湖剑阵", Color(1.00, 0.84, 0.34), true)
			hud.spawn_floating_text(dummies[0].get_head_world_pos(), camera, "重击 -312", Color(1.00, 0.36, 0.24), true, true)
			hud.spawn_floating_text(dummies[1].get_head_world_pos(), camera, "侧击 -246", Color(1.00, 0.76, 0.24), true, true)
			hud.update_enemy_card(dummies[0])
			_refresh_hud_all()

		"battle_winter_dusk":
			# Shared Atmosphere showcase: Winter Snow + Dusk warm lanterns on Cuīhú Battle Stage + Purple Qi Aura + Blue move tiles & lake reflection!
			if atmosphere_system != null:
				atmosphere_system.set_deterministic_state(AtmosphereSystem.Season.WINTER, AtmosphereSystem.Weather.PRECIP, true, 1.45, 0.0)
			hero_qi_style = QiAuraVFX.QiStyle.VIOLET_THUNDER
			hero.set_grid_cell(Vector2i(5, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.qi_buff_turns = 3
			hero.set_sheet("channel")
			hero.set_frame(1)
			hero.qi_aura_vfx.set_dusk_mode(true)
			hero.qi_aura_vfx.set_winter_mode(true)
			hero.qi_aura_vfx.set_deterministic_pose(QiAuraVFX.QiStyle.VIOLET_THUNDER, false, 1.65, 0.45)
			_enter_move_mode()
			hovered_cell = Vector2i(7, 6)
			_refresh_hover_feedback()
			hud.update_enemy_card(dummies[2])
			sync_atmosphere_hud()
			_refresh_hud_all()


func _find_nearest_alive_dummy(from_cell: Vector2i) -> BattleUnit:
	var best: BattleUnit = null
	var best_d := 999
	for d in dummies:
		if not d.is_alive:
			continue
		var dist := BattleGrid.manhattan(from_cell, d.grid_cell)
		if dist < best_d:
			best_d = dist
			best = d
	return best


static func _dominant_cardinal(delta: Vector2i) -> Vector2i:
	if delta == Vector2i.ZERO:
		return Vector2i(1, 0)
	if absi(delta.x) >= absi(delta.y):
		return Vector2i(1, 0) if delta.x > 0 else Vector2i(-1, 0)
	return Vector2i(0, 1) if delta.y > 0 else Vector2i(0, -1)


static func _clamp_cell_to_range(origin: Vector2i, target: Vector2i, max_rng: int) -> Vector2i:
	var cur := origin
	var steps := 0
	while cur != target and steps < max_rng:
		var d := target - cur
		if absi(d.x) >= absi(d.y):
			cur.x += signi(d.x)
		else:
			cur.y += signi(d.y)
		steps += 1
	return cur


static func _get_skill_accent_color(skill_id: String) -> Color:
	match skill_id:
		"basic_thrust": return Color(0.56, 0.92, 0.98)
		"dragon_pierce": return Color(0.28, 0.96, 0.80)
		"cuihu_sweep": return Color(0.32, 0.94, 0.68)
		"sword_array_ult": return Color(1.00, 0.84, 0.34)
		"snow_qinggong": return Color(0.68, 0.96, 1.00)
		"taiji_sword": return Color(0.90, 0.93, 0.95)
		"taiyi_sword": return Color(0.60, 0.94, 0.92)
		"liuyun_sword": return Color(0.52, 0.80, 1.00)
		"zhenwu_sword": return Color(1.00, 0.80, 0.34)
		"heyun_step": return Color(0.94, 0.97, 1.00)
		"tiyun_zong": return Color(1.00, 0.72, 0.46)
		"liangyi_sword": return Color(1.00, 0.46, 0.36)
		"wudang_fist", "bare_fist": return Color(0.86, 0.68, 0.42)
		"cotton_palm": return Color(0.74, 0.92, 0.96)
		"tiger_claw": return Color(1.00, 0.62, 0.26)
		"taiji_fist": return Color(0.84, 0.82, 1.00)
		"iron_palm": return Color(1.00, 0.52, 0.24)
		"qi_channel": return Color(1.00, 0.86, 0.42)
	return Color(0.95, 0.92, 0.84)


# ==============================================================================
# 任务 #3：遭遇切换、黑风寨劫匪回合、回合顺序预测
# ==============================================================================
func _build_enemy_units() -> void:
	for d in dummies:
		if is_instance_valid(d):
			d.queue_free()
	dummies.clear()
	if is_table_encounter():
		var enc := EnemyAI.get_encounter(current_encounter)
		for cfg in enc.get("units", []):
			var b := BattleUnit.new()
			b.name = "BattleBandit_" + str(cfg["id"])
			units_root.add_child(b)
			b.setup_bandit(cfg)
			_apply_enemy_rules(b, cfg)
			dummies.append(b)
	else:
		for cfg in _get_dummy_configs():
			var d := BattleUnit.new()
			d.name = "BattleDummy_" + str(cfg["id"])
			units_root.add_child(d)
			d.setup_dummy(cfg)
			dummies.append(d)
	for al in allies:
		if is_instance_valid(al):
			al.queue_free()
	allies.clear()
	for cfg in _ally_configs():
		var al := BattleUnit.new()
		al.name = "BattleAlly_" + str(cfg["id"])
		units_root.add_child(al)
		_setup_ally(al, cfg)
		allies.append(al)
	all_units = [hero]
	all_units.append_array(allies)
	all_units.append_array(dummies)


func _roofs_of(p_stage: Node) -> RoofMap:
	if not _stage_roofs.has(p_stage):
		_stage_roofs[p_stage] = RoofMap.scan([p_stage])
	return _stage_roofs[p_stage]


## 遭遇表的 allies：和主角一边、自己行动的人，字段和 units 一样；写了 cond 的，条件成立才在场
func _ally_configs() -> Array:
	if not is_table_encounter():
		return []
	return (EnemyAI.get_encounter(current_encounter).get("allies", []) as Array).filter(func(a: Dictionary) -> bool:
		return not a.has("cond") or conditions == null or conditions.test(a["cond"]))


func _setup_ally(u: BattleUnit, cfg: Dictionary) -> void:
	u.setup_bandit(cfg)
	u.is_ally = true
	if not use_prototype_hero_stats:
		Ward.setup(u, int(cfg.get("neili", 0)), int(cfg.get("ward", 0)), str(cfg.get("vein", "")))
	_set_unit_art(u, cfg)
	_watch_ward(u)


func _reset_enemy_units() -> void:
	var helpers := _ally_configs()
	if helpers.size() != allies.size(): # 剧情变了，帮手不在（或又在）了
		_build_enemy_units()
		return
	for i in range(mini(allies.size(), helpers.size())):
		_setup_ally(allies[i], helpers[i])
	if is_table_encounter():
		var units: Array = EnemyAI.get_encounter(current_encounter).get("units", [])
		for i in range(mini(dummies.size(), units.size())):
			dummies[i].setup_bandit(units[i])
			_apply_enemy_rules(dummies[i], units[i])
	else:
		var cfgs := _get_dummy_configs()
		for i in range(mini(dummies.size(), cfgs.size())):
			dummies[i].setup_dummy(cfgs[i])


## 遭遇表里写了 `dummies`（木桩 id 列表）的教学遭遇只摆这几根，其余木桩遭遇是三桩齐上
func _get_dummy_configs() -> Array[Dictionary]:
	var ids: Array = EnemyAI.get_encounter(current_encounter).get("dummies", [])
	if ids.is_empty():
		return DUMMY_PRESETS
	return DUMMY_PRESETS.filter(func(cfg: Dictionary) -> bool: return ids.has(cfg["id"]))


func _is_dummy_encounter(encounter_id: String) -> bool:
	return encounter_id == ENCOUNTER_TRAINING or not (EnemyAI.get_encounter(encounter_id).get("dummies", []) as Array).is_empty()


## 遭遇表（encounter_tables.json）里带 units 的遭遇：黑风寨劫匪、门派擂台对手等
func is_table_encounter(encounter_id: String = "") -> bool:
	var eid := current_encounter if encounter_id == "" else encounter_id
	if eid == ENCOUNTER_TRAINING:
		return false
	return not (EnemyAI.get_encounter(eid).get("units", []) as Array).is_empty()


## 有名有姓的人练着一门内功（遭遇表的 art、art_rank），规则和主角一样
func _set_unit_art(u: BattleUnit, cfg: Dictionary) -> void:
	u.is_boss = bool(cfg.get("boss", u.ai_role == "boss_bruiser"))
	if use_prototype_hero_stats or not cfg.has("art"):
		return
	InnerArts.setup(u, str(cfg["art"]), {str(cfg["art"]): int(cfg["art_rank"])})
	InnerArts.open_battle(u)


func _apply_enemy_rules(u: BattleUnit, cfg: Dictionary) -> void:
	u.min_hp = 1 if _encounter_rule("yield_hp_pct") > 0.0 else 0
	if not use_prototype_hero_stats:
		Ward.setup(u, int(cfg.get("neili", 0)), int(cfg.get("ward", 0)), str(cfg.get("vein", "")))
	_set_unit_art(u, cfg)
	_watch_ward(u)
	_apply_enemy_hp_scale(u)


func _apply_enemy_hp_scale(u: BattleUnit) -> void:
	if is_equal_approx(enemy_hp_scale, 1.0):
		return
	u.max_hp = maxi(1, int(round(float(u.max_hp) * enemy_hp_scale)))
	u.hp = u.max_hp


## 切换遭遇：重建敌方单位；战斗中切换会直接重开一局
func set_encounter(encounter_id: String) -> void:
	if not ENCOUNTER_ORDER.has(encounter_id) and not is_table_encounter(encounter_id) and not _is_dummy_encounter(encounter_id):
		return
	if encounter_id == current_encounter and not dummies.is_empty():
		return
	current_encounter = encounter_id
	if hud != null: # 旧的人要拆掉
		hud.inspect_page.close()
	if stage != null:
		FrostRim.apply(stage, false)
	_switch_stage(get_encounter_stage_id(encounter_id))
	FrostRim.apply(stage, bool(EnemyAI.get_encounter(encounter_id).get("frost_rim", false)))
	# 先让进行中的敌方 / 主角动画协程作废，再释放旧单位
	_cast_generation += 1
	_end_slow()
	_set_hitstop_state(false)
	active_unit = null
	enemy_target = null
	if units_root != null:
		_build_enemy_units()
	if is_active:
		restart_battle(true)


## 门禁 / 截图用：冻结 ATB 推进，避免等待帧时别的单位自动出手
func set_simulation_frozen(frozen: bool) -> void:
	_deterministic_frozen = frozen


func get_encounter_stage_id(encounter_id: String) -> String:
	if encounter_id == ENCOUNTER_TRAINING:
		return DEFAULT_STAGE
	var raw: Variant = EnemyAI.get_encounter(encounter_id).get("stage")
	var sid := "" if raw == null else str(raw)
	if sid == "":
		return DEFAULT_STAGE # 没填就是翠湖
	if not STAGE_SCRIPTS.has(sid):
		push_error("BattleManager: 遭遇 %s 的 stage 未知：%s" % [encounter_id, sid])
		return DEFAULT_STAGE
	return sid


func _get_or_build_stage(stage_id: String) -> BattleStage:
	if _stages.has(stage_id):
		return _stages[stage_id]
	var st := (STAGE_SCRIPTS[stage_id] as GDScript).new() as BattleStage
	st.name = "BattleStage" if stage_id == DEFAULT_STAGE else "BattleStage_" + stage_id
	add_child(st)
	_stages[stage_id] = st
	_stage_ctxs[stage_id] = st.build()
	return st


## 换棋盘：旧场景藏起来，新场景接上四季 / 天气 / 灯光；战斗中切换遭遇时立即生效
func _switch_stage(stage_id: String) -> void:
	var next := _get_or_build_stage(stage_id)
	if next == stage:
		return
	if stage != null:
		stage.exit_cinematic_camera(0.1, true)
		stage.set_stage_active(false)
	stage = next
	grid.set_line_only(stage.uses_line_grid())
	if atmosphere_system != null:
		atmosphere_system.register_battle_stage(_stage_ctxs[stage_id])
	if is_active:
		stage.set_stage_active(true)
		stage.reset_camera()
		_sync_figure_stretch()
		if atmosphere_system != null:
			atmosphere_system.battle_roofs = _roofs_of(stage)
			atmosphere_system.set_battle_mode(true)
			stage.sync_dusk_fill(atmosphere_system.is_dusk, atmosphere_system.current_season == AtmosphereSystem.Season.WINTER)
	stage_changed.emit(stage_id)


func cycle_encounter() -> void:
	if encounter_locked:
		return
	# 敌人出手动画中不切换，避免回合状态被打断（R 重开仍然可用）
	if phase == Phase.ANIMATING and active_unit != null and not active_unit.is_player:
		return
	var idx := ENCOUNTER_ORDER.find(current_encounter)
	set_encounter(ENCOUNTER_ORDER[(idx + 1) % ENCOUNTER_ORDER.size()])


func _get_stage_title() -> String:
	return str(EnemyAI.get_encounter(current_encounter).get("stage_title", "翠湖演武坪"))


func _get_encounter_label() -> String:
	if current_encounter == ENCOUNTER_BANDITS:
		return "N 遭遇:黑风寨"
	if is_table_encounter():
		return "遭遇:" + str(EnemyAI.get_encounter(current_encounter).get("short_label", EnemyAI.get_encounter(current_encounter).get("name", "")))
	return "遭遇:木桩" if encounter_locked else "N 遭遇:木桩"


func _get_victory_text() -> String:
	if is_table_encounter():
		return str(EnemyAI.get_encounter(current_encounter).get("victory_text", "劫匪尽数伏诛"))
	return str(EnemyAI.get_encounter(current_encounter).get("victory_text", "三桩尽破 · 剑意通明"))


## 行动顺序预测：按 (ATB_MAX - atb) / spd 推演，正在行动的单位排第一，之后每次行动 atb 归零继续推
func compute_turn_order(count: int) -> Array[BattleUnit]:
	var order: Array[BattleUnit] = []
	var sim_atb := {}
	for u in all_units:
		if u != null and u.is_alive:
			sim_atb[u] = 0.0 if u == active_unit else u.atb
	if sim_atb.is_empty():
		return order
	if active_unit != null and active_unit.is_alive:
		order.append(active_unit)
	var guard := 0
	while order.size() < count and guard < 200:
		guard += 1
		var best_u: BattleUnit = null
		var best_t := INF
		for u_v in sim_atb.keys():
			var u: BattleUnit = u_v
			var t := (BattleUnit.ATB_MAX - float(sim_atb[u])) / maxf(1.0, float(u.spd))
			if t < best_t - 0.000001 or (absf(t - best_t) <= 0.000001 and best_u != null and u.spd > best_u.spd):
				best_t = t
				best_u = u
		if best_u == null:
			break
		for u_v in sim_atb.keys():
			var u2: BattleUnit = u_v
			sim_atb[u2] = float(sim_atb[u2]) + float(u2.spd) * maxf(0.0, best_t)
		sim_atb[best_u] = 0.0
		order.append(best_u)
	return order


## 黑风寨劫匪的一回合：P1~P4 决策 → 走位 → 出招 / 调息。instant=true 时不播动画（门禁用）
func _execute_bandit_turn(unit: BattleUnit, instant: bool = false) -> Dictionary:
	# 和主角技能协程一样记下代数：动画途中重开（R）、切遭遇（N）、撤离都会让旧协程立刻作废
	var gen := _cast_generation
	active_unit = unit
	grid.clear_all_tiles()
	# 回合开始：冷却与架招计时
	for sid in unit.enemy_cooldowns.keys():
		if int(unit.enemy_cooldowns[sid]) > 0 and not Statuses.is_frozen(unit):
			unit.enemy_cooldowns[sid] = int(unit.enemy_cooldowns[sid]) - 1
	if unit.guard_turns > 0:
		unit.guard_turns -= 1
		if unit.guard_turns == 0:
			_restore_unit_rim(unit)
	InnerArts.begin_turn(unit)
	if _tick_ailments(unit, instant):
		await _end_skipped_turn(unit, instant)
		return {"plan": {}, "damage": 0, "relation": "", "knockback": false, "blocked": false, "skipped": true}
	BeastMoves.react(self) # 灼烧、中毒刚掉到半血的，这一回合就发狂

	var plan := EnemyAI.plan_turn(unit, self)
	var target: BattleUnit = plan["target"]
	enemy_target = target
	last_enemy_plan = plan.duplicate()
	last_enemy_plan["unit_id"] = unit.unit_id
	last_enemy_plan["from_cell"] = unit.grid_cell
	var result := {"plan": plan, "damage": 0, "relation": "", "knockback": false, "blocked": false}

	if not instant:
		phase = Phase.ANIMATING
	_refresh_hud_all()

	# 1. 走位（不踏入已占格：BFS 已剔除占位格，A* 同样避让）
	var dest: Vector2i = plan["move_to"]
	var from_cell := unit.grid_cell
	if dest != unit.grid_cell:
		var occ := get_occupied_cells(unit)
		var path := grid.find_astar_path(unit.grid_cell, dest, occ, unit.get_effective_move_range(), get_pressed_cells(unit))
		if path.is_empty():
			dest = unit.grid_cell
		elif instant:
			unit.set_grid_cell(dest, true)
		else:
			await _animate_unit_path(unit, path, gen)
			if not _bandit_turn_valid(gen, unit): return result
		if dest != from_cell:
			_pay_bleed(unit, path.size())
	var tgt_dir: Vector2i = plan["dir"]
	unit.set_facing_dir(tgt_dir)
	grid.sync_unit_facing_markers(all_units)

	var sid := str(plan["skill_id"])
	if sid == "":
		# P4 逼近回气
		unit.apply_heal(0, EnemyAI.REST_QI_GAIN)
		hud.spawn_floating_text(unit.get_head_world_pos(), camera, "+%d 真气" % EnemyAI.REST_QI_GAIN, Color(0.62, 0.86, 0.96))
	elif sid == EnemyAI.REST:
		hud.show_cast_banner("调息吐纳", Color(0.38, 0.88, 0.72), false, 0.9 / speed_mult)
		_rest(unit)
		if not instant:
			await get_tree().create_timer(0.55 / speed_mult).timeout
			if not _bandit_turn_valid(gen, unit): return result
	elif sid == EnemyAI.CHANNEL:
		if not await _enemy_channel(unit, instant, gen): return result
	else:
		var sk := EnemyAI.get_skill(sid)
		unit.qi = clampi(unit.qi - int(sk.get("qi_cost", 0)) + roundi(int(sk.get("qi_gain", 0)) * Statuses.qi_mult(unit)), 0, unit.max_qi)
		unit.enemy_cooldowns[sid] = int(sk.get("cd", 0))
		if unit.scripted:
			unit.script_step += 1
		if sk.has("call") and not instant:
			hud.spawn_floating_text(unit.get_head_world_pos(), camera, str(sk["call"]), Color(0.98, 0.90, 0.72), true)
		hud.show_cast_banner(str(sk.get("name", sid)), Color(0.40, 0.80, 0.70) if unit.is_ally else Color(0.92, 0.36, 0.26), false, 0.9 / speed_mult)
		var shape := str(sk.get("shape", ""))
		if shape == "SELF":
			var shown := not instant and EnemySkillShow.has_show(sid)
			if shown:
				if not await EnemySkillShow.play_until_hit(self, unit, sid, tgt_dir, gen): return result
			_apply_guard_stance(unit, sk)
			if shown:
				if not await EnemySkillShow.finish(self, unit, sid, tgt_dir, false, gen): return result
			elif not instant:
				await get_tree().create_timer(0.55 / speed_mult).timeout
				if not _bandit_turn_valid(gen, unit): return result
		else:
			if plan["leap_to"] != BattleGrid.INVALID_CELL:
				var land: Vector2i = plan["leap_to"]
				if instant:
					unit.set_grid_cell(land, true)
				elif unit.scripted:
					if not await EnemySkillShow.play_tiyun(self, unit, land, gen): return result
				else:
					await _animate_unit_leap(unit, land, gen)
					if not _bandit_turn_valid(gen, unit): return result
				unit.set_facing_dir(tgt_dir)
				grid.sync_unit_facing_markers(all_units)
			var shown := not instant and EnemySkillShow.has_show(sid)
			if shown:
				if not await EnemySkillShow.play_until_hit(self, unit, sid, tgt_dir, gen): return result
			elif not instant:
				unit.set_sheet("combat")
				unit.set_frame(1)
				var lunge := (target.position - unit.position).normalized() * (0.10 if shape == "THROW" else 0.26)
				unit.set_lunge_offset(lunge)
				await get_tree().create_timer(0.12 / speed_mult).timeout
				if not _bandit_turn_valid(gen, unit): return result
				unit.set_frame(2)
				if shape == "THROW":
					if not await ThrownDart.fly(self, unit, target, gen): return result
			var aoe: Array[Vector2i] = plan["aoe"]
			if plan["leap_to"] == BattleGrid.INVALID_CELL and unit.grid_cell != plan["move_to"]: # 没走成，按站的地方重算
				aoe = EnemyAI.throw_cells(sk, unit.grid_cell, tgt_dir, get_occupied_cells(unit)) if shape == "THROW" else EnemyAI.compute_shape_cells(shape, unit.grid_cell, tgt_dir)
			var marked := get_foes(unit).any(func(f: BattleUnit) -> bool: return aoe.has(f.grid_cell) and Statuses.layers(f, "burn") + Statuses.layers(f, "slack") > 0)
			var landed := false # 留手时打中也可能是 0 伤，不能看伤害
			for foe in get_foes(unit): # 一招扫到几个就打几个；result 只记盯上的那个
				if foe != target and aoe.has(foe.grid_cell):
					var other := {}
					_resolve_bandit_hit(unit, foe, sid, sk, tgt_dir, other)
					landed = landed or not bool(other["dodged"])
			if aoe.has(target.grid_cell) and target.is_alive:
				_resolve_bandit_hit(unit, target, sid, sk, tgt_dir, result)
				landed = landed or not bool(result["dodged"])
			if landed and unit.vein == Wuxing.MIXED:
				WudangTriad.add_guiyuan(unit, WudangTriad.gain_of(sk, unit.vein, marked))
			if shown:
				if not await EnemySkillShow.finish(self, unit, sid, tgt_dir, landed, gen): return result
			elif not instant:
				await get_tree().create_timer(0.26 / speed_mult).timeout
				if not _bandit_turn_valid(gen, unit): return result
				unit.set_lunge_offset(Vector3.ZERO)
				unit.set_sheet("walk")
				unit.set_frame(0)

	unit.atb = 0.0
	if sid != "" and sid != EnemyAI.REST and sid != EnemyAI.CHANNEL:
		unit.next_hit_bonus = 0.0
		WudangTriad.spend(unit, EnemyAI.get_skill(sid))
	_end_unit_turn(unit)
	enemy_target = null
	if unit.is_ally: # 友方身上的破甲和主角一样，自己回合结束时扣
		unit.armor_shred_turns = maxi(0, unit.armor_shred_turns - 1)
	active_unit = null
	grid.sync_unit_facing_markers(all_units)
	if not _check_battle_end():
		var held := BeastMoves.held_by(unit, self)
		if held != null: # 缠着人，身子贴过去
			unit.set_lunge_offset((held.position - unit.position).normalized() * BeastMoves.HOLD_LEAN)
		phase = Phase.ATB_TICK
		_refresh_hud_all()
	return result


func _resolve_bandit_hit(unit: BattleUnit, target: BattleUnit, sid: String, sk: Dictionary, dir: Vector2i, result: Dictionary) -> void:
	var est := EnemyAI.estimate_enemy_damage(unit, target, sid, unit.grid_cell)
	var dmg := int(est["damage"])
	var shred_was_active := target.armor_shred_turns > 0
	var rel: Dictionary = est["relation"]
	var rel_t := str(rel["type"])
	var heavy := bool(sk.get("heavy", false)) or rel_t == "BACK"

	# 带脉身法闪避判定（未点带脉时 dodge_rate == 0.0，100% 零回归）
	if _roll_combat_chance("dodge", target.dodge_rate, unit, target):
		last_enemy_hit_dodged = true
		hud.spawn_floating_text(target.get_head_world_pos(), camera, "闪避!", Color(0.56, 0.96, 0.90), true, false, 2)
		result["damage"] = 0
		result["dodged"] = true
		result["relation"] = rel_t
		result["front_dr"] = float(est.get("front_dr", 0.0))
		grid.sync_unit_facing_markers(all_units)
		return
	last_enemy_hit_dodged = false
	result["dodged"] = false
	result["front_dr"] = float(est.get("front_dr", 0.0))

	# 猛虎跳斩：击退 1 格，身后受阻改为追加撞击伤
	var kb := int(sk.get("knockback", 0))
	if kb > 0:
		var dest := target.grid_cell + dir * kb
		var occ := get_occupied_cells(target)
		if BattleStage.is_in_bounds(dest) and not occ.has(dest):
			target.set_grid_cell(dest, true)
			result["knockback"] = true
		else:
			var extra := int(round(float(est.get("base", 0.0)) * float(sk.get("blocked_bonus", 0.15))))
			dmg += extra
			result["blocked"] = true
			hud.spawn_floating_text(target.get_head_world_pos() + Vector3(0.0, 0.36, 0.0), camera, "撞击!", Color(1.0, 0.56, 0.30))

	var power := Ward.enemy_power(unit, sk)
	var share := InnerInjury.enemy_share(sk) if unit.front_art != "" else float(sk.get("inner", 0.0))
	var held := _held_layers(target, unit, dmg * (1.0 - share))
	dmg = WudangTriad.strike(target, Ward.enemy_power(unit, sk, target), dmg)
	dmg = InnerInjury.strike(target, dmg, share)
	var kept := target.min_hp # 切磋的对手本来就锁着血，打完要还回去
	var spare := float(sk.get("spare_pct", 0.0))
	if spare > 0.0: # 留手：这一招打不倒人，至少给对方留这么多气血
		dmg = clampi(dmg, 0, maxi(0, target.hp - ceili(float(target.max_hp) * spare / 100.0)))
		target.min_hp = maxi(kept, target.hp - dmg)
		hud.spawn_floating_text(target.get_head_world_pos() + Vector3(0.0, 0.62, 0.0), camera, "点到为止", Color(0.92, 0.84, 0.58))
	target.apply_damage(dmg, heavy, unit.position, 0.30 if kb > 0 else -1.0)
	target.min_hp = kept
	stage.trigger_camera_shake(0.10 if heavy else 0.06, 0.22)
	var txt := "-%d" % dmg
	var col := Color(1.00, 0.92, 0.62) if unit.is_ally else Color(1.00, 0.40, 0.30)
	if rel_t == "BACK":
		txt = "背击! -%d" % dmg
	elif rel_t == "SIDE":
		txt = "侧击 -%d" % dmg
	if dmg > 0 or spare <= 0.0: # 留手留到一点血都不掉，就只写"点到为止"
		hud.spawn_floating_text(target.get_head_world_pos(), camera, txt, col, true, false, 2 if heavy else 1)

	# 破甲语义：挨下一刀时生效一次就消耗；没人砍也会在主角再行动两回合后过期（不会因出手顺序空转）
	if shred_was_active:
		target.armor_shred_turns = 0
		target.armor_shred_pct = 0.0
	# 黑风断浪劈：侧 / 背命中附破甲 10%
	if float(sk.get("flank_armor_shred", 0.0)) > 0.0 and rel_t != "FRONT":
		target.armor_shred_turns = 2
		target.armor_shred_pct = float(sk["flank_armor_shred"])
		hud.spawn_floating_text(target.get_head_world_pos() + Vector3(0.0, 0.62, 0.0), camera, "破甲", Color(0.95, 0.66, 0.40))
	# 招式和运功带的状态（锁步刺的封步、刀客的流血……）
	if target.is_alive:
		_mark(target, sk.get("apply", {}))
		if BeastMoves.coiled(target) and (sk.get("apply", {}) as Dictionary).has(BeastMoves.COIL):
			target.coiled_by = unit
		_mark(target, InnerArts.buff(unit, "hit", {}))
		_answer_hit(target, unit, held, power)

	if not target.is_alive and not target.is_player:
		hud.spawn_floating_text(target.get_head_world_pos() + Vector3(0.0, 0.44, 0.0), camera, "退下歇口气" if target.is_ally else "击破!", Color(1.00, 0.88, 0.36), true, false, 2)
	result["damage"] = dmg
	result["relation"] = rel_t
	grid.sync_unit_facing_markers(all_units)


## 对手运功：提气、护体气罩住全身。演完返回 true
func _enemy_channel(unit: BattleUnit, instant: bool, gen: int) -> bool:
	var def := InnerArts.channel_def(unit.front_art, int(unit.art_ranks.get(unit.front_art, 0)))
	var gain := InnerArts.channel_qi(unit, int(def["qi_cost"]), roundi(int(def["qi_gain"]) * Statuses.qi_mult(unit)))
	unit.channel_cd = int(def["cd"])
	hud.show_cast_banner(InnerArts.name_of(unit.front_art), Wuxing.COLORS.get(unit.vein, Color.WHITE), false, 1.1 / speed_mult)
	if instant:
		_channel(unit, gain)
		return true
	if unit.qi_aura_vfx == null:
		unit.qi_aura_vfx = QiAuraVFX.new()
		unit.add_child(unit.qi_aura_vfx)
		unit.qi_aura_vfx.setup(unit.sprite_mat)
		unit.qi_aura_vfx.apply_vein_preset(unit.vein, true)
	unit.set_sheet("combat")
	unit.set_frame(0)
	await get_tree().create_timer(0.25 / speed_mult).timeout
	if not _bandit_turn_valid(gen, unit): return false
	unit.qi_aura_vfx.power = 0.7
	unit.qi_aura_vfx.rest_power = QiOrbFx.aura_share(unit)
	unit.qi_aura_vfx.activate(-1, true)
	unit.qi_aura_vfx.set_guard_mode(true)
	stage.trigger_camera_shake(0.06, 0.25)
	_channel(unit, gain)
	await get_tree().create_timer(0.75 / speed_mult).timeout
	if not _bandit_turn_valid(gen, unit): return false
	unit.set_sheet("walk")
	unit.set_frame(0)
	return true


func _apply_guard_stance(unit: BattleUnit, sk: Dictionary) -> void:
	unit.guard_turns = int(sk.get("guard_turns", 2))
	unit.guard_front_dr = float(sk.get("front_dr", 0.35))
	unit.guard_atk_buff = float(sk.get("atk_buff", 0.15))
	unit.apply_heal(int(sk.get("heal", 120)), 0)
	unit._restore_dummy_rim() # 架招中描边会切成金色
	stage.trigger_camera_shake(0.05, 0.18)
	hud.spawn_floating_text(unit.get_head_world_pos(), camera, "%s +%d 气血" % [str(sk.get("name", "架招")), int(sk.get("heal", 120))], Color(0.95, 0.78, 0.42))


func _restore_unit_rim(unit: BattleUnit) -> void:
	unit._restore_dummy_rim()


## unit 不写类型：单位被 N 切遭遇释放后仍要能安全判断（带类型的参数会在传入已释放对象时直接报错）
func _bandit_turn_valid(gen: int, unit: Variant) -> bool:
	if not is_active or gen != _cast_generation:
		return false
	return is_instance_valid(unit) and (unit as Node).is_inside_tree()


func _animate_unit_path(unit: BattleUnit, path: Array[Vector2i], gen: int) -> void:
	unit.set_sheet("run" if unit.has_gait() else "walk")
	unit.set_dust_emitting(true)
	var step_dur := 0.20 / speed_mult
	var steps := 0.0
	for step_cell in path:
		unit.set_facing_dir(step_cell - unit.grid_cell)
		var start_w := unit.position
		var end_w := BattleStage.grid_to_world(step_cell)
		var t := 0.0
		while t < step_dur:
			if not _bandit_turn_valid(gen, unit):
				return
			t += get_process_delta_time()
			var frac := clampf(t / step_dur, 0.0, 1.0)
			unit.position = start_w.lerp(end_w, frac)
			unit.set_frame(PlayerController.gait_col((steps + frac) * 5.0, true) if unit.has_gait() else int(floor(frac * 4.0)) % 4)
			await get_tree().process_frame
		steps += 1.0
		unit.set_grid_cell(step_cell, true)
		grid.sync_unit_facing_markers(all_units)
	unit.set_dust_emitting(false)
	unit.set_sheet("walk")
	unit.set_frame(0)


func _animate_unit_leap(unit: BattleUnit, land: Vector2i, gen: int) -> void:
	var start_w := unit.position
	var end_w := BattleStage.grid_to_world(land)
	unit.face_toward_cell(land)
	var dur := 0.34 / speed_mult
	var t := 0.0
	while t < dur:
		if not _bandit_turn_valid(gen, unit):
			return
		t += get_process_delta_time()
		var frac := clampf(t / dur, 0.0, 1.0)
		var p := start_w.lerp(end_w, frac)
		p.y += sin(frac * PI) * 0.9
		unit.position = p
		await get_tree().process_frame
	unit.set_grid_cell(land, true)
	stage.trigger_camera_shake(0.09, 0.20)


## 黑风寨实机截图：三名劫匪围住主角，雷彪架招中，顶部显示行动顺序
func setup_bandit_capture_scene(mode: String) -> void:
	set_encounter(ENCOUNTER_BANDITS)
	enter_battle(QiAuraVFX.QiStyle.CYAN_LOTUS, true)
	_deterministic_frozen = true
	match mode:
		"bandit_move":
			hero.set_grid_cell(Vector2i(5, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			dummies[0].set_grid_cell(Vector2i(8, 5), true)
			dummies[1].set_grid_cell(Vector2i(7, 3), true)
			dummies[2].set_grid_cell(Vector2i(9, 7), true)
			for d in dummies:
				d.face_toward_cell(hero.grid_cell)
			hero.atb = BattleUnit.ATB_MAX
			_begin_hero_turn()
			hovered_cell = Vector2i(6, 6)
			_refresh_hover_feedback()
		"bandit_aim":
			hero.set_grid_cell(Vector2i(6, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			dummies[0].set_grid_cell(Vector2i(8, 5), true)
			dummies[0].guard_turns = 2
			dummies[0].hp = 430
			_apply_guard_stance(dummies[0], EnemyAI.get_skill("iron_guard_stance"))
			dummies[0].hp = 430
			dummies[1].set_grid_cell(Vector2i(7, 4), true)
			dummies[2].set_grid_cell(Vector2i(8, 7), true)
			for d in dummies:
				d.face_toward_cell(hero.grid_cell)
			hero.atb = BattleUnit.ATB_MAX
			_begin_hero_turn()
			select_skill(1)
			hovered_cell = Vector2i(7, 5)
			_recompute_skill_preview()
		"bandit_attack":
			# 雷彪挥厚背大刀 + 枪哨长枪突刺电影级平视特写（验证 128x96 出招帧与专属 OpenGL 法线立体受光）
			hero.set_grid_cell(Vector2i(5, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.set_sheet("combat")
			hero.set_frame(1)
			dummies[0].set_grid_cell(Vector2i(7, 5), true)
			dummies[0].set_facing_dir(Vector2i(-1, 0))
			dummies[0].set_sheet("combat")
			dummies[0].set_frame(1)
			dummies[1].set_grid_cell(Vector2i(9, 4), true)
			dummies[1].set_facing_dir(Vector2i(-1, 0))
			dummies[1].set_sheet("combat")
			dummies[1].set_frame(2)
			dummies[2].set_grid_cell(Vector2i(8, 6), true)
			dummies[2].set_facing_dir(Vector2i(-1, 0))
			dummies[2].set_sheet("combat")
			dummies[2].set_frame(2)
			var mid := (hero.position + dummies[0].position + dummies[2].position) / 3.0
			stage.enter_cinematic_camera(mid + Vector3(0.15, 0.0, 0.0), 10.6, 10.8, 30.5, 0.08, 0.25, 1.32, 0.16, true)
			grid.sync_unit_facing_markers(all_units)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
			_refresh_hud_all()
			hud.update_enemy_card(dummies[0])
			return
		"bandit_blade":
			# 刀客弯刀出招 + 敌方状态栏头像特写
			hero.set_grid_cell(Vector2i(6, 5), true)
			hero.set_facing_dir(Vector2i(1, 0))
			hero.set_sheet("walk")
			hero.set_frame(0)
			dummies[0].set_grid_cell(Vector2i(9, 3), true)
			dummies[0].set_facing_dir(Vector2i(-1, 0))
			dummies[0].set_sheet("walk")
			dummies[0].set_frame(0)
			dummies[1].set_grid_cell(Vector2i(7, 5), true)
			dummies[1].set_facing_dir(Vector2i(-1, 0))
			dummies[1].set_sheet("combat")
			dummies[1].set_frame(2)
			dummies[2].set_grid_cell(Vector2i(11, 7), true)
			dummies[2].set_facing_dir(Vector2i(-1, 0))
			dummies[2].set_sheet("walk")
			dummies[2].set_frame(0)
			var focus_b := (hero.position + dummies[1].position) * 0.5
			stage.enter_cinematic_camera(focus_b, 10.4, 9.8, 30.0, 0.08, 0.18, 1.24, 0.16, true)
			grid.sync_unit_facing_markers(all_units)
			stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
			_refresh_hud_all()
			hud.update_enemy_card(dummies[1])
			return
	grid.sync_unit_facing_markers(all_units)
	stage.apply_camera(camera, water_system, 0.0, true, dof_enabled)
	_refresh_hud_all()
