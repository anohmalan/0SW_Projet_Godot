extends Node

signal touches_changees
## Émis quand la sourdine change 
signal sourdine_changee(actif: bool)

const CHEMIN := "user://parametres.cfg"

enum Peripherique { CLAVIER, MANETTE }

## Actions de jeu que le joueur peut réassigner, dans l'ordre d'affichage.
const ACTIONS_MODIFIABLES: Array[StringName] = [
	&"gauche", &"droite", &"bas", &"saut", &"tir", &"melee",
	&"arme_suivante", &"arme_précédente", &"carte", &"pause",
]
const NOMS_ACTIONS := {
	&"gauche": "Gauche",
	&"droite": "Droite",
	&"bas": "S'accroupir",
	&"saut": "Sauter",
	&"tir": "Tirer",
	&"melee": "Couteau",
	&"arme_suivante": "Arme suivante",
	&"arme_précédente": "Arme précédente",
	&"carte": "Carte du niveau",
	&"pause": "Pause",
}
## Noms des boutons de manette PlayStation
const NOMS_BOUTONS_MANETTE := {
	0: "Croix", 1: "Rond", 2: "Carré", 3: "Triangle", 4: "Créer", 5: "PS",
	6: "Options", 7: "L3", 8: "R3", 9: "L1", 10: "R1",
	11: "Dir. ↑", 12: "Dir. ↓", 13: "Dir. ←", 14: "Dir. →",
}
const NOMS_AXES_MANETTE := {
	0: ["Stick G ←", "Stick G →"], 1: ["Stick G ↑", "Stick G ↓"],
	2: ["Stick D ←", "Stick D →"], 3: ["Stick D ↑", "Stick D ↓"],
	4: ["L2", "L2"], 5: ["R2", "R2"],
}
const NOMS_BOUTONS_ARCADE := {
	0: "X", 1: "B", 2: "Y", 3: "A", 4: "Select", 6: "Start", 9: "L1", 10: "R1",
}
const NOMS_AXES_ARCADE := {
	0: ["Joystick ←", "Joystick →"], 1: ["Joystick ↑", "Joystick ↓"],
	4: ["R2", "R2"], 5: ["L2", "L2"],
}
static var sur_arcade := OS.get_executable_path().to_lower().contains("/home/prof/")

var volume_general := 100.0
var volume_musique := 100.0
var volume_effets := 100.0
var sourdine := false
var plein_ecran := false
var sortie_audio := "Default"

var _touches_defaut := {}


func _ready() -> void:
	for action in ACTIONS_MODIFIABLES:
		_touches_defaut[action] = _copier(InputMap.action_get_events(action))
	_charger()
	appliquer_audio()
	appliquer_affichage()
	_ajouter_validation_manette()

	Input.joy_connection_changed.connect(func(_appareil: int, _connecte: bool) -> void:
		appliquer_sortie_audio.call_deferred())


func definir_volume_general(valeur: float) -> void:
	volume_general = clampf(valeur, 0.0, 100.0)
	appliquer_audio()
	enregistrer()


func definir_volume_musique(valeur: float) -> void:
	volume_musique = clampf(valeur, 0.0, 100.0)
	appliquer_audio()
	enregistrer()


func definir_volume_effets(valeur: float) -> void:
	volume_effets = clampf(valeur, 0.0, 100.0)
	appliquer_audio()
	enregistrer()


func definir_sourdine(actif: bool) -> void:
	sourdine = actif
	appliquer_audio()
	enregistrer()
	sourdine_changee.emit(actif)


func definir_sortie_audio(nom: String) -> void:
	sortie_audio = nom
	appliquer_sortie_audio()
	enregistrer()

func appliquer_sortie_audio() -> void:
	var cible := sortie_audio if sortie_audio in AudioServer.get_output_device_list() else "Default"
	if AudioServer.output_device != cible:
		AudioServer.output_device = cible


func definir_plein_ecran(actif: bool) -> void:
	plein_ecran = actif
	appliquer_affichage()
	enregistrer()


func appliquer_audio() -> void:
	_regler_bus(&"Master", volume_general)
	_regler_bus(&"Musique", volume_musique)
	_regler_bus(&"Effets", volume_effets)
	var master := AudioServer.get_bus_index(&"Master")
	if master >= 0:
		AudioServer.set_bus_mute(master, sourdine)
	appliquer_sortie_audio()


func appliquer_affichage() -> void:
	var mode := DisplayServer.window_get_mode()
	var est_plein_ecran := mode == DisplayServer.WINDOW_MODE_FULLSCREEN \
		or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if plein_ecran and not est_plein_ecran:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not plein_ecran and est_plein_ecran:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func _ajouter_validation_manette() -> void:
	var croix := InputEventJoypadButton.new()
	croix.device = -1
	croix.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event(&"ui_accept", croix):
		InputMap.action_add_event(&"ui_accept", croix)


func _regler_bus(nom: StringName, valeur: float) -> void:
	var index := AudioServer.get_bus_index(nom)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(valeur / 100.0))


