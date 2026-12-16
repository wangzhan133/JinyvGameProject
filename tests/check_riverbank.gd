extends SceneTree
## 野外区块、实际寻路、刷怪、栖息地、探索及存档。只使用内存进度。
const Land := preload("res://tools/world/land.gd")
const WindowGrid := preload("res://tools/world/surface_window.gd")
var gs: Node
var bad := 0
var checks := 0


func _check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		bad += 1
		printerr("[FAIL] ",title)


func _initialize() -> void:
	await process_frame
	gs = root.get_node("GameState")
	gs.guest_inventory = true
	gs.sandbox = true
	root.get_node("Combat").set_volume(0)
	_save()
	_distribution()
	_streaming()
	await _map_test()
	print("[check_riverbank] %d / %d %s" % [checks-bad,checks,"FAIL" if bad else "PASS"])
	quit(int(bad>0))


func _save() -> void:
	gs._restore({"caught":[],"version":7,"equipped_weapon":"tide_sword","gold":35})
	var id: int = gs.world_seed
	_check(id>0 and gs.gold==35 and gs.equipped_weapon=="tide_sword","旧档补种子，不改装备和进度")
	var copy: Dictionary = JSON.parse_string(JSON.stringify(gs._snapshot()))
	gs.world_seed = 99
	gs._restore(copy)
	_check(gs.world_seed==id,"读档生成相同大陆")
	_check(not ResourceLoader.exists("res://scenes/plain.tscn") and not ResourceLoader.exists("res://scenes/forest.tscn"),"旧地图完全移除")


func _distribution() -> void:
	_check(Land.key(Vector2(-.01,256))==Vector2i(-1,1) and Land.key(Vector2(-256,-256.1))==Vector2i(-1,-2),"负坐标向下取整")
	var cover := {}
	var figures := {}
	var solids := 0
	var total := 0
	for k in [1, 13, 19527, 61789, 0x7fffffff]:
		var land := Land.new(k)
		var all := {}
		var valid := true
		var bridge := true
		var replica := Land.new(k)
		for y in range(-28,29):
			for x in range(-28,29):
				var pos := Vector2(x,y)*160.
				var which := land.biome_at(pos)
				cover[which] = cover.get(which,0)+1
				all[which] = true
				if x%3 or y%3: continue
				var chunk := Vector2i(x,y)
				var info := land.encounter(chunk)
				if not info.is_empty():
					valid = valid and land.habitat(info.at,info.kind) and land.open_at(info.at)
					figures[info.kind] = true
				var items := land.props(chunk)
				for obj in items:
					solids += int(obj.solid)
					total += 1
					valid = valid and Land.key(obj.at)==chunk and not Land.BRIDGE_RECT.has_point(obj.at)
				valid = valid and info==replica.encounter(chunk) and items==replica.props(chunk)
		for x in range(-334,-182):
			bridge = bridge and land.biome_at(Vector2(x,0))==Land.BRIDGE
		_check(bridge and land.biome_at(Vector2.ZERO)==Land.PLAIN,"起点草地与畅通木桥 %s" % k)
		_check(all.size()>=7 and Land.OCEAN in all and Land.JUNGLE in all and Land.DESERT in all,"七种自然区域 %s" % k)
		_check(valid,"同种子区块与精灵一致且遵守栖息地 %s" % k)
	_check(figures.size()==7,"所有精灵均可收集")
	_check(solids<total*.4,"高大植物留出通道")
	_check(Land.new(9).surface_chunk(Vector2i.ZERO).get_data()!=Land.new(10).surface_chunk(Vector2i.ZERO).get_data(),"不同种子生成不同地貌")
	print("distribution ",cover," trees ",solids," / ",total)


func _streaming() -> void:
	var land := Land.new(81155)
	var window := WindowGrid.new(land)
	var lens := preload("res://tools/pixel/lens.gd").new()
	for zoom in lens.ZOOM_STEPS:
		var correct := true
		for center in [Vector2(-513,-256),Vector2(-2305,18),Vector2(13262,48882),Vector2(-93215,-60640),Vector2(0,0)]:
			window.project(center,zoom)
			lens.zoom=zoom
			for angle in 16:
				lens.bearing=angle*TAU/16.
				lens.aim(center,0.)
				for uv in [Vector2.ZERO,Vector2(640,0),Vector2(640,360),Vector2(0,360),Vector2(320,180)]:
					var p := (lens.unproject(uv)/8.).round()*8.
					var corner := lens.unproject(uv)
					correct = correct and window.covers(corner-Vector2.ONE*WindowGrid.DRAIN_RADIUS) \
						and window.covers(corner+Vector2.ONE*WindowGrid.DRAIN_RADIUS)
					var truth := land.climate(p.x,p.y)
					var value := window.read(p)
					correct = correct and absf(truth.r-value.r)<.004 and absf(truth.g-value.g)<.004 and absf(truth.b-value.b)<.004
		_check(correct and window.slots.size()<=81,"转向及跨页无失效格点 %.3f" % zoom)


