extends SceneTree
## 在隔离的内存进度中核对音源、材质、反馈帧和四条可淡出的环境轨。
const Ground := preload("res://tools/pixel/ground.gd")
const Bank := preload("res://tools/combat/sound_bank.gd")
const STEPS := ["stone","grass","dirt","leaves","sand","wood","snow","puddle","wade"]
var checks := 0
var failures := 0
var sound: Node
var game: Node


func _check(valid: bool,label: String) -> void:
	checks += 1
	if not valid:
		failures += 1
		printerr("[FAIL] ",label)


func _initialize() -> void:
	await process_frame
	sound = root.get_node("Combat")
	game = root.get_node("GameState")
	game.guest_inventory = true
	game.sandbox = true
	game._restore({"world_seed":19527,"caught":[],"sky_minutes":540.})
	root.get_node("InputConfig").sandbox = true
	root.get_node("Music").set_volume(0)
	sound.set_volume(64)
	var distinct := {}
	for key in Bank.TRACKS:
		var stream: AudioStreamWAV = Bank.TRACKS[key]
		var loop := stream.loop_mode==AudioStreamWAV.LOOP_FORWARD
		_check(stream.get_length()>.1 and stream.mix_rate==44100 and loop==(key in sound.AIR),"音源与循环点 "+key)
		distinct[hash(stream.data)] = key
	_check(distinct.size()==75,"75 个独立音源")
	for ground in STEPS:
		for i in range(1,4):
			_check(Bank.TRACKS.has(ground+"_"+str(i)),"三种脚步 "+ground)
	for id in Bank.WEAPONS:
		for n in 4:
			var name := Bank.strike(id,false,n)
			_check(name==Bank.WEAPONS[id]+"_"+str(n+1) and Bank.TRACKS.has(name),"普通攻击 "+name)
		_check(Bank.TRACKS.has(Bank.strike(id,true,0)),"战技使用独立音效 "+id)
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	var player := current_scene.get_node("Player")
	player.set_physics_process(false)
	for m in get_nodes_in_group("monsters"): m.set_physics_process(false)
	var stage := root.get_node("PixelStage")
	var wild: Ground = stage._ground if stage._ground else Ground.new("wild",current_scene)
	var city := Ground.new("city",current_scene)
	wild.window.project(Vector2.ZERO,.385)
	var samples := {"stone":city.foot_material(Ground.Capital.CENTER,.5,0.,0.),
		"wood":wild.foot_material(Vector2(-255,0),.5,1.,0.),
		"wade":wild.foot_material(Vector2(-258,-95),.5,1.,0.),
		"snow":wild.foot_material(Vector2(0,60),.5,0.,1.),
		"dirt":wild.foot_material(Vector2(-100,0),.5,0.,0.),
		"sand":wild.foot_material(Vector2(-3072,5568),.5,0.,0.),
		"grass":wild.foot_material(Vector2(0,72),.5,0.,0.),
		"leaves":wild.foot_material(Vector2(-1152,-512),.5,0.,0.)}
	for key in samples: _check(samples[key]==key,"材质 "+key+" 实际 "+samples[key])
	var found := false
	for x in range(20,200,3):
		for y in range(60,190,3):
			if wild.foot_material(Vector2(x,y),.5,1.,0.)=="puddle":
				found = true
				break
		if found: break
	_check(found,"雨后内陆能踩出水声")
	_surfaces(city, wild)
	if stage._ground:
		_mix(player,stage._rain)
		_footsteps(player,stage._rain)
		sound.set_volume(0)
		await create_timer(.15,true,false,true).timeout
		_check((sound._voices.values()+sound._air_voices.values()).all(func(v):return not v.playing),"静音停止全部轨")
	await _garden()
	print("[check_sound] %d / %d %s" % [checks-failures,checks,"FAIL" if failures else "PASS"])
	quit(int(failures>0))


func _surfaces(city: Ground, wild: Ground) -> void:
	var arena := Ground.new("arena", current_scene)
	_check(arena.foot_material(Vector2(320,190),.55,0.,0.)=="stone","演武场台面是石板")
	_check(city.foot_material(Vector2(745,640),.55,0.,0.)=="grass","皇城石道旁是草地")
	_check(wild.foot_material(Vector2(-410,0),.55,0.,0.)=="dirt"
		and wild.foot_material(Vector2(-445,0),.55,0.,0.)=="grass","土路随画面渐隐")
	_check(wild.foot_material(Vector2(-258,0),.94,1.,0.)=="wood","暴雨和涨潮都不淹木桥")
	_check(wild.foot_material(Vector2(-258,0),.55,0.,1.)=="snow","覆雪桥面")
	_check(wild.foot_material(Vector2(0,60),.55,0.,.50)=="grass"
		and wild.foot_material(Vector2(0,90),.55,0.,.50)=="snow","融雪时同一区块同时有草和雪")
	var trail := []
	for x in [-142,-180,-200,-258,-305,-325,-373]:
		trail.append(wild.foot_material(Vector2(x,72),.55,0.,0.))
	_check(trail==["grass","sand","stone","wade","stone","sand","grass"],"穿过河道两岸 "+str(trail))
	_check(wild.foot_material(Vector2(-205,72),.25,0.,0.)=="stone"
		and wild.foot_material(Vector2(-205,72),.88,0.,0.)=="wade","同一脚点随潮汐露出石沿")
	_check(wild.foot_material(Vector2(-258,72),.55,1.,1.)=="wade","雨雪不覆盖河水脚步")


