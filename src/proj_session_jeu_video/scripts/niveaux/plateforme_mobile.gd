class_name PlateformeMobile
extends AnimatableBody2D

@export var trajet := Vector2(0, 1100)
@export var vitesse := 275.0
@export var pause := 0.4

var _positions: Array[Vector2] = []
var _index_cible := 1
var _attente := 0.0


func _ready() -> void:
	sync_to_physics = false
	var depart := global_position
	var arrivee := depart + _vers_global(trajet)
	_positions = [depart, arrivee]


func _physics_process(delta: float) -> void:
	if _attente > 0.0:
		_attente -= delta
		return
	var ecart := _positions[_index_cible] - global_position
	var pas := vitesse * delta
	if ecart.length() <= pas:
		move_and_collide(ecart)
		_repartir()
		return
	if move_and_collide(ecart.normalized() * pas) != null:
		_repartir()


func _repartir() -> void:
	_index_cible = 1 - _index_cible
	_attente = pause


func _vers_global(deplacement: Vector2) -> Vector2:
	var parent := get_parent() as Node2D
	return parent.global_transform.basis_xform(deplacement) if parent != null else deplacement
