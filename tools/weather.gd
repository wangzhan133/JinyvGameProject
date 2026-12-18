extends Node2D
## 时钟和屏幕 HUD 不受等距投影影响。只有本地正在游玩的视口拥有一套天气。
const Clock := preload("res://tools/sky_clock.gd")
const Icon := preload("res://tools/sky_icon.gd")
const UI := preload("res://tools/harbor_ui.gd")
const OUTDOORS := ["city","wild","home","garden"]

var _badge := CanvasLayer.new()
var _card: Panel
var _text: Label
var _icon := Icon.new()
var _compass := preload("res://tools/pixel/compass.gd").new()
var _zone := ""
var _last_minute := -1
var _elapsed := 0.0
var _night := 0.0
var _rain := 0.0
var snow := 0.0
var cover := 0.0
var warmth := 0.0
var clouds := 0.0
var waterline := 0.5
var sheen := 0.0
var wind := 0.0
var wind_travel := 0.0


func _ready() -> void:
	process_priority = 90
	process_mode = Node.PROCESS_MODE_ALWAYS
	_badge.layer = 3
	_badge.add_child(_compass)
	add_child(_badge)
	_card = UI.card(_badge,Rect2(0,0,123,24),UI.CARD,UI.EDGE)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_icon.position = Vector2(5,2)
	_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.add_child(_icon)
	_text = UI.label(_card,Rect2(26,0,93,24),"",10,UI.GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	DisplayConfig.adapt(_card,Vector2(1,0))
	_card.add_to_group("wall_hud")
	hide()
	_badge.hide()


## 贴近北墙时，让挡住旅人的那块界面淡出。鼠标移回工具栏即可正常查看与点击。
func _clear_sight(scene: Node, building: bool, delta: float) -> void:
	var player := scene.get_node_or_null("Player") as Node2D
	if not player:
		return
	var body := Rect2(player.get_global_transform_with_canvas().origin - Vector2(15, 36), Vector2(30, 43))
	var mouse := get_viewport().get_mouse_position()
	var placing := building and mouse.y >= 32.0 and mouse.y < 80.0
	for panel: Control in get_tree().get_nodes_in_group("wall_hud"):
		if panel.get_viewport() != get_viewport() or not panel.is_visible_in_tree():
			continue
		var area := panel.get_global_rect()
		var fade := (placing or area.intersects(body)) and not area.has_point(mouse)
		panel.modulate.a = move_toward(panel.modulate.a, 0.13 if fade else 1.0, delta * 11.0)


func _process(delta: float) -> void:
	var scene := get_tree().current_scene
	var zone := scene.scene_file_path.get_file().get_basename() if scene else ""
	if not get_tree().paused and (zone in OUTDOORS or zone == "arena"):
		GameState.sky.advance(delta)
		_elapsed += delta
	visible = zone in OUTDOORS
	# 家园建造栏与资源栏共用院墙上方的空间，切换时不压住最后一个建筑按钮。
	var building: bool = zone == "home" and scene._build_mode
	_badge.visible = visible and not building and not GameState.bag_open and not PauseMenu.is_open()
	if _zone != zone:
		_zone = zone
		match zone:
			"city","garden": _card.position = Vector2(509, 34)
			"home": _card.position = Vector2(509, 3)
			_: _card.position = Vector2(8, 89)
		_card.pivot_offset_ratio = Vector2(1, 0) if _card.position.x > 8 else Vector2.ZERO
		_compass.visible = zone in ["wild","city","garden"]
		_compass.position = Vector2(589, 56)
		_card.modulate.a = 1.0
	if zone in ["city","garden"]:
		_compass.position = Vector2(roundf(590.-128.*DisplayConfig.ui_scale),_card.position.y)
	if zone == "home":
		_clear_sight(scene, building, delta)
	var at := GameState.sky.minutes
	if int(at) != _last_minute:
		_last_minute = int(at)
		_icon.set_time(at)
		_text.text = "%s  %s  %s" % [Clock.PERIODS[Clock.period(at)],Clock.time_text(at),Clock.NAMES[Clock.weather(at)]]
	var conditions := Clock.conditions(at)
	_night = Clock.darkness(at) if visible else 0.0
	warmth = Clock.warmth(at) if visible else 0.0
	_rain = conditions.y if visible else 0.0
	sheen = Clock.sheen(at,_rain) if visible else 0.
	clouds = conditions.x if visible else 0.0
	snow = Clock.snowfall(at) if visible else 0.0
	cover = Clock.cover(at) if visible else 0.0
	waterline = Clock.waterline(at) if visible else 0.5
	wind = -0.32 + 0.13*sin(_elapsed*.58) + 0.08*sin(_elapsed*1.71)
	wind_travel = drift_at(_elapsed)


# 对上面的风速积分。时间越长，阵风也只改变漂移速度，不会把过去的路程重新计算。
static func drift_at(t: float) -> float:
	return -.32*t + .13/.58*(1.-cos(t*.58)) + .08/1.71*(1.-cos(t*1.71))


func apply_to(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("clock",_elapsed)
	mat.set_shader_parameter("night",_night)
	mat.set_shader_parameter("dusk",warmth)
	mat.set_shader_parameter("clouds",clouds)
	mat.set_shader_parameter("rain",_rain)
	mat.set_shader_parameter("wet_stone",sheen)
	mat.set_shader_parameter("snow_cover",cover)
	mat.set_shader_parameter("waterline",waterline)
	mat.set_shader_parameter("wind",wind)
	mat.set_shader_parameter("wind_travel",wind_travel)
