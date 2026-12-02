extends Control

@onready var _visuel: VisuelPlayer = %VisuelMenu
@onready var _vue: SubViewport = $Marge/Colonne/Apercu/Vue
@onready var _fond: Node2D = $arriere_plan_menu
@onready var _titre: Control = $Marge/Colonne/BandeauTitre/Titre
@onready var _jouer: Button = %Jouer
@onready var _customisation: Button = %Customisation
@onready var _reglages: Button = %Reglages
@onready var _instructions: Button = %Instructions
@onready var _quitter: Button = %Quitter
@onready var _statut: Label = %StatutMenu

var _transfert_confirmation := false
var _position_fond_initiale := Vector2.ZERO

func _ready() -> void:
	_position_fond_initiale = _fond.position
	_visuel.appliquer_apparence(ApparencePlayer.selection)
	_statut.text = ApparencePlayer.erreur_chargement

	var boutons: Array[Button] = [
		_jouer, _instructions, _customisation, _reglages, _quitter
	]

	for index in range(boutons.size()):
		var bouton := boutons[index]
		Audio.brancher_bouton(bouton)

		var precedent := boutons[posmod(index - 1, boutons.size())]
		var suivant := boutons[(index + 1) % boutons.size()]

		bouton.focus_neighbor_left = bouton.get_path_to(precedent)
		bouton.focus_neighbor_right = bouton.get_path_to(suivant)
		bouton.focus_previous = bouton.get_path_to(precedent)
		bouton.focus_next = bouton.get_path_to(suivant)
		bouton.focus_neighbor_top = bouton.get_path()
		bouton.focus_neighbor_bottom = bouton.get_path()

	_vue.size_changed.connect(_centrer_soldat)
	_centrer_soldat.call_deferred()
	_jouer.grab_focus.call_deferred()

	_titre.modulate.a = 0.02
	if Chargement.couvre_ecran():
		await Chargement.ecran_revele
	Audio.musique("menu")
	create_tween().tween_property(
		_titre, "modulate:a", 1.0, 0.7
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _centrer_soldat() -> void:
	var taille := Vector2(_vue.size)
	_visuel.position = Vector2(taille.x * 0.5, taille.y * 0.72)


func _process(delta: float) -> void:
	var taille := get_viewport_rect().size
	if taille.x > 0.0 and taille.y > 0.0:
		var pointeur := get_viewport().get_mouse_position() / taille
		var decalage := Vector2(
			(0.5 - pointeur.x) * 7.0,
			(0.5 - pointeur.y) * 4.0
		)
		_fond.position = _fond.position.lerp(
			_position_fond_initiale + decalage, minf(delta * 2.0, 1.0)
		)


func _ouvrir_scene(chemin: String) -> void:
	var erreur := Chargement.aller_a(chemin)
	if erreur != OK and erreur != ERR_BUSY:
		_statut.text = "Impossible d'ouvrir la scène : " + error_string(erreur)
		push_error("%s — %s" % [_statut.text, chemin])


func _quitter_jeu() -> void:
	get_tree().quit()

func _input(event: InputEvent) -> void:
	if _transfert_confirmation:
		return

	if event.is_action("confirmer"):
		get_viewport().set_input_as_handled()

		if event.is_echo():
			return

		var validation := InputEventAction.new()
		validation.action = &"ui_accept"
		validation.pressed = event.is_action_pressed("confirmer")

		_transfert_confirmation = true
		get_viewport().push_input(validation)
		_transfert_confirmation = false
		return

	if event.is_action("ui_accept"):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("retour") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_jouer.grab_focus()

