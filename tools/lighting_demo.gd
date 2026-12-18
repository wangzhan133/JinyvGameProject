extends SceneTree
## godot --path . --fixed-fps 60 --script res://tools/lighting_demo.gd -- --full
## 省略 --full 只取代表镜头。测帧时间改用 --disable-vsync，不传 --fixed-fps，尾部传 --bench。
## --bench --motion 额外复现斜移和 90° 转镜。--feedback 单独对照战斗色与提示层。
## 存档和天气只在这个进程内替换。LIGHT_PREVIEW_DIR 指向空的输出目录。
const Clock := preload("res://tools/sky_clock.gd")
const Lens := preload("res://tools/pixel/lens.gd")
const SEED := 19527
const TIMES := [6,9,12,18,22,2]
const WEATHER := ["clear","cloud","rain","snow","afterrain"]
const SITES := {
	"plaza":["city",Vector2(960,522)], "quay":["city",Vector2(1052,1145)],
	"bridge":["city",Vector2(960,1288)], "bank":["wild",Vector2(-149,39)],
	"garden":["garden",Vector2(423,554)], "home":["home",Vector2(622,375)],
	"arena":["arena",Vector2(238,208)]
}
const SHOW := [
	["plaza",22,0,0,0],["plaza",6,0,0,5],["plaza",12,0,0,5],["plaza",18,0,1,5],
	["plaza",22,2,0,5],["quay",18,0,0,5],["quay",18,0,1,5],["quay",9,1,3,5],
	["bridge",22,0,0,5],["bridge",22,2,3,5],["bridge",2,2,0,9],["bridge",9,0,2,5],
	["bank",22,2,0,5],["bank",22,0,0,9],["bank",12,0,0,5],["bank",6,3,0,5],
	["garden",9,0,0,5],["garden",18,0,1,5],["garden",2,3,0,0],
	["home",22,4,0,5],["home",9,0,0,5],["arena",22,0,0,5]
]
var stage: Node
var sky: Node
var game: Node
var hero: Node2D
var partner: Node2D
var foe: Node2D
var folder: String
var location := ""
var count := 0
var ui: Array[Node] = []
var _frames: FileAccess
var _manifest: FileAccess
var _hud := false


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name()=="headless":
		printerr("需要 GL 图形窗口")
		quit(1)
		return
	var args := OS.get_cmdline_user_args()
	folder = OS.get_environment("LIGHT_PREVIEW_DIR")
	if folder.is_empty(): folder = "user://light-preview"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	if not FileAccess.file_exists(folder.path_join(".gdignore")):
		var ignore := FileAccess.open(folder.path_join(".gdignore"),FileAccess.WRITE)
		if not ignore:
			printerr("输出目录不可写 ",folder)
			quit(1)
			return
		ignore.close()
	game = root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	root.get_node("InputConfig").sandbox = true
	root.get_node("Combat").set_volume(0)
	stage = root.get_node("PixelStage")
	# 后台录制仅用下方的指定镜头。桌面的滚轮或转镜键不能改变采样倍率。
	stage.set_process_unhandled_input(false)
	sky = root.get_node("Weather")
	sky.set_process(false)
	RenderingServer.frame_pre_draw.connect(_hide_ui)
	print("Screen ",DisplayServer.screen_get_size()," on ",RenderingServer.get_video_adapter_name())
	if "--bench" in args:
		await _benchmark("--motion" in args)
	else:
		root.size = Vector2i(1280,720)
		_manifest = FileAccess.open(folder.path_join("index.csv"),FileAccess.WRITE)
		_manifest.store_line("image,lights,foot_x,foot_y,partner_x,partner_y,foe_x,foe_y,night,clouds,rain,snow,cover")
		if "--feedback" in args:
			await _feedback()
		elif "--full" in args:
			for site: String in SITES:
				await _enter(site)
				var fixed: bool = stage.lens.room_size != Vector2.ZERO
				for turn in (1 if fixed else 4):
					for hour in TIMES:
						for weather in WEATHER.size():
							for step in ([5] if fixed else [0,5,9]):
								await _capture(hour,weather,turn,step)
					_manifest.flush()
					print(site," ",turn," ",count)
		else:
			for shot in SHOW:
				if shot[0]!=location: await _enter(shot[0])
				await _capture(shot[1],shot[2],shot[3],shot[4])
		if "--feedback" not in args: await _combat_samples()
		_manifest.close()
		print(count," images in ",folder)
	quit()


