class_name PanneauReglages
extends PanelContainer

signal fermer_demande

const COULEUR_TEXTE := Color("#F1F5DF")
const COULEUR_ACCENT := Color("#00D995")
const COULEUR_FOND := Color("#073A35")
const COULEUR_BORDURE := Color("#48A991")
const INTERVALLE_APERCU_MS := 120
const TAILLE_MAX := Vector2(1080, 540)
const MARGE_ECRAN := 32.0

## Styles partagés avec les étiquettes créées en code (grille des touches).
@export var style_texte: LabelSettings
@export var style_accent: LabelSettings

var _boutons_touches := {}
var _capture := {}
var _dernier_apercu := 0

@onready var _plein_ecran: CheckButton = %PleinEcran
@onready var _sourdine: CheckButton = %Sourdine
@onready var _sortie_audio: OptionButton = %SortieAudio
@onready var _volume_general: HSlider = %VolumeGeneral
@onready var _volume_musique: HSlider = %VolumeMusique
@onready var _volume_effets: HSlider = %VolumeEffets
@onready var _valeur_general: Label = %ValeurGeneral
@onready var _valeur_musique: Label = %ValeurMusique
@onready var _valeur_effets: Label = %ValeurEffets
@onready var _grille_touches: GridContainer = %GrilleTouches
@onready var _bouton_reinitialiser: Button = %Reinitialiser
@onready var _bouton_retour: Button = %Retour


func _ready() -> void:
	for controle: Control in [_plein_ecran, _volume_general, _volume_musique, _volume_effets, _sourdine, _sortie_audio]:
		_styliser_controle(controle)
	for bouton: BaseButton in [_plein_ecran, _sourdine, _sortie_audio]:
		Audio.brancher_bouton(bouton)
	_styliser_bouton(_bouton_reinitialiser)
	_styliser_bouton(_bouton_retour)
	_creer_boutons_touches()

	Parametres.touches_changees.connect(_rafraichir_touches)
	# La case suit aussi le raccourci (Ctrl+M / R3) pendant que le panneau est ouvert.
	Parametres.sourdine_changee.connect(_sourdine.set_pressed_no_signal)
	get_viewport().size_changed.connect(_ajuster_taille)
	_ajuster_taille()
	rafraichir()


func _ajuster_taille() -> void:
	var ecran := get_viewport().get_visible_rect().size - Vector2.ONE * MARGE_ECRAN * 2.0
	custom_minimum_size = TAILLE_MAX.min(ecran)


func _exit_tree() -> void:
	if Parametres.touches_changees.is_connected(_rafraichir_touches):
		Parametres.touches_changees.disconnect(_rafraichir_touches)
	if Parametres.sourdine_changee.is_connected(_sourdine.set_pressed_no_signal):
		Parametres.sourdine_changee.disconnect(_sourdine.set_pressed_no_signal)


func rafraichir() -> void:
	_annuler_capture()
	_plein_ecran.set_pressed_no_signal(Parametres.plein_ecran)
	_sourdine.set_pressed_no_signal(Parametres.sourdine)
	_remplir_sorties_audio()
	_volume_general.set_value_no_signal(Parametres.volume_general)
	_volume_musique.set_value_no_signal(Parametres.volume_musique)
	_volume_effets.set_value_no_signal(Parametres.volume_effets)
	_mettre_a_jour_etiquettes()
	_rafraichir_touches()


func donner_focus() -> void:
	_plein_ecran.grab_focus()


# --- Signaux connectés dans panneau_reglages.tscn ---

func _on_plein_ecran_toggled(actif: bool) -> void:
	Parametres.definir_plein_ecran(actif)


func _on_volume_general_value_changed(valeur: float) -> void:
	Parametres.definir_volume_general(valeur)
	_apercu_sonore()
	_valeur_general.text = "%d %%" % valeur


func _on_volume_musique_value_changed(valeur: float) -> void:
	Parametres.definir_volume_musique(valeur)
	_valeur_musique.text = "%d %%" % valeur


func _on_volume_effets_value_changed(valeur: float) -> void:
	Parametres.definir_volume_effets(valeur)
	_apercu_sonore()
	_valeur_effets.text = "%d %%" % valeur


func _on_sourdine_toggled(actif: bool) -> void:
	Parametres.definir_sourdine(actif)


func _on_sortie_audio_item_selected(index: int) -> void:
	Parametres.definir_sortie_audio(_sortie_audio.get_item_metadata(index))


func _on_reinitialiser_pressed() -> void:
	Parametres.reinitialiser_touches()


func _on_retour_pressed() -> void:
	fermer_demande.emit()


# --- Contenu dynamique ---

func _remplir_sorties_audio() -> void:
	_sortie_audio.clear()
	var choisie := 0
	for nom in AudioServer.get_output_device_list():
		var libelle := "Celle de Windows" if nom == "Default" else nom
		_sortie_audio.add_item(libelle)
		_sortie_audio.set_item_metadata(_sortie_audio.item_count - 1, nom)
		if nom == Parametres.sortie_audio:
			choisie = _sortie_audio.item_count - 1
	if _sortie_audio.item_count > 0:
		_sortie_audio.select(choisie)
	_sortie_audio.tooltip_text = _sortie_audio.get_item_text(choisie) if _sortie_audio.item_count > 0 else ""


