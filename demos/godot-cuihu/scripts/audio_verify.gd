class_name AudioVerify
extends RefCounted

## 自动化无头音频回归门禁（--verify-audio）
## 校验内容：
##   1. 音频清单、全部 21 个文件存在、单文件 < 5MB、Godot 4.7 可无损加载且时长合法
##   2. AudioBus 分层（Master / BGM / Ambient / SFX / UI）与路由正确
##   3. 7 板块声景 Schema 完整（jiangnan / zhongyuan 已就绪，其余 5 板块优雅回退）
##   4. 江南 ↔ 中原地域切换与平滑交叉淡入淡出
##   5. 四季 / 天气 / 昼暮环境音层联动（冬停夏蝉、雨雪区分、暴雨叠加）
##   6. 探索 ↔ 战斗 BGM 切换并可正确恢复地域探索乐
##   7. 核心 SFX / UI 触发与有界播放器池零节点泄漏
##   8. M 键静音开关状态准确

static func run(audio: AudioManager, tree: SceneTree) -> int:
	var passed := 0
	var failed := 0
	var checks: Array = []

	if audio == null:
		print("[AUDIO_FAIL] AudioManager instance is null")
		print("[AUDIO_VERIFY_FAIL] 1 failed, 0 passed")
		tree.quit(1)
		return 1

	audio.initialize()
	var base_child_count := audio.get_child_count()
	checks.append(["new game starts on the first map's own track", str(audio.get_audio_stats()["current_bgm"]) == "bgm_cuihu"])

	# 1. 清单与文件体积 / 加载校验
	var manifest_ok := FileAccess.file_exists(AudioManager.MANIFEST_PATH)
	var manifest_count := 0
	var loop_offsets := {}
	if manifest_ok:
		var raw := FileAccess.get_file_as_string(AudioManager.MANIFEST_PATH)
		var parsed = JSON.parse_string(raw)
		if parsed is Dictionary:
			manifest_count = int((parsed as Dictionary).get("asset_count", 0))
			for entry: Dictionary in (parsed as Dictionary).get("assets", []):
				loop_offsets[str(entry.get("id", ""))] = float(entry.get("loop_offset_sec", 0.0))
	var expected_count: int = AudioManager.AUDIO_PATHS.size()
	checks.append(["audio_manifest.json exists with %d entries (%d)" % [expected_count, manifest_count], manifest_ok and manifest_count == expected_count])

	var missing_files := 0
	var oversize_files := 0
	var bad_streams := 0
	var bad_loop_flags := 0
	var bad_loop_offsets := 0
	var total_bytes := 0
	var max_bytes := 0
	for id_var in AudioManager.AUDIO_PATHS.keys():
		var id: String = str(id_var)
		var path: String = str(AudioManager.AUDIO_PATHS[id])
		if not FileAccess.file_exists(path):
			missing_files += 1
			continue
		var fa := FileAccess.open(path, FileAccess.READ)
		if fa != null:
			var sz: int = fa.get_length()
			total_bytes += sz
			if sz > max_bytes:
				max_bytes = sz
			if sz >= AudioManager.MAX_AUDIO_FILE_BYTES:
				oversize_files += 1
			fa.close()
		var stream := load(path) as AudioStream
		if stream == null or stream.get_length() < 0.05:
			bad_streams += 1
			continue
		var expects_loop: bool = (id in AudioManager.BGM_IDS) or (id in AudioManager.AMBIENT_IDS)
		if expects_loop and not (stream is AudioStreamOggVorbis and (stream as AudioStreamOggVorbis).loop):
			bad_loop_flags += 1
		elif expects_loop and absf((stream as AudioStreamOggVorbis).loop_offset - float(loop_offsets.get(id, 0.0))) > 0.001:
			bad_loop_offsets += 1
	print("[AUDIO_INFO] verified %d assets, total %.2f MB, max file %.1f KB" % [AudioManager.AUDIO_PATHS.size(), float(total_bytes) / 1048576.0, float(max_bytes) / 1024.0])
	checks.append(["all %d audio files exist in res://assets/audio/" % expected_count, missing_files == 0])
	checks.append(["all audio files strictly < 5MB (max %.1f KB)" % (float(max_bytes) / 1024.0), oversize_files == 0 and max_bytes > 0])
	checks.append(["all audio streams load cleanly with duration > 0.05s", bad_streams == 0])
	checks.append(["all BGM/ambient stems are OGG Vorbis with loop=true", bad_loop_flags == 0])
	checks.append(["loop offsets match audio_manifest.json", bad_loop_offsets == 0])

	# 2. AudioBus 分层检查
	var buses_ok := true
	for bname in [AudioManager.BUS_BGM, AudioManager.BUS_AMBIENT, AudioManager.BUS_SFX, AudioManager.BUS_UI]:
		var idx := AudioServer.get_bus_index(bname)
		if idx == -1 or AudioServer.get_bus_send(idx) != AudioManager.BUS_MASTER:
			buses_ok = false
	checks.append(["AudioBus hierarchy Master<-{BGM,Ambient,SFX,UI}", buses_ok])

	# 3. 7 板块声景 Schema 完整检查
	var expected_provinces := ["jiangnan", "zhongyuan", "guanzhong", "jingxiang", "bashu", "nanling", "xiyu"]
	var schema_ok := true
	for prov in expected_provinces:
		if not AudioManager.PROVINCE_PROFILES.has(prov):
			schema_ok = false
	var ready_ok := bool(AudioManager.PROVINCE_PROFILES["jiangnan"]["ready"]) and bool(AudioManager.PROVINCE_PROFILES["zhongyuan"]["ready"])
	var fallback_ok := audio.resolve_region_id("guanzhong") == "zhongyuan" and audio.resolve_region_id("bashu") == "jiangnan"
	checks.append(["7-province soundscape schema reserved", schema_ok])
	checks.append(["jiangnan & zhongyuan profiles ready=true", ready_ok])
	checks.append(["unimplemented provinces gracefully fall back", fallback_ok])

	# 4. 地域声景切换（江南 ↔ 中原）
	audio.set_battle_mode(false, true)
	audio.set_region("jiangnan", true)
	audio.sync_atmosphere(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.CLEAR, false, true)
	var jn_stats := audio.get_audio_stats()
	checks.append(["jiangnan explore loads bgm_jiangnan_explore", str(jn_stats["current_bgm"]) == "bgm_jiangnan_explore"])
	checks.append(["jiangnan lake water dominant & no zhongyuan bell", audio.get_ambient_target_gain("amb_lake_water") > 0.4 and audio.get_ambient_target_gain("amb_zhongyuan_bell") == 0.0])

	audio.set_region("zhongyuan", false)
	for _i in range(4):
		await tree.process_frame
	audio.set_region("zhongyuan", true)
	var zy_stats := audio.get_audio_stats()
	checks.append(["zhongyuan explore switches to bgm_zhongyuan_explore", str(zy_stats["current_bgm"]) == "bgm_zhongyuan_explore"])
	checks.append(["zhongyuan activates mountain bell ambient", audio.get_ambient_target_gain("amb_zhongyuan_bell") > 0.35])

	# 5. 四季 / 天气 / 昼暮环境音层响应（切回江南测试全矩阵）
	audio.set_region("jiangnan", true)
	audio.sync_atmosphere(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.CLEAR, false, true)
	var sum_cicada := audio.get_ambient_target_gain("amb_summer_cicada")
	checks.append(["summer clear activates cicada (%.2f)" % sum_cicada, sum_cicada > 0.25])

	audio.sync_atmosphere(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.CLEAR, true, true)
	var dusk_cicada := audio.get_ambient_target_gain("amb_summer_cicada")
	checks.append(["dusk softens cicada level (%.2f < %.2f)" % [dusk_cicada, sum_cicada], dusk_cicada > 0.0 and dusk_cicada < sum_cicada])

	audio.sync_atmosphere(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.PRECIP, false, true)
	checks.append(["summer precip activates rain & mutes cicada", audio.get_ambient_target_gain("amb_rain_light") > 0.4 and audio.get_ambient_target_gain("amb_summer_cicada") == 0.0])

	audio.sync_atmosphere(AtmosphereSystem.Season.WINTER, AtmosphereSystem.Weather.PRECIP, false, true)
	checks.append(["winter precip activates snow & blocks rain/cicada", audio.get_ambient_target_gain("amb_snow_soft") > 0.4 and audio.get_ambient_target_gain("amb_rain_light") == 0.0 and audio.get_ambient_target_gain("amb_summer_cicada") == 0.0])

	audio.sync_atmosphere(AtmosphereSystem.Season.SUMMER, AtmosphereSystem.Weather.STORM, false, true)
	checks.append(["summer storm activates heavy storm ambient", audio.get_ambient_target_gain("amb_storm_heavy") > 0.5])

	# 6. 探索 ↔ 战斗 BGM 切换与地域恢复
	audio.set_region("zhongyuan", true)
	audio.set_battle_mode(true, true)
	checks.append(["battle mode switches to bgm_battle_guzheng_pipa", str(audio.get_audio_stats()["current_bgm"]) == "bgm_battle_guzheng_pipa"])
	audio.set_battle_mode(false, true)
	checks.append(["exiting battle restores regional explore BGM (zhongyuan)", str(audio.get_audio_stats()["current_bgm"]) == "bgm_zhongyuan_explore"])
	audio.set_region("jiangnan", true)
	checks.append(["WORLD_MAP audio_profile dict hook accepted", _test_world_map_profile_hook(audio)])

	# 7. 地图自己的曲子：进图就放，打完接着刚才的地方放，换到没有专属曲子的地图放地区曲
	var cuihu := {"province": "jiangnan", "bgm_id": "bgm_cuihu"}
	audio.apply_region_audio_profile(cuihu, true)
	var switches := int(audio.get_audio_stats()["bgm_switches"])
	audio.apply_region_audio_profile(cuihu, false)
	var own: bool = str(audio.get_audio_stats()["current_bgm"]) == "bgm_cuihu" and int(audio.get_audio_stats()["bgm_switches"]) == switches
	checks.append(["map track plays and re-entering does not restart it", own])
	await tree.create_timer(0.6).timeout
	var before := float(audio.get_audio_stats()["bgm_position"])
	audio.set_battle_mode(true, true)
	audio.set_battle_mode(false, true)
	await tree.process_frame
	var after := float(audio.get_audio_stats()["bgm_position"])
	checks.append(["leaving battle resumes the map track (%.2fs -> %.2fs)" % [before, after], before > 0.2 and after >= before - 0.1 and str(audio.get_audio_stats()["current_bgm"]) == "bgm_cuihu"])
	# 战斗中重复通知不丢位置；战斗中换了图，出来放新图的曲子
	audio.set_battle_mode(true, false)
	audio.set_battle_mode(true, true)
	audio.set_battle_mode(false, false)
	await tree.process_frame
	checks.append(["repeated battle calls keep the resume position", float(audio.get_audio_stats()["bgm_position"]) >= before - 0.1])
	audio.set_battle_mode(true, true)
	audio.apply_region_audio_profile({"province": "zhongyuan", "bgm_id": ""}, true)
	var still_battle: bool = str(audio.get_audio_stats()["current_bgm"]) == "bgm_battle_guzheng_pipa"
	audio.set_battle_mode(false, true)
	await tree.process_frame
	checks.append(["map change during battle plays the new map's track from the top", still_battle and str(audio.get_audio_stats()["current_bgm"]) == "bgm_zhongyuan_explore" and float(audio.get_audio_stats()["bgm_position"]) < before - 0.1])
	var battle := audio.get_parent().get_node_or_null("BattleManager") as BattleManager
	if battle == null:
		checks.append(["BattleManager found", false])
	else:
		audio.set_battle_mode(true, true)
		battle.battle_closed.emit() # 按 B 撤离只发这个信号
		checks.append(["battle_closed alone also ends battle music", not audio.in_battle_mode])
	audio.apply_region_audio_profile({"province": "jiangnan", "bgm_id": "amb_lake_water"}, true)
	checks.append(["ambient id is not accepted as map track", str(audio.get_audio_stats()["current_bgm"]) == "bgm_jiangnan_explore"])
	audio.apply_region_audio_profile({"province": "jiangnan", "bgm_id": "bgm_not_made_yet"}, true)
	checks.append(["map without its own file falls back to the province track", str(audio.get_audio_stats()["current_bgm"]) == "bgm_jiangnan_explore"])

	# 8. 核心 SFX / UI 播放与零节点泄漏验证
	var sfx_all_ok := true
	for sid in AudioManager.SFX_IDS:
		if sid.begins_with("sfx_ui_"):
			if not audio.play_ui(sid):
				sfx_all_ok = false
		else:
			if not audio.play_sfx(sid):
				sfx_all_ok = false
	for _k in range(25):
		audio.play_sfx("sfx_sword_slash")
	var post_child_count := audio.get_child_count()
	checks.append(["all 11 core SFX/UI trigger cleanly", sfx_all_ok])
	checks.append(["bounded player pool zero leak (%d -> %d children)" % [base_child_count, post_child_count], post_child_count == base_child_count])

	# 7b. UI unhover 防误触 & 精确伤害信号回调路由
	var hover_before := int(audio.get_audio_stats()["sfx_counts"].get("sfx_ui_hover", 0))
	audio._on_ui_skill_hovered(-1)
	var hover_after_neg := int(audio.get_audio_stats()["sfx_counts"].get("sfx_ui_hover", 0))
	audio._on_ui_skill_hovered(0)
	var hover_after_pos := int(audio.get_audio_stats()["sfx_counts"].get("sfx_ui_hover", 0))
	checks.append(["unhover (-1) does not play sfx_ui_hover", hover_after_neg == hover_before and hover_after_pos == hover_before + 1])

	var heavy_before := int(audio.get_audio_stats()["sfx_counts"].get("sfx_hit_heavy", 0))
	var light_before := int(audio.get_audio_stats()["sfx_counts"].get("sfx_hit_light", 0))
	audio._on_battle_unit_damaged(null, 0, true)
	var heavy_after_zero := int(audio.get_audio_stats()["sfx_counts"].get("sfx_hit_heavy", 0))
	audio._on_battle_unit_damaged(null, 80, true)
	audio._on_battle_unit_damaged(null, 25, false)
	var heavy_after_sig := int(audio.get_audio_stats()["sfx_counts"].get("sfx_hit_heavy", 0))
	var light_after_sig := int(audio.get_audio_stats()["sfx_counts"].get("sfx_hit_light", 0))
	checks.append(["unit_damaged signal handler routes heavy/light & ignores 0", heavy_after_zero == heavy_before and heavy_after_sig == heavy_before + 1 and light_after_sig == light_before + 1])

	# 9. 静音开关校验
	var initial_mute := audio.is_muted()
	var after_toggle := audio.toggle_mute()
	var bus_muted := AudioServer.is_bus_mute(AudioServer.get_bus_index(AudioManager.BUS_MASTER))
	var after_restore := audio.toggle_mute()
	checks.append(["mute toggle flips Master bus mute & restores", (not initial_mute) and after_toggle and bus_muted and (not after_restore)])

	for c in checks:
		if c[1]:
			print("[AUDIO_OK] " + str(c[0]))
			passed += 1
		else:
			print("[AUDIO_FAIL] " + str(c[0]))
			failed += 1

	if failed == 0:
		print("[AUDIO_VERIFY_PASS] All %d audio checks passed!" % passed)
		tree.quit(0)
		return 0
	else:
		print("[AUDIO_VERIFY_FAIL] %d failed, %d passed" % [failed, passed])
		tree.quit(1)
		return 1


static func _test_world_map_profile_hook(audio: AudioManager) -> bool:
	audio.apply_region_audio_profile({"province": "jiangnan", "bgm_id": "bgm_jiangnan_explore", "ambient_id": "amb_lake_water"}, true)
	return str(audio.get_audio_stats()["current_bgm"]) == "bgm_jiangnan_explore"
