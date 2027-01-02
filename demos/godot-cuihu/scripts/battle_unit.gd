class_name BattleUnit
extends Node3D

# Tactical Combat Unit (Hero Swordsman or Wooden Training Dummy)
# Reuses pixel_sprite_normal.gdshader, foot_y=92 lock (y=0.7875m), Layer 1 planar reflections,
# double-sided shadows, QiAuraVFX (for Hero), and wood-splinter impact particles (for Dummies).

const PIXEL_SIZE := 0.0175
const FEET_OFFSET_PX := 45.0
const CELL_H := 96.0
const ATB_MAX := 1000.0
const MAX_FRONT_DR := 0.70
## 等待时用出招表哪一列当架势，没写的用第 1 列（沉腰亮兵器）；这几位第 0 列更像在等人出手
const STANCE_COL := {"wudang_shen": 0, "wudang_qingxu": 0, "wudang_blackrobe": 0, "leibiao": 0}

var unit_id: String = ""
var unit_name: String = ""
var subtitle: String = ""
var is_player: bool = false
var is_ally: bool = false # 帮主角打的人：自己行动，用敌人那套走路和出招表
var is_alive: bool = true
## "hero" | "dummy" | "bandit"：决定受击帧和倒地表现
var unit_kind: String = "dummy"

# Core combat stats
var max_hp: int = 600
var hp: int = 600
var min_hp: int = 0 # 同门切磋点到为止：气血打不到这个数以下（遭遇表 yield_hp_pct）
var max_qi: int = 0
var qi: int = 0
var atk: int = 100
var def_stat: int = 35
var spd: int = 100
var base_move: int = 4
var atb: float = 0.0

# 护体真气（#103，规则在 ward.gd）
signal ward_struck(unit: BattleUnit, event: String) # 护体挨了一下："held" 没破、"break" 打破
signal healed # 一次回了不少气血或真气
signal inner_struck(unit: BattleUnit, amount: int)
var neili: int = 0 # 内力：摧破别人用，也决定自己的护体
var max_ward: int = 0 # 0 就是没有护体
var ward: int = 0
var ward_broken: int = 0 # 破体还剩几个自己的回合
var ward_regen: float = 0.0
var neili_by_vein: Dictionary = {} # 脉 -> 真气，每一行各有多少
var vein: String = "" # 护体的五行：真气最高的那一行，空串是没有
var ward_shown: int = 0 # 条上画的数：等招式打到身上才跟着变
var ward_event: String = "" # 已经算好、还没演出来的那一下

# Buff durations (remaining turns)
const MAX_SWORD_QI := 5
var max_sword_qi: int = MAX_SWORD_QI # 两仪剑十重装着时是 7
var sword_qi: int = 0 # 剑气：武当剑法打中就叠，绝式打中时全部引爆
const MAX_MIANJIN := 3
const PULSE_LOCK := 2 # 扣脉几层就动不了
var mianjin: int = 0 # 绵劲：自己回合开始时每层掉一次血
var mianjin_turns: int = 0
var pulse_locks: int = 0 # 虎爪手的扣脉层数，满了换成 stun_turns
var stun_turns: int = 0
var stun_by_wall: bool = false # 是撞晕的，不是筋脉扣死
var next_hit_bonus: float = 0.0 # 鹤云步、吐纳诀：下一招加伤
var qinggong_buff_turns: int = 0 # +2 movement range
var next_move_bonus: int = 0 # 下一回合多走几格
var move_bonus: int = 0 # 这一回合多走几格
var worn_perks: Dictionary = {} # 装着就有的特效（MovePerks.worn），只有主角有

# 五行状态和内功（#114，规则在 statuses.gd、inner_arts.gd）
var statuses: Dictionary = {} # 状态 id -> 层数
var inner_wound: int = 0 # 内伤压掉了多少真气上限（max_qi 已经扣过），规则在 inner_injury.gd
var pending_wound: int = 0
var fist_force: int = 0 # 拳劲：拳掌打中就攒，每层让拳掌摧破 +10%
var fist_used: bool = false # 这回合用过拳掌没有
var coiled_by: BattleUnit = null # 正被谁缠着（beast_moves.gd）
var rage: Dictionary = {} # 遭遇表里的发狂设定，空的就不会发狂
var raging: bool = false
var is_boss: bool = false # 头目：扣脉、封步减半
var front_art: String = "" # 前台内功，空串是没有
var art_ranks: Dictionary = {} # 在运转的内功 id -> 重数
var rested: int = 0 # 刚调息过，自动战斗和对手不连着调息
var qi_buff_turns: int = 0 # 运功增益还剩几回合，是什么增益看 front_art
var ward_bonus: int = 0 # 厚土诀运功时多出来的护体上限
var channel_cd: int = 0 # 对手运功的冷却，主角的在出招格里
var taiji: int = 0 # 太极：太极功运功、挨打时攒，太极剑、太极拳用光
var max_taiji: int = 3
var taiji_fed: bool = false # 这一回合已经攒过了
var second_wind_used: bool = false

# 敌方（任务 #3）：招式、冷却、AI 职业与架招 / 减益
var enemy_skill_ids: Array[String] = []
var enemy_cooldowns: Dictionary = {} # skill_id -> remaining turns
var scripted: bool = false # 按 enemy_skill_ids 的顺序一招一招出，出完就算对手过关（师姐接三招）
var script_step: int = 0
var ai_role: String = ""
var guard_turns: int = 0          # 铁臂架招剩余回合
var guard_front_dr: float = 0.35  # 架招正面减伤
var guard_atk_buff: float = 0.15  # 架招增攻
var armor_shred_turns: int = 0    # 被破甲剩余回合（主角）
var armor_shred_pct: float = 0.0
var flat_armor_shred: float = 0.0 # 固定减防（配合 25% 防御保底公式）

# 五脉内力与成长派生字段（看板 #10；默认空脉/零加成，保证既有演武与劫匪门禁零回归）
var crit_rate: float = 0.0
var crit_damage_mult: float = 1.50
var dodge_rate: float = 0.0
var combo_rate: float = 0.0
var qi_cost_mult: float = 1.0
var skill_mult_bonus: float = 0.0
var stamina: int = 0 # 施展轻功用，只有主角有
var max_stamina: int = 0
var rank_mults: Dictionary = {} # 招式 id -> 重数带来的威力倍数，敌人没有
var front_dr_bonus: float = 0.0
var meridian_perks: Array[String] = [] # 圆满的大穴特效，规则在 meridian_perks.gd，只有主角有
var last_move_id: String = "" # 上一次出手用的哪一招
var steady: bool = false # 磐石：上回合没走动
var unbroken_used: bool = false # 不破：这场用过了
var surge_qi: int = 0 # 潮生：攒了多少用掉的真气
var evade_bonus: float = 0.0 # 脱身：用过轻功多出来的闪避
var kill_atb_refund: float = 0.0   # 冲脉大穴：击杀返 350 ATB（每回合限 1 次）
var sprite_variant: String = ""
var is_beast: bool = false # 四条腿的和蛇：格子比人宽，走路和出招同一种格子，出招表第 4 列是倒地
var _beast_cell := Vector2.ZERO # 野兽精灵一格多大（像素），脚底离格底 3 像素，和人一样
var _beast_head_px: float = 0.0 # 头顶离脚底多高（像素），血条和飘字按它摆
var _npc_sheet: bool = false # 对手直接用场景 NPC 的精灵表：前两列待机、后两列抬手
var _npc_combat: bool = false # 这个 NPC 另有自己的出招表，不用抬手的两列凑合
var _fall_tween: Tween = null

