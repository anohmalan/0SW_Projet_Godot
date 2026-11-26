class_name PlayerFly
extends BaseState

## Vol au jetpack : tant que Saut est maintenu et qu'il reste du carburant, le jetpack pousse.
## Stick droit au repos : poussée vers le haut, le stick gauche dirige à gauche / droite.
## Stick droit incliné : vol libre dans sa direction, le corps s'incline dans le même angle.
## On en sort en lâchant Saut, réservoir vide (chute) ou en se posant.

@export var player: Player

func enter() -> void:
	player.jetpack.allumer()
	player.visuel.jouer(player.nom_animation_mouvement("Jump"))

func handle_inputs(_input_event: InputEvent) -> void:
	pass

func update(_delta: float) -> void:
	if player.is_on_floor():
		Transitioned.emit(self, player.etat_au_sol())
	else:
		player.visuel.jouer(player.nom_animation_mouvement("Jump"))

func physics_update(delta: float) -> void:
	var cap := player.jetpack.direction_vol()
	if cap == Vector2.ZERO:
		player.deplacer_horizontalement(delta)
	player.incliner_vol(cap, delta)
	if player.jetpack.peut_continuer():
		player.jetpack.pousser(delta)
	else:
		Transitioned.emit(self, &"PlayerJump" if player.velocity.y < 0.0 else &"PlayerFall")

func exit() -> void:
	player.jetpack.eteindre()
