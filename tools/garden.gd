extends Node2D
## 个人收藏只在本机可见。联机队员和他们当前的伙伴仍由房主同步。
const Park := preload("res://tools/world/garden.gd")
const Resident := preload("res://tools/garden_resident.gd")
const Companion := preload("res://tools/garden_companion.gd")
const Actors := preload("res://tools/harbor_actors.gd")
const Book := preload("res://tools/garden_book.gd")
const UI := preload("res://tools/harbor_ui.gd")
const Lens := preload("res://tools/pixel/lens.gd")
var _spawn := Park.SPAWN
var _herd := Node2D.new()
var _book := Book.new()
var _pending := true
var _watching: Node2D
var _tag: Label
var _halo := Node2D.new()
var _status: Label
var _action: Button
var _near: Node2D
var _hud := CanvasLayer.new()
var _visiting := false
var _focus_record: Dictionary = {}
var _saved_zoom := -1
var _residents: Array[Node] = []
var _positions: Array[Vector2] = []


func _ready() -> void:
	# 读出本帧最终投影，再摆放名签，避免旋转时文字落后一个画面。
	process_priority=110
	Park.build(self)
	_herd.name="Residents"
	add_child(_herd)
	add_child(load("res://scenes/bag_ui.tscn").instantiate())
	var pc := preload("res://tools/pc_ui.gd").new()
	pc.name="PcUI"
	add_child(pc)
	add_child(_book)
	_build_hud()
	_build_actors()
	GameState.companions_changed.connect(_changed)


func _build_actors() -> void:
	add_child(Actors.traveler(_spawn,Park.SIZE))
	var pet := Companion.new()
	pet.name="Pet"
	pet.collision_layer=0
	pet.collision_mask=0
	add_child(pet)
	_visiting=true
	_herd.show()
	_herd.process_mode=PROCESS_MODE_INHERIT
	_hud.show()
	_pending=true


func park_local() -> void:
	# 房主去别的场景时，后台物理空间不需要渲染和更新本人的园中居民。
	_visiting=false
	_stop_watching()
	_near=null
	_herd.hide()
	_herd.process_mode=PROCESS_MODE_DISABLED
	_hud.hide()


func companion_start(origin: Vector2) -> Vector2:
	return origin+Vector2(-25,-25)


func _changed() -> void:
	_pending=true


func _sync() -> void:
	_pending=false
	var desired := GameState.garden_watch
	GameState.garden_watch={}
	if desired.is_empty() and is_instance_valid(_watching):
		desired=_focus_record
	_watching=null
	_near=null
	# 名册中的槽位会移动。用原记录身份确认个体，保留未离园成员的散步进度。
	var old := {}
	for actor in _residents:
		var key := hash(actor.instance)
		if not old.has(key): old[key]=[]
		old[key].append(actor)
	_residents.clear()
	var records: Array = GameState.storage.duplicate()
	for slot in GameState.caught.size():
		if slot!=GameState.pet_index: records.append(GameState.caught[slot])
	var missing := []
	var taken := {}
	for record in records:
		var pool: Array=old.get(hash(record),[])
		var match_index := -1
		for i in pool.size():
			if is_same(pool[i].instance,record):
				match_index=i
				break
		if match_index<0:
			missing.append(record)
			continue
		var actor: Node=pool.pop_at(match_index)
		taken[actor.route.home]=true
		_residents.append(actor)
	for pool in old.values():
		for child in pool:
			child.hide()
			_herd.remove_child(child)
			child.queue_free()
	if _positions.size()<records.size(): _positions=Park.places(records.size())
	var radius := 47. if records.size()<24 else (35. if records.size()<100 else 23.)
	var slot := 0
	for record in missing:
		while taken.has(_positions[slot]): slot+=1
		var resident := Resident.new()
		resident.name="Spirit%d"%slot
		resident.setup(record,_positions[slot],slot,radius)
		_herd.add_child(resident)
		_residents.append(resident)
		slot+=1
	if not desired.is_empty(): watch_spirit(desired)


func _resident(record: Dictionary) -> Node2D:
	if not record.is_empty() and is_same(record,GameState.pet_inst): return get_node_or_null("Pet")
	for child in _residents:
		if is_same(child.instance,record): return child
	return null


