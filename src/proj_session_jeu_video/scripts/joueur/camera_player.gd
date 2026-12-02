class_name CameraPlayer
extends Camera2D

@export_range(0.0, 0.4) var part_ecran_avant := 0.15
@export var hauteur := -78.0
@export var vitesse_bascule := 1.2
@export var vitesse_max_bascule := 350.0
@export var delai_bascule := 0.4
@export var vitesse_min_bascule := 60.0
@export var marge_haut := 150.0

var _cote := 1
var _temps_autre_cote := 0.0

@onready var _player := get_parent() as Player


func _ready() -> void:
	recentrer()


func _process(delta: float) -> void:
	_mettre_a_jour_cote(delta)
	var cible_x := _decalage_avant() * _cote
	var x_amorti := lerpf(position.x, cible_x, 1.0 - exp(-vitesse_bascule * delta))
	position.x = move_toward(position.x, x_amorti, vitesse_max_bascule * delta)
	position.y = hauteur


func recentrer() -> void:
	_cote = _player.direction if _player != null else 1
	_temps_autre_cote = 0.0
	position = Vector2(_decalage_avant() * _cote, hauteur)
	reset_smoothing()


func _decalage_avant() -> float:
	return get_viewport_rect().size.x / zoom.x * part_ecran_avant

func limiter(zone: Rect2) -> void:
	limit_left = floori(zone.position.x)
	limit_top = floori(zone.position.y - marge_haut)
	limit_right = ceili(zone.end.x)
	limit_bottom = ceili(zone.end.y)


func _mettre_a_jour_cote(delta: float) -> void:
	if _player == null:
		return
	var vitesse := _player.velocity.x
	var avance_de_l_autre_cote := signf(vitesse) == -_cote and absf(vitesse) >= vitesse_min_bascule
	if not avance_de_l_autre_cote:
		_temps_autre_cote = 0.0
		return
	_temps_autre_cote += delta
	if _temps_autre_cote >= delai_bascule:
		_cote = -_cote
		_temps_autre_cote = 0.0
