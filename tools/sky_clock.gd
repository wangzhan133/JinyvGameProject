extends RefCounted
## 只记录游戏分钟。三天的天气表随时间一起循环，读档、预报和联机不各自掷骰。

const DAY := 1440
const DAY_MINUTES := 16 # 现实分钟，只影响天时推移。
const RATE := DAY / (DAY_MINUTES * 60.0)
const START := 540.0
const HOURS := [6, 12, 18, 22]
const PERIODS := ["清晨", "白天", "黄昏", "夜晚"]
enum { CLEAR, CLOUD, RAIN, SNOW }
const NAMES := ["晴", "多云", "小雨", "飞雪"]
# 每三小时一段，整点前半小时开始转场。第一天九点从晴天开始。
const FORECAST := [
	CLOUD, CLEAR, CLEAR, CLEAR, CLOUD, RAIN, CLEAR, RAIN,
	RAIN, CLOUD, SNOW, SNOW, CLEAR, CLEAR, CLOUD, CLEAR,
	CLEAR, CLOUD, RAIN, CLEAR, CLEAR, CLOUD, SNOW, SNOW
]
const CYCLE := DAY * 3
# 世界单位/高度单位。0.66 给最高的飞檐在 432×424 日照格里留出边沿。
const HIGH_CAST := .26
const LOW_CAST := .66
const MOON_CAST := .80
const MOON_STRENGTH := .50
const CLOUD_LOSS := .28 # 满云量、满降水量时直射强度与投影长度各自的衰减比例。
const PRECIPITATION_LOSS := .40
const DRY_MINUTES := 78. # 雨停后的石面反光，游戏分钟。只影响材质，不生成积水。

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
	var amounts := [Vector2.ZERO, Vector2(0.8, 0.0), Vector2.ONE, Vector2(0.62, 0.0)]
	return amounts[before].lerp(amounts[current], smoothstep(0.0, 18.0, slot))


## 同一游戏分钟决定飘雪和地面积雪，跳时、读档、客机入场可以直接重建。
static func snowfall(at: float) -> float:
	var slot := fposmod(at + 30.0, 180.0)
	return lerpf(float(weather(at-slot-1.0) == SNOW), float(weather(at) == SNOW), smoothstep(0.0,18.0,slot))


static func cover(at: float) -> float:
	var slot := fposmod(at + 30.0, 180.0)
	var before := float(weather(at - slot - 1.0) == SNOW)
	var now := float(weather(at) == SNOW)
	return lerpf(before, now, smoothstep(0.0, 108.0 if now > 0 else 148.0, slot))


static func waterline(at: float) -> float:
	# 一昼夜两次潮汐，雨后涨水，回落时露出浅滩。
	var tide := 0.48 + 0.19 * sin(at / DAY * TAU * 2.0)
	return tide + 0.20*conditions(at).y + 0.10*conditions(at-50).y


static func darkness(at: float) -> float:
	var hour := fposmod(at, DAY) / 60.0
	return 1.0 - smoothstep(4.8, 7.5, hour) + smoothstep(17.5, 20.0, hour)


static func warmth(at: float) -> float:
	var hour := fposmod(at, DAY) / 60.0
	var sunrise := 1.0 - smoothstep(0.0, 1.9, absf(hour - 6.2))
	var sunset := 1.0 - smoothstep(0.0, 2.0, absf(hour - 18.2))
	return 0.76 * sunrise + sunset


## xy 从地面指向光源，乘物高并取反就是世界投影。z 为直射强度。
## 日弧由东经南到西，月弧经北回到东方，交接时没有方向翻转或零向量。
static func sunlight(at: float, cloud: float, rain: float, snow: float) -> Vector3:
	var axis := Vector2.from_angle(TAU*(fposmod(at,DAY)/DAY-.25))
	var moon := darkness(at)
	var haze := CLOUD_LOSS*cloud+PRECIPITATION_LOSS*maxf(rain,snow)
	var length := lerpf(HIGH_CAST,LOW_CAST,axis.x*axis.x)
	axis *= length*lerpf(1.,MOON_CAST,moon)*(1.-haze)
	return Vector3(axis.x,axis.y,lerpf(1.,MOON_STRENGTH,moon)*(1.-haze))


static func sheen(at: float, rain: float) -> float:
	var age := fposmod(at+30.,180.)
	if weather(at)!=RAIN and weather(at-age-1.)==RAIN:
		return 1.-smoothstep(0.,DRY_MINUTES,age)
	return rain
