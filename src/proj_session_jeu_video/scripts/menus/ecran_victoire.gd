class_name EcranVictoire
extends CanvasLayer

## Écran de fin de niveau : « Niveau terminé » (victoire) ou « Mission échouée » (plus de cœurs).
## Deux blocs côte à côte (Partie / Score), puis les boutons sur une ligne : l'écran reste
## compact et tient sur l'écran du jeu.

const SCENE_MENU_PRINCIPAL := "res://scenes/menus/menu_principal.tscn"
const SCENE_CHOIX_NIVEAU := "res://scenes/menus/choisir_niveau.tscn"
const COULEUR_VICTOIRE := Color(0.247, 0.878, 1.0)
const COULEUR_DEFAITE := Color("#FF3355")
const COULEUR_RECORD := Color(1.0, 0.86, 0.25)
const COULEUR_DISCRETE := Color(0.6, 0.75, 0.7)

var _scene_suivante := ""

@onready var _contenu: Control = $Centre
@onready var _titre: Label = %Titre
@onready var _etoiles: EtoilesNote = %Etoiles
@onready var _sous_titre: Label = %SousTitre
@onready var _grille_partie: GridContainer = %GrillePartie
@onready var _bloc_score: Control = %BlocScore
@onready var _grille_score: GridContainer = %GrilleScore
@onready var _total: Label = %Total
@onready var _record: Label = %Record
@onready var _suivant: Button = %Suivant
@onready var _rejouer: Button = %Rejouer
@onready var _niveaux: Button = %Niveaux
@onready var _menu_principal: Button = %MenuPrincipal
@onready var _quitter: Button = %Quitter


func _ready() -> void:
	visible = false
	for bouton in [_suivant, _rejouer, _niveaux, _menu_principal, _quitter]:
		StyleMenu.styliser_bouton(bouton, 18, 0.0)
		Audio.brancher_bouton(bouton)
	_suivant.pressed.connect(func() -> void: _changer_scene(_scene_suivante))
	_rejouer.pressed.connect(_changer_scene.bind(""))
	_niveaux.pressed.connect(_changer_scene.bind(SCENE_CHOIX_NIVEAU))
	_menu_principal.pressed.connect(_changer_scene.bind(SCENE_MENU_PRINCIPAL))
	_quitter.pressed.connect(func() -> void: get_tree().quit())


## records : résultat de Progression.enregistrer_victoire() (vide pour un Game Over).
## score : détail du score (points, bonus_temps, bonus_coeurs, bonus_sans_mort, total).
## niveau_suivant : scène du niveau suivant ; si renseigné (et victoire), bouton « Niveau suivant ».
func afficher(temps: float, ennemis_vaincus: int, morts: int, victoire: bool = true,
		records: Dictionary = {}, score: Dictionary = {}, niveau_suivant: String = "") -> void:
	_titre.text = "NIVEAU TERMINÉ" if victoire else "MISSION ÉCHOUÉE"
	_titre.add_theme_color_override("font_color", COULEUR_VICTOIRE if victoire else COULEUR_DEFAITE)
	_rejouer.text = "Rejouer" if victoire else "Réessayer"
	_scene_suivante = niveau_suivant if victoire and ResourceLoader.exists(niveau_suivant) else ""
	_suivant.visible = not _scene_suivante.is_empty()
	var boutons: Array[Button] = []
	for bouton in [_suivant, _rejouer, _niveaux, _menu_principal, _quitter]:
		if bouton.visible:
			boutons.append(bouton)
	StyleMenu.chainer_focus_horizontal(boutons)
	var premiere_fois: bool = records.get("premiere_fois", false)
	_sous_titre.text = "Premier passage réussi !" if premiere_fois else ""
	_sous_titre.visible = premiere_fois

	# Note sur trois étoiles, sous le titre, uniquement en cas de victoire.
	_etoiles.visible = victoire and score.has("seuils")
	if _etoiles.visible:
		_etoiles.animer(EtoilesNote.fractions(int(score.get("total", 0)), score["seuils"]))

	_remplir_partie(temps, ennemis_vaincus, morts, records)
	_remplir_score(score, records)

	visible = true
	get_tree().paused = true
	Audio.arreter_musique()
	Audio.jouer("victoire" if victoire else "game_over")
	_contenu.modulate.a = 0.0
	create_tween().tween_property(_contenu, "modulate:a", 1.0, 0.4)
	boutons[0].grab_focus()


