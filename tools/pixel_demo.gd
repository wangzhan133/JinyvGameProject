extends SceneTree
## 在实机场景中录制皇城、旷野、家园和竞技场。加载后用内存测试进度替换角色配置，不写入玩家存档。
## godot --path . --fixed-fps 60 --script res://tools/pixel_demo.gd -- --frames
## 同步录制混音和画面：--write-movie build/shot.png --script res://tools/pixel_demo.gd -- --sound
## 不带 --frames 只保存每段指定的关键帧。可用 PIXEL_PREVIEW_DIR 指定输出文件夹。
var ui: Script
const Art := preload("res://tools/tide_art.gd")
const SHOTS := [
	["city","鲸阙皇城","鲸尾广场","compass",240,Vector2(960,518),Vector2(960,675),575.,0,40],
	["wild","平原","斜向奔跑","watercat",210,Vector2(-56,34),Vector2(118,35),542.,5,91],
	["wild","渡口","风雨与潮汐","jelly",216,Vector2(-142,62),Vector2(-169,161),885.,3,108],
	["wild","河流","夜空倒影","tide",174,Vector2(-202,-92),Vector2(-239,-125),2800.,5,95],
	["wild","森林","叶簇行波","tree",300,Vector2(-1152,-512),Vector2(-1152,-512),558.,5,103],
	["wild","丛林","热带林下","tree",192,Vector2(1646,1921),Vector2(1686,1922),575.,4,67],
	["wild","沙漠","风蚀沙丘","fruit",180,Vector2(4178,3842),Vector2(4284,3842),540.,4,81],
	["wild","沙滩","林海交界","jelly",198,Vector2(1758,1411),Vector2(1824,1411),550.,3,73],
	["wild","海洋","循岸听潮","tide",180,Vector2(-3110,5606),Vector2(-3034,5530),565.,4,84],
	["wild","森林","雪落枝梢","tree",234,Vector2(-4369,-781),Vector2(-4325,-768),1777.,4,147],
	["home","安澜居","灯火初上","house",156,Vector2(533,368),Vector2(739,453),1020.,3,88],
	["arena","演武场","潮汐鲸影","guard",220,Vector2(190,197),Vector2(190,197),540.,5,100]
]

var game: Node
var stage: Node
var sky: Node
var player: Node2D
var partner: Node2D
var path := ""
var frames := false
var movie := false
var index := 0
var title := CanvasLayer.new()
var badge: Panel
var always_hidden: Array[Node] = []


func _initialize() -> void:
	await process_frame
	if DisplayServer.get_name()=="headless":
		printerr("预览需要图形模式。")
		quit(1)
		return
	ui = load("res://tools/harbor_ui.gd")
	frames = "--frames" in OS.get_cmdline_user_args()
	movie = "--sound" in OS.get_cmdline_user_args()
	path = OS.get_environment("PIXEL_PREVIEW_DIR")
	if path.is_empty():
		path = "user://pixel_preview"
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path))!=OK:
		printerr("无法保存到 ",path)
		quit(1)
		return
	game = root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	game.world_seed = 19527
	var controls := root.get_node("InputConfig")
	controls.sandbox = true
	controls.sound_level = 72 if movie else 0
	stage = root.get_node("PixelStage")
	sky = root.get_node("Weather")
	title.layer = 78
	root.add_child(title)
	RenderingServer.frame_pre_draw.connect(_hide_ui)
	for i in SHOTS.size():
		await _scene(i)
		await _capture(i)
	root.get_node("Combat").set_volume(0)
	if movie:
		for tick in 10: await process_frame
	else:
		print(index if frames else SHOTS.size()," images saved in ",ProjectSettings.globalize_path(path))
	quit()


