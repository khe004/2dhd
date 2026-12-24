class_name BattleStageHoushanPines
extends BattleStageHoushan

## 松岭：老松围着的一大片空地，地上落满松针，北边是猎户棚。以后的狼群从四面围上来，所以中间最敞亮，盘内一样东西也不放。

func get_stage_id() -> String:
	return "houshan_pines"


func _paths() -> Array:
	return [
		[Vector3(-26.0, -1.4, 1.0), Vector3(-10.0, -0.4, 1.4), Vector3(-5.4, 0.4, 2.9), Vector3(0.0, 0.0, 3.9), Vector3(4.8, 0.2, 3.3), Vector3(8.6, 2.0, 1.6), Vector3(13.0, 5.0, 1.1), Vector3(20.0, 12.0, 1.1)],
		[Vector3(1.6, -0.6, 1.6), Vector3(3.6, -4.6, 1.0), Vector3(4.4, -7.8, 1.3)],
	]


func _build_scenery() -> void:
	super()
	battle_world_mats[0].set_shader_parameter("dirt_tex", TextureLoader.load_tex("ww_needles_albedo.png"))
	battle_world_mats[0].set_shader_parameter("dirt_normal_tex", TextureLoader.load_tex("ww_needles_normal.png"))
	battle_world_mats[0].set_shader_parameter("dirt_uv_scale", TextureLoader.pixel_uv_scale_for("ww_needles").x)


func _plan() -> void:
	terrace([Vector2(-30, -9.6), Vector2(-15.0, -9.0), Vector2(-8.6, -10.6), Vector2(-3.4, -13.4), Vector2(1.0, -14.6), Vector2(1.0, -30), Vector2(-30, -30)], 1.9)
	rock(Vector2(-6.4, -20.6), Vector2(10.0, 5.0), 6.8, 6.0, 1.9)
	rock(Vector2(5.4, -21.6), Vector2(10.0, 5.0), 8.8, -6.0)
	rock(Vector2(16.0, -20.4), Vector2(9.6, 5.0), 8.0, -12.0)
	rock(Vector2(-3.0, -11.4), Vector2(3.4, 2.2), 1.7, 24.0)
	rock(Vector2(-10.6, -7.2), Vector2(2.2, 1.6), 1.1, -20.0)
	rock(Vector2(11.2, -3.6), Vector2(2.0, 1.6), 1.2, 35.0)
	rock(Vector2(-10.4, 4.2), Vector2(1.7, 1.3), 0.8, 60.0)
	part("WW_Hut", Vector2(7.4, -10.2))
	rocks.append(Rect2(4.9, -12.4, 5.0, 4.6))
	part("WW_HideRack", Vector2(1.6, -9.6), 8.0)
	part("WW_FirePit", Vector2(3.4, -7.9))
	part("WB_Firewood", Vector2(11.2, -9.0), -18.0, "WW_Firewood", "wd_back.glb")
	part("WW_Log", Vector2(-5.6, -8.0), -10.0)
	part("WW_Stump", Vector2(-1.2, -7.9), 30.0)
	part("WW_Stump", Vector2(9.8, 4.6), 100.0, "WW_Stump_1")
	tree("fol_pine_gnarled", Vector2(-12.6, -5.0), 20.0, 1.1)
	tree("fol_pine_gnarled", Vector2(13.0, -6.4), 200.0, 1.1)
	tree("fol_pine_gnarled", Vector2(-12.8, 2.2), 110.0)
	woods(["fol_pine_tall", "fol_pine_gnarled", "fol_pine_tall", "fol_pine_young"], 3.0, 846)
	undergrowth(["fol_bush_round", "fol_tallgrass_clump", "fol_bush_berry", "fol_fern_small", "fol_wildflower_gold", "fol_tallgrass_clump"], 0.42, 847)
	night_light(Vector3(3.4, GRID_Y + 0.8, -7.7), 7.0)
	night_light(Vector3(7.4, GRID_Y + 1.7, -9.6), 5.0)
	night_light(Vector3(0.0, 6.0, 4.6), 20.0, Color(0.62, 0.74, 0.96), 7.0)