func _enter(site: String) -> void:
	ui.clear()
	if current_scene:
		current_scene.queue_free()
		await process_frame
	seed(SEED)
	location = site
	var zone: String = SITES[site][0]
	var record := PetData.make_instance("watercat",0,5,"renzhen")
	game._restore({"caught":[record],"pet_index":0,"gold":200,"balls":6,
		"world_seed":SEED,"equipped_weapon":"twin_lance","sky_minutes":540.})
	if zone=="home":
		game.home_buildings = []
		for i in 3:
			var x := 16+23*i
			game.home_buildings.append({"id":"house","gx":x,"gy":12,"style":i})
			for side: int in [-1,1]:
				game.home_buildings.append({"id":"tree","gx":x+side*7,"gy":16})
				for j in range(3,7):
					game.home_buildings.append({"id":"fence","gx":x+side*j,"gy":18})
	var scene: Node = load("res://scenes/%s.tscn" % zone).instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.set_physics_process(false)
	scene.set_process_unhandled_input(false)
	stage._watch()
	_view(0,5)
	hero = scene.get_node("Player")
	partner = scene.get_node_or_null("Pet")
	if zone=="arena":
		scene.wave = 5
		scene._prepare_wave()
		scene._start_wave()
	hero.set_physics_process(false)
	hero.set_process_unhandled_input(false)
	hero.position = SITES[site][1]
	hero._dir8(Vector2.RIGHT)
	hero.show_motion("idle",0.)
	hero.anim.pause()
	if partner:
		partner.set_physics_process(false)
		partner.position = hero.position + (Vector2(-20,33) if site=="bridge" else Vector2(-34,23))
	if zone=="wild":
		for mob in get_nodes_in_group("monsters"):
			mob.set_physics_process(false)
			mob.hide()
		foe = scene._make_monster(hero.position+Vector2(74,-42),0)
		scene.add_child(foe)
		foe._spot_check()
		foe._alert.hide()
		game.marked_monster = foe
		foe._update_labels()
		hero.locked_enemy = foe
	elif zone=="arena":
		foe = scene.whale
	else:
		foe = null
	if foe:
		foe.set_physics_process(false)
		var warning: Node2D = load("res://tools/combat/telegraph.gd").new()
		scene.add_child(warning)
		warning.position = foe.position
		warning.setup("line",foe.position.direction_to(hero.position),0.,88.,.6)
		warning._t = .39
		warning.set_process(false)
		var arrow: Node2D = load("res://tools/arrow.gd").new()
		arrow.origin = hero.position
		arrow.dir = Vector2(1,.28).normalized()
		arrow.position = hero.position + arrow.dir*89.
		scene.add_child(arrow)
		arrow.set_physics_process(false)
	for layer in scene.find_children("*","CanvasLayer",true,false):
		ui.append(layer)
	_sky(9,0)
	for tick in 8: await process_frame


func _hide_ui() -> void:
	sky._badge.hide()
	for layer in ui:
		if is_instance_valid(layer): layer.visible = _hud and layer.name==&"HUD"


func _sky(hour: int,weather: int) -> void:
	# 把天气样本与太阳时正交组合，覆盖天然预报无法同时出现的组合。演武场沿用室内规则。
	var at := hour*60.
	game.sky.local_minutes = at
	sky._elapsed = 60.5
	sky._process(0.)
	if location=="arena": return
	var sample: float = [540.,720.,960.,1950.,1080.][weather]
	var amounts := Clock.conditions(sample)
	sky.clouds = amounts.x
	sky._rain = amounts.y
	sky.sheen = Clock.sheen(sample,amounts.y)
	sky.cover = Clock.cover(sample)
	sky.snow = Clock.snowfall(sample)
	sky.waterline = .48+.19*sin(at/Clock.DAY*TAU*2.)+.2*amounts.y+.1*Clock.conditions(sample-50.).y


func _view(turn: int,step: int) -> void:
	var lens: Lens = stage.lens
	if lens.room_size!=Vector2.ZERO: return
	lens._target = PI*.25+turn*PI*.5
	lens.bearing = lens._target
	lens.zoom_step = step
	lens.step_zoom(1.)


func _capture(hour: int,weather: int,turn: int,step: int,suffix := "") -> void:
	_view(turn,step)
	_sky(hour,weather)
	var lens: Lens = stage.lens
	var angle := "fixed" if lens.room_size!=Vector2.ZERO else "%03d" % (45+turn*90)
	var file := "%s_%02d00_%s_%s_%sx%s.png" % [location,hour,WEATHER[weather],angle,str(lens.zoom),suffix]
	for frame in 3: await process_frame
	await RenderingServer.frame_post_draw
	if lens.room_size==Vector2.ZERO:
		assert(is_equal_approx(lens.zoom,Lens.ZOOM_STEPS[step]) and is_equal_approx(lens.bearing,PI*.25+turn*PI*.5))
	var image := root.get_texture().get_image()
	if image.save_png(folder.path_join(file))!=OK:
		printerr("保存失败 ",file)
		quit(1)
		return
	var feet: Vector2 = stage._scenery._player_feet
	var pet := lens.project(partner.position+Vector2(0,8)) if partner else Vector2.ZERO
	if partner and stage.zone=="city":
		pet = stage.Ground.Capital.project_feet(lens,partner.position+Vector2(0,8))
	var target := lens.project(foe.position+Vector2(0,8)) if foe else Vector2.ZERO
	_manifest.store_line("%s,%d,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s" % [file,stage._scenery.lights.size(),
		feet.x,feet.y,pet.x,pet.y,target.x,target.y,sky._night,sky.clouds,sky._rain,sky.snow,sky.cover])
	count+=1


