extends Node2D
## 只在主视口绘制。房主的后台地图、角色预览与弹窗都不叠加天气。
const Clock := preload("res://tools/sky_clock.gd")
const Icon := preload("res://tools/sky_icon.gd")
const UI := preload("res://tools/harbor_ui.gd")
const Capital := preload("res://tools/capital.gd")
const OUTDOORS := ["city", "plain", "forest", "home"]
# 灯笼中心用皇城底图像素定位，和宫门、商铺共用地图比例。
const LAMPS := [
	Vector2(293, 304), Vector2(1243, 304), Vector2(351, 326), Vector2(1185, 326),
	Vector2(438, 411), Vector2(1098, 411), Vector2(612, 424), Vector2(924, 424),
	Vector2(612, 570), Vector2(924, 570), Vector2(612, 737), Vector2(924, 737),
	Vector2(100, 553), Vector2(294, 553), Vector2(334, 553), Vector2(531, 553),
	Vector2(100, 756), Vector2(294, 756), Vector2(334, 756), Vector2(531, 756),
	Vector2(1072, 614), Vector2(1152, 614), Vector2(1324, 614), Vector2(1402, 614),
	Vector2(1072, 824), Vector2(1152, 824), Vector2(1324, 824), Vector2(1402, 824)
]
const WINDOWS := [
	Vector2(345, 228), Vector2(1190, 228), Vector2(565, 209), Vector2(650, 209),
	Vector2(707, 209), Vector2(768, 209), Vector2(829, 209), Vector2(887, 209),
	Vector2(970, 209), Vector2(768, 893), Vector2(198, 592), Vector2(433, 592),
	Vector2(198, 794), Vector2(433, 794), Vector2(1113, 518), Vector2(1362, 518),
	Vector2(1113, 733), Vector2(1362, 733)
]

var _shade := ColorRect.new()
var _sky := ShaderMaterial.new()
var _lights := Node2D.new()
var _glow := GradientTexture2D.new()
var _badge := CanvasLayer.new()
var _card: Panel
var _text: Label
var _icon := Icon.new()
var _zone := ""
var _last_minute := -1
var _elapsed := 0.0
var _night := 0.0
var _rain := 0.0
var _warmth := 0.0
var _view := Rect2()


func _ready() -> void:
	process_priority = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 2
	_sky.shader = preload("res://tools/sky_light.gdshader")
	_shade.material = _sky
	_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_shade)
	_glow.fill = GradientTexture2D.FILL_RADIAL
	_glow.fill_from = Vector2(0.5, 0.5)
	_glow.fill_to = Vector2(1.0, 0.5)
	_glow.width = 128
	_glow.height = 128
	_glow.gradient = Gradient.new()
	_glow.gradient.offsets = PackedFloat32Array([0.0, 0.14, 0.43, 1.0])
	_glow.gradient.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.72),
		Color(1, 1, 1, 0.27), Color(1, 1, 1, 0.0)])
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_lights.material = add
	_lights.draw.connect(_paint)
	add_child(_lights)
	_badge.layer = 3
	add_child(_badge)
	_card = UI.card(_badge, Rect2(0, 0, 123, 24), Color("102335ed"), UI.EDGE)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.position = Vector2(5, 2)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_icon)
	_text = UI.label(_card, Rect2(26, 0, 93, 24), "", 10, UI.GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_card, Vector2(1, 0))
	hide()
	_badge.hide()


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	var zone := scene.scene_file_path.get_file().get_basename() if scene else ""
	if not get_tree().paused and (zone in OUTDOORS or zone == "arena"):
		GameState.sky.advance(delta)
		_elapsed += delta
	visible = zone in OUTDOORS
	_badge.visible = visible and not GameState.bag_open and not PauseMenu.is_open()
	if not visible:
		return
	if _zone != zone:
		_zone = zone
		match zone:
			"city": _card.position = Vector2(509, 34)
			"home": _card.position = Vector2(509, 73)
			_: _card.position = Vector2(8, 89)
		_sky.set_shader_parameter("field", zone != "city")
		_card.pivot_offset_ratio = Vector2(1, 0) if _card.position.x > 8 else Vector2.ZERO
	var at := GameState.sky.minutes
	if int(at) != _last_minute:
		_last_minute = int(at)
		_icon.set_time(at)
		_text.text = "%s  %s  %s" % [Clock.PERIODS[Clock.period(at)], Clock.time_text(at), Clock.NAMES[Clock.weather(at)]]
	var conditions := Clock.conditions(at)
	_night = Clock.darkness(at)
	_warmth = Clock.warmth(at)
	_rain = conditions.y
	_view = get_canvas_transform().affine_inverse() * get_viewport_rect()
	_shade.visible = _night + _warmth + conditions.x > 0.001
	if _shade.visible:
		_shade.position = _view.position.floor() - Vector2(4, 4)
		_shade.size = _view.size.ceil() + Vector2(8, 8)
		var player := scene.get_node_or_null("Player") as Node2D
		_sky.set_shader_parameter("traveler", player.global_position + Vector2(0, -10) if player else _view.get_center())
		_sky.set_shader_parameter("night", _night)
		_sky.set_shader_parameter("dusk", _warmth)
		_sky.set_shader_parameter("clouds", conditions.x)
		_sky.set_shader_parameter("rain", _rain)
		_sky.set_shader_parameter("drift", _elapsed)
	_lights.visible = _night + _rain + _warmth > 0.001
	if _lights.visible:
		_lights.queue_redraw()


