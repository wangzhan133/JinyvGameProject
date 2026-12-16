extends RefCounted
## 行走动画只读取逻辑距离。镜头旋转不产生额外步数。
const Art := preload("res://tools/tide_art.gd")
const STRIDE := {
	"watercat": 49.0, "emberfox": 53.0, "grass": 57.0, "rock": 40.0,
	"treant": 56.0, "jelly": 63.0, "sandcrab": 42.0
}

var _sprite: Sprite2D
var _frames: Array[AtlasTexture] = []
var _family := ""
var _last_position := Vector2.ZERO
var _phase := 0.0
var _still := 0.0
var _stride := 1.0
var frame := 0


func setup(sprite: Sprite2D, family: String, stage: int, span: float, origin: Vector2) -> void:
	_sprite = sprite
	_last_position = origin
	_phase = 0.0
	_still = 0.0
	frame = 0
	_family = family
	_sprite.flip_h = false
	_sprite.offset = Vector2.ZERO
	if not STRIDE.has(family):
		_frames = []
		Art.set_companion(sprite, family, stage, span)
		return
	_stride = float(STRIDE[family]) * (1.0 + 0.05 * stage)
	_frames = Art.gait(family, clampi(stage, 0, 2), roundi(span))
	_sprite.texture = _frames[0]
	_sprite.scale = Vector2.ONE
	# 奇数边长的贴图中心在半像素上，左上角和脚底都要落在整数像素。
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.position = Vector2(fmod(span,2.0)*.5,8.0 - span*.5)


func advance(pos: Vector2, delta: float, hidden_in_sand := false) -> void:
	var motion := pos - _last_position
	_last_position = pos
	if _frames.is_empty():
		return
	var distance := motion.length()
	if hidden_in_sand or distance > 50.0:
		_phase = 0.0
		_still = 0.0
	elif distance > 0.06:
		_still = 0.0
		var dx := _sprite.get_canvas_transform().basis_xform(motion).x if _sprite.is_inside_tree() else motion.x
		if absf(dx) > 0.03:
			_sprite.flip_h = dx > 0
		_phase += distance / _stride
	elif _family == "jelly":
		_phase += delta * 0.45
	else:
		# 容忍物理帧与渲染帧不同步，避免高刷新率下每隔一帧回到站姿。
		_still += delta
		if _still > 0.10:
			_phase = 0.0
	_phase = fposmod(_phase, 1.0)
	var next := floori(_phase * _frames.size())
	if frame != next:
		frame = next
		_sprite.texture = _frames[frame]