# Grid placement & orientation
var grid_cell: Vector2i = Vector2i(4, 5)
var facing_dir: Vector2i = Vector2i(1, 0) # (0,1)=front/S, (-1,0)=left/W, (1,0)=right/E, (0,-1)=back/N
var facing_row: int = 2

# Sprite & VFX nodes
var sprite_mesh: MeshInstance3D
var sprite_mat: ShaderMaterial
var qi_aura_vfx: QiAuraVFX
var splinter_particles: CPUParticles3D
var impact_spark_particles: CPUParticles3D
var dust_particles: CPUParticles3D

# Textures
var _tex_walk: Texture2D
var _norm_walk: Texture2D
var _tex_run: Texture2D
var _norm_run: Texture2D
var _tex_combat: Texture2D
var _norm_combat: Texture2D
const SWORD_SHEETS: Array[String] = ["thrust", "sweep", "form"] # 刺、扫、运剑，各六帧；三张都有的只有主角，武当几个人有“扫”
var _sword_moves: Dictionary = {} # 上面三张 -> [贴图, 法线]
var _tex_channel: Texture2D
var _bare_hands: Dictionary = {} # 空手的拳掌："fist"、"palm"、"claw"…… -> [贴图, 法线]
var _norm_channel: Texture2D
var _tex_dummy: Texture2D
var _norm_dummy: Texture2D

var active_sheet: String = "walk"
var anim_frame: int = 0
var _has_gait: bool = false # 有自己的 12 帧走跑
var _base_scale: Vector3 = Vector3.ONE
var _ambient_rim_strength: float = 0.0
var _ambient_rim_color: Color = Color.WHITE

# Hit recoil, elastic knockback & pure-white flash animation
var _hit_timer: float = 0.0
var _hit_duration: float = 0.34
var _hit_heavy: bool = false
var _hit_knock_dir: Vector3 = Vector3.ZERO
var _hit_knock_dist: float = 0.22
var _hit_current_offset: Vector3 = Vector3.ZERO
var _hit_flash_timer: float = 0.0
var _hit_flash_duration: float = 0.11
var _hit_flash_value: float = 0.0
var _hitstop_frozen: bool = false
var _last_pos := Vector3.INF
var _deterministic_hit_frozen: bool = false
var _flash_color: Color = Color(1.0, 0.85, 0.55)
var _lunge_offset: Vector3 = Vector3.ZERO
var _still_sec: float = 0.0 # 站着等了多久，呼吸和架势用
## 等待时摆的架势：[哪张表, 第几列]，空的就是平常站姿。只换画面，active_sheet 仍是 "walk"
var stance: Array = []
var _in_stance: bool = false


func setup_hero(start_cell: Vector2i, initial_qi_style: int = 0) -> void:
	unit_id = "hero"
	unit_name = GameStateStore.HERO_NAME
	subtitle = "江湖散人"
	is_player = true
	is_alive = true
	unit_kind = "hero"
	_clear_enemy_state()

	max_hp = 1200
	hp = 1200
	max_qi = 300
	qi = 300
	max_stamina = 100
	stamina = 100
	atk = 148
	def_stat = 58
	spd = 135
	base_move = 4
	atb = 920.0
	qinggong_buff_turns = 0
	_base_scale = Vector3.ONE
	_ambient_rim_strength = 0.0

	_tex_walk = TextureLoader.load_tex("swordsman_sheet.png")
	_norm_walk = TextureLoader.load_tex("swordsman_normal.png")
	_tex_run = TextureLoader.load_tex("swordsman_run_sheet.png")
	_norm_run = TextureLoader.load_tex("swordsman_run_normal.png")
	_tex_combat = TextureLoader.load_tex("swordsman_combat_sheet.png")
	_norm_combat = TextureLoader.load_tex("swordsman_combat_normal.png")
	_tex_channel = TextureLoader.load_tex("swordsman_channel_sheet.png")
	_norm_channel = TextureLoader.load_tex("swordsman_channel_normal.png")
	for k: String in ["fist", "palm", "claw", "iron", "taiji_a", "taiji_b"]:
		_bare_hands[k] = [TextureLoader.load_tex("swordsman_%s_sheet.png" % k), TextureLoader.load_tex("swordsman_%s_normal.png" % k)]
	for k: String in SWORD_SHEETS:
		_sword_moves[k] = [TextureLoader.load_tex("swordsman_%s_sheet.png" % k), TextureLoader.load_tex("swordsman_%s_normal.png" % k)]

	_ensure_sprite_nodes()
	_apply_sheet("walk", true)
	reset_impact_state()

	if qi_aura_vfx == null:
		qi_aura_vfx = QiAuraVFX.new()
		qi_aura_vfx.name = "BattleHeroQiAura"
		add_child(qi_aura_vfx)
		qi_aura_vfx.setup(sprite_mat)
	qi_aura_vfx.set_style(initial_qi_style, true)
	qi_aura_vfx.deactivate(0.0, true)
	SpriteBreath.enable(sprite_mat)

	_ensure_dust_particles()
	set_grid_cell(start_cell, true)
	set_facing_dir(Vector2i(1, 0))
	set_frame(0)


func setup_dummy(cfg: Dictionary) -> void:
	unit_id = str(cfg["id"])
	unit_name = str(cfg["name"])
	subtitle = str(cfg.get("subtitle", "演武木桩"))
	is_player = false
	is_alive = true
	unit_kind = "dummy"
	_clear_enemy_state()

	max_hp = int(cfg["hp"])
	hp = max_hp
	max_qi = 0
	qi = 0
	atk = int(cfg["atk"])
	def_stat = int(cfg["def"])
	spd = int(cfg["spd"])
	base_move = 0
	atb = float(cfg.get("init_atb", 320.0))
	qinggong_buff_turns = 0
	var scl := float(cfg.get("scale", 1.0))
	_base_scale = Vector3(scl, scl, scl)
	_ambient_rim_strength = float(cfg.get("rim_strength", 0.0))
	_ambient_rim_color = cfg.get("rim_color", Color(0.75, 0.85, 0.95))

	_tex_dummy = TextureLoader.load_tex("wood_dummy_sheet.png")
	_norm_dummy = TextureLoader.load_tex("wood_dummy_normal.png")

	_ensure_sprite_nodes()
	SpriteBreath.set_amount(sprite_mat, 0.0)
	_apply_sheet("dummy", true)
	_ensure_splinter_particles()
	_ensure_impact_spark_particles()
	reset_impact_state()

	set_grid_cell(cfg["cell"], true)
	set_facing_dir(cfg.get("facing", Vector2i(-1, 0)))
	set_frame(0)
	_restore_dummy_rim()


