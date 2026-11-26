class_name ControleNiveau
extends Node2D

## Contrôleur commun à tous les niveaux (racine de niveau_1.tscn, niveau_2.tscn…) : tirs,
## morts et cœurs, score, cartes, fin de niveau. Chaque niveau règle ses propres valeurs.

## Identifiant du niveau dans la progression sauvegardée (doit correspondre à l'écran de choix).
@export var identifiant := "niveau_1"
## TileMapLayer du niveau (sert aux cartes et aux limites de la caméra).
@export var chemin_carte: NodePath = ^"WorldNiveau1/TileMapLayer"
## Scène ouverte par « Niveau suivant » sur l'écran de victoire (vide : pas de bouton).
@export_file("*.tscn") var niveau_suivant := ""
## Piste de assets/audio/musique jouée pendant le niveau.
@export var piste_musique := "niveau_1"
## Ambiance de assets/audio/ambiance jouée sous la musique (vide : aucune).
@export var piste_ambiance := "jungle_insectes"
## Ajuste le zoom pour qu'un pixel du tileset fasse un nombre entier de pixels à l'écran
## (pixel art net, sans pixels de tailles irrégulières).
@export var pixels_nets := true
## Cartes masquées tant que le joueur n'a pas vu les zones (mini-map et grande carte).
@export var brouillard_de_guerre := true
## Intervalle entre deux mises à jour des zones explorées, en secondes.
@export var intervalle_exploration := 0.15

const MARGE_EXPLORATION := 32.0 # pixels ajoutés autour de ce que montre la caméra

@export_group("Score")
## Temps de référence (s) : chaque seconde gagnée en dessous rapporte points_par_seconde.
@export var temps_reference := 300.0
@export var points_par_seconde := 10
@export var points_par_coeur := 300
@export var bonus_sans_mort := 500
## Score total à atteindre pour chaque étoile (1, 2 et 3) sur l'écran de fin.
@export var seuils_etoiles: Array[int] = [2500, 4000, 5000]

@onready var player: Player = $Player
@onready var pool_balles: PoolBalles = $PoolBalles
@onready var pool_orbes: PoolBalles = $PoolOrbes
@onready var conteneur_ennemis: Node2D = $Ennemis
@onready var carte: TileMapLayer = get_node(chemin_carte)
@onready var hud: HUD = $HUD
@onready var drapeau: Drapeau = $Drapeau
@onready var ecran_fin: EcranVictoire = $EcranVictoire
@onready var grande_carte: GrandeCarte = $GrandeCarte

# Statistiques affichées à la fin du niveau.
var _temps_niveau := 0.0
var _ennemis_vaincus := 0
var _morts := 0
## Points gagnés en jeu (ennemis, butins), avant les bonus de fin.
var _score := 0

var _carte_niveau: CarteNiveau
var _attente_exploration := 0.0


func _ready() -> void:
	add_to_group(&"niveau") # les butins y envoient leurs points
	Audio.musique(piste_musique)
	Audio.ambiance(piste_ambiance)
	player.tir_demande.connect(_on_tir_demande)
	player.est_mort.connect(_on_player_est_mort)
	player.camera.limiter(_zone_camera())
	if pixels_nets:
		_ajuster_zoom_pixels_nets()
	hud.brancher(player)
	hud.afficher_score(0, 0)
	# Une seule image du niveau, partagée par la mini-carte et la grande carte.
	_carte_niveau = CarteNiveau.new(carte)
	hud.minimap.configurer(_carte_niveau, player)
	grande_carte.configurer(_carte_niveau, player)
	if not brouillard_de_guerre:
		_carte_niveau.reveler_tout()
		_carte_niveau.appliquer_brouillard()
	else:
		# La caméra n'est placée qu'après la première image : on révèle le départ juste après.
		_explorer.call_deferred()
	drapeau.atteint.connect(_on_drapeau_atteint)
	for ennemi in conteneur_ennemis.get_children():
		if ennemi is Enemy:
			_brancher_ennemi(ennemi)


func _exit_tree() -> void:
	# L'ambiance appartient au niveau : elle s'éteint quand on le quitte.
	Audio.arreter_ambiance()


func _process(delta: float) -> void:
	# Le compteur s'arrête de lui-même pendant la pause (nœud pausable).
	_temps_niveau += delta
	if brouillard_de_guerre:
		_attente_exploration -= delta
		if _attente_exploration <= 0.0:
			_attente_exploration = intervalle_exploration
			_explorer()


## Révèle sur les cartes tout ce que la caméra montre en ce moment.
func _explorer() -> void:
	var camera := player.camera
	var demi := get_viewport_rect().size / camera.zoom * 0.5 + Vector2.ONE * MARGE_EXPLORATION
	var centre := camera.get_screen_center_position()
	_carte_niveau.reveler(Rect2(centre - demi, demi * 2.0))
	_carte_niveau.appliquer_brouillard()


