extends Node
## 键位、音乐、音效和已确认的显示选项保存在 user://controls.json。

signal changed

const SAVE_PATH := "user://controls.json"
const AUTO_SCALE := 0.0
const MIN_UI_SCALE := 0.25
const MAX_UI_SCALE := 1.0
const SCALE_STEP := 0.01

const ACTION_ORDER := [
	"move_up", "move_down", "move_left", "move_right",
	"attack", "dash", "skill", "pet_cmd", "mark", "catch",
	"interact", "bag", "map_return", "heal", "turn_left", "turn_right",
]

const DEFAULTS := {
	"move_up": {"name": "向上移动", "keys": [KEY_W, KEY_UP], "mouse": -1},
	"move_down": {"name": "向下移动", "keys": [KEY_S, KEY_DOWN], "mouse": -1},
	"move_left": {"name": "向左移动", "keys": [KEY_A, KEY_LEFT], "mouse": -1},
	"move_right": {"name": "向右移动", "keys": [KEY_D, KEY_RIGHT], "mouse": -1},
	"attack": {"name": "普攻", "keys": [KEY_J], "mouse": MOUSE_BUTTON_LEFT},
	"dash": {"name": "闪避", "keys": [KEY_SPACE], "mouse": -1},
	"skill": {"name": "战技", "keys": [KEY_E], "mouse": -1},
	"pet_cmd": {"name": "宠物指令", "keys": [KEY_R], "mouse": -1},
	"mark": {"name": "标记目标", "keys": [], "mouse": MOUSE_BUTTON_RIGHT},
	"catch": {"name": "投球", "keys": [KEY_Q], "mouse": -1},
	"interact": {"name": "交互", "keys": [KEY_F], "mouse": -1},
	"bag": {"name": "背包", "keys": [KEY_TAB], "mouse": -1},
	"heal": {"name": "使用潮露果", "keys": [KEY_C], "mouse": -1},
	"turn_left": {"name": "视角左转", "keys": [KEY_Z], "mouse": -1},
	"turn_right": {"name": "视角右转", "keys": [KEY_X], "mouse": -1},
	"map_return": {"name": "皇城指南 / 回城", "keys": [KEY_M], "mouse": -1},
}

var bindings: Dictionary = {}
var sound_level := 45
var music_level := 30
var resolution := ""
var ui_scale_override := AUTO_SCALE
var sandbox := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_reset_memory()
	_load()


func action_ids() -> Array:
	return ACTION_ORDER.duplicate()


func action_name(id: String) -> String:
	var d: Dictionary = DEFAULTS.get(id, {})
	return str(d.get("name", id))


func is_pressed(id: String) -> bool:
	if not bindings.has(id):
		return false
	var b: Dictionary = bindings[id]
	for k in b.get("keys", []):
		if Input.is_physical_key_pressed(int(k)):
			return true
	var m := int(b.get("mouse", -1))
	return m > 0 and Input.is_mouse_button_pressed(m)


## 交互、投球和切换指令用按下事件，长按只触发一次。
func pressed_event(event: InputEvent, id: String) -> bool:
	var bind: Dictionary = bindings.get(id, {})
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		return event.pressed and not event.echo and code in bind.get("keys", [])
	if event is InputEventMouseButton:
		return event.pressed and event.button_index == int(bind.get("mouse", -1))
	return false


func action_text(id: String) -> String:
	var b: Dictionary = bindings.get(id, {})
	var parts: Array[String] = []
	var m := int(b.get("mouse", -1))
	if m > 0:
		parts.append(_mouse_name(m))
	for k in b.get("keys", []):
		var kk := int(k)
		if kk > 0:
			parts.append(_key_name(kk))
	if parts.is_empty():
		return "未绑定"
	return " / ".join(parts)


func primary_text(id: String) -> String:
	var b: Dictionary = bindings.get(id, {})
	var m := int(b.get("mouse", -1))
	if m > 0:
		return _mouse_name(m)
	for k in b.get("keys", []):
		var kk := int(k)
		if kk > 0:
			return _key_name(kk)
	return "未绑定"


func short_hint() -> String:
	var move := "%s%s%s%s" % [
		primary_text("move_up"), primary_text("move_left"),
		primary_text("move_down"), primary_text("move_right"),
	]
	return "%s 移动 · %s 普攻 · %s 闪避 · %s 战技 · %s 宠物 · %s 投球 · %s 交互 · Esc 菜单" % [
		move, primary_text("attack"), primary_text("dash"), primary_text("skill"),
		primary_text("pet_cmd"), primary_text("catch"), primary_text("interact"),
	]


