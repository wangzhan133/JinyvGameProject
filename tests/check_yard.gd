extends SceneTree
## 家园存档、建造事务和按行渲染。图形模式还会检查正面、倒影、阴影三个批次。
const Yard := preload("res://tools/world/yard.gd")
const LEGACY := [{"id":"house","gx":9,"gy":8},{"id":"farm","gx":12,"gy":8,"crop":"growing"},
	{"id":"tree","gx":38,"gy":20}]
var game: Node
var stage: Node
var home: Node
var checks := 0
var failures := 0


func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		printerr("[FAIL] ",label)
		failures += 1


func _initialize() -> void:
	await process_frame
	game = root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	root.get_node("Combat").set_volume(0)
	stage = root.get_node("PixelStage")
	_validation()
	await _load_yard(LEGACY.duplicate(true))
	_rejected_save()
	await _cycle()
	await _filled()
	print("[check_yard] %d / %d %s (%s)" % [checks-failures,checks,"FAIL" if failures else "PASS",DisplayServer.get_name()])
	quit(1 if failures else 0)


func _validation() -> void:
	_check(game._valid_save({"caught":[]}),"无家园的旧档")
	_check(game._valid_save({"caught":[],"version":7,"home_buildings":LEGACY}),"兼容旧房屋旁紧邻的作物")
	_check(not game._valid_save({"caught":[],"home_buildings":{}}),"建筑表必须是数组")
	for invalid in [null,[],{},{"id":"farm","gy":3},{"id":"unknown","gx":1,"gy":2},
			{"id":"tree","gx":1,"gy":2,"crop":"ripe"},{"id":"farm","gx":1,"gy":2,"crop":[]},
			{"id":"farm","gx":1,"gy":2,"crop":"unknown"},{"id":"farm","gx":1,"gy":0},
			{"id":"house","gx":79,"gy":1},{"id":"tree","gx":1,"gy":41},
			{"id":"farm","gx":2.5,"gy":2},{"id":"farm","gx":3,"gy":"2"},
			{"id":"farm","gx":4294967297,"gy":1},{"id":"tree","gx":1,"gy":INF}]:
		_check(not game._valid_save({"caught":[],"home_buildings":[invalid]}),"拒绝损坏的建筑 "+str(invalid))
	_check(not game._valid_save({"caught":[],"home_buildings":[LEGACY[0],LEGACY[0]]}),"拒绝重复锚点")


func _load_yard(entries: Array) -> void:
	var data = JSON.parse_string(JSON.stringify({"caught":[],"version":7,"gold":100,"home_buildings":entries}))
	_check(game._valid_save(data),"读取 JSON 后的家园格位")
	game._restore(data)
	change_scene_to_file("res://scenes/home.tscn")
	await scene_changed
	home = current_scene
	home._player.set_physics_process(false)
	await _settle()
	_check(home._occupied.size()==entries.size(),"读档后锚点数量正确")


func _settle() -> void:
	await process_frame
	await process_frame
	if stage._scenery:
		_check(stage._scenery._dirty_rows.is_empty(),"已处理本轮变化的地块")


func _rejected_save() -> void:
	var before: Array = game.home_buildings.duplicate(true)
	home._select(4)
	# 阻止文件写入，模拟存档不可用。先开启保护，再解除测试模式。
	var blocked: bool = game._save_blocked
	game._save_blocked = true
	game.sandbox = false
	game.guest_inventory = false
	home._place(Vector2i(78,40))
	home._remove(Vector2i(9,8))
	game.sandbox = true
	game.guest_inventory = true
	game._save_blocked = blocked
	_check(game.home_buildings==before,"放置和移除保存失败时保留原数据与次序")
	_check(not home._occupied.has(Vector2i(78,40)) and home._occupied.has(Vector2i(9,8)),"未保存的变更不留残影")


func _row(cell: Vector2i, count: int, house := false) -> void:
	if not stage._scenery: return
	var depth := roundi(stage.lens.project(Yard.center(cell)).y) + (18 if house else 0)
	var batch: Dictionary = stage._scenery._yard_batches.get(depth,{})
	_check(not batch.is_empty() and batch.layers.size()==3 and batch.layers.all(
		func(plane): return plane.multimesh.visible_instance_count==count),"各层显示数量一致 "+str(cell))
	if house:
		_check(not batch.is_empty() and batch.lamps.size()==count*2,"院落的两盏灯随房屋增减")


func _cycle() -> void:
	var cottage := Vector2i(9,8)
	var plot := Vector2i(12,8)
	var remote := Vector2i(78,40)
	_row(cottage,1,true)
	_row(plot,1)
	home._remove(plot)
	_check(home._is_plot(plot) and home._occupied.has(cottage),"优先命中作物，保护未收获的田")
	home._place(remote)
	home._tend(remote)
	await _settle()
	_row(remote,1)
	_check(home._occupied[remote].get_meta("yard_item")=="growing","扩建区可播种")
	_check(game.complete_outing(0,0,"")==2,"旧田和新田一起成熟")
	home.refresh_farms()
	await _settle()
	_check(home._occupied[plot].get_meta("yard_item")=="ripe" and home._occupied[remote].get_meta("yard_item")=="ripe","成熟后两行同步更新")
	_check(game.harvest_all()==2 and game.dewfruit==2,"批量收果")
	home.refresh_farms()
	await _settle()
	_check(home._occupied[remote].get_meta("yard_item")=="farm","收获后恢复空田")
	home._remove(plot)
	home._remove(remote)
	await _settle()
	_row(plot,0)
	_row(remote,0)
	_row(cottage,1,true)
	_check(home._occupied.has(cottage) and not home._is_plot(plot),"移除旧档重叠农田时保留院落")
	home._remove(cottage)
	await _settle()
	_row(cottage,0,true)
	_check(game.home_buildings.size()==1 and game.home_buildings.front().id=="tree","删除院落后其它行不受影响")


func _filled() -> void:
	var entries := []
	for y in range(Yard.LAND.position.y,Yard.LAND.end.y):
		for x in range(Yard.LAND.position.x,Yard.LAND.end.x):
			entries.append({"id":"farm","gx":x,"gy":y})
	await _load_yard(entries)
	_check(game._valid_save(JSON.parse_string(JSON.stringify(game._snapshot()))),"满场家园可保存并重新读取")
	if stage._scenery:
		_check(stage._scenery._yard_batches.size()==Yard.LAND.size.y,"满场农田每行仅一组批次")
		for y in range(Yard.LAND.position.y,Yard.LAND.end.y):
			_row(Vector2i(1,y),Yard.LAND.size.x)
	home._select(4)
	home._remove(Vector2i(66,27))
	await _settle()
	_row(Vector2i(66,27),Yard.LAND.size.x-1)
	_row(Vector2i(66,28),Yard.LAND.size.x)
	_check(home._occupied.size()==Yard.LAND.get_area()-1,"满场建造时按格移除")
