extends SceneTree
## 主机和客机各有自己的藏品，两人能先后进园、会合、分别回城。
var lan: Node
var gs: Node
var role: String
var errors := 0
var count := 0


func _initialize() -> void:
	await process_frame
	var params := OS.get_cmdline_user_args()
	if params.size()!=2 or not params[0] in ["host","guest"]:
		quit(2)
		return
	role=params[0]
	var port := int(params[1])
	lan=root.get_node("Lan")
	gs=root.get_node("GameState")
	gs.sandbox=true
	gs.guest_inventory=true
	root.get_node("InputConfig").sandbox=true
	root.get_node("InputConfig").reset_defaults()
	root.get_node("Music").set_volume(0)
	root.get_node("Combat").set_volume(0)
	var own := PetData.make_instance("watercat" if role=="host" else "treant",1,17,"renzhen")
	var stored := []
	count=4 if role=="host" else 8
	for i in count:
		stored.append(PetData.make_instance("rock" if role=="host" else "emberfox",0,4+i,"renzhen"))
	gs._restore({"caught":[own],"pet_index":0,"storage":stored,"world_seed":19527,"sky_minutes":600.})
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	await process_frame
	if role=="host": lan.host("园主",port)
	else: lan.join("客人","127.0.0.1",port)
	await _until(func(): return _together("city"),"两人在主城")
	if role=="host":
		await _until(func(): return lan.rooms.has("garden") and lan.rooms.garden.heroes.size()==1,"客机先去花园")
		_check(lan.at_port() and lan.rooms.garden.scene._visiting==false,"后台花园暂停房主名册")
		current_scene._do_action("garden",{})
	else:
		current_scene._do_action("garden",{})
	await _until(func(): return _together("garden"),"两人在花园")
	await _local()
	if role=="host":
		await _until(func(): return lan.world.pets.values().any(func(p):return p.instance.get("family_id")=="emberfox"),"客机在园中更换出战伙伴")
		current_scene._leave()
		await _until(func():return lan.at_port() and lan.world and lan.world.heroes.size()==1,"房主单独回城")
		_check(lan.rooms.has("garden") and not lan.rooms.garden.scene._visiting,"客机留园时关闭房主本地展示")
		await create_timer(.7).timeout
		current_scene._do_action("garden",{})
	else:
		current_scene._book.open()
		current_scene._book._transfer()
		current_scene._book._escape()
		gs.select_pet(1)
		count-=1
		await _until(func():return lan.zone=="garden" and lan.locations.get(1)=="city" and lan.world.heroes.size()==1,"房主离开不影响客机观赏")
	await _until(func():return _together("garden"),"房主重新加入")
	await _local()
	if role=="host":
		await _until(func():return lan.world.heroes.size()==1 and lan.rooms.has("city"),"队友独立回城")
	current_scene._leave()
	await _until(func():return _together("city"),"两人回城")
	_check(gs.storage.size()==count and not gs.bag_open and not paused,"各自名册与面板状态保留")
	await create_timer(.8 if role=="host" else .3).timeout
	lan.leave()
	await process_frame
	await process_frame
	print("[check_lan_garden %s] %s"%[role,"PASS" if errors==0 else "FAIL"])
	quit(int(errors>0))


func _local() -> void:
	for n in 4: await physics_frame
	_check(not lan.in_field() and current_scene.get_node("Player").peaceful,"花园为和平地图")
	_check(not lan._valid_route("garden","wild"),"不直接切换战斗地图")
	_check(current_scene._visiting and current_scene._herd.get_child_count()==gs.storage.size()+gs.caught.size()-1,
		"本地精灵全部出现且无重复")
	_check(lan.world.heroes.size()==2 and lan.world.pets.size()==2,"队友和各自的出战精灵可见")
	current_scene._book.open()
	var actual: Array=current_scene._book._rows
	_check(not paused and gs.active_panel==current_scene._book and actual.size()==gs.storage.size()+gs.caught.size(),"查看名册不暂停队友")
	_check(actual[0].pet.family_id==("rock" if role=="host" else "emberfox"),"寄养内容不串档")
	current_scene._book._escape()


func _together(area: String) -> bool:
	return lan.active and lan.zone==area and lan.world!=null and lan.world.heroes.size()==2


func _check(ok: bool, title: String) -> void:
	if ok: print("[OK] ",title)
	else:
		errors+=1
		printerr("[FAIL] ",title)


func _until(predicate: Callable,title: String) -> void:
	var end := Time.get_ticks_msec()+18000
	while not predicate.call():
		if Time.get_ticks_msec()>end:
			_check(false,"超时 "+title)
			quit(1)
			await process_frame
			return
		await process_frame
	_check(true,title)
