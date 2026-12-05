extends "res://scripts/characters/zombie.gd"

## Главный зомбарь: большой, толстый, с рывками.


func _ready() -> void:
	super()
	is_boss = true
	radius = 32.0
