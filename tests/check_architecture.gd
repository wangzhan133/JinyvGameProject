extends SceneTree
## godot --path . --script res://tests/check_architecture.gd
## 先用旋转半径校验任意角度的屋架，再在图形模式回读正交屋架与实机画面。
const Capital := preload("res://tools/capital.gd")
const Halls := preload("res://tools/pixel/halls.gd")
const Model := preload("res://tools/pixel/pavilion.gd")
const Lens := preload("res://tools/pixel/lens.gd")
var checks := 0
var failed := 0
var stage: Node
var player: Node2D
var halls: Halls
var sky: Node


func _initialize() -> void:
	await process_frame
	var game := root.get_node("GameState")
	game.guest_inventory = true
	game.sandbox = true
	game._restore({"caught":[], "world_seed":19527, "sky_minutes":600.})
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	root.get_node("Combat").set_volume(0)
	root.get_node("Music").set_volume(0)
	stage = root.get_node("PixelStage")
	sky = root.get_node("Weather")
	_geometry()
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	player.set_physics_process(false)
	if DisplayServer.get_name() != "headless":
		if not stage._scenery or not stage._scenery._halls:
			printerr("[FAIL] 图形流程没有建立建筑视口")
			quit(1)
			return
		halls = stage._scenery._halls
		await _views()
		await _weather()
		await _passage()
		await _companion()
		var previous: WeakRef = weakref(halls)
		change_scene_to_file("res://scenes/wild.tscn")
		await scene_changed
		await _settle()
		_check(previous.get_ref()==null and stage._scenery._halls==null,"离城后释放屋架画布")
		change_scene_to_file("res://scenes/city.tscn")
		await scene_changed
		await _settle()
		_check(stage._scenery._halls.get_texture().get_image().get_used_rect().has_area(),
			"回城后重用模型并恢复图像")
	else:
		_check(not stage._frame.has_node("CityHalls"),"无窗口流程不分配建筑视口")
	print("[check_architecture] %d / %d %s (%s)" % [checks-failed,checks,"FAIL" if failed else "PASS",DisplayServer.get_name()])
	quit(int(failed>0))


func _check(ok: bool, reason: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		printerr("[FAIL] ",reason)


func _geometry() -> void:
	var model := Model.new()
	var mesh := model.build()
	_check(mesh.get_surface_count()==1,"十座建筑与石桥共用一次绘制")
	var bounds := []
	var signs := []
	for i in Capital.GATES.size()+4:
		bounds.append(Rect2())
		signs.append(0)
	var finite := true
	var clear := true
	for i in model._points.size():
		var v: Vector3 = model._points[i]
		var id := int(model._labels[i].x)
		finite = finite and v.is_finite() and model._normals[i].is_finite()
		var radius := Vector2(v.x,v.y).length()*Lens.SCALE
		var b: Rect2 = bounds[id]
		bounds[id] = b.expand(Vector2(radius,radius*.5-v.z)).expand(Vector2(-radius,-radius*.5-v.z))
		if id>=Capital.GATES.size(): continue
		if int(model._labels[i].y)==Model.SIGN:
			signs[id] += 1
			if Capital.GATES[id].action != "arch" and Capital.GATES[id].action != "notice":
				clear = clear and v.y>0.
		if Capital.GATES[id].action == "arch" and v.z<48.:
			clear = clear and absf(v.x)>=24.99
	_check(finite,"顶点与法线有效")
	_check(clear,"正门匾固定在南面，朱雀门下方留出五十单位通道")
	var safe := Rect2(-Vector2(Halls.ANCHOR),Vector2(Halls.SLOT)).grow(-1.)
	for layer in 2:
		var id := Capital.GATES.size()+2+layer
		_check(safe.encloses(bounds[id]) and bounds[id].has_area() and model.lamp_sets[id].size()>=2,
			"北门和告示保留轮廓和灯位 "+str(layer))
	for layer in 2:
		var extent: Rect2 = bounds[Capital.GATES.size()+layer]
		_check(extent.has_area() and safe.encloses(extent),"石桥转向不裁剪 "+str(layer))
	for i in Capital.GATES.size():
		var title: String = Capital.GATES[i].title
		_check(safe.encloses(bounds[i]),"转满一圈不裁剪 "+title+" "+str(bounds[i]))
		_check(signs[i]>=4 and model.lamp_sets[i].size()>=2,"匾额和灯位 "+title)


func _settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw


func _press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)


