extends AnimatedSprite2D

## Effet ponctuel : joue l'animation une fois puis disparaît.

func _ready() -> void:
	play(&"default")
