extends RefCounted
## 独立随机序列让每个个体的步伐、停留和方向各不相同。坐标始终取脚底。
const Park := preload("res://tools/world/garden.gd")
const GAIT := {"rock":22., "treant":24., "sandcrab":33., "watercat":38., "emberfox":43., "jelly":25., "grass":30.}
var home: Vector2
var goal: Vector2
var speed: float
var range_size: float
var pace := 0.
var rest := 0.
var rng := RandomNumberGenerator.new()


func setup(point: Vector2,family: String,index: int,radius: float) -> void:
	home=point
	rng.seed=hash(family)+119353*(index+1)
	range_size=radius
	speed=GAIT.get(family,30.)*rng.randf_range(.87,1.14)
	rest=0.
	pace=speed*.5
	_choose(point)


func _choose(from: Vector2) -> void:
	for i in 18:
		var heading := Vector2.from_angle(rng.randf_range(0.,TAU))
		var to := home+heading*rng.randf_range(range_size*.32,range_size)
		if from.distance_squared_to(to)<121.: continue
		if not Park.can_roam(to): continue
		var clear := true
		for k in range(1,6):
			if not Park.can_roam(from.lerp(to,k/6.),12.):
				clear=false
				break
		if clear:
			goal=to
			return
	goal=from
	rest=.45


func step(feet: Vector2,dt: float) -> Vector2:
	if rest>0.:
		rest-=dt
		if rest<=0.: _choose(feet)
		return feet
	var gap := feet.distance_to(goal)
	if gap<=.25:
		rest=rng.randf_range(.42,2.3)
		pace=0.
		return goal
	pace=move_toward(pace,speed,dt*155.)
	return feet.move_toward(goal,dt*pace*clampf(gap/9.,.27,1.))
