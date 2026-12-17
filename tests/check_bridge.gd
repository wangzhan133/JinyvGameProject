extends SceneTree
## 用真实角色从广场穿门过桥，不把传送到出口等同于可通行。
const Capital := preload("res://tools/capital.gd")
const Ground := preload("res://tools/pixel/ground.gd")
const Halls := preload("res://tools/pixel/halls.gd")
const Lens := preload("res://tools/pixel/lens.gd")
var checks := 0
var failures := 0
var stage: Node
var player: CharacterBody2D
var pet: Node2D
var graphics: bool


func _initialize() -> void:
	await process_frame
	var game := root.get_node("GameState")
	game.sandbox = true
	game.guest_inventory = true
	game._restore({"world_seed":19527,"sky_minutes":580.,
		"caught":[PetData.make_instance("watercat",1,14,"renzhen")],"pet_index":0})
	root.get_node("InputConfig").sandbox = true
	root.get_node("InputConfig").reset_defaults()
	root.get_node("Combat").set_volume(0.)
	root.get_node("Music").set_volume(0.)
	graphics = DisplayServer.get_name()!="headless"
	stage = root.get_node("PixelStage")
	change_scene_to_file("res://scenes/city.tscn")
	await scene_changed
	player = current_scene.get_node("Player")
	pet = current_scene.get_node("Pet")
	await physics_frame
	await physics_frame
	_structure(stage._ground if graphics else Ground.new("city",current_scene))
	await _cross()
	if graphics: await _perspectives()
	await _journey()
	print("[check_bridge] %d / %d %s (%s)" % [checks-failures,checks,"FAIL" if failures else "PASS",DisplayServer.get_name()])
	quit(int(failures>0))


