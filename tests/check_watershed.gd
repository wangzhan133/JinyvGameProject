extends SceneTree
## 真正走一次海岸碰撞，然后在实际离屏渲染结果上测水岸到雨洼外缘的最短距离。
const Land := preload("res://tools/world/land.gd")
const Ground := preload("res://tools/pixel/ground.gd")
const FEET := Vector2(0,8)
var checks := 0
var failed := 0
var field: Node
var hero: Node2D
var stage: Node


func _check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("[FAIL] ",title)


func _initialize() -> void:
	await process_frame
	var gs := root.get_node("GameState")
	gs.sandbox = true
	gs.guest_inventory = true
	gs.world_seed = 19527
	gs.sky.local_minutes = 900.
	root.get_node("Combat").set_volume(0)
	stage = root.get_node("PixelStage")
	change_scene_to_file("res://scenes/wild.tscn")
	await scene_changed
	await physics_frame
	field = current_scene
	hero = field.get_node("Player")
	hero.set_physics_process(false)
	field.set_physics_process(false)
	field.get_node("Pet").set_physics_process(false)
	for m in get_nodes_in_group("monsters"):
		m.set_physics_process(false)
	var start := _coastlines()
	_player(start)
	var ground: Ground = stage._ground if stage._ground else Ground.new("wild",field)
	_runoff(ground)
	if stage._ground:
		await _render()
	print("[check_watershed] %d / %d %s" % [checks-failed,checks,"FAIL" if failed else "PASS"])
	quit(int(failed>0))


func _coastlines() -> Vector2:
	var original: Land = field.land
	var stuck := Vector2.INF
	for seed_id in [1,19527,49371,2147483647]:
		var land := Land.new(seed_id)
		field.land = land
		var count := 0
		var valid := true
		var passed_cove := 0
		for j in range(-22,23):
			for i in range(-22,23):
				var p := Vector2(i,j)*128.
				if not land.can_stand(p): continue
				for d in [Vector2.RIGHT,Vector2.DOWN,Vector2(1,-1),Vector2(-1,-1)]:
					var q: Vector2 = p + d*112.
					if land.biome_at(q)!=Land.OCEAN: continue
					count += 1
					var last: Vector2 = field.constrain_travel(p-FEET,q-FEET)+FEET
					if last==q or not land.can_stand(last): valid = false
					var beyond := q + (q-p)*1.5
					if land.can_stand(beyond):
						passed_cove += 1
						var final: Vector2 = field.constrain_travel(p-FEET,beyond-FEET)+FEET
						if not land.can_stand(final) or final==beyond: valid=false
					if seed_id==19527 and d==Vector2.RIGHT and not stuck.is_finite() and last.x-p.x>18.:
						stuck = last-FEET
		print("shore ",seed_id," routes ",count," inlets ",passed_cove)
		_check(count>50 and passed_cove>0 and valid,"不同种子、斜向长位移和窄海湾扫掠 %d"%seed_id)
		for path in [[Vector2(-368,0),Vector2(-128,0)],[Vector2(-130,-123),Vector2(-380,-123)]]:
			_check(field.constrain_travel(path[0]-FEET,path[1]-FEET)==path[1]-FEET,"木桥与内河均可通过")
	field.land = original
	return stuck


func _player(stop: Vector2) -> void:
	_check(stop.is_finite(),"找到可直行检验的海滩")
	if not stop.is_finite(): return
	hero.collision_mask = 0
	hero.position = stop - Vector2(12,0)
	var legal := true
	for i in 45:
		hero.velocity = Vector2(112,0)
		hero._move_body()
		legal = legal and field.land.can_stand(hero.position+FEET)
	_check(legal and hero.position.distance_to(stop)<2.,"玩家持续推向外海时停在沙滩")
	hero.try_dash(Vector2.RIGHT)
	for i in 12:
		hero._physics_process(1./60.)
		legal = legal and field.land.can_stand(hero.position+FEET)
	_check(legal and hero.position.distance_to(stop)<2.,"玩家闪避无法冲下海")
	for i in 12:
		hero.velocity = Vector2(-92,0)
		hero._move_body()
	_check(hero.position.x<stop.x-6.,"退离海岸时不会黏住")


