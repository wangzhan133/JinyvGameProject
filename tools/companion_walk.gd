extends RefCounted
## 每个形态有相同的纵向基线和六个独立的横向取样框。
## 每行依次为顶部、帧高和六组（左边缘，宽度）。保留兔子起跳和落地的高差。
const Art := preload("res://tools/tide_art.gd")
const ROWS := {
	"watercat": [
		[55, 191, Vector2i(67, 197), Vector2i(356, 197), Vector2i(644, 202), Vector2i(932, 208), Vector2i(1219, 215), Vector2i(1521, 198)],
		[310, 220, Vector2i(55, 224), Vector2i(346, 222), Vector2i(635, 223), Vector2i(922, 230), Vector2i(1214, 234), Vector2i(1514, 220)],
		[574, 267, Vector2i(43, 252), Vector2i(330, 261), Vector2i(620, 258), Vector2i(907, 259), Vector2i(1190, 280), Vector2i(1502, 246)]
	],
	"emberfox": [
		[75, 164, Vector2i(73, 195), Vector2i(357, 196), Vector2i(641, 201), Vector2i(922, 203), Vector2i(1214, 199), Vector2i(1523, 204)],
		[319, 195, Vector2i(48, 237), Vector2i(338, 235), Vector2i(626, 243), Vector2i(916, 251), Vector2i(1209, 243), Vector2i(1506, 243)],
		[570, 259, Vector2i(34, 260), Vector2i(333, 251), Vector2i(618, 259), Vector2i(912, 255), Vector2i(1206, 251), Vector2i(1497, 255)]
	],
	"grass": [
		[31, 227, Vector2i(63, 163), Vector2i(358, 158), Vector2i(638, 188), Vector2i(938, 189), Vector2i(1244, 168), Vector2i(1543, 165)],
		[306, 251, Vector2i(52, 194), Vector2i(347, 195), Vector2i(614, 228), Vector2i(929, 218), Vector2i(1233, 202), Vector2i(1536, 197)],
		[585, 289, Vector2i(37, 228), Vector2i(338, 223), Vector2i(610, 256), Vector2i(924, 230), Vector2i(1219, 233), Vector2i(1524, 224)]
	],
	"rock": [
		[92, 143, Vector2i(53, 193), Vector2i(343, 196), Vector2i(633, 200), Vector2i(941, 182), Vector2i(1241, 191), Vector2i(1526, 200)],
		[333, 200, Vector2i(35, 230), Vector2i(329, 231), Vector2i(615, 242), Vector2i(916, 235), Vector2i(1221, 227), Vector2i(1506, 238)],
		[606, 239, Vector2i(17, 266), Vector2i(314, 263), Vector2i(611, 263), Vector2i(906, 263), Vector2i(1202, 265), Vector2i(1496, 266)]
	],
	"treant": [
		[26, 210, Vector2i(79, 165), Vector2i(374, 155), Vector2i(669, 153), Vector2i(976, 142), Vector2i(1259, 157), Vector2i(1564, 146)],
		[293, 230, Vector2i(47, 214), Vector2i(349, 206), Vector2i(650, 201), Vector2i(950, 190), Vector2i(1240, 200), Vector2i(1537, 199)],
		[565, 290, Vector2i(27, 250), Vector2i(326, 253), Vector2i(621, 253), Vector2i(923, 248), Vector2i(1219, 253), Vector2i(1510, 246)]
	],
	"jelly": [
		[32, 213, Vector2i(42, 245), Vector2i(383, 162), Vector2i(639, 195), Vector2i(898, 280), Vector2i(1242, 190), Vector2i(1540, 167)],
		[290, 222, Vector2i(26, 271), Vector2i(372, 177), Vector2i(625, 214), Vector2i(889, 281), Vector2i(1236, 199), Vector2i(1535, 180)],
		[545, 274, Vector2i(10, 302), Vector2i(358, 194), Vector2i(598, 247), Vector2i(877, 312), Vector2i(1224, 226), Vector2i(1525, 195)]
	],
	"sandcrab": [
		[43, 178, Vector2i(30, 234), Vector2i(317, 241), Vector2i(605, 254), Vector2i(914, 229), Vector2i(1201, 244), Vector2i(1512, 229)],
		[315, 218, Vector2i(14, 266), Vector2i(302, 270), Vector2i(592, 286), Vector2i(905, 259), Vector2i(1197, 264), Vector2i(1495, 257)],
		[601, 243, Vector2i(5, 284), Vector2i(295, 288), Vector2i(587, 296), Vector2i(898, 279), Vector2i(1191, 282), Vector2i(1487, 282)]
	]
}
const STRIDE := {
	"watercat": 49.0, "emberfox": 53.0, "grass": 57.0, "rock": 40.0,
	"treant": 56.0, "jelly": 63.0, "sandcrab": 42.0
}

static var _atlas_cache := {}
var _sprite: Sprite2D
var _frames: Array[AtlasTexture] = []
var _family := ""
var _last_position := Vector2.ZERO
var _phase := 0.0
var _still := 0.0
var _stride := 1.0
var frame := 0


static func _clip(family: String, stage: int) -> Array[AtlasTexture]:
	var key := "%s_%d" % [family, stage]
	if not _atlas_cache.has(key):
		var sheet := load("res://assets/companion_walk/%s.png" % family) as Texture2D
		var row: Array = ROWS[family][stage]
		var poses: Array[AtlasTexture] = []
		for i in 6:
			var bounds: Vector2i = row[i + 2]
			poses.append(Art.region(sheet, Rect2(bounds.x, row[0], bounds.y, row[1])))
		_atlas_cache[key] = poses
	return _atlas_cache[key]


func setup(sprite: Sprite2D, family: String, stage: int, span: float, origin: Vector2) -> void:
	_sprite = sprite
	_last_position = origin
	_phase = 0.0
	_still = 0.0
	frame = 0
	_family = family
	_sprite.flip_h = false
	_sprite.offset = Vector2.ZERO
	if not ROWS.has(family):
		_frames = []
		Art.set_companion(sprite, family, stage, span)
		return
	_stride = float(STRIDE[family]) * (1.0 + 0.05 * stage)
	_frames = _clip(family, clampi(stage, 0, 2))
	var extent := 1.0
	for pose in _frames:
		extent = maxf(extent, maxf(pose.get_width(), pose.get_height()))
	_sprite.texture = _frames[0]
	_sprite.scale = Vector2.ONE * span / extent
	_sprite.position.y = 8.0 - _sprite.scale.y * _sprite.texture.get_height() * 0.5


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
		if absf(motion.x) > 0.12:
			_sprite.flip_h = motion.x > 0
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
