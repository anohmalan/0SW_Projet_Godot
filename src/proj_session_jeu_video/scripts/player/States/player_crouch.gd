class_name PlayerCrouch
extends BaseState

## Accroupi : silhouette réduite ; avance lentement (gauche / droite), se retourne et tire.

@export var player: Player

## Pixels parcourus accroupi, pour le balancement du visuel.
var _distance := 0.0

func enter() -> void:
	player.s_accroupir()
	player.visuel.jouer(_animation())
	_distance = 0.0

func handle_inputs(_input_event: InputEvent) -> void:
	pass

func physics_update(delta: float) -> void:
	player.deplacer_horizontalement(delta, player.vitesse_accroupi)
	if absf(player.velocity.x) > 10.0:
		_distance += absf(player.velocity.x) * delta
	else:
		_distance = 0.0
	player.balancer_accroupi(_distance)
	# Sauter depuis l'accroupi : il faut d'abord pouvoir se relever.
	if player.peut_se_relever() and player.essayer_de_sauter():
		player.se_relever()
		Transitioned.emit(self, &"PlayerJump")

func update(_delta: float) -> void:
	if not player.au_sol_ou_presque():
		player.se_relever(true)
		Transitioned.emit(self, player.etat_en_l_air())
	elif Input.get_action_strength("bas") < player.seuil_accroupi and player.se_relever():
		Transitioned.emit(self, player.etat_au_sol())
	else:
		player.visuel.jouer(_animation())

func exit() -> void:
	player.balancer_accroupi(0.0)
	# Pas de se_relever() ici : PlayerMelee garde la posture accroupie (Crouch_Melee).
	pass

func _animation() -> String:
	if player.vient_de_tirer():
		return "Crouch_Shoot"
	return player.nom_animation_mouvement("Crouch")
