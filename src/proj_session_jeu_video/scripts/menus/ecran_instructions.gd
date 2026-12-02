extends Control

const SCENE_MENU_PRINCIPAL := "res://scenes/menus/menu_principal.tscn"
const COULEUR_SECTION := Color("#FFD84F")
const COULEUR_TOUCHE := Color("#9FE8FF")
const PAS_DEFILEMENT := 70.0

const SECTIONS := [
	["Mission", [
		"Tu es un soldat de la marine plongé dans une simulation d'entraînement.",
		"Traverse chaque niveau et touche le drapeau pour le terminer.",
		"La mini-carte (en haut à droite) indique la direction du drapeau.",
	]],
	["Vie et cœurs", [
		"Ta barre de vie baisse quand un ennemi te touche ou quand tu tombes de trop haut.",
		"Tu as 3 cœurs : à chaque mort, tu en perds un et tu réapparais là où tu étais.",
		"Sans cœur restant, la mission est échouée.",
	]],
	["Jetpack", [
		"En l'air, maintiens Saut pour voler : le jetpack prend le relais au sommet du saut.",
		"Le réservoir (jauge JET) donne 4 s de vol ; il se recharge après 7 s passées au sol.",
		"Manette : en vol, le stick droit dirige le vol librement et incline le soldat.",
		"Freiner une chute avec le jetpack évite les dégâts de chute.",
	]],
	["Ennemis", [
		"Tireur : garde ses distances et tire.",
		"Kamikaze : fonce sur toi et explose. Éloigne-toi ou abats-le de loin.",
		"Sentinelle : reste à son poste et tire de très loin.",
		"Les ennemis ne te voient pas à travers les murs.",
	]],
	["Armes et butin", [
		"Fusil d'assaut : munitions illimitées.",
		"Fusil à pompe et fusil de précision : munitions limitées, plus de dégâts.",
		"Le couteau frappe au corps à corps.",
		"Les ennemis vaincus lâchent parfois du butin : soin (vert) ou munitions.",
	]],
	["Niveaux", [
		"Niveau 1 : plateformes mobiles. Attention aux longues chutes.",
		"Niveau 2 : tunnels. Monte d'un étage à l'autre par les corniches métalliques.",
		"La grande carte montre les zones déjà explorées (brouillard de guerre).",
	]],
	["Score et étoiles", [
		"Points : ennemis vaincus et butin ramassé.",
		"Bonus de fin : temps restant, cœurs restants et partie sans mort.",
		"Le score donne une note sur 3 étoiles. Le record de chaque niveau est sauvegardé.",
	]],
]

const RACCOURCIS := [
	["Ctrl + M  /  R3", "Couper / rétablir le son (R3 : clic du stick droit)"],
	["F12", "Données de débogage (FPS, mémoire, collisions, vecteurs)"],
	["F3 / F4", "Aller directement à la fin gagnante / perdante"],
	["Échap", "Fermer la grande carte"],
]

@onready var _defilement: ScrollContainer = %Defilement
@onready var _gauche: VBoxContainer = %Gauche
@onready var _droite: VBoxContainer = %Droite
@onready var _retour: Button = %Retour


func _ready() -> void:
	for i in SECTIONS.size():
		_ajouter_section(_gauche if i < 4 else _droite, SECTIONS[i][0], SECTIONS[i][1])
	_ajouter_commandes(_gauche)
	_ajouter_raccourcis(_droite)

	Audio.brancher_bouton(_retour)
	_retour.grab_focus.call_deferred()


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("retour") and not event.is_echo():
		get_viewport().set_input_as_handled()
		_retour_menu()
	elif event.is_action_pressed("ui_down", true) or event.is_action_pressed("bas", true):
		get_viewport().set_input_as_handled()
		_defilement.scroll_vertical += int(PAS_DEFILEMENT)
	elif event.is_action_pressed("ui_up", true) or event.is_action_pressed("haut", true):
		get_viewport().set_input_as_handled()
		_defilement.scroll_vertical -= int(PAS_DEFILEMENT)


func _retour_menu() -> void:
	Chargement.aller_a(SCENE_MENU_PRINCIPAL)


func _ajouter_section(parent: Control, titre: String, lignes: Array) -> void:
	_titre_section(parent, titre)
	for ligne in lignes:
		var texte := _label("•  " + ligne, 17, StyleMenu.COULEUR_TEXTE)
		texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		parent.add_child(texte)


func _ajouter_commandes(parent: Control) -> void:
	_titre_section(parent, "Commandes")
	var grille := GridContainer.new()
	grille.columns = 3
	grille.add_theme_constant_override("h_separation", 20)
	grille.add_theme_constant_override("v_separation", 4)
	parent.add_child(grille)
	for entete in ["Action", "Clavier / souris", "Manette"]:
		grille.add_child(_label(entete, 15, COULEUR_SECTION))
	for action in Parametres.ACTIONS_MODIFIABLES:
		grille.add_child(_label(Parametres.NOMS_ACTIONS[action], 16, StyleMenu.COULEUR_TEXTE))
		grille.add_child(_label(Parametres.description(action, Parametres.Peripherique.CLAVIER), 16, COULEUR_TOUCHE))
		grille.add_child(_label(Parametres.description(action, Parametres.Peripherique.MANETTE), 16, COULEUR_TOUCHE))
	var note := _label("Les touches se modifient dans Réglages.", 14, Color(0.6, 0.75, 0.7))
	parent.add_child(note)


func _ajouter_raccourcis(parent: Control) -> void:
	_titre_section(parent, "Raccourcis")
	var grille := GridContainer.new()
	grille.columns = 2
	grille.add_theme_constant_override("h_separation", 20)
	grille.add_theme_constant_override("v_separation", 4)
	parent.add_child(grille)
	var pause := [Parametres.description(&"pause", Parametres.Peripherique.CLAVIER), "Mettre en pause"]
	var retour := ["%s  /  %s" % [
		Parametres.description(&"retour", Parametres.Peripherique.CLAVIER),
		Parametres.description(&"retour", Parametres.Peripherique.MANETTE)], "Revenir en arrière dans les menus"]
	var quitter := ["%s + %s" % [
		Parametres.description(&"hotkey", Parametres.Peripherique.MANETTE),
		Parametres.description(&"quit", Parametres.Peripherique.MANETTE)], "Quitter le jeu (maintenir les deux boutons)"]
	for raccourci in [pause, retour, quitter] + RACCOURCIS:
		grille.add_child(_label(raccourci[0], 16, COULEUR_TOUCHE))
		var texte := _label(raccourci[1], 16, StyleMenu.COULEUR_TEXTE)
		texte.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texte.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grille.add_child(texte)


func _titre_section(parent: Control, titre: String) -> void:
	var espace := Control.new()
	espace.custom_minimum_size = Vector2(0, 6)
	parent.add_child(espace)
	parent.add_child(_label(titre.to_upper(), 20, COULEUR_SECTION))


func _label(texte: String, taille: int, couleur: Color) -> Label:
	var label := Label.new()
	label.text = texte
	label.add_theme_font_size_override("font_size", taille)
	label.add_theme_color_override("font_color", couleur)
	label.add_theme_color_override("font_outline_color", StyleMenu.COULEUR_CONTOUR_TEXTE)
	label.add_theme_constant_override("outline_size", 2)
	return label
