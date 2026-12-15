extends RefCounted
## 三档共用相同的作战规则。所有强化仅写入当前场次的角色节点。

const PLAY_AREA := Rect2(36, 62, 568, 260)
const CENTER := Vector2(320, 192)
const MODES := [
	{"id": "calm", "name": "平潮", "level": 5, "hp": 0.85, "power": 0.74, "speed": 0.95,
		"boss_hp": 1550, "heal": 15, "player_xp": 60, "exp": 260, "coins": 22, "balls": 1},
	{"id": "rising", "name": "涨潮", "level": 12, "hp": 1.4, "power": 1.05, "speed": 1.1,
		"boss_hp": 2950, "heal": 12, "player_xp": 96, "exp": 480, "coins": 38, "balls": 2},
	{"id": "spring", "name": "大潮", "level": 24, "hp": 2.0, "power": 1.35, "speed": 1.25,
		"boss_hp": 4950, "heal": 10, "player_xp": 144, "exp": 760, "coins": 65, "balls": 3}
]
const WAVE_NAMES := ["破风先阵", "水火交锋", "礁林守卫", "双生精英", "潮汐鲸影"]
const WAVES := [
	[0, 2, 0],
	[1, 0, 1, 2],
	[3, 4, 3],
	[0, 3]
]
const AFFIXES := ["疾风", "潮甲", "汲取"]
const BOONS := {
	"crest": ["潮锋", "普攻与战技伤害", "+22%"],
	"shell": ["海甲", "最大生命增加 30", "并恢复 35 生命"],
	"tide": ["涌流", "潮汐获取速度", "+50%"],
	"step": ["踏浪", "移动速度 +15%", "闪避冷却降至 0.48 秒"],
	"bond": ["共鸣", "伙伴造成的伤害", "+30%"],
	"echo": ["回响", "常态战技冷却", "降至 3.5 秒"],
	"ward": ["潮盾", "每次涨潮获得", "30 点护盾，持续 8 秒"],
	"spring": ["甘泉", "立刻恢复 55 生命", "伙伴满血回场"]
}


static func clock_text(seconds: float) -> String:
	return "%02d:%02d" % [floori(seconds / 60.0), floori(fmod(seconds, 60.0))]


static func score(waves: int, seconds: float, perfect: int) -> int:
	return 100 * waves + maxi(0, 200 - ceili(seconds)) + 40 * perfect


static func apply_boon(id: String, hero: Node, pet: Node) -> void:
	match id:
		"crest":
			hero.attack_scale = 1.22
		"shell":
			hero.max_hp += 30
			hero.heal(35)
		"tide":
			hero.tide_scale = 1.5
		"step":
			hero.speed_scale *= 1.15
			hero.speed *= 1.15
			hero.dash_cd_max = 0.48
		"bond":
			pet.power_scale = 1.30
		"echo":
			hero.skill_interval = 3.5
		"ward":
			hero.flood_shield = 30.0
		"spring":
			hero.heal(55)
			pet.restore_for_wave()