## 解析敌人精灵与法线贴图文件名（通用化扩展，100% 向后兼容旧版 heifeng 劫匪命名）
## 优先匹配 enemy_%s_{walk,combat}_{sheet,normal}.png；缺失时回退 enemy_heifeng_%s_...（法线兜底主角法线）
## "npc_" 开头的是场景里的 NPC（同门切磋用），走路和出招共用那一张 64×96 的四向表，等正式战斗精灵到位再换
static func has_own_combat_sheet(variant: String) -> bool:
	return ResourceLoader.exists("res://assets/textures/%s_combat_sheet.png" % variant)


static func resolve_enemy_sprite_paths(variant: String) -> Dictionary:
	var v := variant if variant != "" else "blade"
	if v.begins_with("npc_"):
		return {
			"walk_sheet": v + "_sheet.png", "walk_normal": v + "_normal.png",
			"combat_sheet": v + ("_combat_sheet.png" if has_own_combat_sheet(v) else "_sheet.png"),
			"combat_normal": v + ("_combat_normal.png" if has_own_combat_sheet(v) else "_normal.png"),
		}
	var walk_sheet := "enemy_%s_walk_sheet.png" % v
	if not ResourceLoader.exists("res://assets/textures/" + walk_sheet):
		walk_sheet = "enemy_heifeng_%s_walk_sheet.png" % v
	var walk_norm := "enemy_%s_walk_normal.png" % v
	if not ResourceLoader.exists("res://assets/textures/" + walk_norm):
		var hf_wn := "enemy_heifeng_%s_walk_normal.png" % v
		walk_norm = hf_wn if ResourceLoader.exists("res://assets/textures/" + hf_wn) else "swordsman_normal.png"
	var combat_sheet := "enemy_%s_combat_sheet.png" % v
	if not ResourceLoader.exists("res://assets/textures/" + combat_sheet):
		combat_sheet = "enemy_heifeng_%s_combat_sheet.png" % v
	var combat_norm := "enemy_%s_combat_normal.png" % v
	if not ResourceLoader.exists("res://assets/textures/" + combat_norm):
		var hf_cn := "enemy_heifeng_%s_combat_normal.png" % v
		combat_norm = hf_cn if ResourceLoader.exists("res://assets/textures/" + hf_cn) else "swordsman_combat_normal.png"
	return {
		"walk_sheet": walk_sheet,
		"walk_normal": walk_norm,
		"combat_sheet": combat_sheet,
		"combat_normal": combat_norm,
	}


## 敌人战斗单位（黑风寨劫匪 / 武当散修 / 武当执法弟子）：走路表 (256x384) + 出招表 (512x384)
func setup_bandit(cfg: Dictionary) -> void:
	unit_id = str(cfg["id"])
	unit_name = str(cfg["name"])
	subtitle = str(cfg.get("subtitle", "绿林悍匪"))
	is_player = false
	is_alive = true
	unit_kind = "bandit"
	_clear_enemy_state()

	max_hp = int(cfg["hp"])
	hp = max_hp
	max_qi = int(cfg.get("qi", 100))
	qi = max_qi
	atk = int(cfg["atk"])
	def_stat = int(cfg["def"])
	spd = int(cfg["spd"])
	base_move = int(cfg.get("move", 4))
	atb = float(cfg.get("init_atb", 320.0))
	ai_role = str(cfg.get("role", "aggressive_melee"))
	var pr: Array = cfg.get("portrait_region", [14, 18, 36, 30])
	portrait_region = Rect2(float(pr[0]), float(pr[1]), float(pr[2]), float(pr[3]))
	for sid in cfg.get("skills", []):
		enemy_skill_ids.append(str(sid))
		enemy_cooldowns[str(sid)] = 0
	_base_scale = Vector3.ONE
	scripted = bool(cfg.get("scripted", false))
	rage = cfg.get("rage", {})
	_ambient_rim_strength = float(cfg.get("rim_strength", 0.0))
	var rc: Array = cfg.get("rim_color", [0.8, 0.8, 0.8])
	_ambient_rim_color = Color(float(rc[0]), float(rc[1]), float(rc[2]))

	sprite_variant = str(cfg.get("sprite", "blade"))
	_npc_sheet = sprite_variant.begins_with("npc_")
	_npc_combat = _npc_sheet and has_own_combat_sheet(sprite_variant)
	var bc: Array = cfg.get("sheet_cell", [])
	if bc.size() == 2:
		is_beast = true
		_beast_cell = Vector2(float(bc[0]), float(bc[1]))
		_beast_head_px = float(cfg.get("head_px", 60))
	var spaths := resolve_enemy_sprite_paths(sprite_variant)
	_tex_walk = TextureLoader.load_tex(str(spaths["walk_sheet"]))
	_norm_walk = TextureLoader.load_tex(str(spaths["walk_normal"]))
	_tex_combat = TextureLoader.load_tex(str(spaths["combat_sheet"]))
	_norm_combat = TextureLoader.load_tex(str(spaths["combat_normal"]))
	var gait := gait_sheets(sprite_variant)
	_has_gait = gait.has("run")
	_tex_run = gait["run"][0] if _has_gait else _tex_walk
	_norm_run = gait["run"][1] if _has_gait else _norm_walk
	# 会拳掌的另有一张空手的图，没有的照用出招表
	var palm := (sprite_variant if _npc_sheet else "enemy_" + sprite_variant) + "_palm"
	if ResourceLoader.exists("res://assets/textures/%s_sheet.png" % palm):
		_bare_hands["palm"] = [TextureLoader.load_tex(palm + "_sheet.png"), TextureLoader.load_tex(palm + "_normal.png")]
	var sweep := str(spaths["combat_sheet"]).trim_suffix("_combat_sheet.png") + "_sweep"
	if ResourceLoader.exists("res://assets/textures/%s_sheet.png" % sweep):
		_sword_moves["sweep"] = [TextureLoader.load_tex(sweep + "_sheet.png"), TextureLoader.load_tex(sweep + "_normal.png")]

	_ensure_sprite_nodes()
	if is_beast:
		SpriteBreath.enable_beast(sprite_mat, cfg)
	else:
		SpriteBreath.enable(sprite_mat)
		if not _npc_sheet or _npc_combat:
			set_stance("combat", int(STANCE_COL.get(sprite_variant, 1)))
	_apply_sheet("walk", true)
	_ensure_impact_spark_particles()
	_ensure_dust_particles()
	reset_impact_state()

	var cell_arr: Array = cfg["cell"]
	var face_arr: Array = cfg.get("facing", [-1, 0])
	set_grid_cell(Vector2i(int(cell_arr[0]), int(cell_arr[1])), true)
	set_facing_dir(Vector2i(int(face_arr[0]), int(face_arr[1])))
	set_frame(0)
	_restore_dummy_rim()


