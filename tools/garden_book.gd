extends CanvasLayer
## 同一块名册用于园门内外、仓库和点选精灵。行号只在当前页有效，选中对象按记录身份保留。
const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
const PAGE := 6
const COLORS := {"water":Color("80dafa"),"grass":Color("aada89"),"fire":Color("ffa17c"),"rock":Color("e6c895")}
var _panel: Panel
var _body: Control
var _rows: Array[Dictionary] = []
var _filter := 0
var _cursor := 0
var _message := ""
var _park := false


func _init() -> void:
	name="GardenBook"


func _ready() -> void:
	_park=get_parent().has_method("watch_spirit")
	_panel=UI.modal(self,Vector2(608,332))
	UI.label(_panel,Rect2(17,8,151,28),"精灵花园 · 名册",17,UI.GOLD)
	UI.button(_panel,Rect2(427,10,78,23),"精灵仓库",_warehouse,false,11)
	UI.button(_panel,Rect2(512,10,79,23),"关闭  Esc",_escape,false,11)
	_body=Control.new()
	_panel.add_child(_body)


func open(record: Dictionary = {}) -> void:
	if _panel.visible or not GameState.open_panel(self): return
	_filter=0
	_cursor=0
	_message=""
	_panel.show()
	_refresh(record)


func _escape() -> void:
	_panel.hide()
	GameState.close_panel(self)
	_rows.clear()


func _warehouse() -> void:
	_escape()
	get_parent().get_node("PcUI").toggle()