func _halo(pos: Vector2, radius: Vector2, tint: Color) -> void:
	_lights.draw_texture_rect(_glow, Rect2(pos - radius, radius * 2), false, tint)


func _paint() -> void:
	var power := minf(1.0, _night + _warmth * 0.45)
	if _zone == "city" and power > 0.0:
		var bounds := _view.grow(55.0)
		for lamp in LAMPS:
			var p: Vector2 = lamp * Capital.SCALE
			if not bounds.has_point(p):
				continue
			var flicker := power * (0.95 + 0.05 * sin(_elapsed * 3.4 + p.x + p.y))
			_halo(p, Vector2(43, 42), Color(1, 0.44, 0.07, flicker * 0.85))
			_halo(p, Vector2(9, 11), Color(1, 0.86, 0.43, flicker))
			_halo(p + Vector2(0, 28), Vector2(33, 12), Color(1, 0.55, 0.16, flicker * 0.45))
		for window in WINDOWS:
			var p: Vector2 = window * Capital.SCALE
			if bounds.has_point(p):
				_halo(p, Vector2(42, 29), Color(1, 0.37, 0.07, power * 0.72))
				_halo(p, Vector2(17, 11), Color(1, 0.63, 0.15, power * 0.48))
	elif _night > 0.0 and _rain < 0.9:
		_fireflies()
	if _rain > 0.0:
		_drizzle()


func _fireflies() -> void:
	for i in 27:
		var t := _elapsed * (0.55 + 0.04 * (i % 8)) + i * 7.7
		var p := _view.position + Vector2(fposmod(i * 157.5 - _view.position.x + 14 * sin(t), _view.size.x),
			fposmod(i * 93.8 - _view.position.y + 8 * cos(t * 1.2), _view.size.y))
		var glow := _night * (1.0 - _rain) * (0.5 + 0.5 * sin(t * 2))
		_halo(p, Vector2(8, 8), Color(0.57, 1, 0.24, glow * 0.7))
		_lights.draw_rect(Rect2(p, Vector2(1.5, 1.5)), Color(0.94, 1, 0.54, glow))


func _drizzle() -> void:
	# 双层斜雨和短暂的落地水纹。用世界坐标平铺，镜头移动时雨幕不会粘住屏幕。
	var wind := -0.21 + 0.04 * sin(_elapsed * 0.8)
	var area := _view.grow(14.0)
	for i in 168:
		var speed := 167.0 + (i % 7) * 16.0
		var fall := _elapsed * speed
		var drift := -0.21 * fall - 0.05 * speed * cos(_elapsed * 0.8)
		var p := area.position + Vector2(fposmod(i * 233.7 + drift - area.position.x, area.size.x),
			fposmod(i * i * 37.7 + fall - area.position.y, area.size.y))
		var length := 4.0 + (i % 6)
		var tint := Color(0.53, 0.78, 1.0, _rain * (0.22 + 0.04 * (i % 5)))
		_lights.draw_line(p, p + Vector2(wind, 1) * length, tint, 0.85)
		if i < 35:
			var phase := fposmod(_elapsed * 1.75 + i * 0.19, 1.0)
			var cycle := floorf(_elapsed * 1.75 + i * 0.19)
			var hit := area.position + Vector2(fposmod(i * 91.6 + cycle * 164.4 - area.position.x, area.size.x),
				fposmod(i * 163.3 + cycle * 37.7 - area.position.y, area.size.y))
			if _zone == "city" and not _street(hit):
				continue
			_lights.draw_set_transform(hit, 0, Vector2(1.0, 0.38))
			_lights.draw_arc(Vector2.ZERO, 1.0 + phase * 4, 0, TAU, 10,
				Color(0.64, 0.86, 1.0, _rain * 0.46 * (1.0 - phase)), 1.4)
			_lights.draw_set_transform(Vector2.ZERO)


func _street(pos: Vector2) -> bool:
	var pixel := pos / Capital.SCALE
	for block in Capital.BLOCKS:
		if block.has_point(pixel):
			return false
	return true
