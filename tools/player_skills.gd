extends RefCounted
## 玩家成长独立于精灵。每条路线连续学习，用已学阶数表示，不存可被重复领取的点数。

const TIERS := 5
const PATHS := ["power", "guard", "tide"]
const MAX_LEVEL := 1 + TIERS * 3
const WILD_XP := 12
const ELITE_XP := 40
const TRAITS := {
	"power": {
		"title": "破浪", "stat": "普攻与战技伤害", "unit": "%",
		"steps": ["锋芒", "劲弦", "裂风", "破阵", "鲸击"], "gains": [2, 4, 7, 11, 18],
		"mastery": "常态战技冷却缩短 1 秒"
	},
	"guard": {
		"title": "磐礁", "stat": "生命上限", "unit": "",
		"steps": ["坚韧", "贝甲", "礁壁", "铁潮", "不屈"], "gains": [3, 6, 10, 16, 25],
		"mastery": "每次击败怪物恢复 4 点生命"
	},
	"tide": {
		"title": "逐潮", "stat": "潮汐获取量", "unit": "%",
		"steps": ["涟漪", "汇流", "弄潮", "巨浪", "鲸歌"], "gains": [4, 7, 11, 16, 22],
		"mastery": "涨潮持续时间延长 2 秒"
	}
}

var level := 1
var xp := 0
var ranks := {"power": 0, "guard": 0, "tide": 0}
var points: int:
	get:
		return level - 1 - spent()


static func needed(lv: int) -> int:
	return 0 if lv >= MAX_LEVEL else 36 + 12 * (lv - 1)


func gain(amount: int) -> int:
	if amount <= 0 or level >= MAX_LEVEL:
		return 0
	var before := level
	xp += amount
	while level < MAX_LEVEL and xp >= needed(level):
		xp -= needed(level)
		level += 1
	if level == MAX_LEVEL:
		xp = 0
	return level - before


func spent() -> int:
	return ranks.power + ranks.guard + ranks.tide


func can_learn(path: String, tier: int) -> bool:
	return path in PATHS and tier >= 1 and tier <= TIERS and ranks[path] + 1 == tier and points > 0


func learn(path: String, tier: int) -> bool:
	if not can_learn(path, tier):
		return false
	ranks[path] = tier
	return true


func reset() -> void:
	for path in PATHS:
		ranks[path] = 0


func mastered(path: String) -> bool:
	return ranks.get(path, 0) == TIERS


func bonus(path: String) -> int:
	var total := 0
	for i in ranks.get(path, 0):
		total += TRAITS[path].gains[i]
	return total


func multiplier(path: String) -> float:
	return 1.0 + bonus(path) * 0.01


func snapshot() -> Dictionary:
	return {"level": level, "xp": xp, "ranks": ranks.duplicate()}


static func _integer(value: Variant, low: int, high: int) -> bool:
	return typeof(value) in [TYPE_INT, TYPE_FLOAT] and value >= low and value <= high and value == int(value)


# 存档与联机共用校验。客户端只传等级和各分支阶数，所有加成由本地规则计算。
static func valid(data: Variant) -> bool:
	if not data is Dictionary or not _integer(data.get("level"), 1, MAX_LEVEL):
		return false
	var lv := int(data.level)
	if not _integer(data.get("xp"), 0, maxi(0, needed(lv) - 1)):
		return false
	var values = data.get("ranks")
	if not values is Dictionary or values.size() != PATHS.size():
		return false
	var used := 0
	for path in PATHS:
		if not _integer(values.get(path), 0, TIERS):
			return false
		used += int(values[path])
	return used <= lv - 1


func restore(data: Variant) -> void:
	if not valid(data):
		level = 1
		xp = 0
		reset()
		return
	level = int(data.level)
	xp = int(data.xp)
	for path in PATHS:
		ranks[path] = int(data.ranks[path])