func _combat_samples() -> void:
	await _enter("bank")
	var pose: Node2D = hero.weapon_pose
	pose.pose_at(pose.SPECIAL,hero.position.direction_to(foe.position),0.)
	pose.pose_at(pose.SPECIAL,pose.aim,pose.contact_time())
	for climate in [0,2,3]:
		await _capture(22,climate,0,5,"_skill")
	# 只冻结已有反馈的颜色，不对目标结算伤害。
	foe.modulate = Color(2.4,2.4,2.4)
	await _capture(22,2,0,5,"_flash")
	foe.modulate = Color.WHITE
	pose.stop()
	hero.flood_t = 7.8
	await _capture(22,0,0,5,"_tide")


func _feedback() -> void:
	await _enter("bank")
	for hour in TIMES:
		for weather in 4:
			hero.weapon_pose.stop()
			foe.modulate = Color.WHITE
			await _capture(hour,weather,0,5,"_idle")
			hero.weapon_pose.pose_at(hero.weapon_pose.SPECIAL,hero.position.direction_to(foe.position),0.)
			hero.weapon_pose.elapsed = hero.weapon_pose.contact_time()
			await _capture(hour,weather,0,5,"_strike")
			foe.modulate = Color(2.4,2.4,2.4)
			await _capture(hour,weather,0,5,"_flash")
	hero.weapon_pose.stop()
	foe.modulate = Color.WHITE
	foe.statuses.burn = 2.
	foe._update_status_ui()
	await _capture(22,2,0,5,"_burn")
	_hud = true
	hero.flood_t = 7.8
	game.rewarded.emit("%s +1" % game.REEF_RECIPE.jelly.name)
	await _capture(22,0,0,5,"_reward")
	hero.flood_t = 0.
	hero.try_dash(Vector2.RIGHT)
	hero.on_perfect_dodge()
	await _capture(22,2,0,5,"_dodge")
	for frame in 22: await process_frame


func _benchmark(motion: bool) -> void:
	_frames = FileAccess.open(folder.path_join("frames.csv"),FileAccess.WRITE)
	_frames.store_line("width,height,scene,hour,weather,zoom,lights,frame,us")
	var n := 600
	if OS.has_environment("LIGHT_SAMPLES"): n = maxi(100,int(OS.get_environment("LIGHT_SAMPLES")))
	for site in (["plaza","bank"] if motion else ["plaza","bridge","bank","garden"]):
		await _enter(site)
		for pixels: Vector2i in [Vector2i(1280,720),Vector2i(3840,2160)]:
			root.borderless = true
			root.size = pixels
			for tick in 8: await process_frame
			var actual := root.get_texture().get_image().get_size()
			print("Window ",root.size," backbuffer ",actual)
			if actual!=pixels:
				printerr("输出尺寸不符合预期")
				quit(1)
				return
			if motion:
				var step := 0 if site=="plaza" else 5
				await _time_view(22,2,step,n,"pan")
				await _time_view(22,2,step,n,"turn")
			elif site=="plaza":
				for w in 4: await _time_view(22,w,0,n)
				await _time_view(12,0,5,n)
			else:
				await _time_view(22,2,5,n)
	_frames.close()


func _time_view(hour: int,weather: int,step: int,n: int,motion := "") -> void:
	_sky(hour,weather)
	_view(0,step)
	var values := PackedInt64Array()
	values.resize(n)
	for frame in 120: await RenderingServer.frame_post_draw
	var before := Time.get_ticks_usec()
	for frame in n:
		if not motion.is_empty():
			# 独立于 GPU 吞吐量推进相同的逐帧路线，包含每个游戏分钟重绘屋架的代价。
			hero.position = SITES[location][1]+Vector2(38.,17.)*sin(frame*.042)
			if partner: partner.position=hero.position+Vector2(-34,23)
			sky._process(1./60.)
			if motion=="turn":
				var turn := floorf(frame/60.)+smoothstep(0.,Lens.TURN_SECONDS,fmod(frame,60)/60.)
				stage.lens.bearing=PI*.25+turn*PI*.5
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		assert(is_equal_approx(stage.lens.zoom,Lens.ZOOM_STEPS[step]))
		values[frame] = now-before
		before = now
	var label := "%d,%d,%s,%d,%s,%s,%d" % [root.size.x,root.size.y,location+motion,hour,WEATHER[weather],
		str(stage.lens.zoom),stage._scenery.lights.size()]
	var total := 0
	for i in n:
		total+=values[i]
		_frames.store_line("%s,%d,%d" % [label,i,values[i]])
	_frames.flush()
	values.sort()
	var tail := 0
	var k := ceili(n*.01)
	for i in k: tail+=values[n-i-1]
	print(label," mean %.3f ms  1%% low %.2f fps"%[total/(1000.*n),1.e6*k/tail])
