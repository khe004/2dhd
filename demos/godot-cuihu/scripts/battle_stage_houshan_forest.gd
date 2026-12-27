class_name BattleStageHoushanForest
extends BattleStageHoushan

## 险林：密杉林里一小片空地，一条小路斜穿过去，北边的岩坎上老虎能趴着。以后的老虎在这里打，现在先用来捉偷药贼。

func get_stage_id() -> String:
	return "houshan_forest"


func _paths() -> Array:
	return [
		[Vector3(-26.0, 4.6, 0.9), Vector3(-10.0, 3.4, 0.85), Vector3(-5.0, 2.2, 1.0), Vector3(-1.0, 0.6, 1.9), Vector3(3.2, 0.2, 1.7), Vector3(7.0, -1.8, 0.9), Vector3(12.0, -2.8, 0.85), Vector3(26.0, -4.0, 0.9)],
	]


func _plan() -> void:
	terrace([Vector2(-30, -13.4), Vector2(-16, -12.8), Vector2(-9.5, -13.8), Vector2(-3.5, -12.4), Vector2(2.5, -11.4), Vector2(9.0, -12.6), Vector2(17.0, -13.6), Vector2(30, -12.8), Vector2(30, -30), Vector2(-30, -30)], 2.4)
	rock(Vector2(3.4, -9.2), Vector2(5.0, 3.0), 2.3, 6.0)
	rock(Vector2(-8.0, -7.6), Vector2(2.2, 1.7), 1.3, -14.0)
	rock(Vector2(-10.4, -4.6), Vector2(2.0, 1.6), 1.3, 30.0)
	rock(Vector2(10.6, 1.4), Vector2(1.9, 1.5), 1.1, -40.0)
	rock(Vector2(7.6, -7.9), Vector2(1.6, 1.3), 0.9, 65.0)
	rock(Vector2(-13.0, -20.5), Vector2(10.0, 5.0), 7.5, 8.0, 2.4)
	rock(Vector2(12.0, -21.0), Vector2(10.5, 5.0), 8.2, -7.0, 2.4)
	part("WW_Log", Vector2(-3.0, -7.9), 7.0)
	part("WW_Stump", Vector2(-10.2, 0.4), 40.0)
	part("WW_Stump", Vector2(9.7, -6.6), 110.0, "WW_Stump_1")
	tree("fol_maple_lean", Vector2(-13.4, -1.4), 40.0)
	tree("fol_pine_tall", Vector2(-5.4, -9.6), 70.0, 1.1)
	woods(["fol_fir_spire", "fol_fir_slender", "fol_fir_spire", "fol_fir_slender", "fol_fir_spire", "fol_pine_tall"], 1.85, 841)
	undergrowth(["fol_fern_broad", "fol_fern_small", "fol_bush_sprawl", "fol_fern_broad", "fol_bush_round", "fol_tallgrass_clump", "fol_wildflower_white"], 0.62, 842)
	night_light(Vector3(0.0, 6.0, 4.6), 20.0, Color(0.62, 0.74, 0.96), 7.0)