func peripherique_de(evenement: InputEvent) -> int:
	if evenement is InputEventKey or evenement is InputEventMouseButton:
		return Peripherique.CLAVIER
	if evenement is InputEventJoypadButton or evenement is InputEventJoypadMotion:
		return Peripherique.MANETTE
	return -1


func evenements(action: StringName, peripherique: int) -> Array[InputEvent]:
	var resultat: Array[InputEvent] = []
	for evenement in InputMap.action_get_events(action):
		if peripherique_de(evenement) == peripherique:
			resultat.append(evenement)
	return resultat


func description(action: StringName, peripherique: int) -> String:
	var noms: PackedStringArray = []
	for evenement in evenements(action, peripherique):
		noms.append(nom_evenement(evenement))
	return " / ".join(noms) if not noms.is_empty() else "—"


func assigner(action: StringName, evenement: InputEvent) -> void:
	var nouvel := normaliser(evenement)
	if nouvel == null:
		return
	for autre in ACTIONS_MODIFIABLES:
		for existant in InputMap.action_get_events(autre):
			if _identiques(existant, nouvel) or (autre == action and _meme_type(existant, nouvel)):
				InputMap.action_erase_event(autre, existant)
	InputMap.action_add_event(action, nouvel)
	enregistrer()
	touches_changees.emit()


func reinitialiser_touches() -> void:
	for action in ACTIONS_MODIFIABLES:
		InputMap.action_erase_events(action)
		for evenement in _copier(_touches_defaut[action]):
			InputMap.action_add_event(action, evenement)
	enregistrer()
	touches_changees.emit()

static func normaliser(evenement: InputEvent) -> InputEvent:
	if evenement is InputEventKey:
		var touche := InputEventKey.new()
		touche.physical_keycode = evenement.physical_keycode if evenement.physical_keycode != 0 \
			else evenement.keycode
		return touche
	if evenement is InputEventMouseButton:
		var souris := InputEventMouseButton.new()
		souris.button_index = evenement.button_index
		return souris
	if evenement is InputEventJoypadButton:
		var bouton := InputEventJoypadButton.new()
		bouton.device = -1
		bouton.button_index = evenement.button_index
		return bouton
	if evenement is InputEventJoypadMotion:
		var axe := InputEventJoypadMotion.new()
		axe.device = -1
		axe.axis = evenement.axis
		axe.axis_value = signf(evenement.axis_value)
		return axe
	return null


## touches spéciales 
const NOMS_TOUCHES := {
	KEY_SPACE: "Espace", KEY_ENTER: "Entrée", KEY_KP_ENTER: "Entrée (pavé)", KEY_ESCAPE: "Échap",
	KEY_TAB: "Tab", KEY_BACKSPACE: "Retour arr.", KEY_SHIFT: "Maj", KEY_CTRL: "Ctrl", KEY_ALT: "Alt",
	KEY_CAPSLOCK: "Verr. maj", KEY_INSERT: "Inser", KEY_DELETE: "Suppr", KEY_HOME: "Début",
	KEY_END: "Fin", KEY_PAGEUP: "Page ↑", KEY_PAGEDOWN: "Page ↓",
	KEY_LEFT: "←", KEY_RIGHT: "→", KEY_UP: "↑", KEY_DOWN: "↓",
	KEY_KP_0: "Pavé 0", KEY_KP_1: "Pavé 1", KEY_KP_2: "Pavé 2", KEY_KP_3: "Pavé 3", KEY_KP_4: "Pavé 4",
	KEY_KP_5: "Pavé 5", KEY_KP_6: "Pavé 6", KEY_KP_7: "Pavé 7", KEY_KP_8: "Pavé 8", KEY_KP_9: "Pavé 9",
	KEY_KP_ADD: "Pavé +", KEY_KP_SUBTRACT: "Pavé -", KEY_KP_MULTIPLY: "Pavé ×", KEY_KP_DIVIDE: "Pavé ÷",
	KEY_KP_PERIOD: "Pavé .",
}


static func nom_evenement(evenement: InputEvent) -> String:
	if evenement is InputEventKey:
		var physique: Key = evenement.physical_keycode if evenement.physical_keycode != KEY_NONE else evenement.keycode
		if NOMS_TOUCHES.has(physique):
			return NOMS_TOUCHES[physique]
		var code: Key = evenement.physical_keycode
		if code != KEY_NONE:
			code = DisplayServer.keyboard_get_keycode_from_physical(code)
		else:
			code = evenement.keycode
		return OS.get_keycode_string(code)
	if evenement is InputEventMouseButton:
		match evenement.button_index:
			MOUSE_BUTTON_LEFT: return "Clic gauche"
			MOUSE_BUTTON_RIGHT: return "Clic droit"
			MOUSE_BUTTON_MIDDLE: return "Clic molette"
		return "Souris %d" % evenement.button_index
	if evenement is InputEventJoypadButton:
		var noms_boutons: Dictionary = NOMS_BOUTONS_ARCADE if sur_arcade else NOMS_BOUTONS_MANETTE
		return noms_boutons.get(evenement.button_index, "Bouton %d" % evenement.button_index)
	if evenement is InputEventJoypadMotion:
		var noms_axes: Dictionary = NOMS_AXES_ARCADE if sur_arcade else NOMS_AXES_MANETTE
		var noms: Array = noms_axes.get(evenement.axis, ["Axe %d -" % evenement.axis, "Axe %d +" % evenement.axis])
		return noms[1] if evenement.axis_value > 0.0 else noms[0]
	return "?"


