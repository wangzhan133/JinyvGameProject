extends SceneTree
## 真实北门、告示、仓库、捕捉、镜头和出园往返，全部使用隔离内存档。
const Capital := preload("res://tools/capital.gd")
const Park := preload("res://tools/world/garden.gd")
const Ground := preload("res://tools/pixel/ground.gd")
const Walk := preload("res://tools/world/garden_walk.gd")
const Halls := preload("res://tools/pixel/halls.gd")
var game: Node
var stage: Node
var checks := 0
var failures := 0
var graphics := false


func _initialize() -> void:
	await process_frame
	game=root.get_node("GameState")
	stage=root.get_node("PixelStage")
	game.sandbox=true
	game.guest_inventory=true
	root.get_node("InputConfig").sandbox=true
	root.get_node("InputConfig").reset_defaults()
	root.get_node("Music").set_volume(0)
	root.get_node("Combat").set_volume(0)
	graphics=DisplayServer.get_name()!="headless"
	_paths()
	game._restore({"world_seed":19527,"caught":[],"storage":[],"sky_minutes":570.})
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await _settle()
	await _empty()
	await _members()
	await _boards()
	await _large()
	print("[check_garden] %d / %d %s (%s)"%[checks-failures,checks,"FAIL" if failures else "PASS",DisplayServer.get_name()])
	quit(int(failures>0))


