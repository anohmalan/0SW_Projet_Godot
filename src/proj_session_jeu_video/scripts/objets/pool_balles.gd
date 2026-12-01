class_name PoolBalles
extends Node

@export var scene_balle: PackedScene
@export var taille := 64

var _balles: Array[Balle] = []
var _suivant := 0


func _ready() -> void:
	add_to_group(&"pools") # compté par le panneau de débogage (F12)
	for i in taille:
		var b: Balle = scene_balle.instantiate()
		add_child(b)
		_balles.append(b)


func tirer(pos: Vector2, dir: Vector2, arme: Arme, du_joueur: bool) -> void:
	for i in _balles.size():
		var idx := (_suivant + i) % _balles.size()
		if not _balles[idx].actif:
			_suivant = (idx + 1) % _balles.size()
			_balles[idx].activer(pos, dir, arme, du_joueur)
			return
	# Aucune balle libre : le tir est ignoré (peu probable avec 64 balles).


func tout_desactiver() -> void:
	for b in _balles:
		if b.actif:
			b.desactiver()


# Utilisé par le panneau de débogage (F12).
func nombre_actives() -> int:
	var n := 0
	for b in _balles:
		if b.actif:
			n += 1
	return n