func _view_keys() -> Array:
	var pic := halls.get_texture().get_image()
	var keys := []
	for i in Capital.GATES.size():
		var tile := Halls.tile(i)
		var region := Rect2i(int(tile.uv.r),int(tile.uv.g),Halls.SLOT.x,Halls.SLOT.y)
		var part := pic.get_region(region)
		var area := part.get_used_rect()
		_check(area.size.x>95 and area.size.y>100 and Rect2i(Vector2i.ONE,Halls.SLOT-Vector2i(2,2)).encloses(area),
			Capital.GATES[i].title+" 当前朝向完整 "+str(area))
		keys.append(hash(part.get_data()))
	return keys


func _views() -> void:
	var lens: Lens = stage.lens
	lens.zoom_step = 0
	lens.step_zoom(1.)
	sky.set_process(false)
	sky.cover=0.
	sky._night=0.
	sky.warmth=0.
	await _settle()
	var views := []
	var reflections := []
	var same_mesh := Halls._mesh
	var daylight := hash(halls.sun.get_texture().get_image().get_data())
	for turn in 4:
		var start := lens.bearing
		views.append(_view_keys())
		var reflected := halls.mirror.get_texture().get_image()
		var shadow := halls.sun.get_texture().get_image()
		_check(reflected.get_used_rect().has_area() and shadow.get_used_rect().has_area(),
			"反射和日照高度图可读取 "+str(turn))
		_check(hash(shadow.get_data())==daylight,"镜头旋转不改变世界日照方向")
		reflections.append(hash(reflected.get_data()))
		_check(reflections.back()!=hash(halls.get_texture().get_image().get_data()),"水面下视角独立于地面视角")
		for gate in Capital.GATES:
			player.position = gate.at-Capital.FEET
			await _settle()
			var hall: Dictionary = stage._scenery._sorted.filter(func(x): return x.kind==gate.title).front()
			var center: Vector2 = lens.project(Capital.base(gate).get_center())
			var spot: Dictionary = current_scene._nearest(player.position)
			var valid: bool = spot.is_empty() if gate.action=="arch" else spot.get("action")==gate.action
			_check(hall.screen.distance_to(center)<.01 and valid,
				gate.title+" 屋基与交互点 "+str(turn))
			_check(hall.y<=stage._scenery._player_feet.y if cos(lens.bearing)>0. else hall.tint.a<.2,
				gate.title+" 门前排序与背面遮挡 "+str(turn))
		player.position = Capital.SPAWN
		await _settle()
		_press(KEY_X)
		# 实际触发一次转向，再准确推进至中点，取相机正对山墙或正立面时的画面。
		lens.aim(player.position+Capital.FEET,Lens.TURN_SECONDS*.5)
		paused = true
		await _settle()
		_check(is_equal_approx(lens.bearing,start+PI*.25),"旋转中点 "+str(turn))
		var intermediate := _view_keys()
		_check(intermediate!=views.back(),"转向中途不沿用上个方向的图片")
		paused = false
		lens.aim(player.position+Capital.FEET,1.)
		await _settle()
		_check(same_mesh==Halls._mesh,"镜头旋转不重复装配模型")
	for i in Capital.GATES.size():
		var forms := {}
		for view in views: forms[view[i]]=true
		_check(forms.size()==4,Capital.GATES[i].title+" 四个方向的外观")
	_check(views[0]==_view_keys(),"转满一圈与起始每座屋宇逐像素相同")
	_check(reflections[0]==hash(halls.mirror.get_texture().get_image().get_data())
		and reflections[0]!=reflections[2],"正背两面倒影不同，转满一圈准确复位")
	_press(KEY_Z)
	lens.aim(player.position+Capital.FEET,1.)
	await _settle()
	_check(views[3]==_view_keys(),"反向旋转回到同一视图")


