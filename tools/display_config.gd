extends Node
## 画面保留 640×360 的逻辑坐标。界面额外等比缩小，不改变摄像机、场景或物理坐标。

signal ui_scale_changed(value: Vector2)

const PRESETS := [
	Vector2i(960, 540), Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900),
	Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3200, 1800), Vector2i(3840, 2160),
	Vector2i(1280, 800), Vector2i(1440, 900), Vector2i(1680, 1050), Vector2i(1920, 1200),
	Vector2i(800, 600), Vector2i(1024, 768), Vector2i(1280, 960), Vector2i(1280, 1024),
	Vector2i(2560, 1080), Vector2i(2560, 1600), Vector2i(3440, 1440), Vector2i(3840, 1600)
]
const DEFAULT_SIZE := Vector2i(1280, 720)
var ui_scale := 0.85
var _frame := Vector2i.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var window := get_window()
	window.size_changed.connect(_refresh)
	_refresh()
	if not can_resize():
		return
	if InputConfig.resolution == "native":
		apply_size(screen_size())
		return
	for preset in PRESETS:
		if InputConfig.resolution == "%dx%d" % [preset.x, preset.y] and available(preset):
			apply_size(preset)
			return
	# 换到更小的显示器时，保留能完整显示的窗口和标题栏。
	if window.mode == Window.MODE_WINDOWED and not fits_window(window.size):
		for fallback in [DEFAULT_SIZE, Vector2i(960, 540), Vector2i(800, 600), screen_size()]:
			if apply_size(fallback):
				break


static func scale_for(pixels: Vector2i) -> float:
	# 720p、1080p、1440p 分别显示原界面的 85%、80%、75%，留边不参与计算。
	var height := minf(pixels.y, pixels.x * 9.0 / 16.0)
	return clampf(0.85 - (height - 720.0) / 7200.0, 0.70, 0.90)


func _refresh() -> void:
	var window := get_window()
	if window.mode == Window.MODE_WINDOWED and can_resize():
		_frame = window.get_size_with_decorations() - window.size
	var factor := effective_scale(current_size())
	if not is_equal_approx(ui_scale, factor):
		ui_scale = factor
		ui_scale_changed.emit(Vector2.ONE * ui_scale)


func current_size() -> Vector2i:
	return DEFAULT_SIZE if DisplayServer.get_name() == "headless" else get_window().size


func effective_scale(pixels: Vector2i) -> float:
	if InputConfig.ui_scale_override == InputConfig.AUTO_SCALE:
		return scale_for(pixels)
	return InputConfig.ui_scale_override


func apply_ui_scale(factor: float) -> bool:
	if factor != InputConfig.AUTO_SCALE:
		if not is_finite(factor) or factor < InputConfig.MIN_UI_SCALE or factor > InputConfig.MAX_UI_SCALE:
			return false
	var previous := InputConfig.ui_scale_override
	InputConfig.ui_scale_override = snappedf(factor, InputConfig.SCALE_STEP)
	if not InputConfig.save():
		InputConfig.ui_scale_override = previous
		return false
	_refresh()
	return true


## 只缩放最外层控件。子控件和点击区域自动继承相同变换。
func adapt(control: Control, pivot := Vector2(0.5, 0.5)) -> void:
	control.pivot_offset_ratio = pivot
	# 缩小时保留汉字的细笔画。场景精灵及物品图标继续使用最近邻采样。
	control.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	control.scale = Vector2.ONE * ui_scale
	ui_scale_changed.connect(control.set_scale)


func can_resize() -> bool:
	return DisplayServer.get_name() != "headless" and not get_window().is_embedded()


func screen_size() -> Vector2i:
	return DisplayServer.screen_get_size(get_window().current_screen)


func fits_window(pixels: Vector2i) -> bool:
	var area := DisplayServer.screen_get_usable_rect(get_window().current_screen)
	var outer := pixels + _frame
	return outer.x <= area.size.x and outer.y <= area.size.y


func available(pixels: Vector2i) -> bool:
	if not can_resize() or pixels.x <= 0 or pixels.y <= 0:
		return false
	return pixels == screen_size() or (pixels in PRESETS and fits_window(pixels))


func apply_size(pixels: Vector2i) -> bool:
	if not available(pixels):
		return false
	var window := get_window()
	if pixels == screen_size():
		window.mode = Window.MODE_FULLSCREEN
	else:
		var area := DisplayServer.screen_get_usable_rect(window.current_screen)
		window.mode = Window.MODE_WINDOWED
		window.size = pixels
		var inset := window.position - window.get_position_with_decorations()
		window.position = area.position + (area.size - window.get_size_with_decorations()) / 2 + inset
	_refresh()
	return true


func confirm_size(pixels: Vector2i) -> bool:
	if not available(pixels) or get_window().size != pixels:
		return false
	var before := InputConfig.resolution
	InputConfig.resolution = "native" if pixels == screen_size() else "%dx%d" % [pixels.x, pixels.y]
	if InputConfig.save():
		return true
	InputConfig.resolution = before
	return false