func _check(ok: bool, reason: String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("[FAIL] ",reason)


func _press(code: Key) -> void:
	for down in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = down
		root.push_input(event,true)


func _structure(ground: Ground) -> void:
	var mid := Capital.BRIDGE_CENTER
	_check(ground.deck==Capital.BRIDGE and ground.deck.get_center()==mid,"石桥和水系对齐")
	_check(Capital.BRIDGE.end.y==Capital.LANDING.position.y,"南桥头连接林道")
	_check(Capital.height_at(mid)>20. and Capital.height_at(Vector2(mid.x,Capital.BRIDGE.position.y))==0. \
		and Capital.height_at(Vector2(mid.x,Capital.BRIDGE.end.y))==0.,"两端接地，桥心抬高")
	for s: float in [-1.,1.]:
		var stream := mid+Vector2(130.*s,0)
		_check(ground.wet(stream,.10,0.) and not Capital.can_depart(stream),"桥侧低潮仍有水")
		var collision := KinematicCollision2D.new()
		var body := Transform2D(0.,mid-Capital.FEET)
		_check(player.test_move(body,Vector2(175.*s,0),collision) and absf(collision.get_travel().x-41.*s)<1.,
			"真实脚底无法穿过石栏 "+str(s))
		_check(current_scene._nearest(mid+Vector2(s*58.,45.)-Capital.FEET).is_empty(),"栏外不触发野外交互")
	var safe := true
	var reach := true
	for x in [-40.,0.,40.]:
		for y in range(int(ground.deck.position.y),int(ground.deck.end.y)):
			var pt := Vector2(mid.x+x,y)
			safe = safe and not ground.wet(pt,1.,1.) and ground.foot_material(pt,1.,1.,0.)=="stone" \
				and ground.immersion(pt,1.)==0. and absf(Capital.height_at(pt)-Capital.height_at(pt+Vector2.DOWN))<=.51
			var spot: Dictionary = current_scene._nearest(pt-Capital.FEET)
			reach = reach and (spot.get("action")=="wild" if y>=mid.y else spot.is_empty())
	_check(safe,"暴雨、高潮时桥面干燥，行走连续且为石板声")
	_check(reach,"仅从桥心向南可出城，左右边道一致")
	_check(ground.foot_material(mid,.5,0.,1.)=="snow","积雪覆盖桥面后使用雪地声")
	_check(ground.foot_material(Capital.LANDING.get_center(),.5,0.,0.)=="dirt","桥南接土路")
	_check(Capital.chart().get_size()==Vector2(333,222),"舆图保留原有显示尺寸")


func _cross() -> void:
	var saw_gate := false
	var saw_north := false
	var saw_mid := false
	var kept_up := true
	var passed := false
	var pet_crossed := false
	var premature := false
	var gates: Rect2 = Capital.base(Capital.GATES[1])
	player.external_move = Vector2.DOWN
	for k in 540:
		await physics_frame
		var at := player.position+Capital.FEET
		if gates.has_point(at) and not saw_gate:
			saw_gate = true
			_press(KEY_F)
		if not is_instance_valid(player) or not current_scene or current_scene.name!="City":
			premature = true
			break
		if at.y<Capital.BRIDGE_CENTER.y and not current_scene._nearest(player.position).is_empty():
			premature = true
		if Capital.BRIDGE.has_point(at):
			if at.y<Capital.BRIDGE_CENTER.y: saw_north = true
			elif current_scene._nearest(player.position).get("action")=="wild": saw_mid = true
			kept_up = kept_up and pet.visible and player.position.distance_to(pet.position)<52.
		if Capital.BRIDGE.has_point(pet.position+Capital.FEET): pet_crossed = true
		if Capital.LANDING.has_point(at):
			passed = true
			break
	_check(not premature and saw_gate,"朱雀门只通行，城内和北引桥不误出城")
	_check(saw_north and saw_mid and passed,"广场出发，连续行走至南岸")
	_check(kept_up and pet_crossed,"伙伴在身后随行过桥")
	if not is_instance_valid(player): return
	player.external_move=Vector2.ZERO
	for tick in 14: await physics_frame
	_check(current_scene._btn.visible and current_scene._btn.text.contains("望潮桥"),"桥南出现交互提示")


func _perspectives() -> void:
	player.set_physics_process(false)
	pet.set_physics_process(false)
	var lens: Lens = stage.lens
	var scenery = stage._scenery
	var halls: Halls = scenery._halls
	player.position = Capital.BRIDGE_CENTER - Capital.FEET
	pet.position = player.position + Vector2(-21,30)
	var views := {}
	for k in 8:
		lens.bearing=k*PI/4.
		lens._time=Lens.TURN_SECONDS
		lens.zoom_step = [0,5,9,3][k%4]
		lens.step_zoom(2.)
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		for actor: Node2D in [player,pet]:
			var feet := actor.position+Capital.FEET
			var pin := actor.get_node("Upright") as Node2D
			var actual := pin.get_global_transform_with_canvas()*Capital.FEET
			var expected := lens.project(feet)-Vector2(0,Capital.height_at(feet)*lens.zoom)
			_check(actual.distance_to(expected)<.8,"桥面高度跟随脚点 "+str(k)+" "+str(actor.name))
		var layers: Array = scenery._sorted.filter(func(item): return item.has("bridge"))
		_check(layers.size()==2 and layers[0].bridge==0 and layers[0].y<scenery._player_feet.y \
			and layers[1].y>scenery._player_feet.y,"桥面与前栏分层 "+str(k))
		var page := halls.get_texture().get_image()
		for part in 2:
			var tile := Halls.tile(Capital.GATES.size()+part)
			var clip := page.get_region(Rect2i(Vector2i(int(tile.uv.r),int(tile.uv.g)),Halls.SLOT))
			var area := clip.get_used_rect()
			_check(area.has_area() and Rect2i(Vector2i.ONE,Halls.SLOT-Vector2i(2,2)).encloses(area),
				"全角度桥身与护栏完整 "+str(k)+"/"+str(part))
			if part==0: views[hash(clip.get_data())]=true
	_check(views.size()==8,"八个角度均重新投影")


func _journey() -> void:
	if not is_instance_valid(player): return
	var lens: Lens = stage.lens
	var before := lens.bearing
	var zoom := lens.zoom_step
	_press(KEY_F)
	for k in 12:
		await process_frame
		if current_scene and stage.zone=="wild": break
	_check(stage.zone=="wild","按 F 通过桥进入旷野")
	if stage.zone!="wild": return
	_press(KEY_M)
	for k in 12:
		await process_frame
		if current_scene and stage.zone=="city": break
	_check(current_scene!=null and stage.zone=="city","按 M 返回皇城")
	if not current_scene or stage.zone!="city": return
	var hero := current_scene.get_node("Player") as Node2D
	_check(hero.position.distance_to(Capital.SPAWN)<1. and current_scene._nearest(hero.position).is_empty(),
		"回城仍在鲸尾广场，不会再次触发出城")
	_check(is_equal_approx(lens.bearing,before) and lens.zoom_step==zoom,"出城再返回保留镜头")