func _check(ok: bool,label: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("[FAIL] ",label)


func _key(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.physical_keycode=code
		event.keycode=code
		event.pressed=down
		root.push_input(event,true)


func _click(at: Vector2) -> void:
	for down in [true,false]:
		var event := InputEventMouseButton.new()
		event.position=at
		event.button_index=MOUSE_BUTTON_LEFT
		event.pressed=down
		root.push_input(event,true)


func _settle() -> void:
	for k in 3: await process_frame
	if graphics: await RenderingServer.frame_post_draw


func _zone(area: String) -> void:
	for k in 22:
		await process_frame
		if current_scene and stage.zone==area: break
	_check(current_scene!=null and stage.zone==area,"进入"+area)
	if not current_scene or stage.zone!=area:
		quit(1)
		return
	for j in 2: await physics_frame
	await _settle()


func _paths() -> void:
	var places := Park.places(215)
	var clear := places.size()==215
	var moved := 0
	var paused_once := 0
	for i in places.size():
		var route := Walk.new()
		route.setup(places[i],"emberfox",i,41.)
		var p := places[i]
		var travelled := 0.
		var rested := false
		for k in 156:
			var last := p
			p=route.step(p,.10)
			travelled+=p.distance_to(last)
			if k%8==0: clear=clear and Park.can_roam(p,6.)
			if route.rest>0.: rested=true
		if travelled>31.: moved+=1
		if rested: paused_once+=1
	_check(clear,"活动点和路线避开莲池、告示和树根")
	_check(moved==places.size(),"所有个体走动 %d"%moved)
	_check(paused_once==places.size(),"个体独立停下休息 %d"%paused_once)


func _empty() -> void:
	var city := current_scene
	var player := city.get_node("Player")
	var old_lens = stage.lens
	old_lens.zoom_step=4
	old_lens.step_zoom(1.)
	old_lens.turn(1)
	old_lens.aim(player.position,1.)
	var view: float = old_lens.bearing
	var step: int = old_lens.zoom_step
	player.position=Capital.REGISTER.at-Capital.FEET
	_key(KEY_F)
	var board := city.get_node("GardenBook")
	_check(game.active_panel==board and paused and board._rows.is_empty(),"北门空名册")
	_key(KEY_ESCAPE)
	_check(not game.bag_open and not paused,"关闭空名册")
	await _settle()
	_click(stage.lens.project(Capital.BOARD)-Vector2(0,40)*stage.lens.zoom)
	_check(game.active_panel==board,"鼠标点击城内告示")
	_key(KEY_ESCAPE)
	player.position=Capital.GARDEN.at-Capital.FEET
	_key(KEY_F)
	await _zone("garden")
	_check(current_scene._herd.get_child_count()==0 and not current_scene.get_node("Pet").visible,"空档入园无伪造精灵")
	_check(current_scene.get_node("Player").peaceful and get_nodes_in_group("monsters").is_empty(),"园内无战斗")
	_check(stage.lens!=old_lens and stage.lens.room_size==Vector2.ZERO,"独立可旋转镜头")
	var ground: Ground=stage._ground if graphics else Ground.new("garden",current_scene)
	for pond: Vector4 in Park.PONDS:
		_check(ground.wet(Vector2(pond.x,pond.y),.10,0.),"低水位保留莲池")
	var hero: CharacterBody2D=current_scene.get_node("Player")
	_check(hero.test_move(Transform2D(0.,Vector2(320,622)),Vector2.UP*148.),"玩家不能穿过莲池")
	_check(ground.foot_material(Park.CENTER,.5,0.,0.)=="stone" and ground.foot_material(Park.SPAWN,.5,0.,0.)=="dirt","中心石坪和园路脚步")
	_check(root.get_node("Weather").visible and root.get_node("Music")._song in root.get_node("Music").OUTSIDE,"昼夜和休闲配乐")
	_key(KEY_X)
	stage.lens.aim(hero.position,1.)
	hero.position=Park.GATE-Park.FEET-Vector2(0,25)
	_key(KEY_F)
	await _zone("city")
	_check(is_equal_approx(stage.lens.bearing,view) and stage.lens.zoom_step==step,"出园恢复原镜头")
	var exit_pos: Vector2=current_scene.get_node("Player").position
	_check(current_scene._nearest(exit_pos).is_empty() and exit_pos.distance_to(Capital.GARDEN.at)<80.,"回北门安全位置")


func _members() -> void:
	var family := ["watercat","emberfox","grass","rock","treant","jelly","sandcrab"]
	var animals := []
	for i in 21:
		var pet := PetData.make_instance(family[i%7],i/7,[6,16,28][i/7],"renzhen")
		pet.exp=i*2
		animals.append(pet)
	game._restore({"caught":animals.slice(0,6),"storage":animals.slice(6),"pet_index":1,"world_seed":19527})
	var duplicate := PetData.make_instance("watercat",0,6,"renzhen")
	_check(game.catch_pet("watercat",duplicate) and is_same(game.storage.back(),duplicate),"满包捕捉直接寄养")
	var old := JSON.stringify([game.caught,game.storage,game.pet_index])
	var city := current_scene
	city.get_node("Player").position=Capital.REGISTER.at-Capital.FEET
	_key(KEY_F)
	var sign := city.get_node("GardenBook")
	_check(sign._rows.size()==22,"两份来源共用一份名册")
	sign._tab(1)
	_check(sign._rows.size()==16,"寄养筛选")
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_4)
	_check(is_same(sign._rows[sign._cursor].pet,duplicate),"重复精灵按个体定位")
	sign._transfer()
	_check(game.storage.size()==16 and game.caught.size()==6,"满包不能取回")
	_key(KEY_ENTER)
	await _zone("garden")
	_check(current_scene._herd.get_child_count()==21 and current_scene.get_node("Pet").visible,"所有个体出现，出战只算一次")
	var watched: Node2D=current_scene._watching
	_check(is_instance_valid(watched) and is_same(watched.instance,duplicate),"由城内告示找到同名个体")
	var original: Vector2=watched.position
	for k in 20: await physics_frame
	_check(watched.position.distance_to(original)>1.,"入园可见精灵在散步")
	_check(stage.lens.focus.distance_to(watched.position+Park.FEET)<8.,"观察相机跟随")
	_check(current_scene._halo.visible and stage.lens.zoom_step>=6,"观赏时拉近并标记选中个体")
	_key(KEY_F)
	await _settle()
	_check(not current_scene._watching and stage.lens.zoom_step==2,"结束观赏恢复镜头")
	_check(old==JSON.stringify([game.caught,game.storage,game.pet_index]),"观赏不更改属性或收藏")
	if graphics:
		var scenery = stage._scenery
		var halls: Halls = scenery._halls
		var views := {}
		for turn in 4:
			await _settle()
			var img := halls.get_texture().get_image()
			for n in 2:
				var rect := img.get_region(Rect2i(Vector2i(Halls.SLOT.x*n,0),Halls.SLOT)).get_used_rect()
				_check(rect.has_area() and Rect2i(Vector2i.ONE,Halls.SLOT-Vector2i(2,2)).encloses(rect),"门楼及告示四面完整")
			views[hash(img.get_data())]=true
			_key(KEY_Z)
			stage.lens.aim(Park.CENTER,1.)
		_check(views.size()==4,"门楼与告示支持四面转动")
		_check(scenery.lights.size()>=4,"园内灯位")
	_key(KEY_M)
	await _zone("city")

func _boards() -> void:
	current_scene._do_action("pc",{})
	var storage := current_scene.get_node("PcUI")
	_check(storage._panel.visible,"原仓库入口")
	var old : Dictionary=game.caught[0]
	var active: Dictionary=game.pet_inst
	storage._store(game.pet_index)
	_check(game.caught.size()==6,"不寄养正在出战的伙伴")
	storage._store(0)
	_check(is_same(game.storage.back(),old) and is_same(game.caught[game.pet_index],active),"寄养不换错伙伴")
	storage._visit()
	await _zone("garden")
	var visitor := current_scene
	var board := visitor.get_node("GardenBook")
	visitor.get_node("Player").position=Park.BOARD+Vector2(0,26)-Park.FEET
	await _settle()
	_click(stage.lens.project(Park.BOARD)-Vector2(0,38)*stage.lens.zoom)
	_check(game.active_panel==board,"鼠标点击园内告示")
	_key(KEY_ESCAPE)
	var prior: Node2D=visitor._resident(old)
	var other: Node2D=visitor._resident(game.storage[0])
	_key(KEY_F)
	_check(game.active_panel==board and board._rows.size()==22,"出口旁的告示")
	board._tab(2)
	_check(board._rows.size()==5 and board._rows[0].active,"随身和出战状态")
	board._transfer()
	_check(game.caught.size()==5,"名册不允许寄养出战伙伴")
	board._tab(1)
	board._select(16)
	board._transfer()
	_check(game.caught.size()==6 and is_same(game.caught.back(),old) and board._rows.size()==16,"取回指定精灵并刷新")
	_key(KEY_ESCAPE)
	for j in 3: await physics_frame
	var who: Node2D=visitor._resident(old)
	_check(is_instance_valid(who),"取回时不丢失园中个体")
	_check(who==prior and visitor._resident(game.storage[0])==other,"寄养与取回不重置其他精灵或散步路线")
	visitor.get_node("Player").position=who.position+Vector2(0,20)
	await _settle()
	var at := who.position+Park.FEET
	_click(stage.lens.project(at)-Vector2(0,9))
	_check(game.active_panel==board and is_same(board._rows[board._cursor].pet,old),"点击精灵查看本人")
	if game.bag_open: _key(KEY_ESCAPE)
	game.select_pet(5)
	for j in 3: await physics_frame
	_check(is_same(visitor.get_node("Pet").instance,old) and visitor._herd.get_child_count()==21,"出战切换后不重不漏")
	game.release_pet(0)
	for j in 3: await physics_frame
	_check(not visitor._resident(active) and visitor._herd.get_child_count()==20,"放生后移除对应精灵")
	_key(KEY_M)
	await _zone("city")
	var state: Dictionary=JSON.parse_string(JSON.stringify(game._snapshot()))
	_check(not state.has("garden") and not state.has("garden_watch"),"无重复花园存档")
	game._restore(state)
	current_scene._guide.open("guide")
	current_scene._guide._visit("garden")
	await _zone("garden")
	_check(current_scene._herd.get_child_count()==20 and current_scene.get_node("Pet").visible,"读档后通过指南进园")
	_key(KEY_M)
	await _zone("city")


func _large() -> void:
	var saved := []
	for n in 128: saved.append(PetData.make_instance("grass",0,6,"renzhen"))
	game._restore({"caught":[],"storage":saved,"world_seed":19527})
	current_scene._do_action("garden",{})
	await _zone("garden")
	_check(current_scene._herd.get_child_count()==128,"全部寄养精灵入园，不受页数限制")
	current_scene._book.open(saved.back())
	_check(current_scene._book._cursor==127,"最后一只同名个体可以定位")
	_key(KEY_ESCAPE)
	_key(KEY_M)
	await _zone("city")
	_check(not paused and not game.bag_open and not stage._frame.has_node("Residents"),"退出清理界面和散步节点")
