extends Node2D

## Fond des menus : l'image couvre toujours tout l'écran (recadrée au besoin), quelle que soit
## la taille de la fenêtre. Une petite marge laisse la place au léger effet de parallaxe du menu.

const MARGE := 16.0

@onready var _image: Sprite2D = $Sprite2D


func _ready() -> void:
	get_viewport().size_changed.connect(_couvrir_ecran)
	_couvrir_ecran()


func _couvrir_ecran() -> void:
	if _image.texture == null:
		return
	var ecran := get_viewport_rect().size
	var taille := _image.texture.get_size()
	var echelle := maxf((ecran.x + MARGE * 2.0) / taille.x, (ecran.y + MARGE * 2.0) / taille.y)
	_image.scale = Vector2.ONE * echelle
	_image.position = ecran * 0.5 - position
