extends Panel
## 发现端口只在打开加入面板时监听；无法接收广播时仍可手动直连。

signal back
signal resume

const UI := preload("res://tools/harbor_ui.gd")

var _setup: Control
var _room: Control
var _name_input: LineEdit
var _address: LineEdit
var _port: LineEdit
var _notice: Label
var _list: Control
var _listener: PacketPeerUDP
var _rooms := {}
var _next_poll := 0
var _host: Button
var _join: Button
var _cancel: Button
var _ip_index := 0


func _ready() -> void:
	position = Vector2(66, 33)
	size = Vector2(508, 294)
	add_theme_stylebox_override("panel", UI.box(UI.INK, Color("558497")))
	UI.label(self, Rect2(20, 10, 280, 28), "鲸阙皇城 · 局域网联机", 17)
	UI.button(self, Rect2(404, 12, 84, 25), "返回  Esc", back.emit, false, 11)
	UI.rect(self, Rect2(20, 45, 468, 1), UI.EDGE)
	_setup = Control.new()
	add_child(_setup)
	_room = Control.new()
	add_child(_room)
	UI.label(_setup, Rect2(20, 54, 61, 26), "昵称", 12, UI.MUTED)
	_name_input = _input_box(Rect2(68, 54, 142, 26), "可选，最多 8 字", 8)
	UI.label(_setup, Rect2(226, 54, 40, 26), "端口", 12, UI.MUTED)
	_port = _input_box(Rect2(267, 54, 78, 26), "", 5)
	_port.text = str(Lan.PORT)
	_host = UI.button(_setup, Rect2(360, 53, 128, 28), "创建房间", _create, true)
	UI.label(_setup, Rect2(20, 88, 44, 26), "房主 IP", 11, UI.MUTED)
	_address = _input_box(Rect2(68, 88, 277, 26), "输入房主的局域网 IPv4 地址", 15)
	_address.text_submitted.connect(func(_value): _connect_room())
	_join = UI.button(_setup, Rect2(360, 87, 128, 28), "加入房间", _connect_room)
	UI.label(_setup, Rect2(20, 124, 275, 24), "附近的房间", 12, UI.SEA)
	UI.label(_setup, Rect2(222, 124, 266, 24), "同一局域网  ·  最多 4 人", 11, UI.MUTED, HORIZONTAL_ALIGNMENT_RIGHT)
	_list = Control.new()
	_setup.add_child(_list)
	_cancel = UI.button(_setup, Rect2(173, 179, 162, 30), "取消连接", Lan.leave.bind("已取消连接。"))
	_notice = UI.label(self, Rect2(20, 257, 468, 26), "", 11, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	Lan.changed.connect(_refresh)
	visibility_changed.connect(_refresh)
	hide()


func _input_box(area: Rect2, hint: String, limit: int) -> LineEdit:
	var box := LineEdit.new()
	box.position = area.position
	box.size = area.size
	box.placeholder_text = hint
	box.max_length = limit
	box.add_theme_font_override("font", UI.font())
	box.add_theme_font_size_override("font_size", 12)
	box.add_theme_stylebox_override("normal", UI.box(Color("0b1e2e"), UI.EDGE))
	box.add_theme_stylebox_override("focus", UI.box(Color("0b1e2e"), UI.SEA))
	_setup.add_child(box)
	return box


func open() -> void:
	show()


func show_notice(text: String) -> void:
	_notice.text = text


func _create() -> void:
	Lan.host(_name_input.text, _number())


func _number() -> int:
	return int(_port.text) if _port.text.is_valid_int() else 0


func _connect_room() -> void:
	Lan.join(_name_input.text, _address.text, _number())


func _refresh() -> void:
	if _listener:
		_listener.close()
		_listener = null
	_rooms.clear()
	if not visible:
		return
	_setup.visible = not Lan.active
	_room.visible = Lan.active
	_notice.text = ""
	if Lan.active:
		_draw_room()
		return
	_cancel.visible = Lan.connecting
	_list.visible = not Lan.connecting
	_host.disabled = Lan.connecting
	_join.disabled = Lan.connecting
	for input in [_name_input, _address, _port]:
		input.editable = not Lan.connecting
	if not Lan.connecting:
		_listener = PacketPeerUDP.new()
		if _listener.bind(Lan.BEACON_PORT, "0.0.0.0") != OK:
			_listener = null
		_draw_list()


func _draw_room() -> void:
	UI.clear(_room)
	var location := {"city": "鲸阙皇城", "plain": "平原", "forest": "树林"}
	UI.label(_room, Rect2(20, 51, 170, 25), "%s  ·  %d / %d 人" % [
		location[Lan.zone], Lan.roster.size(), Lan.CAPACITY], 13, UI.SEA)
	UI.label(_room, Rect2(200, 51, 288, 25), "UDP  %d" % Lan.port, 12, UI.GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	var i := 0
	for id in Lan.roster:
		var row := UI.card(_room, Rect2(20, 82 + 36 * i, 212, 31))
		var role := "房主" if id == 1 else "队员"
		UI.label(row, Rect2(9, 0, 44, 31), role, 11, UI.GOLD if id == 1 else UI.MUTED)
		UI.label(row, Rect2(44, 0, 121, 31), str(Lan.roster[id]) + (" (我)" if id == Lan.local_id else ""), 11)
		UI.label(row, Rect2(165, 0, 39, 31), location[Lan.locations[id]], 11, UI.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
		i += 1
	var note := "可独自出城，进入同一地图即可会合。\n同图共享掉落和清图奖励，精灵归投球者。"
	if Lan.in_field():
		note = "探索中，菜单不会暂停战斗。\n按 %s 单独回城，队友可继续探索。" % InputConfig.primary_text("map_return")
	UI.label(_room, Rect2(248, 80, 244, 47), note, 11, UI.TEXT)
	if Lan.hosting:
		var addresses := Lan.addresses
		UI.label(_room, Rect2(248, 129, 226, 20), "房主 IP · 选择与队友同网段的地址", 11, UI.MUTED)
		if addresses.is_empty():
			UI.label(_room, Rect2(248, 152, 240, 26), "请检查局域网连接", 11, UI.CORAL)
		else:
			_ip_index %= addresses.size()
			var ip := addresses[_ip_index]
			UI.button(_room, Rect2(248, 152, 148, 26), ip + "  复制", _copy_ip.bind(ip), false, 11)
			if addresses.size() > 1:
				var text := "切换 %d/%d" % [_ip_index + 1, addresses.size()]
				UI.button(_room, Rect2(402, 152, 86, 26), text, _next_ip, false, 11)
	else:
		UI.label(_room, Rect2(248, 131, 240, 44), "进度保存在本机。离开房间后，\n可以从鲸阙皇城继续单人冒险。", 11, UI.MUTED)
	UI.button(_room, Rect2(248, 194, 112, 31), "解散房间" if Lan.hosting else "离开房间", _leave)
	UI.button(_room, Rect2(374, 194, 114, 31), "继续游戏", resume.emit, true)
	_notice.text = "按 Esc 返回队伍菜单，联机期间游戏持续运行。"


func _leave() -> void:
	Lan.leave("房间已解散。" if Lan.hosting else "已离开房间。")


func _copy_ip(ip: String) -> void:
	DisplayServer.clipboard_set(ip)
	show_notice("已复制房主 IP · " + ip)


func _next_ip() -> void:
	_ip_index += 1
	_draw_room()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if not _listener or now < _next_poll:
		return
	_next_poll = now + 250
	var dirty := false
	for i in mini(_listener.get_available_packet_count(), 16):
		var packet := _listener.get_packet()
		var ip := _listener.get_packet_ip()
		if packet.size() > 96 or not Lan.lan_address(ip):
			continue
		var info := packet.get_string_from_utf8().split("|")
		if info.size() != 4 or info[0] != Lan.PROTOCOL or not info[1].is_valid_int() or not info[2].is_valid_int():
			continue
		var key := ip + ":" + info[1]
		var title := "%s  ·  %d / 4" % [Lan.clean_name(info[3]), clampi(int(info[2]), 1, 4)]
		if not _rooms.has(key) or title != _rooms[key].title:
			dirty = true
		_rooms[key] = {"ip": ip, "port": info[1], "title": title, "until": now + 3500}
	for key in _rooms.keys():
		if now > _rooms[key].until:
			_rooms.erase(key)
			dirty = true
	if dirty:
		_draw_list()


func _draw_list() -> void:
	UI.clear(_list)
	if _rooms.is_empty():
		var tip := "正在查找房间… 也可以直接输入房主 IP 和端口。" if _listener else "自动发现不可用，请输入房主 IP 和端口。"
		UI.label(_list, Rect2(20, 152, 468, 90), tip, 11, UI.MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		return
	var y := 151
	for key in _rooms.keys().slice(0, 3):
		var info: Dictionary = _rooms[key]
		var row := UI.button(_list, Rect2(20, y, 468, 31), "", _select.bind(info))
		UI.label(row, Rect2(12, 0, 166, 31), info.title, 11)
		UI.label(row, Rect2(185, 0, 215, 31), key, 11, UI.MUTED)
		UI.label(row, Rect2(405, 0, 52, 31), "加入", 12, UI.SEA, HORIZONTAL_ALIGNMENT_RIGHT)
		y += 35


func _select(info: Dictionary) -> void:
	_address.text = info.ip
	_port.text = info.port
	_connect_room()
