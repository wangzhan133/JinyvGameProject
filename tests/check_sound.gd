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
	if stage._ground:
		_mix(player,stage._rain)
		sound.set_volume(0)
		await create_timer(.15,true,false,true).timeout
		_check((sound._voices.values()+sound._air_voices.values()).all(func(v):return not v.playing),"静音停止全部轨")
	print("[check_sound] %d / %d %s" % [checks-failures,checks,"FAIL" if failures else "PASS"])
	quit(int(failures>0))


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
