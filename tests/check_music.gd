extends SceneTree
## godot --headless --path . --script res://tests/check_music.gd
## 使用实际 Ogg 音轨，手动推进过渡和脱战倒计时，不写入玩家存档。

var music: Node
var gs: Node
var checks := 0
var failures := 0


func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	gs._restore({"gold": 0, "caught": [], "pet_index": -1, "hunts_unlocked": true, "world_seed": 19527})
	var controls := root.get_node("InputConfig")
	controls.sandbox = true
	root.get_node("Combat").set_volume(0)
	music = root.get_node("Music")
	music.set_process(false)
	music.set_volume(30)
	for id: String in music.TRACKS:
		var song: AudioStreamOggVorbis = music.TRACKS[id]
		_check(song.loop == (id in ["court", "breakers"]), "循环设置 " + id)
		_check(song.get_length() > (7.0 if id == "triumph" else 90.0), "音轨时长 " + id)
	await _travel("city")
	_only("court", "皇城")
	_check(is_equal_approx(music._voices.court.volume_linear, 0.3), "背景音乐独立默认值")
	# 使用虚拟输出检查实际混音信号，不涉及麦克风或操作系统的音量。
	if AudioServer.get_driver_name() == "Dummy":
		_check_audio()
	var menu := root.get_node("PauseMenu")
	menu.open_menu()
	menu._on_settings()
	menu._music.value = 65
	menu._volume.value = 0
	_check(is_equal_approx(music._voices.court.volume_linear, 0.65) and controls.sound_level == 0,
		"暂停时音量调整即时生效，关闭音效仍有音乐")
	menu._volume.value = 45
	menu._music.value = 0
	menu._on_reset()
	_check(controls.sound_level == 45 and controls.music_level == 0 and music._voices.court.volume_linear == 0,
		"恢复键位保留独立静音与音效音量")
	_check(not music._voices.court.playing, "静音后释放播放实例")
	menu._music.value = 30
	menu.close_menu()
	_only("court", "暂停菜单恢复音乐")
	music._on_cue("whale")
	music._mix(0.1)
	_check(music._voices.court.volume_linear < 0.18, "为鲸歌降低配乐")
	music._mix(2.0)
	_check(is_equal_approx(music._voices.court.volume_linear, 0.3), "提示结束后恢复音乐")
	await _travel("home")
	_only("kites", "安澜居")
	for next in ["bridges", "ginkgo", "kites"]:
		_near_end()
		_check(music._song == next, "临近曲尾自动轮换 " + next)
		music._process(1.7)
		_only(next, "渐变结束")
	await _fields()
	await _arena()
	root.get_node("Combat").set_volume(0)
	music._stop()
	OS.delay_msec(200)
	await process_frame
	print("[check_music] %d / %d %s" % [checks - failures, checks, "PASS" if failures == 0 else "FAIL"])
	quit(0 if failures == 0 else 1)


func _travel(zone: String) -> void:
	paused = false
	change_scene_to_file("res://scenes/%s.tscn" % zone)
	await scene_changed
	current_scene.process_mode = Node.PROCESS_MODE_DISABLED
	music._process(1.75)


func _check_audio() -> void:
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 1.0
	var slot := AudioServer.get_bus_effect_count(0)
	AudioServer.add_bus_effect(0, capture)
	# 音频线程独立于 --fixed-fps，等它真正混出几帧再检查音量。
	_wait_audio(capture)
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, frame.length())
	_check(peak > 0.001 and peak < 1.0, "皇城音乐实际输出")
	music.set_volume(0)
	# Dummy 按块混音。先丢弃含音量渐变的块，再取下一块做静音断言。
	_wait_audio(capture)
	capture.clear_buffer()
	_wait_audio(capture)
	var silent := capture.get_frames_available() > 0
	for frame in capture.get_buffer(capture.get_frames_available()):
		silent = silent and frame.is_zero_approx()
	_check(silent, "静音后混音输出为零")
	AudioServer.remove_bus_effect(0, slot)
	music.set_volume(30)
	var voice: AudioStreamPlayer = music._voices.court
	voice.seek(voice.stream.get_length() - 0.06)
	OS.delay_msec(220)
	_check(voice.playing and voice.get_playback_position() < 1.0, "跨越皇城循环点继续播放")


func _wait_audio(capture: AudioEffectCapture) -> void:
	var deadline := Time.get_ticks_msec() + 1500
	while capture.get_frames_available() < 8192 and Time.get_ticks_msec() < deadline:
		OS.delay_msec(5)


func _near_end() -> void:
	var voice: AudioStreamPlayer = music._voices[music._song]
	voice.seek(voice.stream.get_length() - 1.25)
	OS.delay_msec(120)
	music._process(0.05)