func rebind(id: String, key: int, mouse: int) -> String:
	if not bindings.has(id):
		return "未知操作"
	if key <= 0 and mouse <= 0:
		return "没有捕获到按键"
	if key == KEY_ESCAPE:
		return "Esc 已用于菜单"
	if mouse in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		return "鼠标滚轮用于调整视野"
	if key == KEY_B or (key >= KEY_1 and key <= KEY_6):
		return "B 与数字 1–6 用于建造和精灵管理"
	var conflict := find_conflict(id, key, mouse)
	if conflict != "":
		return "已被【%s】使用" % action_name(conflict)
	# 重新绑定会替换旧键，避免旧鼠标键继续占用且提示仍显示旧值。
	bindings[id] = {"keys": [key] if key > 0 else [], "mouse": mouse if mouse > 0 else -1}
	save()
	changed.emit()
	return ""


func find_conflict(id: String, key: int, mouse: int) -> String:
	for other in ACTION_ORDER:
		if other == id:
			continue
		var b: Dictionary = bindings.get(other, {})
		if key > 0:
			for k in b.get("keys", []):
				if int(k) == key:
					return str(other)
		if mouse > 0 and int(b.get("mouse", -1)) == mouse:
			return str(other)
	return ""


func reset_defaults() -> void:
	_reset_memory()
	save()
	changed.emit()


func save() -> bool:
	if sandbox:
		return true
	var out := {}
	for id in ACTION_ORDER:
		out[id] = bindings[id]
	var temporary := SAVE_PATH + ".tmp"
	var f := FileAccess.open(temporary, FileAccess.WRITE)
	if not f:
		return false
	var written := f.store_string(JSON.stringify({
		"bindings": out, "sound_level": sound_level, "music_level": music_level, "resolution": resolution,
		"ui_scale": ui_scale_override
	}))
	f.flush()
	var ok := written and f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(SAVE_PATH)) == OK


func _reset_memory() -> void:
	bindings = DEFAULTS.duplicate(true)


func _load() -> void:
	var path := SAVE_PATH
	if not FileAccess.file_exists(path):
		var paths := GameState.legacy_paths("controls.json")
		if paths.is_empty():
			return
		path = paths.front()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return
	var d: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (d is Dictionary):
		return
	if typeof(d.get("sound_level")) in [TYPE_INT, TYPE_FLOAT]:
		sound_level = clampi(int(d.sound_level), 0, 100)
	if typeof(d.get("music_level")) in [TYPE_INT, TYPE_FLOAT]:
		music_level = clampi(int(d.music_level), 0, 100)
	elif sound_level == 0:
		# 旧版只有一个音量选项，尊重已经选择静音的玩家。
		music_level = 0
	if d.get("resolution") is String:
		resolution = d.resolution
	var factor = d.get("ui_scale", AUTO_SCALE)
	if typeof(factor) in [TYPE_INT, TYPE_FLOAT] and factor >= MIN_UI_SCALE and factor <= MAX_UI_SCALE:
		ui_scale_override = snappedf(factor, SCALE_STEP)
	else:
		ui_scale_override = AUTO_SCALE
	var saved: Variant = d.get("bindings", {})
	if not (saved is Dictionary):
		return
	for id in ACTION_ORDER:
		if not saved.get(id) is Dictionary or not saved[id].get("keys", []) is Array:
			continue
		var s: Dictionary = saved[id]
		var keys: Array = []
		for k in s.get("keys", []):
			var kk := int(k)
			if kk > 0:
				keys.append(kk)
		var mouse := int(s.get("mouse", -1))
		if mouse in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			continue
		bindings[id] = {"keys": keys, "mouse": mouse}
	# 旧档绑定优先，为后续新增的按键选择空闲键。
	for id in ["heal", "turn_left", "turn_right"]:
		if saved.has(id) or find_conflict(id, DEFAULTS[id].keys[0], -1).is_empty():
			continue
		bindings[id]["keys"] = []
		for alternate in [KEY_V, KEY_H, KEY_G, KEY_X, KEY_Z, KEY_COMMA, KEY_PERIOD]:
			if find_conflict(id, alternate, -1).is_empty():
				bindings[id]["keys"] = [alternate]
				break


func _key_name(k: int) -> String:
	var s := OS.get_keycode_string(k)
	match s:
		"Space":
			return "空格"
		"Up":
			return "↑"
		"Down":
			return "↓"
		"Left":
			return "←"
		"Right":
			return "→"
		"Escape":
			return "Esc"
		"Tab":
			return "Tab"
		_:
			return s


func _mouse_name(m: int) -> String:
	match m:
		MOUSE_BUTTON_LEFT:
			return "左键"
		MOUSE_BUTTON_RIGHT:
			return "右键"
		MOUSE_BUTTON_MIDDLE:
			return "中键"
		MOUSE_BUTTON_XBUTTON1:
			return "侧键1"
		MOUSE_BUTTON_XBUTTON2:
			return "侧键2"
		_:
			return "鼠标%d" % m