func _creer_boutons_touches() -> void:
	for action in Parametres.ACTIONS_MODIFIABLES:
		var nom := Label.new()
		nom.text = Parametres.NOMS_ACTIONS.get(action, String(action))
		nom.label_settings = style_texte
		nom.custom_minimum_size.x = 140
		_grille_touches.add_child(nom)
		_boutons_touches[action] = {}
		for peripherique in [Parametres.Peripherique.CLAVIER, Parametres.Peripherique.MANETTE]:
			var bouton := Button.new()
			_styliser_bouton(bouton)
			bouton.custom_minimum_size = Vector2(170, 0)
			bouton.add_theme_font_size_override("font_size", 15)
			bouton.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bouton.clip_text = true
			bouton.pressed.connect(_demarrer_capture.bind(action, peripherique, bouton))
			_grille_touches.add_child(bouton)
			_boutons_touches[action][peripherique] = bouton


func _demarrer_capture(action: StringName, peripherique: int, bouton: Button) -> void:
	_annuler_capture()
	bouton.text = "Appuyez…" if peripherique == Parametres.Peripherique.CLAVIER else "Bouton manette…"
	set_deferred("_capture", {"action": action, "peripherique": peripherique, "bouton": bouton})


func _annuler_capture() -> void:
	_capture = {}
	_rafraichir_touches()


func _input(event: InputEvent) -> void:
	if _capture.is_empty() or not is_visible_in_tree():
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or not event.is_pressed():
		return
	var touche := event as InputEventKey
	if touche != null and touche.physical_keycode == KEY_ESCAPE:
		_annuler_capture()
		return
	if Parametres.peripherique_de(event) != _capture["peripherique"]:
		return
	var axe := event as InputEventJoypadMotion
	if axe != null and absf(axe.axis_value) < 0.6:
		return
	var action: StringName = _capture["action"]
	var bouton: Button = _capture["bouton"]
	_capture = {}
	Parametres.assigner(action, event)
	bouton.grab_focus()


func _apercu_sonore() -> void:
	var maintenant := Time.get_ticks_msec()
	if maintenant - _dernier_apercu < INTERVALLE_APERCU_MS:
		return
	_dernier_apercu = maintenant
	Audio.jouer("tir_fusil", Vector2.INF, -4.0)


func _rafraichir_touches() -> void:
	for action in _boutons_touches:
		for peripherique in _boutons_touches[action]:
			var bouton: Button = _boutons_touches[action][peripherique]
			bouton.text = Parametres.description(action, peripherique)
			bouton.tooltip_text = bouton.text


func _mettre_a_jour_etiquettes() -> void:
	_valeur_general.text = "%d %%" % _volume_general.value
	_valeur_musique.text = "%d %%" % _volume_musique.value
	_valeur_effets.text = "%d %%" % _volume_effets.value


# --- Styles des contrôles (à remplacer par un Theme) ---

func _styliser_controle(controle: Control) -> void:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = COULEUR_ACCENT
	focus.set_border_width_all(2)
	focus.set_corner_radius_all(8)
	focus.set_expand_margin_all(4)
	controle.add_theme_stylebox_override("focus", focus)
	if controle is OptionButton:
		for etat in ["normal", "hover", "pressed"]:
			controle.add_theme_stylebox_override(etat, _style_bouton(
				COULEUR_FOND if etat == "normal" else Color("#10574B"), COULEUR_BORDURE, false))
		controle.add_theme_color_override("font_color", COULEUR_TEXTE)
		controle.add_theme_font_size_override("font_size", 16)


func _styliser_bouton(bouton: Button) -> void:
	Audio.brancher_bouton(bouton)
	bouton.focus_mode = Control.FOCUS_ALL
	bouton.add_theme_font_size_override("font_size", 17)
	bouton.add_theme_color_override("font_color", COULEUR_TEXTE)
	bouton.add_theme_color_override("font_hover_color", Color.WHITE)
	bouton.add_theme_color_override("font_focus_color", Color.WHITE)
	bouton.add_theme_stylebox_override("normal", _style_bouton(COULEUR_FOND, COULEUR_BORDURE, false))
	bouton.add_theme_stylebox_override("hover", _style_bouton(Color("#10574B"), COULEUR_BORDURE, false))
	bouton.add_theme_stylebox_override("pressed", _style_bouton(Color("#0B4037"), COULEUR_BORDURE, false))
	bouton.add_theme_stylebox_override("focus", _style_bouton(Color("#0E6B57"), Color.WHITE, true))


func _style_bouton(fond: Color, bordure: Color, illumine: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fond
	style.border_color = bordure
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	if illumine:
		style.shadow_color = Color(0.0, 1.0, 0.62, 0.6)
		style.shadow_size = 10
	return style
