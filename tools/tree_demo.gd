extends Node2D
## 树妖演示：idle 循环 + 定时攻击

@onready var sprite: AnimatedSprite2D = $Sprite
var _atk_cd := 3.0


func _ready() -> void:
	sprite.animation_finished.connect(_on_finished)


func _process(delta: float) -> void:
	if sprite.animation == "idle":
		_atk_cd -= delta
		if _atk_cd <= 0.0:
			_atk_cd = 4.0
			sprite.play("attack")


func _on_finished() -> void:
	if sprite.animation == "attack":
		sprite.play("idle")
