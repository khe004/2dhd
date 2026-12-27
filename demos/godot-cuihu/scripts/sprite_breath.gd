class_name SpriteBreath
extends RefCounted

## 活的东西站着不动时的呼吸（任务 #98）。凡是用 pixel_sprite_normal 的精灵都能开：
##   SpriteBreath.enable(mat)            一直站着的 NPC，建好材质时调一次
##   SpriteBreath.set_amount(mat, 0..1)  会走会打的人，动起来时关掉，站定后再慢慢起来
## 画法在 shaders/sprite_breath.gdshaderinc；剪影材质由 OcclusionSilhouette 同步。

const LIFT_PX := 2.0
const PERSON_PX := 74.0
const PERSON_SEC := 2.3
const PARAMS := ["breath_px", "breath_k", "breath_sway_px", "breath_body_px", "breath_rate", "breath_offset"]
const SETTLE_DELAY := 0.15 # 站定多久才开始呼吸
const SETTLE_SEC := 0.45

static var _count := 0


static func enable(mat: ShaderMaterial, body_px: float = PERSON_PX, sec: float = PERSON_SEC, sway_px: float = 0.0) -> void:
	_count += 1
	mat.set_shader_parameter("breath_body_px", body_px)
	# 快慢差一点、起点错开，一群人不会一起做操
	mat.set_shader_parameter("breath_rate", TAU / (sec * (1.0 + 0.05 * float(_count % 5 - 2))))
	mat.set_shader_parameter("breath_offset", fmod(float(_count) * 2.4, TAU))
	mat.set_shader_parameter("breath_sway_px", sway_px)
	set_amount(mat, 1.0)


static func set_amount(mat: ShaderMaterial, k: float) -> void:
	mat.set_shader_parameter("breath_px", LIFT_PX * k)
	mat.set_shader_parameter("breath_k", k)


## 站定 still_sec 秒之后该有几成
static func settle(still_sec: float) -> float:
	return clampf((still_sec - SETTLE_DELAY) / SETTLE_SEC, 0.0, 1.0)


## 野兽：遭遇表一行的数据。蛇主要靠脖子晃
static func enable_beast(mat: ShaderMaterial, unit: Dictionary) -> void:
	var snake := str(unit.get("sprite", "")).ends_with("python")
	enable(mat, float(unit.get("head_px", 60)), 3.0 if snake else 1.9, 4.0 if snake else 0.0)


static func is_breathing(mat: ShaderMaterial) -> bool:
	var v: Variant = mat.get_shader_parameter("breath_px") if mat != null else null
	return v != null and float(v) > 0.0