func _scene(i: int) -> void:
	var clip: Array = SHOTS[i]
	var id := "emberfox" if i in [0,4,9] else "watercat"
	var pet := PetData.make_instance(id,0,5,"renzhen")
	game._restore({"caught":[pet],"pet_index":0,"gold":270,"balls":10,"dewfruit":3,
		"equipped_weapon":"wood_bow" if i in [5,7,10] else "tide_sword" if i in [6,9] else "twin_lance","sky_minutes":clip[7]})
	if clip[0]=="home": _garden()
	if current_scene:
		current_scene.queue_free()
		await process_frame
	var target: Node = load("res://scenes/%s.tscn" % clip[0]).instantiate()
	root.add_child(target)
	current_scene = target
	stage._watch()
	if clip[0] in ["city","wild"]:
		stage.lens.zoom_step = clip[8]
		stage.lens.zoom = stage.lens.ZOOM_STEPS[clip[8]]
	player = target.get_node("Player")
	partner = target.get_node_or_null("Pet")
	game.sky.local_minutes = clip[7]
	if clip[0]=="arena":
		target.wave = 5
		target._prepare_wave()
		target._start_wave()
		player.external_aim = Vector2.RIGHT
	else:
		player.set_physics_process(false)
		player.position = clip[5]
		if clip[0]=="wild":
			target._refresh(true)
			target.set_physics_process(false)
		player._dir8(Vector2.RIGHT)
		player.show_motion("idle")
		if partner:
			partner.set_physics_process(false)
			partner.position = player.position+_pet_offset(i)
		for m in get_nodes_in_group("monsters"):
			m.set_physics_process(false)
			m._nameplate.hide()
			if i in [4,9] or m.position.distance_to(player.position)<56.:
				m.hide()
	always_hidden.clear()
	for layer in target.find_children("*","CanvasLayer",true,false):
		always_hidden.append(layer)
		layer.hide()
	_label(i)
	sky._elapsed = 60.5 if i==3 else 0.
	for tick in (2 if clip[0]=="arena" else 8):
		await process_frame


## 预览存档仅用可放置的建筑。新建家园仍是一片空地。
func _garden() -> void:
	game.home_buildings = []
	for x in [16,39,62]:
		var y := 10 if x==39 else 14
		game.home_buildings.append({"id":"house","gx":x,"gy":y,"style":[16,39,62].find(x)})
		for s: int in [-1,1]:
			game.home_buildings.append({"id":"tree","gx":x+s*7,"gy":y+1})
			for j in range(3,8):
				game.home_buildings.append({"id":"fence","gx":x+s*j,"gy":y+5})
				if j%2==1: game.home_buildings.append({"id":"flower","gx":x+s*j,"gy":y+4})
	for side: int in [-1,1]:
		for row in [23,31]:
			for j in 14:
				var x := 39+side*(9+j)
				game.home_buildings.append({"id":"fence","gx":x,"gy":row+4})
				for y in range(row,row+3):
					var crop := "ripe" if (side<0)==(row==23) else "growing"
					game.home_buildings.append({"id":"farm","crop":crop,"gx":x,"gy":y})
			for j in [5,11]:
				game.home_buildings.append({"id":"tree","gx":39+side*(21+j),"gy":row+4})
		for j in range(6):
			game.home_buildings.append({"id":"flower","gx":39+side*(3+j),"gy":36+j%2})


func _hide_ui() -> void:
	sky._badge.hide()
	if stage.zone=="city" and is_instance_valid(stage._frame):
		for label in stage._frame.find_children("*","Label",true,false): label.hide()
	for node in always_hidden:
		if is_instance_valid(node):
			node.hide()


func _label(i: int) -> void:
	if badge:
		badge.queue_free()
	var clip: Array = SHOTS[i]
	badge = ui.card(title,Rect2(13,13,168,30),Color("102730e8"),Color("bf9b62"))
	var id: String = clip[3]
	var icon := Art.portrait(id) if id in ["jelly","watercat"] else Art.equipment_icon(id)
	ui.icon(badge,Rect2(7,4,22,22),icon)
	ui.label(badge,Rect2(33,0,54,30),clip[1],11,ui.GOLD)
	ui.rect(badge,Rect2(85,8,1,14),Color("937855"))
	ui.label(badge,Rect2(90,0,73,30),clip[2],12,ui.TEXT,HORIZONTAL_ALIGNMENT_CENTER)


