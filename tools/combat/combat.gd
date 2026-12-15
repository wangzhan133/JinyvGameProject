extends Node
## 战斗公共反馈：命中停顿、伤害数字、震屏、受击闪白
## 由 project.godot 的 [autoload] 注册为 Combat。

signal cue_played(id: String)

const MAX_NUMBERS := 12
const CUES := {
	"hit": preload("res://assets/sound/hit.wav"),
	"hurt": preload("res://assets/sound/hurt.wav"),
	"dash": preload("res://assets/sound/dash.wav"),
	"dodge": preload("res://assets/sound/dodge.wav"),
	"caught": preload("res://assets/sound/caught.wav"),
	"miss": preload("res://assets/sound/miss.wav"),
	"boon": preload("res://assets/sound/boon.wav"),
	"win": preload("res://assets/sound/win.wav"),
	"lose": preload("res://assets/sound/lose.wav"),
	"tide": preload("res://assets/sound/tide.wav"),
	"whale": preload("res://assets/sound/whale.wav")
}

var _voices: Dictionary = {}
var _last_played: Dictionary = {}

var _hitstop_token := 0
var _shake_token := 0
var _font: Font


func _ready() -> void:
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"
	])
	f.font_weight = 600
	_font = f


## 每种提示使用独立的播放通道，避免连击打断鲸歌或结算音。
func cue(id: String, source: Node = null) -> void:
	if source and source.get_viewport() != get_viewport():
		return
	if InputConfig.sound_level <= 0 or DisplayServer.get_name() == "headless" or not CUES.has(id):
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -500)) < 85:
		return
	_last_played[id] = now
	if not _voices.has(id):
		var player := AudioStreamPlayer.new()
		player.stream = CUES[id]
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_voices[id] = player
	var voice: AudioStreamPlayer = _voices[id]
	voice.volume_db = linear_to_db(InputConfig.sound_level / 100.0)
	voice.play()
	cue_played.emit(id)


func set_volume(level: int) -> void:
	InputConfig.sound_level = clampi(level, 0, 100)
	for player in _voices.values():
		if InputConfig.sound_level == 0:
			player.stop()
		else:
			player.volume_db = linear_to_db(InputConfig.sound_level / 100.0)


## 命中停顿：把整个游戏时间压到 5%，持续 seconds 秒。
## 用真实时间计时，避免被 time_scale 自己拖长。
func hitstop(seconds: float = 0.06) -> void:
	if seconds <= 0.0 or Lan.active:
		return
	_hitstop_token += 1
	var token := _hitstop_token
	Engine.time_scale = 0.05
	await get_tree().create_timer(seconds, true, false, true).timeout
	if token == _hitstop_token:
		Engine.time_scale = 1.0


## 伤害数字：在 pos 处冒一个数字，向上飘并淡出。
func damage_number(parent: Node, pos: Vector2, amount: float, kind: String = "enemy") -> void:
	if parent == null or not is_instance_valid(parent):
		return
	if kind in ["enemy", "crit"]:
		cue("hit", parent)
	var active := Lan.members(parent, "damage_numbers")
	if active.size() >= MAX_NUMBERS:
		active[0].remove_from_group("damage_numbers")
		active[0].queue_free()
	var lbl := Label.new()
	lbl.add_to_group("damage_numbers")
	lbl.text = str(maxi(1, roundi(amount)))
	lbl.z_index = 60
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", 10)
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.08, 0.95))
	match kind:
		"player":
			lbl.add_theme_color_override("font_color", Color(1.0, 0.36, 0.30))
		"crit":
			lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.25))
		"heal":
			lbl.add_theme_color_override("font_color", Color(0.40, 1.0, 0.50))
		_:
			lbl.add_theme_color_override("font_color", Color(1.0, 0.93, 0.76))
	DisplayConfig.adapt(lbl)
	parent.add_child(lbl)
	lbl.global_position = pos + Vector2(-4, -6)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 18.0, 0.5) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.15)
	tw.chain().tween_callback(lbl.queue_free)


## 大字提示（涨潮 / 闪避 / 宠物指令）。
func popup_text(parent: Node, pos: Vector2, text: String, color: Color = Color(1, 1, 1), size: int = 12) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.z_index = 70
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _font:
		lbl.add_theme_font_override("font", _font)
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_constant_override("outline_size", 4)
	lbl.add_theme_color_override("font_outline_color", Color(0.03, 0.05, 0.08, 0.95))
	lbl.add_theme_color_override("font_color", color)
	DisplayConfig.adapt(lbl)
	parent.add_child(lbl)
	lbl.global_position = pos + Vector2(-28, -12)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "global_position:y", lbl.global_position.y - 22.0, 0.7) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tw.chain().tween_callback(lbl.queue_free)


## 震屏：按真实时间震 duration 秒，结束后归位。
func shake(cam: Camera2D, strength: float = 2.0, duration: float = 0.12) -> void:
	if cam == null or not is_instance_valid(cam):
		return
	_shake_token += 1
	var token := _shake_token
	var start := Time.get_ticks_msec()
	while Time.get_ticks_msec() - start < int(duration * 1000.0):
		if token != _shake_token or not is_instance_valid(cam):
			return
		cam.offset = Vector2(
			randf_range(-strength, strength),
			randf_range(-strength, strength)
		)
		await get_tree().process_frame
	if token == _shake_token and is_instance_valid(cam):
		cam.offset = Vector2.ZERO


## 受击闪白：把 CanvasItem 的 modulate 短暂拉亮再还回去。
func flash(node: CanvasItem, color: Color = Color(2.4, 2.4, 2.4), duration: float = 0.08) -> void:
	if node == null or not is_instance_valid(node):
		return
	var key := "_combat_flash_orig"
	if not node.has_meta(key):
		node.set_meta(key, node.modulate)
	node.modulate = color
	await get_tree().create_timer(duration, true, false, true).timeout
	if is_instance_valid(node) and node.has_meta(key):
		node.modulate = node.get_meta(key)
		node.remove_meta(key)