func _clear_enemy_state() -> void:
	is_ally = false
	enemy_skill_ids.clear()
	enemy_cooldowns.clear()
	scripted = false
	script_step = 0
	mianjin = 0
	mianjin_turns = 0
	pulse_locks = 0
	stun_turns = 0
	stun_by_wall = false
	Ward.setup(self, 0, 0)
	min_hp = 0
	_npc_sheet = false
	_npc_combat = false
	_has_gait = false
	_bare_hands.erase("palm")
	_sword_moves.clear()
	is_beast = false
	ai_role = ""
	stance = []
	_in_stance = false
	guard_turns = 0
	armor_shred_turns = 0
	armor_shred_pct = 0.0
	flat_armor_shred = 0.0
	statuses.clear()
	InnerInjury.clear(self)
	fist_force = 0
	fist_used = false
	coiled_by = null
	rage = {}
	raging = false
	rested = 0
	drop_aura(true)
	is_boss = false
	front_art = ""
	art_ranks = {}
	qi_buff_turns = 0
	ward_bonus = 0
	channel_cd = 0
	taiji = 0
	max_taiji = 3
	taiji_fed = false
	second_wind_used = false
	next_hit_bonus = 0.0
	sword_qi = 0
	max_sword_qi = MAX_SWORD_QI
	next_move_bonus = 0
	move_bonus = 0
	worn_perks = {}
	crit_rate = 0.0
	crit_damage_mult = 1.50
	dodge_rate = 0.0
	combo_rate = 0.0
	qi_cost_mult = 1.0
	skill_mult_bonus = 0.0
	rank_mults.clear()
	front_dr_bonus = 0.0
	meridian_perks.clear()
	last_move_id = ""
	steady = false
	unbroken_used = false
	surge_qi = 0
	evade_bonus = 0.0
	kill_atb_refund = 0.0
	if _fall_tween != null and _fall_tween.is_valid():
		_fall_tween.kill()
	_fall_tween = null
	visible = true
	if sprite_mesh != null:
		sprite_mesh.rotation = Vector3.ZERO
		sprite_mesh.visible = true


## 主角这一边的（主角和友方）
func is_friend() -> bool:
	return is_player or is_ally


func script_done() -> bool:
	return scripted and script_step >= enemy_skill_ids.size()


func has_enemy_skill(skill_id: String) -> bool:
	return enemy_skill_ids.has(skill_id)


func get_atk_buff_mult() -> float:
	return 1.0 + (guard_atk_buff if guard_turns > 0 else 0.0)


## 督脉正面减伤与铁臂架招正面减伤协调叠加（总上限 <= 70%），仅对正面受击生效
func get_effective_front_dr() -> float:
	var dr := clampf(front_dr_bonus, 0.0, MAX_FRONT_DR)
	if guard_turns > 0:
		dr += maxf(0.0, guard_front_dr)
	return clampf(dr, 0.0, MAX_FRONT_DR)


## 防御保底 25% 精确公式（SYSTEMS_PLAN.md 2.3 痛点 a）：
## effective_def = max(base_def * 0.25, base_def * (1.0 - armor_shred_pct) - flat_shred)
static func compute_effective_def(base_def: float, shred_pct: float = 0.0, flat_shred: float = 0.0) -> float:
	var safe_base := maxf(0.0, base_def)
	return maxf(safe_base * 0.25, safe_base * (1.0 - maxf(0.0, shred_pct)) - maxf(0.0, flat_shred))


func get_effective_def(extra_shred_pct: float = 0.0, extra_flat_shred: float = 0.0) -> float:
	var pct := (armor_shred_pct if armor_shred_turns > 0 else 0.0) + maxf(0.0, extra_shred_pct)
	var flat := (flat_armor_shred if armor_shred_turns > 0 else 0.0) + maxf(0.0, extra_flat_shred)
	return compute_effective_def(float(def_stat), pct, flat)


## 回合顺序条用的头像：取走路表正面第 0 帧的头部（按贴图缓存，不每帧新建）
## 换成体型不同的正式原稿时，在遭遇表里给 "portrait_region": [x, y, w, h] 覆盖默认裁剪框
var portrait_region: Rect2 = Rect2(14, 18, 36, 30)
var _portrait_cache: AtlasTexture = null


func get_portrait_texture() -> Texture2D:
	var src: Texture2D = _tex_dummy if unit_kind == "dummy" else _tex_walk
	if src == null:
		return null
	if _portrait_cache == null or _portrait_cache.atlas != src or _portrait_cache.region != portrait_region:
		_portrait_cache = AtlasTexture.new()
		_portrait_cache.atlas = src
		_portrait_cache.region = portrait_region
	return _portrait_cache


## 顺序条下方的两字短名：劫匪取名字末两字（雷彪、刀客），木桩取前两字（青木、铁箍、疾风）
func get_short_name() -> String:
	if unit_kind == "dummy":
		return unit_name.substr(0, 2)
	return unit_name.substr(maxi(0, unit_name.length() - 2), 2)


## 劫匪倒地：停一会儿隐去（木桩仍用第 3 列碎裂帧）
func play_defeat_fall(instant: bool = false) -> void:
	if unit_kind != "bandit" or sprite_mesh == null:
		return
	if instant:
		visible = false
		return
	var tw := create_tween()
	_fall_tween = tw
	if is_beast: # 野兽有画好的倒地帧，不把精灵整张转过去
		set_sheet("combat")
		set_frame(3)
		tw.tween_interval(0.9)
		tw.tween_callback(func(): visible = false)
		return
	tw.tween_interval(0.77) # 人像总是立着正对镜头，转它看不出来，只留着站一会儿
	tw.tween_callback(func(): visible = false)


func get_effective_move_range() -> int:
	if BeastMoves.coiled(self):
		return 0
	return maxi(1, base_move + move_bonus + (2 if qinggong_buff_turns > 0 else 0) - Statuses.layers(self, "root"))


func get_dodge_rate() -> float:
	return dodge_rate + evade_bonus


## 下一招算上运功增益、下一招加成，要多打多少
func get_damage_boost_mult() -> float:
	return float(InnerArts.buff(self, "deal", 1.0)) * (1.0 + next_hit_bonus)


func set_grid_cell(cell: Vector2i, snap_world: bool = true) -> void:
	grid_cell = cell
	if snap_world:
		position = BattleStage.grid_to_world(cell)


func set_facing_dir(dir: Vector2i) -> void:
	var norm_dir := dir
	if abs(dir.x) >= abs(dir.y):
		norm_dir = Vector2i(1, 0) if dir.x >= 0 else Vector2i(-1, 0)
	else:
		norm_dir = Vector2i(0, 1) if dir.y >= 0 else Vector2i(0, -1)
	if dir == Vector2i.ZERO:
		return
	facing_dir = norm_dir
	facing_row = facing_dir_to_row(norm_dir)
	_apply_frame()


func face_toward_cell(target_cell: Vector2i) -> void:
	var d := target_cell - grid_cell
	if d == Vector2i.ZERO:
		return
	set_facing_dir(d)


static func facing_dir_to_row(dir: Vector2i) -> int:
	if dir.y > 0:
		return 0 # front (+Z)
	if dir.x < 0:
		return 1 # left (-X)
	if dir.x > 0:
		return 2 # right (+X)
	return 3     # back (-Z)


static func facing_dir_to_cn(dir: Vector2i) -> String:
	if dir == Vector2i(0, 1):
		return "南 ↓"
	if dir == Vector2i(-1, 0):
		return "西 ←"
	if dir == Vector2i(1, 0):
		return "东 →"
	return "北 ↑"


