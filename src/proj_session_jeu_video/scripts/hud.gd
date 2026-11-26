class_name HUD
extends CanvasLayer

## Affiche la vie, le carburant du jetpack, l'arme, les munitions et les cœurs du joueur,
## le score et des messages.

const COULEUR_PLEINE := Color("#00D995")
const COULEUR_CRITIQUE := Color("#FF3355")
const SEUIL_CRITIQUE := 0.3
const COULEUR_TEXTE := Color("#F1F5DF")
const COULEUR_JETPACK := Color("#FFB347")
const COULEUR_JETPACK_VIDE := Color("#7A5A3A")

@onready var _panneau: Control = %Panneau
@onready var _barre_vie: ProgressBar = %BarreVie
@onready var _texte_vie: Label = %TexteVie
@onready var _nom_arme: Label = %NomArme
@onready var _munitions: Label = %Munitions
@onready var minimap: Minimap = %Minimap
@onready var _message: Label = %Message
@onready var _coeurs: CoeursHUD = %Coeurs
@onready var _ligne_jetpack: Control = %LigneJetpack
@onready var _barre_jetpack: ProgressBar = %BarreJetpack
@onready var _score: Label = %Score
@onready var _gain: Label = %GainScore

var _style_vie: StyleBoxFlat
var _style_jetpack: StyleBoxFlat
var _vie_precedente := -1
var _tween_vie: Tween
var _tween_flash: Tween
var _tween_message: Tween
var _tween_score: Tween
var _tween_gain: Tween
var _position_gain := Vector2.ZERO


func _ready() -> void:
	# Copie propre à cette instance : sa couleur change avec la vie.
	_style_vie = _barre_vie.get_theme_stylebox("fill").duplicate()
	_barre_vie.add_theme_stylebox_override("fill", _style_vie)
	_style_jetpack = _style_vie.duplicate()
	_style_jetpack.bg_color = COULEUR_JETPACK
	_barre_jetpack.add_theme_stylebox_override("fill", _style_jetpack)
	_message.modulate.a = 0.0
	_gain.modulate.a = 0.0
	_position_gain = _gain.position


## Met à jour le score ; un gain positif s'affiche en « +N » qui monte et s'efface.
func afficher_score(score: int, gain: int) -> void:
	_score.text = "SCORE  %s" % EcranVictoire.formater_points(score)
	if gain <= 0:
		return
	# Petit « coup » sur le score.
	_score.pivot_offset = _score.size * 0.5
	if _tween_score:
		_tween_score.kill()
	_score.scale = Vector2.ONE * 1.2
	_tween_score = create_tween()
	_tween_score.tween_property(_score, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	# « +N » qui monte en s'effaçant.
	_gain.text = "+%s" % EcranVictoire.formater_points(gain)
	if _tween_gain:
		_tween_gain.kill()
	_gain.position = _position_gain
	_gain.modulate.a = 1.0
	_tween_gain = create_tween().set_parallel(true)
	_tween_gain.tween_property(_gain, "position:y", _position_gain.y - 14.0, 0.8)
	_tween_gain.tween_property(_gain, "modulate:a", 0.0, 0.8).set_delay(0.3)


## Message bref au centre-haut de l'écran (ex. « Point de passage activé »).
func afficher_message(texte: String, duree: float = 2.0) -> void:
	_message.text = texte
	if _tween_message:
		_tween_message.kill()
	_tween_message = create_tween()
	_tween_message.tween_property(_message, "modulate:a", 1.0, 0.2)
	_tween_message.tween_interval(duree)
	_tween_message.tween_property(_message, "modulate:a", 0.0, 0.5)


func brancher(player: Player) -> void:
	player.vie_changee.connect(_sur_vie_changee)
	player.arme_changee.connect(_sur_arme_changee)
	player.munitions_changees.connect(_sur_munitions_changees)
	player.coeurs_changes.connect(_coeurs.definir)
	player.carburant_change.connect(_sur_carburant_change)
	_ligne_jetpack.visible = player.jetpack.actif
	# Le joueur a déjà émis ses valeurs de départ : on les redemande.
	player.rafraichir()


func _sur_vie_changee(vie: int, vie_max: int) -> void:
	_barre_vie.max_value = vie_max
	if _tween_vie:
		_tween_vie.kill()
	_tween_vie = create_tween()
	_tween_vie.tween_property(_barre_vie, "value", float(vie), 0.2) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_texte_vie.text = "%d / %d" % [vie, vie_max]

	var critique := float(vie) / float(vie_max) <= SEUIL_CRITIQUE
	_style_vie.bg_color = COULEUR_CRITIQUE if critique else COULEUR_PLEINE
	_texte_vie.modulate = COULEUR_CRITIQUE if critique else Color.WHITE

	if _vie_precedente >= 0 and vie < _vie_precedente:
		_flasher_panneau()
	_vie_precedente = vie


func _sur_carburant_change(carburant: float, carburant_max: float) -> void:
	_barre_jetpack.max_value = carburant_max
	_barre_jetpack.value = carburant
	# Plus sombre tant que le réservoir n'est pas assez rempli pour un vrai vol.
	_style_jetpack.bg_color = COULEUR_JETPACK if carburant >= carburant_max * 0.25 else COULEUR_JETPACK_VIDE


func _sur_arme_changee(arme: Arme, munitions: int) -> void:
	_nom_arme.text = arme.nom
	_sur_munitions_changees(munitions)


func _sur_munitions_changees(munitions: int) -> void:
	_munitions.text = "∞" if munitions < 0 else str(munitions)
	_munitions.modulate = COULEUR_CRITIQUE if munitions == 0 else Color.WHITE


func _flasher_panneau() -> void:
	if _tween_flash:
		_tween_flash.kill()
	_panneau.modulate = Color(1.0, 0.45, 0.45)
	_tween_flash = create_tween()
	_tween_flash.tween_property(_panneau, "modulate", Color.WHITE, 0.3)