static func _identiques(a: InputEvent, b: InputEvent) -> bool:
	if a is InputEventKey and b is InputEventKey:
		var code_a: int = a.physical_keycode if a.physical_keycode != 0 else a.keycode
		var code_b: int = b.physical_keycode if b.physical_keycode != 0 else b.keycode
		return code_a == code_b
	if a is InputEventMouseButton and b is InputEventMouseButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadButton and b is InputEventJoypadButton:
		return a.button_index == b.button_index
	if a is InputEventJoypadMotion and b is InputEventJoypadMotion:
		return a.axis == b.axis and signf(a.axis_value) == signf(b.axis_value)
	return false


func _meme_type(a: InputEvent, b: InputEvent) -> bool:
	if peripherique_de(a) == Peripherique.CLAVIER and peripherique_de(b) == Peripherique.CLAVIER:
		return true
	return a.get_class() == b.get_class()


static func _copier(liste: Array) -> Array[InputEvent]:
	var copie: Array[InputEvent] = []
	for evenement in liste:
		copie.append(evenement.duplicate())
	return copie


# --- Sauvegarde ----

func enregistrer() -> void:
	var fichier := ConfigFile.new()
	fichier.set_value("son", "volume_general", volume_general)
	fichier.set_value("son", "volume_musique", volume_musique)
	fichier.set_value("son", "volume_effets", volume_effets)
	fichier.set_value("son", "sourdine", sourdine)
	fichier.set_value("affichage", "plein_ecran", plein_ecran)
	fichier.set_value("son", "sortie_audio", sortie_audio)
	for action in ACTIONS_MODIFIABLES:
		var liste: Array = []
		for evenement in InputMap.action_get_events(action):
			var donnees := _serialiser(evenement)
			if not donnees.is_empty():
				liste.append(donnees)
		fichier.set_value("touches", String(action), liste)
	var erreur := fichier.save(CHEMIN)
	if erreur != OK:
		push_error("Sauvegarde des réglages impossible : " + error_string(erreur))


func _charger() -> void:
	if not FileAccess.file_exists(CHEMIN):
		return
	var fichier := ConfigFile.new()
	var erreur := fichier.load(CHEMIN)
	if erreur != OK:
		push_error("Lecture des réglages impossible : " + error_string(erreur))
		return
	volume_general = float(fichier.get_value("son", "volume_general", volume_general))
	volume_musique = float(fichier.get_value("son", "volume_musique", volume_musique))
	volume_effets = float(fichier.get_value("son", "volume_effets", volume_effets))
	sourdine = bool(fichier.get_value("son", "sourdine", sourdine))
	plein_ecran = bool(fichier.get_value("affichage", "plein_ecran", plein_ecran))
	sortie_audio = String(fichier.get_value("son", "sortie_audio", sortie_audio))
	for action in ACTIONS_MODIFIABLES:
		# Action ajoutée après la sauvegarde (ex. « carte ») : on garde ses touches par défaut.
		# get_value(..., null) ne compte pas comme une valeur par défaut : il faut tester la clé.
		if not fichier.has_section_key("touches", String(action)):
			continue
		var liste: Variant = fichier.get_value("touches", String(action))
		if not liste is Array:
			continue
		InputMap.action_erase_events(action)
		for donnees in liste:
			var evenement := _deserialiser(donnees)
			if evenement != null:
				InputMap.action_add_event(action, evenement)


static func _serialiser(evenement: InputEvent) -> Dictionary:
	var e := normaliser(evenement)
	if e is InputEventKey:
		return {"type": "touche", "code": e.physical_keycode}
	if e is InputEventMouseButton:
		return {"type": "souris", "bouton": e.button_index}
	if e is InputEventJoypadButton:
		return {"type": "manette_bouton", "bouton": e.button_index}
	if e is InputEventJoypadMotion:
		return {"type": "manette_axe", "axe": e.axis, "sens": e.axis_value}
	return {}


static func _deserialiser(donnees: Variant) -> InputEvent:
	if not donnees is Dictionary:
		return null
	match donnees.get("type", ""):
		"touche":
			var touche := InputEventKey.new()
			touche.physical_keycode = int(donnees.get("code", 0)) as Key
			return touche
		"souris":
			var souris := InputEventMouseButton.new()
			souris.button_index = int(donnees.get("bouton", 1)) as MouseButton
			return souris
		"manette_bouton":
			var bouton := InputEventJoypadButton.new()
			bouton.device = -1
			bouton.button_index = int(donnees.get("bouton", 0)) as JoyButton
			return bouton
		"manette_axe":
			var axe := InputEventJoypadMotion.new()
			axe.device = -1
			axe.axis = int(donnees.get("axe", 0)) as JoyAxis
			axe.axis_value = float(donnees.get("sens", 1.0))
			return axe
	return null
