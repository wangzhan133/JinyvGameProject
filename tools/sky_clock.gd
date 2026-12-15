extends RefCounted
## 只记录游戏分钟。三天的天气表随时间一起循环，读档、预报和联机不各自掷骰。

const DAY := 1440
const DAY_MINUTES := 16 # 现实分钟，只影响天时推移。
const RATE := DAY / (DAY_MINUTES * 60.0)
const START := 540.0
const HOURS := [6, 12, 18, 22]
const PERIODS := ["清晨", "白天", "黄昏", "夜晚"]
enum { CLEAR, CLOUD, RAIN }
const NAMES := ["晴", "多云", "小雨"]
# 每三小时一段，整点前半小时开始转场。第一天九点从晴天开始。
const FORECAST := [
	CLOUD, CLEAR, CLEAR, CLEAR, CLOUD, RAIN, CLEAR, RAIN,
	RAIN, CLOUD, CLEAR, CLOUD, CLEAR, CLEAR, CLOUD, CLEAR,
	CLEAR, CLOUD, RAIN, CLEAR, CLEAR, CLOUD, RAIN, CLOUD
]
const CYCLE := DAY * 3

var local_minutes := START
var remote_minutes := -1.0
var minutes: float:
	get:
		return remote_minutes if remote_minutes >= 0.0 else local_minutes


func restore(value: Variant) -> void:
	local_minutes = float(value) if valid(value) else START


static func valid(value: Variant) -> bool:
	return (value is int or value is float) and value >= 0.0 and value < CYCLE


func advance(delta: float) -> void:
	if remote_minutes >= 0.0:
		remote_minutes = fposmod(remote_minutes + delta * RATE, CYCLE)
	else:
		local_minutes = fposmod(local_minutes + delta * RATE, CYCLE)


func next_hour(hour: int) -> float:
	var target := floorf(minutes / DAY) * DAY + hour * 60
	return fposmod(target + (DAY if target <= minutes else 0), CYCLE)


static func time_text(at: float) -> String:
	return "%02d:%02d" % [floori(at / 60.0) % 24, int(at) % 60]


static func period(at: float) -> int:
	var hour := fposmod(at, DAY) / 60.0
	if hour < 5 or hour >= 20:
		return 3
	if hour < 8:
		return 0
	return 1 if hour < 17 else 2


static func weather(at: float) -> int:
	return FORECAST[floori((at + 30.0) / 180.0) % FORECAST.size()]


static func conditions(at: float) -> Vector2:
	# 云量与降水连续过渡，跨越最后一天的午夜也不跳变。
	var slot := fposmod(at + 30.0, 180.0)
	var before := weather(at - slot - 1.0)
	var current := weather(at)
	var amounts := [Vector2.ZERO, Vector2(0.8, 0.0), Vector2.ONE]
	return amounts[before].lerp(amounts[current], smoothstep(0.0, 18.0, slot))


static func darkness(at: float) -> float:
	var hour := fposmod(at, DAY) / 60.0
	return 1.0 - smoothstep(4.8, 7.5, hour) + smoothstep(17.5, 20.0, hour)


static func warmth(at: float) -> float:
	var hour := fposmod(at, DAY) / 60.0
	var sunrise := 1.0 - smoothstep(0.0, 1.9, absf(hour - 6.2))
	var sunset := 1.0 - smoothstep(0.0, 2.0, absf(hour - 18.2))
	return 0.76 * sunrise + sunset