# Exact Front (100%) / Side (+15%) / Back (+30%) flanking判定
static func compute_attack_relation(attacker_cell: Vector2i, defender_cell: Vector2i, defender_facing: Vector2i) -> Dictionary:
	if attacker_cell == defender_cell:
		return {"type": "FRONT", "label": "正面", "mult": 1.00, "bonus_pct": 0}
	var v := Vector2(float(defender_cell.x - attacker_cell.x), float(defender_cell.y - attacker_cell.y)).normalized()
	var f := Vector2(float(defender_facing.x), float(defender_facing.y)).normalized()
	var d := v.dot(f)
	if d > 0.50:
		return {"type": "BACK", "label": "背击", "mult": 1.30, "bonus_pct": 30}
	elif d < -0.50:
		return {"type": "FRONT", "label": "正面", "mult": 1.00, "bonus_pct": 0}
	return {"type": "SIDE", "label": "侧击", "mult": 1.15, "bonus_pct": 15}


## 精灵格中心离脚底多高（像素）
func _feet_offset_px() -> float:
	return _beast_cell.y * 0.5 - (CELL_H * 0.5 - FEET_OFFSET_PX) if is_beast else FEET_OFFSET_PX


func set_sheet(sheet_name: String) -> void:
	if sheet_name == "palm" and not _bare_hands.has("palm"):
		sheet_name = "combat"
	if sheet_name in SWORD_SHEETS and not has_sword_sheet(sheet_name):
		sheet_name = "combat"
	_leave_stance() # 走位也用 walk 表，表名没变也要先收架势
	_apply_sheet(sheet_name, false)


## 有没有这张六帧的剑招（SWORD_SHEETS）；别人还用四列的出招表
func has_sword_sheet(sheet_name: String) -> bool:
	return _sword_moves.has(sheet_name) and _sword_moves[sheet_name][0] != null


func set_frame(col_idx: int) -> void:
	if col_idx != anim_frame:
		_leave_stance()
	anim_frame = clampi(col_idx, 0, _sheet_cols(active_sheet) - 1)
	_apply_frame()


## 主角的走和跑一轮 12 帧，师姐的跑也是；刺、扫、运剑 6 帧；其余的表都是 4 列
func _sheet_cols(sheet_name: String) -> int:
	if _has_gait and sheet_name == "run":
		return PlayerController.RUN_COLS
	return PlayerController.sheet_cols(sheet_name) if is_player or sheet_name in SWORD_SHEETS else 4


## 重要的人另有一轮 12 帧的走和跑（gait 每格 64 宽；run 每格 96 宽，npc_ 开头的 64 宽；清虚的拂尘长，两张都是 96 宽），没有的返回空
static func gait_sheets(variant: String) -> Dictionary:
	var base := variant.trim_prefix("npc_") # 战斗和剧情数据里写的是 npc_wudang_song
	for who: String in ["enemy_" + base, "npc_" + base]:
		var out := {}
		for k: String in ["gait", "run"]:
			var stem := "%s_%s" % [who, k]
			if ResourceLoader.exists("res://assets/textures/%s_sheet.png" % stem):
				out[k] = [TextureLoader.load_tex(stem + "_sheet.png"), TextureLoader.load_tex(stem + "_normal.png")]
		if out.has("gait"): # 老人只有走，没有跑
			return out
	return {}


func has_gait() -> bool:
	return _has_gait


func set_dust_emitting(enabled: bool) -> void:
	if dust_particles != null and dust_particles.emitting != enabled:
		dust_particles.emitting = enabled


func set_lunge_offset(off: Vector3) -> void:
	_lunge_offset = off
	if sprite_mesh != null:
		sprite_mesh.position = Vector3(
			off.x + _hit_current_offset.x,
			_feet_offset_px() * PIXEL_SIZE * _base_scale.y + off.y + _hit_current_offset.y,
			off.z + _hit_current_offset.z
		)


func set_hitstop_frozen(paused: bool) -> void:
	_hitstop_frozen = paused


func reset_impact_state() -> void:
	_hit_timer = 0.0
	_hit_flash_timer = 0.0
	_hit_flash_value = 0.0
	_hit_current_offset = Vector3.ZERO
	_hitstop_frozen = false
	_deterministic_hit_frozen = false
	_lunge_offset = Vector3.ZERO
	if sprite_mat != null:
		sprite_mat.set_shader_parameter("hit_flash", 0.0)
	if sprite_mesh != null:
		sprite_mesh.position = Vector3(0.0, _feet_offset_px() * PIXEL_SIZE * _base_scale.y, 0.0)


func get_hit_flash_value() -> float:
	return _hit_flash_value


func get_current_knockback_offset() -> Vector3:
	return _hit_current_offset


func set_deterministic_hit_state(flash_amt: float, knock_offset: Vector3, frame_idx: int = 2) -> void:
	_deterministic_hit_frozen = true
	_hit_flash_value = clampf(flash_amt, 0.0, 1.0)
	_hit_current_offset = knock_offset
	if unit_kind == "dummy":
		set_frame(frame_idx)
	if sprite_mat != null:
		sprite_mat.set_shader_parameter("hit_flash", _hit_flash_value)
	if sprite_mesh != null:
		sprite_mesh.position = Vector3(
			_lunge_offset.x + knock_offset.x,
			_feet_offset_px() * PIXEL_SIZE * _base_scale.y + _lunge_offset.y + knock_offset.y,
			_lunge_offset.z + knock_offset.z
		)
	if splinter_particles != null:
		splinter_particles.amount = 38
		splinter_particles.restart()
		splinter_particles.emitting = true
	if impact_spark_particles != null:
		impact_spark_particles.amount = 42
		impact_spark_particles.restart()
		impact_spark_particles.emitting = true