func _remplir_partie(temps: float, ennemis: int, morts: int, records: Dictionary) -> void:
	_vider(_grille_partie)
	var record := func(cle: String) -> bool:
		return records.get(cle, false) and not records.get("premiere_fois", false)
	var valeur_temps := Progression.formater_temps(temps)
	if record.call("nouveau_temps") and float(records.get("ancien_temps", -1.0)) >= 0.0:
		valeur_temps += "  (était %s)" % Progression.formater_temps(records["ancien_temps"])
	_ligne(_grille_partie, "Temps", valeur_temps, record.call("nouveau_temps"))
	_ligne(_grille_partie, "Ennemis vaincus", str(ennemis), record.call("nouveau_ennemis"))
	_ligne(_grille_partie, "Morts", str(morts), record.call("nouveau_morts"))


func _remplir_score(score: Dictionary, records: Dictionary) -> void:
	_bloc_score.visible = not score.is_empty()
	if score.is_empty():
		return
	_vider(_grille_score)
	_ligne(_grille_score, "Points de jeu", formater_points(score.get("points", 0)))
	for cle_libelle in [["bonus_temps", "Bonus temps"], ["bonus_coeurs", "Bonus cœurs"],
			["bonus_sans_mort", "Sans mort"]]:
		var valeur := int(score.get(cle_libelle[0], 0))
		if valeur > 0:
			_ligne(_grille_score, cle_libelle[1], "+" + formater_points(valeur))
	_total.text = formater_points(score.get("total", 0))
	var nouveau: bool = records.get("nouveau_score", false) and not records.get("premiere_fois", false)
	if nouveau:
		_record.text = "Nouveau record du niveau !"
		_record.add_theme_color_override("font_color", COULEUR_RECORD)
	elif int(records.get("ancien_score", -1)) >= 0:
		_record.text = "Record du niveau : %s" % formater_points(records["ancien_score"])
		_record.add_theme_color_override("font_color", COULEUR_DISCRETE)
	else:
		_record.text = ""
	_record.visible = not _record.text.is_empty()


## Une ligne « libellé … valeur » ; la valeur passe en doré si c'est un record battu.
func _ligne(grille: GridContainer, libelle: String, valeur: String, record: bool = false) -> void:
	var gauche := Label.new()
	gauche.text = libelle
	gauche.add_theme_color_override("font_color", COULEUR_DISCRETE)
	var droite := Label.new()
	droite.text = valeur + ("  record !" if record else "")
	droite.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	droite.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if record:
		droite.add_theme_color_override("font_color", COULEUR_RECORD)
	grille.add_child(gauche)
	grille.add_child(droite)


func _vider(conteneur: Node) -> void:
	for enfant in conteneur.get_children():
		conteneur.remove_child(enfant)
		enfant.queue_free()


## Chemin vide : recharge le niveau en cours.
func _changer_scene(chemin: String) -> void:
	if chemin.is_empty():
		Chargement.recharger()
	else:
		Chargement.aller_a(chemin)


## 12450 → « 12 450 » (espace comme séparateur de milliers).
static func formater_points(valeur: int) -> String:
	var texte := str(absi(valeur))
	var resultat := ""
	while texte.length() > 3:
		resultat = " " + texte.right(3) + resultat
		texte = texte.left(texte.length() - 3)
	return ("-" if valeur < 0 else "") + texte + resultat
