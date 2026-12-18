extends RefCounted
## 锁定只选择朝向，不替玩家移动。近战起手、命中帧共用相同的逻辑坐标和判定。
const RELEASE := 220.0
const SWITCH_MARGIN := 12.0
const SWORD_REACH := 36.
const SWORD_HALF_ANGLE := 68.*PI/180.
const SPIN_RADIUS := 34.
const LANCE_REACH := 80.
const LANCE_WIDTH := 14. # 半宽
const PIERCE_REACH := 136.
const PIERCE_WIDTH := 9.


static func reach(weapon: String,special: bool) -> float:
	if weapon=="twin_lance": return PIERCE_REACH if special else LANCE_REACH
	return SPIN_RADIUS if special else SWORD_REACH


static func half_width(special: bool) -> float:
	return PIERCE_WIDTH if special else LANCE_WIDTH


## 局部坐标中 +X 朝前。地面范围、刃光和近战命中都使用这一组边界。
static func outline(weapon: String,special: bool) -> PackedVector2Array:
	var edge := reach(weapon,special)
	var result := PackedVector2Array()
	if weapon=="twin_lance":
		var w := half_width(special)
		return PackedVector2Array([Vector2(0,-w),Vector2(edge,-w),Vector2(edge,w),Vector2(0,w)])
	var angle := PI if special else SWORD_HALF_ANGLE
	var steps := 64 if special else 32
	if not special: result.append(Vector2.ZERO)
	for i in range(steps+int(not special)):
		result.append(Vector2.from_angle(lerpf(-angle,angle,float(i)/steps))*edge)
	return result


static func live(enemy: Node2D) -> bool:
	return is_instance_valid(enemy) and not enemy.is_queued_for_deletion() \
		and enemy.is_visible_in_tree() and enemy.hp > 0.0


static func touches(weapon: String, offset: Vector2, radius: float, direction: Vector2, special: bool) -> bool:
	var edge := reach(weapon,special)
	var along := offset.dot(direction)
	var side := absf(offset.cross(direction))
	if weapon == "twin_lance":
		if along<0.: return false
		# 在矩形上取离目标最近的点，枪尖两角不再按方形额外扩大。
		var gap := Vector2(maxf(0.,along-edge),maxf(0.,side-half_width(special)))
		return gap.is_zero_approx() or gap.length_squared()<radius*radius
	if special:
		return offset.length() < SPIN_RADIUS + radius
	if weapon=="tide_sword":
		if along<0. or offset.length()>=edge+radius: return false
		if side<=along*tan(SWORD_HALF_ANGLE): return true
		var p := Vector2(along,side)
		var closest := Geometry2D.get_closest_point_to_segment(p,Vector2.ZERO,
			Vector2.from_angle(SWORD_HALF_ANGLE)*edge)
		return p.distance_squared_to(closest)<radius*radius
	# 原有徒手直拳。
	return offset.distance_to(direction*22.)<14.+radius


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