func play_hit_reaction(heavy: bool, from_world: Vector3, freeze_broken: bool = false, knock_dist_override: float = -1.0) -> void:
	_deterministic_hit_frozen = false
	_hit_heavy = heavy
	_hit_duration = 0.40 if heavy else 0.28
	_hit_timer = _hit_duration
	_hit_flash_duration = 0.11 if heavy else 0.095
	_hit_flash_timer = _hit_flash_duration
	_hit_flash_value = 1.0

	var push := position - from_world
	push.y = 0.0
	_hit_knock_dir = push.normalized() if push.length_squared() > 0.001 else Vector3(1.0, 0.0, 0.0)
	_hit_knock_dist = knock_dist_override if knock_dist_override >= 0.0 else (0.28 if heavy else 0.19)
	_hit_current_offset = _hit_knock_dir * (_hit_knock_dist * 0.88) + Vector3(0.0, 0.04, 0.0)
	_flash_color = Color(1.0, 0.34, 0.22) if heavy else Color(1.0, 0.86, 0.52)

	if sprite_mat != null:
		sprite_mat.set_shader_parameter("hit_flash", 1.0)
	if sprite_mesh != null:
		sprite_mesh.position = Vector3(
			_lunge_offset.x + _hit_current_offset.x,
			_feet_offset_px() * PIXEL_SIZE * _base_scale.y + _lunge_offset.y + _hit_current_offset.y,
			_lunge_offset.z + _hit_current_offset.z
		)

	if unit_kind == "bandit":
		if impact_spark_particles != null:
			impact_spark_particles.direction = (_hit_knock_dir * 0.88 + Vector3(0.0, 0.48, 0.0)).normalized()
			impact_spark_particles.amount = 40 if (freeze_broken or heavy) else 22
			impact_spark_particles.restart()
			impact_spark_particles.emitting = true
		if not is_alive:
			play_defeat_fall(false)
	elif not is_player:
		if freeze_broken or not is_alive:
			set_frame(3) # Col 3 = broken wooden dummy!
		else:
			set_frame(2 if heavy else 1) # Col 2 = hit_heavy, Col 1 = hit_light
		if splinter_particles != null:
			splinter_particles.direction = (_hit_knock_dir * 0.72 + Vector3(0.0, 0.82, 0.0)).normalized()
			splinter_particles.amount = 44 if (freeze_broken or heavy) else 26
			splinter_particles.restart()
			splinter_particles.emitting = true
		if impact_spark_particles != null:
			impact_spark_particles.direction = (_hit_knock_dir * 0.88 + Vector3(0.0, 0.48, 0.0)).normalized()
			impact_spark_particles.amount = 48 if (freeze_broken or heavy) else 28
			impact_spark_particles.restart()
			impact_spark_particles.emitting = true


func apply_damage(amount: int, heavy: bool, from_world: Vector3, knock_dist_override: float = -1.0) -> bool:
	hp = maxi(min_hp, hp - maxi(1, amount))
	var just_defeated := false
	if hp <= 0 and is_alive and InnerArts.second_wind(self):
		hp = roundi(max_hp * 0.30)
	if hp <= 0 and is_alive:
		is_alive = false
		just_defeated = true
		drop_aura()
	play_hit_reaction(heavy or just_defeated, from_world, not is_alive, knock_dist_override)
	ward_shown = ward
	if pending_wound > 0:
		inner_struck.emit(self, InnerInjury.settle(self))
	if ward_event != "":
		var ev := ward_event
		ward_event = ""
		ward_struck.emit(self, ev)
	return just_defeated


## 运功的气光收掉（主角的由 battle_manager 管）
func drop_aura(now: bool = false) -> void:
	if not is_player and qi_aura_vfx != null:
		qi_aura_vfx.deactivate(0.0 if now else 0.35, now)


func apply_heal(hp_gain: int, qi_gain: int = 0) -> void:
	var had_hp := hp
	var had_qi := qi
	hp = mini(max_hp, hp + roundi(maxi(0, hp_gain) * Statuses.heal_mult(self)))
	if max_qi > 0:
		qi = mini(max_qi, qi + roundi(maxi(0, qi_gain) * Statuses.qi_mult(self)))
	if hp - had_hp > max_hp * BoonFx.HEAL_MIN or qi - had_qi > max_qi * BoonFx.HEAL_MIN:
		healed.emit()