## Le monde est agrandi (ex. ×1,1) : on compense par le zoom de la caméra pour obtenir un
## rapport entier entre pixels du tileset et pixels de l'écran. Le placement ne change pas.
func _ajuster_zoom_pixels_nets() -> void:
	var echelle_monde := carte.get_global_transform().get_scale().x
	if echelle_monde <= 0.0:
		return
	var rapport_entier := maxf(1.0, roundf(echelle_monde))
	player.camera.zoom = Vector2.ONE * (rapport_entier / echelle_monde)


## Zone que la caméra peut montrer : les tuiles du niveau, plus le drapeau (mât et halo
## compris), qui peut dépasser au-dessus des tuiles les plus hautes.
func _zone_camera() -> Rect2:
	return _zone_du_niveau().merge(drapeau.zone_visible())


## Rectangle (coordonnées globales) couvert par les tuiles peintes du niveau.
func _zone_du_niveau() -> Rect2:
	var cases := carte.get_used_rect()
	var demi_tuile := Vector2(carte.tile_set.tile_size) * 0.5
	var debut := carte.to_global(carte.map_to_local(cases.position) - demi_tuile)
	var fin := carte.to_global(carte.map_to_local(cases.end) - demi_tuile)
	return Rect2(debut, fin - debut)


func _brancher_ennemi(ennemi: Enemy) -> void:
	ennemi.tir_demande.connect(_on_tir_ennemi)
	ennemi.est_mort.connect(func() -> void:
		if ennemi.tue_par_joueur:
			_ennemis_vaincus += 1
			ajouter_points(ennemi.points))


## Données du niveau pour le panneau de débogage (F12).
func donnees_debogage() -> Dictionary:
	return {
		"identifiant": identifiant,
		"temps": _temps_niveau,
		"score": _score,
		"ennemis_vaincus": _ennemis_vaincus,
		"morts": _morts,
	}


## Ajoute des points au score de la partie (ennemis, butins via le groupe « niveau »).
func ajouter_points(points: int) -> void:
	_score += points
	hud.afficher_score(_score, points)


## Score final : points de jeu + bonus. Sans victoire, seuls les points de jeu comptent.
func _calculer_score(victoire: bool) -> Dictionary:
	var detail := {"points": _score, "bonus_temps": 0, "bonus_coeurs": 0, "bonus_sans_mort": 0}
	if victoire:
		detail["bonus_temps"] = maxi(0, int((temps_reference - _temps_niveau) * points_par_seconde))
		detail["bonus_coeurs"] = player.sante.coeurs * points_par_coeur
		detail["bonus_sans_mort"] = bonus_sans_mort if _morts == 0 else 0
	detail["total"] = detail["points"] + detail["bonus_temps"] + detail["bonus_coeurs"] + detail["bonus_sans_mort"]
	detail["seuils"] = seuils_etoiles
	detail["etoiles"] = EtoilesNote.nombre_etoiles(detail["total"], seuils_etoiles) if victoire else 0
	return detail


func _on_tir_demande(position_tir: Vector2, direction: Vector2, arme: Arme) -> void:
	pool_balles.tirer(position_tir, direction, arme, true)


func _on_tir_ennemi(position_tir: Vector2, direction: Vector2, arme: Arme) -> void:
	pool_orbes.tirer(position_tir, direction, arme, false)


func _on_drapeau_atteint() -> void:
	var score := _calculer_score(true)
	var records: Dictionary = Progression.enregistrer_victoire(
		identifiant, _temps_niveau, _morts, _ennemis_vaincus, score["total"], score["etoiles"])
	ecran_fin.afficher(_temps_niveau, _ennemis_vaincus, _morts, true, records, score, niveau_suivant)


## Touche de test (F3 / F4, voir Debogage) : affiche directement la fin gagnante ou perdante,
## sans enregistrer de record.
func forcer_fin(victoire: bool) -> void:
	if ecran_fin.visible:
		return
	ecran_fin.afficher(_temps_niveau, _ennemis_vaincus, _morts, victoire, {}, _calculer_score(victoire),
		niveau_suivant if victoire else "")


## Chaque mort coûte un cœur. S'il en reste, le joueur réapparaît là où il se tenait en
## dernier sur le décor ; le niveau (ennemis, butins) reste tel quel. Sinon : Game Over.
func _on_player_est_mort() -> void:
	_morts += 1
	var restants := player.sante.perdre_coeur()
	if restants <= 0:
		ecran_fin.afficher(_temps_niveau, _ennemis_vaincus, _morts, false, {}, _calculer_score(false))
		return
	pool_balles.tout_desactiver()
	pool_orbes.tout_desactiver()
	player.reapparaitre(player.derniere_position_sure)
	Audio.jouer("coeur_perdu")
	hud.afficher_message("Cœur perdu — %d restant%s" % [restants, "s" if restants > 1 else ""])
