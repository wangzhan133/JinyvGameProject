extends Node
## 战斗公共反馈：命中停顿、伤害数字、震屏、受击闪白
## 由 project.godot 的 [autoload] 注册为 Combat。

signal cue_played(id: String)
signal audio_stopping

const MAX_NUMBERS := 12
const AUDIBLE_RADIUS := 420.0
const Bank := preload("res://tools/combat/sound_bank.gd")
const CUES := Bank.TRACKS
const AIR := ["air_wind","air_woods","air_surf","air_rain"]
var _air_level := {}
var _air_voices := {}
var _ear := Vector2.ZERO
var _gains := {}
var _closing := false

var _voices: Dictionary = {}
var _last_played: Dictionary = {}

var _hitstop_token := 0
var _shake_token := 0
var _font: Font


func _ready() -> void:
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(finish)
	var f := SystemFont.new()
	f.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC"
	])
	f.font_weight = 600
	_font = f


## 先让混音器释放正在循环的播放实例，再销毁场景树。音量偏好不随退出改变。
func finish() -> void:
	if _closing: return
	_closing = true
	var tree := get_tree()
	audio_stopping.emit()
	for voice in _voices.values()+_air_voices.values():
		voice.stop()
	# 音效静音时，混音器仍可能持有正在循环的音乐。
	await tree.create_timer(.09,true,false,true).timeout
	tree.quit()


func _exit_tree() -> void:
	for voice in _voices.values():
		voice.stop()
		voice.stream = null
	_voices.clear()
	for voice in _air_voices.values():
		voice.stop()
		voice.stream = null
	_air_voices.clear()


## 战斗由房主在实际动作帧发声，房主静音不影响队友，背景地图也不会串音。
func cue(id: String, source: Node = null) -> void:
	if source is Node2D and source.is_inside_tree():
		if Lan.hosting:
			Lan.broadcast_cue(source,id)
		if source.get_viewport()!=get_viewport():
			return
		at_point(id,source.global_position)
	elif not source or source.get_viewport()==get_viewport():
		_play(id,1.)


func at_point(id: String, pos: Vector2, gain := 1.0, pitch := 1.0) -> void:
	var scene := get_tree().current_scene
	var listener := scene.get_node_or_null("Player") as Node2D if scene else null
	if listener: _ear = listener.global_position
	var distance := _ear.distance_to(pos)
	if distance < AUDIBLE_RADIUS:
		_play(id, gain * (1. - smoothstep(62., AUDIBLE_RADIUS, distance)), pitch)


func _play(id: String, gain: float, pitch := 1.0) -> void:
	if _closing or InputConfig.sound_level<=0 or DisplayServer.get_name()=="headless" or not CUES.has(id) or id in AIR:
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_played.get(id, -500)) < (55 if id=="ui" else 75):
		return
	_last_played[id] = now
	if not _voices.has(id):
		var player := AudioStreamPlayer.new()
		player.stream = CUES[id]
		player.max_polyphony = 2
		player.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(player)
		_voices[id] = player
	var voice: AudioStreamPlayer = _voices[id]
	_gains[id] = gain
	voice.pitch_scale = pitch
	voice.volume_db = linear_to_db(maxf(.0001,InputConfig.sound_level/100.*gain))
	voice.play()
	cue_played.emit(id)


## 海浪、风、枝叶和雨各自淡入淡出，始终只保留四条循环声轨。
func ambience(dt: float, woods: float, water: float, rain: float, outdoors: bool) -> void:
	if _closing or InputConfig.sound_level<=0 or DisplayServer.get_name()=="headless": return
	var levels := [.26*(1.-rain*.61), .41*woods*(1.-rain*.64), .34*water, .53*rain]
	for i in AIR.size():
		var id: String = AIR[i]
		var level := move_toward(_air_level.get(id,0.),levels[i] if outdoors else 0.,dt*.36)
		_air_level[id] = level
		if level<=.001:
			if _air_voices.has(id): _air_voices[id].stop()
			continue
		if not _air_voices.has(id):
			var track := AudioStreamPlayer.new()
			track.stream = CUES[id]
			add_child(track)
			_air_voices[id] = track
		var voice: AudioStreamPlayer = _air_voices[id]
		voice.volume_db = linear_to_db(level * InputConfig.sound_level/100.)
		if not voice.playing: voice.play()


func set_volume(level: int) -> void:
	InputConfig.sound_level = clampi(level, 0, 100)
	for id in _voices:
		if InputConfig.sound_level == 0:
			_voices[id].stop()
		else:
			_voices[id].volume_db = linear_to_db(maxf(.0001,_gains[id] * InputConfig.sound_level/100.))
	for id in _air_voices:
		if InputConfig.sound_level==0:
			_air_voices[id].stop()
		else:
			_air_voices[id].volume_db = linear_to_db(maxf(.0001,_air_level[id]*InputConfig.sound_level/100.))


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


## 世界锚点留在受击处，浮字在屏幕局部坐标中上升。转动时方向和字号不变。
func feedback(parent: Node, pos: Vector2, label: Label, lift: float) -> Node2D:
	var pin := Node2D.new()
	pin.name = "Feedback"
	pin.add_to_group("upright_text")
	pin.z_index = 3450
	parent.add_child(pin)
	pin.global_position = pos
	pin.set_meta("anchor",pos)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size.x = maxf(label.size.x,label.get_combined_minimum_size().x)
	label.position = Vector2(-roundf(label.size.x*.5),-lift)
	DisplayConfig.adapt(label,Vector2(.5,1.))
	pin.add_child(label)
	return pin


## 伤害数字：在 pos 处冒一个数字，向上飘并淡出。
func damage_number(parent: Node, pos: Vector2, amount: float, kind: String = "enemy") -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var active := Lan.members(parent, "damage_numbers")
	if active.size() >= MAX_NUMBERS:
		active[0].remove_from_group("damage_numbers")
		active[0].queue_free()
	var lbl := Label.new()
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
	var pin := feedback(parent,pos,lbl,27.)
	pin.add_to_group("damage_numbers")
	var tw := pin.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 18.0, 0.5) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.35).set_delay(0.15)
	tw.chain().tween_callback(pin.queue_free)


## 大字提示（涨潮 / 闪避 / 宠物指令）。
func popup_text(parent: Node, pos: Vector2, text: String, color: Color = Color(1, 1, 1),
		size: int = 12, skill_actor: Node2D = null) -> void:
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
	var pin := feedback(parent,pos,lbl,0. if skill_actor else 55.)
	if skill_actor:
		pin.set_meta("skill_actor", weakref(skill_actor))
	var tw := pin.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 22.0, 0.7) \
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tw.chain().tween_callback(pin.queue_free)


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