func _fields() -> void:
	await _travel("wild")
	_only("bridges", "旷野初访")
	var actor: Node = current_scene.get_node("Player")
	var start: Vector2 = actor.position
	var wild := current_scene
	for mob in get_nodes_in_group("monsters"):
		wild._discard(mob)
	music._process(0.5)
	_check(wild.monsters_left == 0 and wild.progress == 0, "卸载不会奖励")
	_only("bridges", "区块卸空不触发战斗或胜利")
	actor.position = Vector2(-26624, 41216)
	wild._refresh(true)
	actor.position = start
	wild._refresh(true)
	music._process(0.5)
	_only("bridges", "跨区块往返")
	var enemy: Node = get_nodes_in_group("monsters")[0]
	enemy._spotted = true
	enemy.position = start + Vector2(900, 0)
	music._process(0.2)
	_only("bridges", "远方警戒不切歌")
	enemy._spotted = false
	actor._attack_at(Vector2.RIGHT)
	music._process(0.12)
	_only("bridges", "空挥不触发战斗曲")
	music._voices.bridges.seek(19.0)
	OS.delay_msec(120)
	enemy.position = actor.position + Vector2(15, 0)
	enemy._spot_check()
	music._process(0.21)
	_check(music._song == "breakers" and music._voices.bridges.playing and music._voices.breakers.playing,
		"警戒切入战斗，原曲渐弱")
	_check(is_equal_approx(music._power.breakers + music._power.bridges, 1.0), "过渡中总功率稳定")
	music._process(0.33)
	_only("breakers", "战斗中")
	_check(music._bookmark >= 19.0, "保存探险曲位置")
	var section: int = music._battle_section
	music._process(7.0)
	_check(music._battle_section == section and music._song == "breakers", "持续交战不重启音乐")
	enemy._spotted = false
	music._process(3.5)
	_only("breakers", "短暂脱战保留鼓点")
	paused = true
	music._process(8.0)
	_only("breakers", "暂停冻结脱战计时")
	paused = false
	music._process(0.65)
	music._process(1.7)
	_only("bridges", "脱战续播")
	OS.delay_msec(120)
	_check(music._voices.bridges.get_playback_position() >= 19.0, "野外曲从原位置接续")
	enemy._die()
	music._process(0.6)
	_only("breakers", "瞬时解决一只野怪")
	OS.delay_msec(120)
	_check(music._voices.breakers.get_playback_position() > 24.0, "第二场从另一个乐段起奏")
	var others := get_nodes_in_group("monsters")
	var threat := others.back() as Node2D
	threat.position = start + Vector2(32, 0)
	threat._spot_check()
	for i in 5:
		others[i]._die()
	music._process(0.7)
	_check(wild.completed == 1 and wild.progress == 0 and wild.monsters_left > 0, "第六只结算，旷野仍有精灵")
	_only("breakers", "交战时先保留战斗曲")
	threat._spotted = false
	music._process(0.7)
	_only("triumph", "探索完成后奏凯")
	_near_end()
	music._process(1.7)
	_only("bridges", "尾奏结束恢复探索")
	wild._hunt_type = 0
	wild._start_hunt()
	music._process(0.55)
	_only("breakers", "精英追猎")
	actor.position = Vector2(-26624, 41216)
	wild._refresh(true)
	music._process(4.5)
	_only("bridges", "离开追猎区不奏凯")
	actor.position = start
	wild._refresh(true)
	wild._start_hunt()
	music._process(0.6)
	_only("breakers", "重新接取追猎")
	wild._quarry._die()
	music._process(0.7)
	_only("triumph", "追猎完成奏凯")
	await _travel("city")
	_only("court", "回城清除结算状态")
	await _travel("wild")
	_only("ginkgo", "再次出城轮换曲目")
	# 混音过渡尚未完成时又回城，旧通道也须退出。
	gs.reward_capture_assist(false)
	music._process(0.16)
	_check(music._song == "breakers", "捕捉协助触发战斗余音")
	await _travel("city")
	_only("court", "快速切图")
	gs.reward_capture_assist(true)
	music._process(0.7)
	_only("court", "城内忽略野外结算")


func _arena() -> void:
	await _travel("arena")
	var arena := current_scene
	_only("breakers", "试炼起奏")
	arena._start_wave()
	music._process(0.25)
	for enemy in get_nodes_in_group("monsters"):
		enemy.retire()
	arena._finish_wave()
	music._process(0.25)
	_check(music._song == "breakers" and music._gain < 0.5, "波间选择压低战斗曲")
	arena.select_boon(0)
	music._process(0.8)
	_check(music._song == "breakers" and is_equal_approx(music._gain, 1.0), "下一波自然恢复")
	arena._start_wave()
	arena.hero.take_damage(9999)
	music._process(1.5)
	_only("court", "失败不播放胜利曲")
	arena.ui.close()
	await _travel("arena")
	current_scene.stage = current_scene.Stage.WON
	paused = true
	music._process(0.8)
	_only("triumph", "试炼胜利，暂停结算时仍能听到尾奏")
	_near_end()
	music._process(2.0)
	music._process(2.0)
	_only("court", "胜利曲只播一次")
	paused = false


func _only(song: String, label: String) -> void:
	var playing := []
	for id in music._voices:
		if music._voices[id].playing:
			playing.append(id)
	_check(music._song == song and playing == [song], "%s · 目标 %s ，实际 %s" % [label, song, playing])


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("[FAIL] ", label)