func _garden() -> void:
	change_scene_to_file("res://scenes/home.tscn")
	await scene_changed
	var lawn := Ground.new("home", current_scene)
	var cell := Vector2i(8, 12)
	var point := Ground.Yard.center(cell)
	_check(lawn.foot_material(point,.55,0.,0.)=="grass","家园空地是草地")
	current_scene._select(4)
	current_scene._place(cell)
	_check(lawn.foot_material(point,.55,0.,0.)=="dirt","新农田立即切换土壤脚步")
	current_scene._remove(cell)
	_check(lawn.foot_material(point,.55,0.,0.)=="grass","移除农田恢复草地")


func _footsteps(player: Node2D, rain: Node) -> void:
	var weather := root.get_node("Weather")
	weather.waterline = .55
	weather.cover = 0.
	var heard: Array[String] = []
	var capture := func(id: String): heard.append(id)
	sound.cue_played.connect(capture)
	rain._step_rng.seed = 31927
	rain._feet.clear()
	rain._step_cd = 0.
	player.cancel_attack()
	player.show_motion("walk")
	player.position = Vector2(0,64)
	rain._footfall(player,0.)
	player.position.x += 12
	rain._footfall(player,0.)
	rain._footfall(player,0.,.3)
	player.position.x += 4
	rain._footfall(player,0.)
	_check(heard.is_empty(),"小幅移动后停步，重走不沿用上次的半步")
	player.position.x += 12
	sound._last_played.clear()
	rain._footfall(player,0.)
	_check(heard.size()==1 and heard[0].begins_with("grass_"),"起步踩草地")
	if heard.is_empty():
		sound.cue_played.disconnect(capture)
		return
	var soft: float = sound._gains[heard.back()]
	player.show_motion("run")
	player.position.x += 38
	rain._step_cd = 0.
	sound._last_played.clear()
	rain._footfall(player,0.)
	_check(heard.size()==2 and heard[0]!=heard[1] and sound._gains[heard.back()]>soft,"跑步比慢走重，连续落脚不同声")
	heard.clear()
	player.position = Vector2(-180,64)
	rain._footfall(player,0.)
	rain._footfall(player,0.,.4)
	_check(heard.is_empty(),"传送和静止不触发脚步")
	rain._step_cd = 0.
	player.position.x = -202
	rain._footfall(player,0.)
	player.position.x = -213
	rain._footfall(player,0.)
	_check(heard.size()==2 and heard[0].begins_with("stone_") and heard[1].begins_with("wade_"),
		"从石沿连续踏入浅水不丢水花")
	if heard.size()==2:
		_check(sound._gains[heard[1]] < .65,"紧邻岸边落脚使用轻水花")
	for x in [-200,-213,-200,-213]:
		player.position.x = x
		rain._footfall(player,0.)
	_check(heard.size()==2,"在水线抖动不连发水花")
	heard.clear()
	player.position = Vector2(0,64)
	rain._footfall(player,0.)
	rain._step_cd = 0.
	player.show_motion("dash")
	player.position.x += 30
	rain._footfall(player,0.)
	player.show_motion("walk")
	player.position.x += 4
	rain._footfall(player,0.)
	_check(heard.is_empty(),"闪避动作不叠普通脚步，闪避后重计步幅")
	sound.cue_played.disconnect(capture)


func _mix(player: Node2D,rain: Node) -> void:
	sound.ambience(2.,1.,1.,.85,true)
	_check(sound._air_voices.size()==4 and sound._air_voices.values().all(func(v):return v.playing),"四路环境声")
	sound.ambience(3.,0.,0.,0.,false)
	_check(sound._air_voices.values().all(func(v):return not v.playing),"室内环境声淡出")
	sound.at_point("coins",player.position+Vector2(500,0))
	_check(not sound._last_played.has("coins"),"远端事件不可听")
	sound.at_point("coins",player.position+Vector2(270,0))
	_check(sound._gains.get("coins",1.)<.6 and sound._gains.get("coins",0.)>.1,"距离衰减")
	rain._feet.clear()
	var last := -1
	var alternating := true
	for n in 12:
		rain._step_cd = 0.
		player.position = Vector2(5,60+32*(n%2))
		rain._footfall(player,0.)
		if n>0:
			alternating = alternating and rain._sample!=last and sound._last_played.has("grass_"+str(rain._sample+1))
			last = rain._sample
	_check(alternating,"连续走动采用不同脚步")
	for weapon in Bank.WEAPONS:
		for special in [false,true]:
			player.cancel_attack()
			game.equipped_weapon = weapon
			player._sound_take=0
			player._chain_time=0.
			var key := Bank.strike(weapon,special,0)
			sound._last_played.erase(key)
			if special: player._use_skill(Vector2.RIGHT)
			else: player._attack_at(Vector2.RIGHT)
			var time: float = player.weapon_pose.contact_time()
			player._advance_attack(time*.8)
			_check(not sound._last_played.has(key),"前摇留白 "+key)
			player._advance_attack(time*.2+.002)
			_check(sound._last_played.has(key),"接触时发声 "+key)