func _weather() -> void:
	var bare := _view_keys()
	sky.cover = 1.
	await _settle()
	var winter := _view_keys()
	sky.cover = 0.
	sky._night = 1.
	await _settle()
	var lit := _view_keys()
	for i in Capital.GATES.size():
		_check(winter[i]!=bare[i],Capital.GATES[i].title+" 屋面覆雪")
	_check(lit!=bare and stage._scenery.lights.size()>0 and stage._scenery.lights.size()<=32,"夜间窗纸与灯火")
	sky._night=0.
	await _settle()
	_check(_view_keys()==bare,"融雪后恢复同一座房屋")


func _passage() -> void:
	var lens: Lens=stage.lens
	lens.zoom_step=Lens.DEFAULT_STEP
	lens.step_zoom(1.)
	var center := Capital.base(Capital.GATES[1]).get_center()
	for turn in 4:
		for offset in [-48.,0.,48.]:
			player.position=center+Vector2(0,offset)-Capital.FEET
			await _settle()
			var gate: Dictionary = stage._scenery._sorted.filter(func(x): return x.kind=="朱雀门").front()
			_check(gate.tint.a<.2 and current_scene._nearest(player.position).is_empty(),
				"门洞内不踩屋顶 "+str(turn)+" "+str(offset))
		lens.turn(1)
		lens.aim(player.position+Capital.FEET,1.)


func _companion() -> void:
	var pet := current_scene.get_node("Pet")
	pet.set_physics_process(false)
	pet._deploy(PetData.make_instance("watercat",1,14,"renzhen"))
	var lens: Lens = stage.lens
	var center := Capital.base(Capital.GATES[1]).get_center()
	var scenery = stage._scenery
	for turn in 4:
		# 旅人先走出门洞，精灵分别经过两头。两者不能因脚点深度不同而踩在瓦面上。
		player.position = center+Vector2(0,90)-Capital.FEET
		for offset in [-48.,0.,48.]:
			pet.position = center+Vector2(0,offset)-Capital.FEET
			await _settle()
			var gate: Dictionary = scenery._sorted.filter(func(x): return x.kind=="朱雀门").front()
			var foot := lens.project(pet.position+Capital.FEET)
			var target: Vector2 = scenery._ink[0].get_shader_parameter("focus_target")
			_check(gate.tint.b>.5 and gate.y>foot.y and target==foot-Vector2(0,14)*lens.zoom,
				"拱券内精灵透视跟随脚点 "+str(turn)+" "+str(offset))
		var store: Dictionary = Capital.GATES[3]
		player.position = store.at-Capital.FEET
		pet.position = player.position + Vector2(-30,12)
		await _settle()
		var shop: Dictionary = scenery._sorted.filter(func(x): return x.kind==store.title).front()
		var signpost: Label = shop.sign
		var bounds := Rect2(signpost.get_parent().position, signpost.size)
		var body := Rect2(lens.project(pet.position+Capital.FEET)-Vector2(18,34),Vector2(36,37))
		_check(signpost.visible and not bounds.intersects(body),"商铺门牌避开精灵 "+str(turn))
		lens.turn(1)
		lens.aim(player.position+Capital.FEET,1.)
	pet._deploy({})
	await _settle()
	_check(scenery._companion_foot==Vector2.INF and scenery._sorted.all(func(x): return x.tint.b<.5),
		"收回精灵后不留下空洞")