func _pet_offset(i: int) -> Vector2:
	return Vector2(30,-20) if i==2 else Vector2(-44,17)


## 按加速、匀速、制动三段计算位移，避免演示在同一段路上忽快忽慢。
func _run_progress(seconds: float, distance: float) -> float:
	if distance<.1: return 0.
	var top: float = player.speed
	var up: float = player.ACCEL_SECONDS
	var down: float = player.BRAKE_SECONDS
	var cruise := maxf(0.,distance/top-(up+down)*.5)
	var t := clampf(seconds,0.,up+cruise+down)
	var ramp := minf(t,up)
	var braking := maxf(0.,t-up-cruise)
	return clampf((ramp*ramp/(up*2.)+maxf(0.,t-up)-braking*braking/(down*2.))*top/distance,0.,1.)


func _capture(i: int) -> void:
	var clip: Array = SHOTS[i]
	var steps: int = clip[4]
	var start: Vector2 = clip[5]
	var goal: Vector2 = clip[6]
	var previous := start
	if movie:
		print("CAPTURE ",i+1," ",Engine.get_frames_drawn()," ",steps)
	for frame in steps:
		var t := float(frame)/(steps-1)
		badge.modulate.a = 1.-smoothstep(.57,.78,t)
		var q := smoothstep(.11,.89,t)
		if clip[0]!="arena":
			if i==10: q = _run_progress((frame-17)/60.,start.distance_to(goal))
			var here := start.lerp(goal,q)
			if clip[0]=="wild" and not current_scene.land.can_stand(here+Vector2(0,8)):
				printerr("镜头路径进入外海 ",i+1," ",here)
				quit(1)
				return
			if i==0 and frame in [56,158]:
				stage.lens.turn(1 if frame==56 else -1)
			match i:
				2: game.sky.local_minutes = lerpf(895.,956.,q)
				9: game.sky.local_minutes = lerpf(1780.,2300.,q)
				10: game.sky.local_minutes = lerpf(1020.,1210.,q)
			var moving := here.distance_to(previous)>.08
			var move := start.direction_to(goal) if moving else Vector2.ZERO
			if moving:
				player._dir8(move)
			player.position = here
			var clip_id: String = player.stride.step(1./60., move, false)
			player.anim.speed_scale = Art.Stride.rate(clip_id,(here-previous)*60.,move)
			player.show_motion(clip_id)
			previous = here
			if partner:
				partner.position = start.lerp(goal,smoothstep(.17,.96,t))+_pet_offset(i)
		else:
			if is_instance_valid(current_scene.whale):
				var to := player.position.direction_to(current_scene.whale.position)
				player.external_aim = to
				if frame in [11,36,61,86,170,195]:
					player._attack_at(to)
				if frame==111:
					player._use_skill(to)
				if frame==148:
					player.try_dash(Vector2.DOWN)
		if frame==clip[9] and not frames and not movie:
			title.hide()
		await process_frame
		if not movie and (frame==clip[9] or (frames and frame%2==0)):
			await RenderingServer.frame_post_draw
			var im := root.get_texture().get_image()
			if frame==clip[9] and not frames:
				_save(im,"%02d-%s.png" % [i+1,clip[0]])
			if frames and frame%2==0:
				_save(im,"frame%04d.png" % index)
				index+=1
		title.show()
		if not movie and not frames and frame>=clip[9] and i!=0:
			break
	print(i+1," ",clip[1]," ",index)


func _save(im: Image, file: String) -> void:
	if im.save_png(path.path_join(file))!=OK:
		printerr("预览帧保存失败 ",file)
		quit(1)
