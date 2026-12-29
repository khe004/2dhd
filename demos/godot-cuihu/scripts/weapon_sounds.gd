class_name WeaponSounds
extends RefCounted

## 谁手里是什么兵器，出招和打中各是什么声音（看板 #136）。没录专门声音的先用原来那套。

const BARE_SHEETS: Array[String] = ["fist", "palm", "claw", "iron", "taiji_a", "taiji_b"]
const KIND_BY_SPRITE := {
	"blade": "blade", "wudang_twinblade": "blade", "npc_zhao": "blade", "spear": "spear",
	"leibiao": "fist", "wudang_ironarm": "fist", "wudang_blackrobe": "fist",
}
const SWING := {"sword": "sfx_sword_swing", "blade": "sfx_blade_swing", "fist": "sfx_fist_swing"}
const HIT := {"sword": "sfx_sword_hit", "blade": "sfx_blade_hit", "fist": "sfx_fist_hit"}


static func kind_of(u: BattleUnit) -> String:
	if u.is_beast:
		return "beast"
	if u.is_player:
		return "fist" if BARE_SHEETS.has(u.active_sheet) else "sword"
	return str(KIND_BY_SPRITE.get(u.sprite_variant, "sword"))
