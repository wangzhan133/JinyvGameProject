extends RefCounted
## 新图集的各帧按脚底对齐。水平镜像只用于左右对称的朝向。

const HERO_SHEET = preload("res://assets/tide/hero_steps.png")
const HOME_SHEET = preload("res://assets/tide/homestead.png")
const PET_SHEET = preload("res://assets/tide/companions.png")
const REEF_SHEET = preload("res://assets/tide/reef.png")
const REEF_REGIONS := {
	"jelly": [Rect2(88, 124, 240, 234), Rect2(431, 65, 320, 325), Rect2(796, 9, 439, 399)],
	"sandcrab": [Rect2(42, 542, 275, 204), Rect2(378, 482, 369, 282), Rect2(780, 430, 463, 350)]
}
const EQUIPMENT_REGIONS := {
	"reef_helm": Rect2(53, 852, 291, 361),
	"reef_mail": Rect2(396, 874, 390, 315),
	"reef_boots": Rect2(852, 893, 368, 274)
}
const DIRECTIONS := ["S", "SE", "E", "NE", "N", "NW", "W", "SW"]
const HERO_X := [154, 395, 630, 871]
const HERO_FEET := [
	[287, 287, 287, 287],
	[577, 574, 577, 575],
	[858, 858, 858, 860],
	[1150, 1150, 1150, 1146],
	[1452, 1452, 1452, 1452]
]
const FAMILIES := ["watercat", "emberfox", "grass", "rock", "treant"]
const PET_REGIONS := [
	[Rect2(78, 69, 189, 175), Rect2(391, 81, 202, 163), Rect2(722, 39, 158, 207),
		Rect2(1037, 121, 180, 126), Rect2(1366, 39, 180, 206)],
	[Rect2(48, 299, 246, 230), Rect2(361, 311, 262, 221), Rect2(693, 294, 194, 237),
		Rect2(983, 333, 240, 196), Rect2(1317, 289, 266, 247)],
	[Rect2(12, 579, 293, 327), Rect2(327, 585, 318, 320), Rect2(655, 569, 268, 336),
		Rect2(944, 613, 319, 292), Rect2(1294, 569, 315, 337)]
]

const HOME_REGIONS := {
	"house": Rect2(0, 7, 442, 432), "fence": Rect2(469, 149, 394, 260),
	"flower": Rect2(915, 104, 369, 307), "tree": Rect2(1345, 0, 418, 440),
	"farm": Rect2(22, 506, 400, 326), "growing": Rect2(460, 506, 400, 326),
	"ripe": Rect2(911, 506, 400, 326), "fruit": Rect2(1380, 489, 326, 362)
}

const FACADES := {
	"council": Rect2(0, 8, 439, 307), "watch": Rect2(457, 9, 377, 306),
	"lab": Rect2(854, 9, 390, 307), "ear": Rect2(1271, 29, 401, 288),
	"shop": Rect2(0, 356, 437, 247), "smith": Rect2(441, 320, 398, 283),
	"home": Rect2(852, 363, 392, 242), "herb": Rect2(1262, 354, 410, 249),
	"dock": Rect2(0, 649, 417, 267), "arena": Rect2(422, 630, 425, 289),
	"fish": Rect2(862, 677, 371, 242), "guest": Rect2(1265, 655, 402, 262)
}
const LANDMARKS := {
	"tower": Rect2(77, 0, 218, 392), "fountain": Rect2(380, 80, 328, 315),
	"altar": Rect2(753, 34, 276, 361), "gate": Rect2(1055, 63, 376, 330),
	"lamp": Rect2(114, 411, 170, 299), "bench": Rect2(383, 483, 313, 222),
	"map": Rect2(739, 420, 301, 292), "seller": Rect2(1114, 415, 284, 301),
	"keeper": Rect2(81, 722, 237, 361), "tide": Rect2(444, 740, 195, 332),
	"bell": Rect2(726, 748, 317, 297), "fin": Rect2(1095, 750, 306, 305)
}

static var _hero_frames: SpriteFrames
static var _portraits := {}


static func region(sheet: Texture2D, area: Rect2) -> AtlasTexture:
	var texture := AtlasTexture.new()
	texture.atlas = sheet
	texture.region = area
	texture.filter_clip = true
	return texture


static func hero_frame(row: int, column: int) -> AtlasTexture:
	return region(HERO_SHEET, Rect2(HERO_X[column] - 78, HERO_FEET[row][column] - 254, 156, 260))


static func hero_frames() -> SpriteFrames:
	if _hero_frames:
		return _hero_frames
	_hero_frames = SpriteFrames.new()
	_hero_frames.remove_animation("default")
	for i in DIRECTIONS.size():
		var row := mini(i, 8 - i)
		var idle: String = "idle_" + DIRECTIONS[i]
		var walking: String = "walk_" + DIRECTIONS[i]
		_hero_frames.add_animation(idle)
		_hero_frames.add_frame(idle, hero_frame(row, 1))
		_hero_frames.add_animation(walking)
		_hero_frames.set_animation_speed(walking, 8.0)
		for col in 4:
			_hero_frames.add_frame(walking, hero_frame(row, col))
	return _hero_frames


static func portrait(family: String, stage := 0) -> Texture2D:
	if REEF_REGIONS.has(family):
		var form := clampi(stage, 0, 2)
		var id := "%s_%d" % [family, form]
		if not _portraits.has(id):
			_portraits[id] = region(REEF_SHEET, REEF_REGIONS[family][form])
		return _portraits[id]
	var column := FAMILIES.find(family)
	if column < 0:
		return null
	var key := Vector2i(column, clampi(stage, 0, 2))
	if not _portraits.has(key):
		_portraits[key] = region(PET_SHEET, PET_REGIONS[key.y][key.x])
	return _portraits[key]


static func equipment_icon(id: String) -> Texture2D:
	return region(REEF_SHEET, EQUIPMENT_REGIONS[id])


static func set_companion(sprite: Sprite2D, family: String, stage: int, span: float) -> void:
	var texture := portrait(family, stage)
	if not texture:
		return
	sprite.texture = texture
	var size := texture.get_size()
	sprite.scale = Vector2.ONE * span / maxf(size.x, size.y)
	sprite.position.y = 8.0 - sprite.scale.y * size.y * 0.5


static func home_icon(id: String) -> AtlasTexture:
	return region(HOME_SHEET, HOME_REGIONS.get(id, HOME_REGIONS.fence))


static func harbor_icon(id: String) -> AtlasTexture:
	if FACADES.has(id):
		return region(load("res://assets/tide/harbor.png"), FACADES[id])
	return region(load("res://assets/tide/landmarks.png"), LANDMARKS[id])