func spawn_afterimage(parent_node: Node3D, world_pos: Vector3, tint: Color = Color(0.42, 0.94, 1.0)) -> void:
	if parent_node == null or not is_player:
		return
	var ghost := MeshInstance3D.new()
	ghost.name = "QinggongGhost"
	var q := QuadMesh.new()
	var w := PlayerController.CELL_W_RUN if active_sheet == "run" else 64.0
	q.size = Vector2(w * PIXEL_SIZE, CELL_H * PIXEL_SIZE)
	ghost.mesh = q
	ghost.position = world_pos + Vector3(0.0, FEET_OFFSET_PX * PIXEL_SIZE * scale.y, 0.0)
	ghost.scale.y = scale.y
	ghost.layers = WaterSystem.LAYER_ABOVE_WATER
	ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	gmat.set_shader_parameter("albedo_tex", _tex_run if active_sheet == "run" else _tex_walk)
	gmat.set_shader_parameter("normal_tex", _norm_run if active_sheet == "run" else _norm_walk)
	gmat.set_shader_parameter("grid_size", Vector2(float(_sheet_cols("run" if active_sheet == "run" else "walk")), 4.0))
	gmat.set_shader_parameter("frame_coords", Vector2(float(anim_frame), float(facing_row)))
	gmat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	gmat.set_shader_parameter("qi_glow_strength", 1.85)
	gmat.set_shader_parameter("qi_glow_color", tint)
	ghost.material_override = gmat
	parent_node.add_child(ghost)

	var tw := ghost.create_tween()
	var wr_mat: WeakRef = weakref(gmat)
	tw.tween_property(ghost, "scale", Vector3(1.12, 1.04 * scale.y, 1.12), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_method(func(v: float):
		var m: Object = wr_mat.get_ref()
		if m != null:
			(m as ShaderMaterial).set_shader_parameter("alpha_scissor_threshold", v)
	, 0.45, 0.99, 0.34)
	tw.tween_callback(ghost.queue_free)


func get_head_world_pos() -> Vector3:
	if is_beast:
		return position + Vector3(0.0, (_beast_head_px + 11.0) * PIXEL_SIZE * scale.y, 0.0)
	return position + Vector3(0.0, 1.48 * _base_scale.y * scale.y, 0.0)


func get_center_world_pos() -> Vector3:
	if is_beast:
		return position + Vector3(0.0, _beast_head_px * 0.55 * PIXEL_SIZE * scale.y, 0.0)
	return position + Vector3(0.0, 0.78 * _base_scale.y * scale.y, 0.0)


func set_stance(sheet_name: String, col: int) -> void:
	_leave_stance()
	stance = [sheet_name, col]


func _leave_stance() -> void:
	_still_sec = 0.0
	if _in_stance:
		_in_stance = false
		_show_sheet(active_sheet)


## 等待时摆好架势再呼吸（任务 #98）：没挨打、没在出招走位才算；木桩不动
func _update_breath(delta: float) -> void:
	if sprite_mat == null or unit_kind == "dummy":
		return
	var stays := position.is_equal_approx(_last_pos) # 走位、跳斩时人在动，不算等待
	_last_pos = position
	if _in_stance and not stays:
		_leave_stance()
	var waiting := stays and not _deterministic_hit_frozen and is_alive and active_sheet == "walk" and anim_frame == 0 and _hit_timer <= 0.0 and _lunge_offset == Vector3.ZERO and not _hitstop_frozen
	_still_sec = _still_sec + delta if waiting else 0.0
	if not _in_stance and not stance.is_empty() and _still_sec > SpriteBreath.SETTLE_DELAY:
		_in_stance = true
		_show_sheet(str(stance[0]))
	SpriteBreath.set_amount(sprite_mat, SpriteBreath.settle(_still_sec))


func _process(delta: float) -> void:
	_update_breath(delta)
	if _deterministic_hit_frozen:
		return
	if _hitstop_frozen:
		# Hold peak pure-white flash + micro-tremor during real Hit-Stop freeze frames!
		if _hit_timer > 0.0 and sprite_mesh != null:
			var j := sin(Time.get_ticks_msec() * 0.095) * 0.022
			var perp := Vector3(-_hit_knock_dir.z, 0.0, _hit_knock_dir.x)
			sprite_mesh.position = Vector3(
				_lunge_offset.x + _hit_current_offset.x + perp.x * j,
				_feet_offset_px() * PIXEL_SIZE * _base_scale.y + _lunge_offset.y + _hit_current_offset.y,
				_lunge_offset.z + _hit_current_offset.z + perp.z * j
			)
		return

	# Crisp ~0.09s pure-white sprite hit flash with rapid trailing release
	if _hit_flash_timer > 0.0:
		_hit_flash_timer = maxf(0.0, _hit_flash_timer - delta)
		var fu := _hit_flash_timer / maxf(_hit_flash_duration, 0.001)
		# Stay solid 1.0 pure white for the first ~72% (~0.075-0.08s), then snap off smoothly
		_hit_flash_value = 1.0 if fu > 0.28 else clampf(fu / 0.28, 0.0, 1.0)
		if sprite_mat != null:
			sprite_mat.set_shader_parameter("hit_flash", _hit_flash_value)
	elif _hit_flash_value > 0.0:
		_hit_flash_value = 0.0
		if sprite_mat != null:
			sprite_mat.set_shader_parameter("hit_flash", 0.0)

	# Elastic directional knockback (0.18-0.32m snap-back + high-frequency damped shudder return!)
	if _hit_timer > 0.0:
		_hit_timer = maxf(0.0, _hit_timer - delta)
		var elapsed_u := 1.0 - (_hit_timer / maxf(_hit_duration, 0.001))
		var push_amt := 0.0
		var hop_y := 0.0
		var tremor := 0.0
		if elapsed_u < 0.18:
			# Snap back rapidly along strike vector
			var k := elapsed_u / 0.18
			push_amt = _hit_knock_dist * (1.0 - pow(1.0 - k, 2.4))
			hop_y = sin(k * PI * 0.5) * (0.07 if _hit_heavy else 0.04)
		else:
			# Elastic spring return with high-frequency damped rattle
			var rec := (elapsed_u - 0.18) / 0.82
			var decay := pow(1.0 - rec, 1.65)
			push_amt = _hit_knock_dist * decay
			tremor = sin(rec * PI * 8.5) * (_hit_knock_dist * 0.26) * decay
			hop_y = sin((1.0 - rec) * PI * 0.5) * (0.055 if _hit_heavy else 0.03) * decay

		var perp := Vector3(-_hit_knock_dir.z, 0.0, _hit_knock_dir.x)
		_hit_current_offset = _hit_knock_dir * push_amt + perp * tremor + Vector3(0.0, hop_y, 0.0)
		if sprite_mesh != null:
			sprite_mesh.position = Vector3(
				_lunge_offset.x + _hit_current_offset.x,
				_feet_offset_px() * PIXEL_SIZE * _base_scale.y + _lunge_offset.y + _hit_current_offset.y,
				_lunge_offset.z + _hit_current_offset.z
			)
		var u := _hit_timer / maxf(_hit_duration, 0.001)
		if sprite_mat != null and (not is_player or qi_aura_vfx == null or not qi_aura_vfx.is_active):
			sprite_mat.set_shader_parameter("qi_glow_strength", 1.75 * u)
			sprite_mat.set_shader_parameter("qi_glow_color", _flash_color)
		if _hit_timer <= 0.001:
			_hit_current_offset = Vector3.ZERO
			if sprite_mesh != null:
				sprite_mesh.position = Vector3(_lunge_offset.x, _feet_offset_px() * PIXEL_SIZE * _base_scale.y + _lunge_offset.y, _lunge_offset.z)
			if unit_kind == "dummy":
				if not is_alive:
					set_frame(3)
				else:
					set_frame(0)
				_restore_dummy_rim()
			elif unit_kind == "bandit":
				if active_sheet == "walk":
					set_frame(0)
				_restore_dummy_rim()
			elif qi_aura_vfx == null or not qi_aura_vfx.is_active:
				if sprite_mat != null:
					sprite_mat.set_shader_parameter("qi_glow_strength", 0.0)


## 换一圈边光（发狂的野兽发红），直到这一场打完
func set_rim(color: Color, strength: float) -> void:
	_ambient_rim_color = color
	_ambient_rim_strength = strength
	_restore_dummy_rim()


func _restore_dummy_rim() -> void:
	if sprite_mat == null or is_player:
		return
	if not is_alive:
		sprite_mat.set_shader_parameter("qi_glow_strength", 0.0)
	elif guard_turns > 0:
		# 铁臂架招期间保持金色描边，受击闪烁结束后也不丢
		sprite_mat.set_shader_parameter("qi_glow_strength", 0.55)
		sprite_mat.set_shader_parameter("qi_glow_color", Color(0.86, 0.62, 0.30))
	else:
		sprite_mat.set_shader_parameter("qi_glow_strength", _ambient_rim_strength)
		sprite_mat.set_shader_parameter("qi_glow_color", _ambient_rim_color)


func _ensure_sprite_nodes() -> void:
	if sprite_mesh != null:
		sprite_mesh.scale = _base_scale
		sprite_mesh.position = Vector3(0.0, _feet_offset_px() * PIXEL_SIZE * _base_scale.y, 0.0)
		return

	sprite_mesh = MeshInstance3D.new()
	sprite_mesh.name = "UnitSpriteMesh"
	var q := QuadMesh.new()
	q.size = Vector2(64.0 * PIXEL_SIZE, CELL_H * PIXEL_SIZE)
	sprite_mesh.mesh = q
	sprite_mesh.scale = _base_scale
	sprite_mesh.position = Vector3(0.0, _feet_offset_px() * PIXEL_SIZE * _base_scale.y, 0.0)
	sprite_mesh.layers = WaterSystem.LAYER_ABOVE_WATER
	sprite_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED

	sprite_mat = ShaderMaterial.new()
	sprite_mat.shader = load("res://shaders/pixel_sprite_normal.gdshader") as Shader
	sprite_mat.set_shader_parameter("alpha_scissor_threshold", 0.5)
	sprite_mat.set_shader_parameter("normal_depth", 1.05)
	sprite_mat.set_shader_parameter("roughness_val", 0.85)
	sprite_mat.set_shader_parameter("specular_val", 0.12)
	sprite_mat.set_shader_parameter("invert_normal_y", false)
	sprite_mat.set_shader_parameter("grid_size", Vector2(4.0, 4.0))
	sprite_mesh.material_override = sprite_mat
	add_child(sprite_mesh)
	add_child(StatusFx.new())
	add_child(BoonFx.new())
	add_child(QiOrbFx.new())


func _apply_sheet(sheet_name: String, force: bool = false) -> void:
	if not force and active_sheet == sheet_name:
		return
	active_sheet = sheet_name
	_in_stance = false
	_show_sheet(sheet_name)


## 只换画面上的贴图和格子大小
func _show_sheet(sheet_name: String) -> void:
	var alb: Texture2D = _tex_walk
	var nrm: Texture2D = _norm_walk
	var cell_w := 64.0

	match sheet_name:
		"dummy":
			alb = _tex_dummy
			nrm = _norm_dummy
			cell_w = 64.0
		"run":
			alb = _tex_run
			nrm = _norm_run
			cell_w = float(alb.get_width()) / PlayerController.RUN_COLS if _has_gait else (PlayerController.CELL_W_RUN if is_player else 80.0)
		"channel":
			alb = _tex_channel
			nrm = _norm_channel
			cell_w = 80.0
		"combat":
			alb = _tex_combat
			nrm = _norm_combat
			cell_w = 64.0 if _npc_sheet and not _npc_combat else 128.0
		"thrust", "sweep", "form":
			alb = _sword_moves[sheet_name][0]
			nrm = _sword_moves[sheet_name][1]
			cell_w = PlayerController.CELL_W_SWORD
		"fist", "palm", "claw", "iron", "taiji_a", "taiji_b":
			alb = _bare_hands[sheet_name][0]
			nrm = _bare_hands[sheet_name][1]
			cell_w = 128.0
		_:
			alb = _tex_walk
			nrm = _norm_walk
			cell_w = 64.0

	if sprite_mesh != null:
		var q := sprite_mesh.mesh as QuadMesh
		if q != null:
			q.size = (_beast_cell if is_beast else Vector2(cell_w, CELL_H)) * PIXEL_SIZE
		sprite_mesh.position = Vector3(_lunge_offset.x, _feet_offset_px() * PIXEL_SIZE * _base_scale.y + _lunge_offset.y, _lunge_offset.z)
	if sprite_mat != null:
		sprite_mat.set_shader_parameter("feet_offset", _feet_offset_px() * PIXEL_SIZE)
		if alb != null:
			sprite_mat.set_shader_parameter("albedo_tex", alb)
		if nrm != null:
			sprite_mat.set_shader_parameter("normal_tex", nrm)
		sprite_mat.set_shader_parameter("grid_size", Vector2(float(_sheet_cols(sheet_name)), 4.0))
	_apply_frame()


func _apply_frame() -> void:
	var col := int(stance[1]) if _in_stance else clampi(anim_frame, 0, _sheet_cols(active_sheet) - 1)
	if _npc_sheet and active_sheet == "walk" and not _in_stance:
		col %= 2
	elif _npc_sheet and active_sheet == "combat" and not _npc_combat:
		col = [0, 2, 3, 3][col]
	if sprite_mat != null:
		sprite_mat.set_shader_parameter("frame_coords", Vector2(float(col), float(clampi(facing_row, 0, 3))))


func _ensure_splinter_particles() -> void:
	if splinter_particles != null:
		return
	splinter_particles = CPUParticles3D.new()
	splinter_particles.name = "WoodSplinters"
	splinter_particles.amount = 24
	splinter_particles.lifetime = 0.56
	splinter_particles.one_shot = true
	splinter_particles.explosiveness = 0.92
	splinter_particles.local_coords = false
	splinter_particles.emitting = false
	splinter_particles.position = Vector3(0.0, 0.72, 0.0)
	splinter_particles.layers = WaterSystem.LAYER_ABOVE_WATER

	var q := QuadMesh.new()
	q.size = Vector2(0.085, 0.048)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(0.84, 0.62, 0.36, 1.0)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	splinter_particles.mesh = q

	splinter_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splinter_particles.emission_box_extents = Vector3(0.22, 0.32, 0.16)
	splinter_particles.direction = Vector3(0.0, 0.85, 0.0)
	splinter_particles.spread = 82.0
	splinter_particles.initial_velocity_min = 2.4
	splinter_particles.initial_velocity_max = 5.8
	splinter_particles.gravity = Vector3(0.0, -8.8, 0.0)
	splinter_particles.angular_velocity_min = -420.0
	splinter_particles.angular_velocity_max = 420.0
	splinter_particles.scale_amount_min = 0.75
	splinter_particles.scale_amount_max = 1.65

	var grad := Gradient.new()
	grad.set_color(0, Color(0.95, 0.74, 0.44, 1.0))
	grad.add_point(0.55, Color(0.70, 0.46, 0.24, 0.95))
	grad.set_color(1, Color(0.45, 0.28, 0.14, 0.0))
	splinter_particles.color_ramp = grad
	add_child(splinter_particles)


func _ensure_impact_spark_particles() -> void:
	if impact_spark_particles != null:
		return
	impact_spark_particles = CPUParticles3D.new()
	impact_spark_particles.name = "ImpactSparks"
	impact_spark_particles.amount = 36
	impact_spark_particles.lifetime = 0.42
	impact_spark_particles.one_shot = true
	impact_spark_particles.explosiveness = 0.95
	impact_spark_particles.local_coords = false
	impact_spark_particles.emitting = false
	impact_spark_particles.position = Vector3(0.0, 0.82, 0.0)
	impact_spark_particles.layers = WaterSystem.LAYER_ABOVE_WATER
	impact_spark_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var q := QuadMesh.new()
	q.size = Vector2(0.095, 0.095)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.albedo_color = Color(1.0, 0.95, 0.72, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.68, 0.22)
	mat.emission_energy_multiplier = 2.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	impact_spark_particles.mesh = q

	impact_spark_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	impact_spark_particles.emission_sphere_radius = 0.20
	impact_spark_particles.direction = Vector3(1.0, 0.55, 0.0).normalized()
	impact_spark_particles.spread = 68.0
	impact_spark_particles.initial_velocity_min = 2.8
	impact_spark_particles.initial_velocity_max = 6.8
	impact_spark_particles.gravity = Vector3(0.0, -5.4, 0.0)
	impact_spark_particles.scale_amount_min = 0.55
	impact_spark_particles.scale_amount_max = 1.45

	var grad := Gradient.new()
	grad.set_color(0, Color(1.0, 1.0, 0.92, 1.0))
	grad.add_point(0.35, Color(1.0, 0.72, 0.22, 0.98))
	grad.add_point(0.75, Color(1.0, 0.34, 0.10, 0.75))
	grad.set_color(1, Color(0.85, 0.16, 0.04, 0.0))
	impact_spark_particles.color_ramp = grad
	add_child(impact_spark_particles)


func _ensure_dust_particles() -> void:
	if dust_particles != null:
		return
	dust_particles = CPUParticles3D.new()
	dust_particles.name = "BattleRunDust"
	dust_particles.amount = 14
	dust_particles.lifetime = 0.36
	dust_particles.one_shot = false
	dust_particles.local_coords = false
	dust_particles.emitting = false
	dust_particles.position = Vector3(0.0, 0.05, 0.0)
	dust_particles.layers = WaterSystem.LAYER_ABOVE_WATER

	var q := QuadMesh.new()
	q.size = Vector2(0.095, 0.095)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.albedo_color = Color(0.84, 0.82, 0.78, 0.75)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	q.material = mat
	dust_particles.mesh = q

	dust_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust_particles.emission_box_extents = Vector3(0.10, 0.02, 0.10)
	dust_particles.direction = Vector3(0.0, 0.45, 0.0)
	dust_particles.spread = 45.0
	dust_particles.initial_velocity_min = 0.30
	dust_particles.initial_velocity_max = 0.65
	dust_particles.gravity = Vector3(0.0, -0.25, 0.0)
	add_child(dust_particles)