func _runoff(ground: Ground) -> void:
	var dry := 0
	var wet := 0
	var violations := 0
	for center in [Vector2(-242,0),Vector2(-907,-430),Vector2(1792,1408),Vector2(2304,128),Vector2(-26624,41216)]:
		ground.window.project(center,.385)
		for j in range(-105,106):
			for i in range(-105,106):
				var p: Vector2 = center + Vector2(i,j)*4.
				if not Ground.puddle_at(p,1.) or ground.wet(p,.97,0.): continue
				var puddle := ground.wet(p,.97,1.)
				if not puddle:
					dry+=1
					continue
				wet+=1
				for k in 16:
					var near := p + Vector2.from_angle(k*TAU/16.)*16.
					if ground.wet(near,.97,0.) or ground.deck.has_point(near):
						violations+=1
						break
	print("runoff: suppressed ",dry,", remaining ",wet,", near water ",violations)
	_check(violations==0 and dry>200 and wet>200,"满雨最高潮时河边排水，内陆保留雨洼")
	_check(ground.immersion(Vector2(-258,0),.97)==0. and ground.immersion(Vector2(-258,-92),.97)>12.,"桥不浸水，内河淹至靴上")
	_check(ground.foot_material(Vector2(-258,0),.97,1.,0.)=="wood","木桥雨中仍是木板声")


func _views() -> Array:
	var samples := []
	for p in [Vector2(-242,0),Vector2(-260,345),Vector2(2304,128),Vector2(-26624,41216)]:
		for bearing in 4:
			for step in [0,5]:
				samples.append([p,PI*.25 + bearing*PI*.5,step,.97 if bearing%2==0 else .29])
	if "--estuaries" not in OS.get_cmdline_user_args(): return samples
	# 扩展检查可复现的远端样本，含区块负坐标、内河、河口与任意旋转角。
	var rng := RandomNumberGenerator.new()
	rng.seed=211325
	var points := PackedVector2Array()
	for n in 24000:
		var p := Vector2(rng.randi_range(-524288,524288),rng.randi_range(-524288,524288))
		if field.land.biome_at(p)!=Land.RIVER: continue
		var estuary := false
		for angle in 6:
			if field.land.biome_at(p+Vector2.from_angle(angle)*120.)==Land.OCEAN:
				estuary=true
				break
		if estuary or points.size()<32: points.append(p)
		if points.size()>=168: break
	for p in points:
		samples.append([p,rng.randf()*TAU,0,.97])
	return samples


func _render() -> void:
	var weather := root.get_node("Weather")
	weather.set_process(false)
	weather._rain = 1.
	stage.debug_layer = 6
	var lens = stage.lens
	var views := 0
	var least := 99
	var water := 0
	var bank := 0
	var rain := 0
	for sample in _views():
		hero.position=sample[0]-FEET
		lens.bearing=sample[1]
		lens.zoom_step=sample[2]
		lens.zoom=lens.ZOOM_STEPS[lens.zoom_step]
		weather.waterline=sample[3]
		await process_frame
		await RenderingServer.frame_post_draw
		var mask: Image = stage._views.Terrain.get_texture().get_image()
		var hits := _measure(mask,clampi(least,3,9))
		water+=hits.x
		bank+=hits.y
		rain+=hits.z
		least=mini(least,hits.w)
		views+=1
		_check(hits.w>=4,"雨洼外缘与水面和岩壁间隔 %s 角度%.4f 倍率%.3f，距离%d" % [sample[0],lens.bearing,lens.zoom,hits.w])
	_check(water>10000 and bank>1000 and rain>5000,"水面、岩石和雨洼三类着色均已渲染")
	print("GPU masks ",views," nearest ",least," wet ",water," ledge ",bank," puddles ",rain)
	stage.debug_layer = 0
	weather.set_process(true)


func _measure(image: Image, radius: int) -> Vector4i:
	image.convert(Image.FORMAT_RGBA8)
	var data := image.get_data()
	var width := image.get_width()
	var height := image.get_height()
	var found := Vector4i(0,0,0,100)
	for y in height:
		for x in width:
			var index := (x+y*width)*4
			if data[index]>127:
				found.x+=1
			elif data[index+1]>127:
				found.y+=1
			elif data[index+2]>0:
				found.z+=1
				# 只需从雨洼的轮廓出发检查，包括斜相邻的像素。
				if x>0 and y>0 and x<width-1 and y<height-1 and data[index-2] and data[index+6] and data[index-width*4+2] and data[index+width*4+2]:
					continue
				for j in range(maxi(0,y-radius),mini(height,y+radius+1)):
					for i in range(maxi(0,x-radius),mini(width,x+radius+1)):
						var tap := (i+j*width)*4
						if data[tap]>127 or data[tap+1]>127:
							found.w=mini(found.w,maxi(absi(i-x),absi(j-y)))
							radius=found.w-1
	return found