func _map_test() -> void:
	gs._restore({"caught":[],"balls":4,"gold":0,"hunts_unlocked":true,"world_seed":19527,
		"home_buildings":[{"id":"farm","gx":5,"gy":5,"crop":"growing"}]})
	gs.sandbox = false
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	await physics_frame
	var field := current_scene
	var player := field.get_node("Player") as Node2D
	player.set_physics_process(false)
	var start := get_nodes_in_group("monsters")
	_check(field.chunks.size()==25 and field.monsters_left==start.size(),"出城加载周边区块")
	var shore := {}
	for m in start:
		m.set_physics_process(false)
		if m.type_index in [Land.JELLY,Land.CRAB]:
			shore[m.type_index]=true
			var safe := true
			m._chase_player()
			for cell in m.path:
				var p := Vector2(cell*16)+Vector2(8,8)
				safe = safe and field.land.habitat(p,m.type_index)
			for j in 12:
				m.knockback(Vector2.from_angle(j*TAU/12.),34.)
				safe = safe and field.land.habitat(m.position,m.type_index)
			_check(safe,"巡逻、击退不让水母和沙蟹越过岸线")
	_check(shore.size()==2,"渡口附近能取得两种制作材料")
	var tx := Vector2i(-1,-1)
	var old: Node = field.chunks[tx].body
	player.position=Vector2(-16,-17)
	field._refresh()
	_check(field.chunks[tx].body==old,"跨边只换新增区块")
	for i in range(36):
		player.position=Vector2(5833*i+111,-997*i-82)
		field._refresh()
		await process_frame
		for m in get_nodes_in_group("monsters"):
			m.set_physics_process(false)
		_check(field.chunks.size()==25 and field.monsters_left==get_nodes_in_group("monsters").size() and field.land._chunks.size()<=121,"远行活跃内存上界 %d"%i)
	_check(gs.gold==0 and field.progress==0 and gs.home_buildings.front().crop=="growing","卸载不结算奖励、作物或追猎")
	player.position=Vector2.ZERO
	field._refresh()
	await process_frame
	var mobs := get_nodes_in_group("monsters")
	_check(mobs.size()==start.size(),"离开再回到原位恢复未清理遭遇")
	for i in 6:
		mobs[i].retire()
	_check(field.completed==1 and gs.gold==4 and gs.home_buildings.front().crop=="ripe" and not field.hunt_name.is_empty(),"无限地图六次探索结算、解锁追猎")
	var remaining: int = field.monsters_left
	player.position=Vector2(-3352,945)
	field._refresh()
	player.position=Vector2.ZERO
	field._refresh()
	await process_frame
	_check(field.monsters_left==remaining and field.progress==0 and gs.gold==4,"本次出城内已击败的精灵不重刷")
	for kind in [Land.JELLY,Land.CRAB]:
		field.hunt_name="追猎"
		field._hunt_type=kind
		field._start_hunt()
		var elite: Node = field._quarry
		_check(is_instance_valid(elite) and elite.is_hunt and field.land.habitat(elite.position,kind),"精英施加同一栖息地限制")
		if is_instance_valid(elite): elite.retire()
	_check(gs.gold==4 and field.progress==0,"追猎不会额外结算探索奖励")
	gs.sandbox=true
	_roaming(field,player)


func _roaming(field: Node,player: Node2D) -> void:
	# 过区块边缘时，出生区块先离开活动范围，追上来的精灵仍在玩家身边。
	for k in field.chunks:
		var mob: Node2D = field.chunks[k].mob
		if not is_instance_valid(mob) or mob.type_index in field.RARE: continue
		mob.set_physics_process(false)
		var return_to := player.position
		var center: Vector2i = k+Vector2i(3,0)
		player.position = Vector2(center*Land.CHUNK)+Vector2(12,12)
		mob.position = player.position+Vector2(34,0)
		field._refresh()
		_check(not field.chunks.has(k) and field._roaming.get(k)==mob and not mob.is_queued_for_deletion(),"越界追逐保持同一精灵")
		player.position = return_to
		field._refresh()
		_check(not field._roaming.has(k) and field.chunks[k].mob==mob,"原区块恢复时不重复刷怪")
		player.position = Vector2(center*Land.CHUNK)+Vector2(12,12)
		field._refresh()
		mob.retire()
		_check(not field._roaming.has(k) and field.resolved.has(k) and field.progress==1,"在原区块外击败只结算一次")
		player.position = return_to
		field._refresh()
		_check(field.chunks[k].mob==null,"回到出生区块不再生成")
		return
	_check(false,"存在可跨区移动的精灵")