func _input(event: InputEvent) -> void:
	if not _panel.visible: return
	if InputConfig.pressed_event(event,"interact"):
		_escape()
	elif event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		_page(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key>=KEY_1 and key<=KEY_6: _select((_cursor/PAGE)*PAGE+key-KEY_1)
		elif key==KEY_UP: _select(_cursor-1)
		elif key==KEY_DOWN: _select(_cursor+1)
		elif key==KEY_LEFT: _page(-1)
		elif key==KEY_RIGHT: _page(1)
		elif key in [KEY_ENTER,KEY_KP_ENTER]:
			get_viewport().set_input_as_handled()
			_watch()
			return
		else: return
	else: return
	get_viewport().set_input_as_handled()


func _tab(tab: int) -> void:
	_filter=tab
	_cursor=0
	_message=""
	_refresh()


func _select(index: int) -> void:
	if index<0 or index>=_rows.size(): return
	_cursor=index
	_message=""
	_paint()


func _page(delta: int) -> void:
	_select((_cursor/PAGE+delta)*PAGE)


func _watch() -> void:
	if _rows.is_empty(): return
	var record: Dictionary = _rows[_cursor].pet
	_escape()
	if _park:
		get_parent().watch_spirit(record)
	else:
		GameState.garden_watch=record
		get_parent()._do_action("garden",{})


func _transfer() -> void:
	if _rows.is_empty(): return
	var entry := _rows[_cursor]
	var collection: Array = GameState.storage if entry.stored else GameState.caught
	if entry.index>=collection.size() or not is_same(entry.pet,collection[entry.index]):
		_refresh()
		return
	var ok := GameState.take_from_storage(entry.index) if entry.stored else GameState.store_pet(entry.index)
	if ok:
		_message="%s 已%s" % [entry.pet.form_name,"回到背包" if entry.stored else "交给花园寄养"]
		_refresh(entry.pet)


func _refresh(focus: Dictionary = {}) -> void:
	_rows.clear()
	for stored in [true,false]:
		if (_filter==1 and not stored) or (_filter==2 and stored): continue
		var source: Array = GameState.storage if stored else GameState.caught
		for i in source.size():
			var active: bool = not stored and GameState.pet_index==i
			if not focus.is_empty() and is_same(source[i],focus): _cursor=_rows.size()
			_rows.append({"pet":source[i],"index":i,"stored":stored,"active":active,
				"tag":"寄养" if stored else ("出战" if active else "随身")})
	_cursor=clampi(_cursor,0,maxi(0,_rows.size()-1))
	_paint()


func _paint() -> void:
	UI.clear(_body)
	var count := GameState.storage.size()+GameState.caught.size()
	var page := _cursor/PAGE
	var pages := maxi(1,ceili(_rows.size()/float(PAGE)))
	UI.label(_body,Rect2(172,10,248,24),"在园 %d 只    ·    背包 %d / %d" % [count,GameState.caught.size(),GameState.BAG_LIMIT],12,UI.SEA)
	var tabs := ["全部 %d"%count,"寄养 %d"%GameState.storage.size(),"随身 %d"%GameState.caught.size()]
	for i in 3:
		UI.button(_body,Rect2(16+i*86,43,82,24),tabs[i],_tab.bind(i),i==_filter,11)
	UI.button(_body,Rect2(17,289,39,23),"‹",_page.bind(-1)).disabled=page==0
	UI.label(_body,Rect2(60,289,169,23),"第 %d / %d 页"%( [page+1,pages] ),11,UI.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(_body,Rect2(231,289,39,23),"›",_page.bind(1)).disabled=page+1>=pages
	if _rows.is_empty():
		UI.label(_body,Rect2(13,136,259,36),"当前分类暂无精灵",13,UI.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		var empty := UI.card(_body,Rect2(282,43,310,268))
		UI.label(empty,Rect2(5,52,300,30),"花园等你来",19,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		var detail := "去旷野捕捉伙伴，回来就能看到它们散步。" if not count else "切换到「全部」可以查看其他伙伴。"
		UI.label(empty,Rect2(5,95,300,28),detail,12,UI.TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		UI.label(empty,Rect2(5,124,300,28),"满包时捕获的伙伴会自动寄养。",11,UI.MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		if not _park: UI.button(empty,Rect2(79,185,152,31),"前往精灵花园",_enter_empty,true)
	else:
		for k in PAGE:
			var number := page*PAGE+k
			if number>=_rows.size(): break
			var entry := _rows[number]
			var rec: Dictionary = entry.pet
			var b := UI.button(_body,Rect2(16,72+k*35,255,32),"",_select.bind(number),number==_cursor)
			UI.label(b,Rect2(7,0,12,32),str(k+1),10,UI.MUTED)
			UI.icon(b,Rect2(21,2,28,28),Art.portrait(rec.family_id,PetData.form_index(rec)))
			UI.label(b,Rect2(55,0,103,32),rec.form_name,12,UI.TEXT)
			UI.label(b,Rect2(152,0,57,32),"Lv.%d"%int(rec.level),11,UI.GOLD)
			UI.label(b,Rect2(210,0,39,32),entry.tag,11,UI.SEA if entry.stored else UI.GOLD)
		_detail(_rows[_cursor])
	UI.label(_body,Rect2(283,289,306,24),_message if _message!="" else "1–6 选择    ←  → 翻页    Enter 观赏",11,
		UI.GOLD if _message!="" else UI.MUTED,HORIZONTAL_ALIGNMENT_CENTER)


func _enter_empty() -> void:
	_escape()
	get_parent()._do_action("garden",{})


func _detail(entry: Dictionary) -> void:
	var record: Dictionary = entry.pet
	var family: String = record.family_id
	var stage := PetData.form_index(record)
	var element := PetData.element(family)
	var color: Color = COLORS.get(element,UI.SEA)
	var detail := UI.card(_body,Rect2(282,43,310,242))
	var portrait := UI.card(detail,Rect2(11,12,70,70),Color("112d36"),color)
	UI.icon(portrait,Rect2(5,4,60,60),Art.portrait(family,stage))
	UI.label(detail,Rect2(92,9,210,25),"%s  Lv.%d"%[record.form_name,int(record.level)],16,UI.TEXT)
	UI.label(detail,Rect2(92,35,210,18),"%s系   %s   ·   %s  %d 号"%[
		PetData.ELEMENT_NAMES.get(element,"无"),record.get("nature_name","认真"),entry.tag,entry.index+1],11,color)
	var next := PetData.next_evolution(record)
	var growth := "最终形态" if next.is_empty() else "Lv.%d 进化为%s"%[next.level,next.name]
	UI.label(detail,Rect2(92,55,209,21),growth,11,UI.MUTED)
	var exp := int(record.get("exp",0))
	var need := GameState.exp_need(record)
	UI.rect(detail,Rect2(12,94,286,5),UI.INK)
	UI.rect(detail,Rect2(12,94,286*clampf(float(exp)/maxi(need,1),0.,1.),5),color)
	UI.label(detail,Rect2(12,101,154,20),"经验  %d / %d"%[exp,need],11,UI.MUTED)
	UI.label(detail,Rect2(168,101,129,20),str(PetData.get_combat(family).get("role","")),11,UI.GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
	var names := ["生命","攻击","防御","速度"]
	for k in 4:
		var p := Vector2(12+(k%2)*147,125+(k/2)*23)
		UI.label(detail,Rect2(p,Vector2(66,22)),names[k],12,UI.MUTED)
		var val := int(record.stats.get(["hp","atk","def","spd"][k],0))
		UI.label(detail,Rect2(p+Vector2(72,0),Vector2(58,22)),str(val),13,UI.TEXT,HORIZONTAL_ALIGNMENT_RIGHT)
	var full := GameState.caught.size()>=GameState.BAG_LIMIT
	var place := "在园中自由散步"
	if _park: place=get_parent().describe(record)
	if entry.active: place+="   ·   先收回再寄养"
	elif entry.stored and full: place+="   ·   背包已满"
	UI.label(detail,Rect2(12,173,287,24),place,11,UI.SEA)
	UI.button(detail,Rect2(12,202,139,29),"跟随观赏" if _park else "入园找它",_watch,true,12)
	var move := UI.button(detail,Rect2(159,202,139,29),"取回背包" if entry.stored else ("出战中" if entry.active else "交给花园寄养"),_transfer,false,12)
	move.disabled=entry.active or (entry.stored and full)
