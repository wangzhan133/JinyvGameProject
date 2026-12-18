extends RefCounted
## 主角原画统一用脚底坐标。道具、身体、倒影及导出器均从此处取锚点。
const Motion := preload("res://tools/pixel/landmarks.gd")
const Pose := preload("res://tools/pixel/travel_pose.gd")
const SIZE := Vector2i(144, 112)
const FEET := Vector2i(72, 104)
const ORIGIN := Vector2(72, 96)
const WORLD_SCALE := 1.
const WORLD_OFFSET := Vector2(0, 8) * (1. - WORLD_SCALE)
const COLUMNS := 28
const ROWS := 5
const COUNT := Pose.COUNT
const UNARMED := 0
const LANCE := 1
const COMBAT := 2
const BODY_COUNT := Pose.BODY_COUNT
const LEGS := Rect2(0,0,72,112)
const COAT := Rect2(72,0,72,112)
const BOOT_ANCHOR := Vector2(36,96)
const COAT_ANCHOR := Vector2(48,96)
const NPC_START := ROWS * (COUNT * 2 + BODY_COUNT)
const ATTACK_SIZE := Vector2i(256, 144)
const ATTACK_ORIGIN := Vector2(128, 104)


static func cell(row: int, phase: int, layer: int) -> int:
	if layer == COMBAT:
		return 2 * ROWS * COUNT + row * BODY_COUNT + phase
	return (layer * ROWS + row) * COUNT + phase


static func area(index: int) -> Rect2i:
	return Rect2i(Vector2i(index % COLUMNS, index / COLUMNS) * SIZE, SIZE)


static var _stances := {}


static func stance(row: int, phase: int, battle := false) -> Pose:
	var key := Vector3i(row, phase, int(battle))
	if not _stances.has(key):
		_stances[key] = Pose.new(row, phase, battle)
	return _stances[key]


static func hand(row: int, phase: int) -> Vector2:
	return Vector2(stance(row, phase).right) + Vector2(FEET) - ORIGIN


static func merchant_hand(row: int, phase: int) -> Vector2:
	var p: Array = Motion.CELLS[phase]
	var side := float([0., .72, 1., .72, 0.][row])
	var forward := clampf((p[14] - p[4]) * side, -11., 10.)
	var x := roundf(p[4] * side + forward + (1. - side) * (13. if row <= 2 else -13.))
	# 切到正背侧时握点必须留在轮廓外，弓弦才会在内侧。
	if absf(x) < 4.:
		x = -5. if row > 2 or (phase >= 24 and phase < 35) else 5.
	return Vector2(x, clampi(p[15], -46, -9) + 8)
