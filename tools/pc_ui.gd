extends CanvasLayer
## 仓库与背包双向调度。出战中的同伴需要先卸下。

const UI := preload("res://tools/harbor_ui.gd")
const PAGE_SIZE := 6

var _panel: Panel
var _list: Control
var _hint: Label
var _page := 0


func _ready() -> void:
	_panel = UI.modal(self, Vector2(604, 320))
	UI.label(_panel, Rect2(16, 10, 200, 24), "精灵仓库", 17)
	UI.button(_panel, Rect2(510, 10, 78, 24), "关闭  Esc", _escape, false, 11)
	_list = Control.new()
	_list.position = Vector2(16, 42)
	_panel.add_child(_list)
	_hint = UI.label(_panel, Rect2(16, 286, 576, 20), "", 11, UI.MUTED)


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
	UI.label(_list, Rect2(0, 0, 200, 22), "背包  %d / 6" % count, 13, UI.SEA)
	UI.label(_list, Rect2(294, 0, 160, 22), "仓库  %d 只" % stored, 13, UI.SEA)
	UI.rect(_list, Rect2(285, 2, 1, 230), UI.EDGE)
	UI.button(_list, Rect2(462, 0, 25, 22), "‹", _turn_page.bind(-1)).disabled = _page == 0
	UI.label(_list, Rect2(488, 0, 58, 22), "%d / %d" % [_page + 1, pages], 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	UI.button(_list, Rect2(547, 0, 25, 22), "›", _turn_page.bind(1)).disabled = _page + 1 == pages
	for i in count:
		var y := 30 + i * 35
		var active := i == GameState.pet_index
		var name_text := ("★ " if active else "") + UI.pet_text(GameState.caught[i])
		UI.label(_list, Rect2(0, y, 208, 28), name_text, 11, UI.GOLD if active else UI.TEXT)
		var button := UI.button(_list, Rect2(210, y, 62, 28), "出战中" if active else "存入", _store.bind(i), false, 11)
		button.disabled = active
	for offset in PAGE_SIZE:
		var i := _page * PAGE_SIZE + offset
		if i >= stored:
			break
		var y := 30 + offset * 35
		var name_text := "%d  %s" % [offset + 1, UI.pet_text(GameState.storage[i])]
		UI.label(_list, Rect2(294, y, 210, 28), name_text, 11)
		UI.button(_list, Rect2(510, y, 62, 28), "取出", _take.bind(i), false, 11).disabled = full
	if stored == 0:
		UI.label(_list, Rect2(300, 38, 270, 32), "背包满后，新伙伴会在这里等你。", 11, UI.MUTED)
	if count == 0:
		UI.label(_list, Rect2(0, 38, 270, 32), "背包暂无精灵", 11, UI.MUTED)
	var tip := "背包已满，先存入一只即可取出。" if full else "1–6 取出本页精灵，← → 翻页。"
	_hint.text = "%s   出战精灵需先卸下。  %s 关闭" % [tip, InputConfig.primary_text("interact")]
