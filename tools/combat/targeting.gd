extends RefCounted
## 锁定只选择朝向，不替玩家移动。近战起手、命中帧共用相同的逻辑坐标和判定。
const RELEASE := 220.0
const SWITCH_MARGIN := 12.0
const SWORD_CENTER := 22.0
const SWORD_RADIUS := 14.0
const LANCE_REACH := 40.0
const LANCE_WIDTH := 14.0


static func live(enemy: Node2D) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() \
		and enemy.is_visible_in_tree() and enemy.hp > 0.0


static func touches(weapon: String, offset: Vector2, radius: float, direction: Vector2, special: bool) -> bool:
	if weapon == "twin_lance":
		var along := offset.dot(direction)
		return along >= 0. and along < (68. if special else LANCE_REACH) + radius \
			and absf(offset.cross(direction)) < (9. if special else LANCE_WIDTH) + radius
	if special:
		return offset.length() < 34. + radius
	return offset.distance_to(direction * SWORD_CENTER) < SWORD_RADIUS + radius


static func in_reach(weapon: String, offset: Vector2, radius: float) -> bool:
	if weapon not in ["twin_lance", "tide_sword"]:
		return false
	return touches(weapon, offset, radius, offset.normalized() if offset else Vector2.RIGHT, false)


static func pick(hero: Node2D, enemies: Array, marked: Node) -> Node2D:
	var closest: Node2D
	var priority := -1
	var score := INF
	var weapon: String = hero.inventory.equipped_weapon
	for enemy in enemies:
		if not live(enemy) or enemy.get_parent() != hero.get_parent():
			continue
		var offset: Vector2 = enemy.global_position - hero.global_position
		var distance := offset.length()
		var close := in_reach(weapon, offset, enemy.hit_radius)
		if not hero.in_trial:
			if distance > RELEASE:
				continue
			if not close and not enemy._spotted and not (hero._combat_t > 0. and distance < 140.):
				continue
		# 优先能打到的敌人，其次是手动标记。同级目标轻微交错时保持原锁定。
		var saved: bool = enemy == marked and not hero.in_trial and enemy.hp <= 1.
		var rank := 2*int(close and not saved) + int(enemy == marked)
		var adjusted := distance - (SWITCH_MARGIN if enemy == hero.locked_enemy else 0.)
		if rank > priority or (rank == priority and adjusted < score):
			priority = rank
			score = adjusted
			closest = enemy
	return closest