func watch_spirit(record: Dictionary) -> void:
	_watching=_resident(record)
	_focus_record=record if _watching else {}
	if _watching and PixelStage.zone=="garden":
		if _saved_zoom<0: _saved_zoom=PixelStage.lens.zoom_step
		PixelStage.lens.zoom_step=maxi(6,PixelStage.lens.zoom_step)
	elif _saved_zoom>=0: _stop_watching()


func describe(record: Dictionary) -> String:
	var who := _resident(record)
	if not is_instance_valid(who): return "正在入园"
	var at := who.position+Park.FEET
	return Park.region(at)+(" · 小憩" if who.route.rest>0. else " · 漫步")


func camera_point(player: Node2D) -> Vector2:
	if is_instance_valid(_watching):
		if player.read_move().length_squared()>.001 and not GameState.bag_open and not Lan.typing():
			_stop_watching()
		else: return _watching.position+Park.FEET
	return player.visual_position()+Park.FEET


func _stop_watching() -> void:
	if _saved_zoom>=0 and PixelStage.zone=="garden":
		PixelStage.lens.zoom_step=_saved_zoom
	_saved_zoom=-1
	_watching=null
	_focus_record={}


func _build_hud() -> void:
	_hud.name="HUD"
	add_child(_hud)
	var top := UI.card(_hud,Rect2(8,6,624,26),Color("102d32ed"),UI.EDGE)
	top.mouse_filter=Control.MOUSE_FILTER_IGNORE
	DisplayConfig.adapt(top,Vector2(.5,0))
	UI.label(top,Rect2(10,1,83,24),"精灵花园",14,UI.GOLD)
	_status=UI.label(top,Rect2(99,1,293,24),"",11,UI.TEXT)
	UI.button(top,Rect2(398,3,64,20),"名册",_show_book,true,11)
	UI.button(top,Rect2(467,3,66,20),"仓库",_open_pc,false,11)
	UI.button(top,Rect2(538,3,81,20),"%s 回城"%InputConfig.primary_text("map_return"),_leave,false,11)
	_action=UI.button(_hud,Rect2(203,322,234,28),"",_interact,true,11)
	DisplayConfig.adapt(_action,Vector2(.5,1))
	_action.hide()
	_tag=UI.label(_hud,Rect2(0,0,144,19),"",11,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	_tag.add_theme_constant_override("outline_size",4)
	_tag.add_theme_color_override("font_outline_color",UI.INK)
	_tag.hide()
	_halo.hide()
	_halo.draw.connect(_draw_halo)
	_hud.add_child(_halo)


func _draw_halo() -> void:
	_halo.draw_set_transform(Vector2.ZERO,0.,Vector2(1.,.5))
	for i in 4:
		var angle := i*PI*.5
		_halo.draw_arc(Vector2.ZERO,20.,angle+.12,angle+1.28,8,UI.INK,3.)
		_halo.draw_arc(Vector2.ZERO,20.,angle+.12,angle+1.28,8,UI.GOLD,1.5)


func _available() -> bool:
	return _visiting and not GameState.bag_open and not PauseMenu.is_open() and not Lan.typing()


func _show_book() -> void:
	if _available(): _book.open(_focus_record)


func _open_pc() -> void:
	if _available(): get_node("PcUI").toggle()


func _leave() -> void:
	if not _available(): return
	_visiting=false
	GameState.garden_watch={}
	if Lan.active:
		Lan.travel("city")
	else:
		GameState.from_garden=true
		get_tree().change_scene_to_file("res://scenes/city.tscn")


func _at(at: Vector2) -> String:
	if (at-Park.BOARD).abs().x<=60. and absf(at.y-Park.BOARD.y)<=45.: return "register"
	if absf(at.x-Park.GATE.x)<50. and absf(at.y-Park.GATE.y)<=53.: return "city"
	return ""


func _closest(at: Vector2,screen := false) -> Node2D:
	var best: Node2D
	var limit := 1.0 if screen else 55.*55.
	var active := get_node("Pet")
	for i in _residents.size()+1:
		var actor := _residents[i] if i<_residents.size() else active
		if not actor.visible: continue
		if actor==active and GameState.pet_inst.is_empty(): continue
		var foot: Vector2 = actor.position+Park.FEET
		var d := at.distance_squared_to(foot)
		if screen:
			var span := 30.+7.*PetData.form_index(actor.instance)
			var scale: float = PixelStage.lens.zoom
			var center := PixelStage.lens.project(foot)-Vector2(0,span*.5*scale)
			var delta := (at-center)/maxf(10.,span*.58*scale)
			d=delta.length_squared()
		if d<limit:
			limit=d
			best=actor
	return best


func _interact() -> void:
	if not _available(): return
	if is_instance_valid(_watching):
		_stop_watching()
		return
	var at: Vector2 = $Player.position+Park.FEET
	match _at(at):
		"city": _leave()
		"register": _show_book()
		_:
			var closest := _closest(at)
			if closest: _book.open(GameState.pet_inst if closest==$Pet else closest.instance)


func _unhandled_input(event: InputEvent) -> void:
	if not _available(): return
	# 切图后当前节点会立即离树，先在原视口消费按键。
	if InputConfig.pressed_event(event,"map_return"):
		get_viewport().set_input_as_handled()
		_leave()
	elif InputConfig.pressed_event(event,"interact"):
		get_viewport().set_input_as_handled()
		_interact()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var chosen := _closest(event.position,true)
		if chosen: _book.open(GameState.pet_inst if chosen==$Pet else chosen.instance)
		elif _hit_sign(event.position): _show_book()
		else: return
		get_viewport().set_input_as_handled()


func _hit_sign(where: Vector2) -> bool:
	return Park.hit_board(PixelStage.lens,Park.BOARD,where)


func _physics_process(_delta: float) -> void:
	if not _visiting or get_tree().current_scene!=self: return
	if _pending: _sync()
	var at: Vector2 = $Player.position+Park.FEET
	var which := _at(at)
	var watching := is_instance_valid(_watching)
	_near=_watching if watching else (_closest(at) if which=="" else null)
	var amount := GameState.caught.size()+GameState.storage.size()
	var heading := Lens.arrow(get_canvas_transform().basis_xform(Park.GATE-at))
	if watching:
		_status.text="观赏  %s   ·   %s    移动返回"%[_watching.instance.form_name,describe(_focus_record)]
	elif not amount:
		_status.text="还没有伙伴，前往旷野捕捉吧。     %s 出口"%heading
	else:
		_status.text="%d 只在园   ·   %d 只寄养     %s 出口    点击精灵查看"%[amount,GameState.storage.size(),heading]
	var prompt := ""
	if watching: prompt="结束观赏"
	elif which=="city": prompt="返回鲸阙皇城"
	elif which=="register": prompt="查看花园告示"
	elif _near: prompt="查看 "+str(_near.instance.form_name)
	_action.visible=not prompt.is_empty() and _available()
	if _action.visible: _action.text="%s   %s"%[InputConfig.primary_text("interact"),prompt]


func _process(_dt: float) -> void:
	if not _visiting or get_tree().current_scene!=self: return
	_tag.visible=is_instance_valid(_near) and _available()
	_halo.visible=_tag.visible and is_instance_valid(_watching)
	if _tag.visible:
		var p := PixelStage.lens.project(_near.position+Park.FEET)
		var z := PixelStage.lens.zoom
		var h := 34.+7.*PetData.form_index(_near.instance)
		var anchor := Vector2(p.x-72,p.y-h*z-22)
		var hero := PixelStage.lens.project($Player.visual_position()+Park.FEET)
		if not _halo.visible and Rect2(anchor+Vector2(14,0),Vector2(116,19)).intersects(Rect2(hero-Vector2(15,80)*z,Vector2(30,89)*z)):
			anchor.y=maxf(p.y,hero.y)+10.*z
		_tag.position=anchor.round()
		if _halo.visible:
			_halo.position=p.round()
			_halo.scale=Vector2.ONE*z
		_tag.text="%s   Lv.%d"%[_near.instance.form_name,int(_near.instance.level)]
