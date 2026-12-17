extends CanvasLayer
## 仓库与背包双向调度。出战中的同伴需要先卸下。

const UI := preload("res://tools/harbor_ui.gd")
const Art := preload("res://tools/tide_art.gd")
const PAGE_SIZE := 6

var _panel: Panel
var _list: Control
var _hint: Label
var _page := 0


func _ready() -> void:
	_panel = UI.modal(self, Vector2(604, 320))
	UI.label(_panel,Rect2(16,10,224,24),"精灵仓库 · 花园寄养",16,UI.GOLD)
	UI.button(_panel,Rect2(287,10,102,24),"查看名册",_open_book,false,11)
	var in_park := get_parent().has_method("watch_spirit")
	UI.button(_panel,Rect2(396,10,106,24),"回到花园" if in_park else "进入精灵花园",_visit,true,11)
	UI.button(_panel, Rect2(510, 10, 78, 24), "关闭  Esc", _escape, false, 11)
	_list = Control.new()
	_list.position = Vector2(16, 42)
	_panel.add_child(_list)
	_hint = UI.label(_panel, Rect2(16, 286, 576, 20), "", 11, UI.MUTED)


func _open_book() -> void:
	_escape()
	get_parent().get_node("GardenBook").open()


func _visit() -> void:
	_escape()
	if not get_parent().has_method("watch_spirit"):
		get_parent()._do_action("garden",{})


func toggle() -> void:
	if _panel.visible:
		_escape()
	elif GameState.open_panel(self):
		_page = 0
		_panel.show()
		_refresh()


func _input(event: InputEvent) -> void:
	if not _panel.visible:
		return
	if InputConfig.pressed_event(event, "interact"):
		_escape()
	elif event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.physical_keycode if event.physical_keycode else event.keycode
		if key >= KEY_1 and key <= KEY_6:
			_take(_page * PAGE_SIZE + key - KEY_1)
		elif key == KEY_LEFT:
			_turn_page(-1)
		elif key == KEY_RIGHT:
			_turn_page(1)
		else:
			return
	else:
		return
	get_viewport().set_input_as_handled()


func _escape() -> void:
	_panel.hide()
	GameState.close_panel(self)


func _turn_page(step: int) -> void:
	_page += step
	_refresh()


func _store(i: int) -> void:
	if GameState.store_pet(i):
		_page = floori((GameState.storage.size() - 1) / float(PAGE_SIZE))
		_refresh()


func _take(i: int) -> void:
	if GameState.take_from_storage(i):
		_refresh()


func _refresh() -> void:
	UI.clear(_list)
	var count := GameState.caught.size()
	var stored := GameState.storage.size()
	var full := count >= GameState.BAG_LIMIT
	var pages := maxi(1, ceili(stored / float(PAGE_SIZE)))
	_page = clampi(_page, 0, pages - 1)
	UI.label(_list, Rect2(0, 0, 200, 22), "随身  %d / %d" % [count,GameState.BAG_LIMIT], 13, UI.SEA)
	UI.label(_list, Rect2(294, 0, 160, 22), "花园寄养  %d 只" % stored, 13, UI.SEA)
	UI.rect(_list, Rect2(285, 2, 1, 230), UI.EDGE)
	UI.button(_list, Rect2(462, 0, 25, 22), "‹", _turn_page.bind(-1)).disabled = _page == 0
	UI.label(_list, Rect2(488, 0, 58, 22), "%d / %d" % [_page + 1, pages], 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(_list, Rect2(547, 0, 25, 22), "›", _turn_page.bind(1)).disabled = _page + 1 == pages
	for i in count:
		var y := 30 + i * 35
		var active := i == GameState.pet_index
		var inst: Dictionary = GameState.caught[i]
		UI.icon(_list,Rect2(0,y+1,26,26),Art.portrait(inst.family_id,PetData.form_index(inst)))
		UI.label(_list,Rect2(32,y,177,28),UI.pet_text(inst),11,UI.GOLD if active else UI.TEXT)
		var button := UI.button(_list, Rect2(210, y, 62, 28), "出战中" if active else "寄养", _store.bind(i), false, 11)
		button.disabled = active
	for offset in PAGE_SIZE:
		var i := _page * PAGE_SIZE + offset
		if i >= stored:
			break
		var y := 30 + offset * 35
		var inst: Dictionary = GameState.storage[i]
		UI.label(_list,Rect2(294,y,11,28),str(offset+1),10,UI.MUTED)
		UI.icon(_list,Rect2(307,y+1,26,26),Art.portrait(inst.family_id,PetData.form_index(inst)))
		UI.label(_list,Rect2(339,y,171,28),UI.pet_text(inst),11)
		UI.button(_list, Rect2(510, y, 62, 28), "取出", _take.bind(i), false, 11).disabled = full
	if stored == 0:
		UI.label(_list, Rect2(300, 38, 270, 32), "背包满时，捕捉的精灵会自动寄养。", 11, UI.MUTED)
	if count == 0:
		UI.label(_list, Rect2(0, 38, 270, 32), "背包暂无精灵", 11, UI.MUTED)
	var tip := "背包已满，先寄养一只即可取出。" if full else "1–6 取出本页精灵，← → 翻页。"
	_hint.text = "%s   出战精灵需先收回。  %s 关闭" % [tip, InputConfig.primary_text("interact")]
