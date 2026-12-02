extends Node

signal ecran_revele

const DUREE_FONDU_SORTIE := 0.2
const DUREE_FONDU_ENTREE := 0.3
const DELAI_BARRE := 0.25
const DUREE_FONDU_LANCEMENT := 0.5
const IMAGE_STABLE_MS := 34
const IMAGES_STABLES_REQUISES := 3
const IMAGES_ATTENTE_MAX := 90

var _calque: CanvasLayer
var _voile: ColorRect
var _boite: Control
var _barre: ProgressBar
var _chemin := ""
var _attente := 0.0
var _en_cours := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_construire()
	set_process(false)
	_couvrir_au_lancement()


func couvre_ecran() -> bool:
	return _calque.visible


func _couvrir_au_lancement() -> void:
	_en_cours = true
	_calque.visible = true
	_voile.color.a = 1.0
	_voile.mouse_filter = Control.MOUSE_FILTER_STOP
	_boite.visible = false
	_reveler_quand_stable.call_deferred()


func _reveler_quand_stable() -> void:
	var stables := 0
	for i in IMAGES_ATTENTE_MAX:
		var debut := Time.get_ticks_msec()
		await get_tree().process_frame
		stables = stables + 1 if Time.get_ticks_msec() - debut < IMAGE_STABLE_MS else 0
		if stables >= IMAGES_STABLES_REQUISES:
			break
	var tween := create_tween()
	tween.tween_property(_voile, "color:a", 0.0, DUREE_FONDU_LANCEMENT)
	await tween.finished
	_terminer()

func aller_a(chemin: String, avant: Callable = Callable()) -> Error:
	if _en_cours:
		return ERR_BUSY
	if not ResourceLoader.exists(chemin):
		push_error("Scène introuvable : " + chemin)
		return ERR_FILE_NOT_FOUND
	_en_cours = true
	_chemin = chemin
	_demarrer(avant)
	return OK


func _demarrer(avant: Callable) -> void:
	_calque.visible = true
	_voile.mouse_filter = Control.MOUSE_FILTER_STOP
	_boite.visible = false
	_barre.value = 0.0
	var tween := create_tween()
	tween.tween_property(_voile, "color:a", 1.0, DUREE_FONDU_SORTIE)
	await tween.finished
	if avant.is_valid():
		avant.call()
	get_tree().paused = false
	if ResourceLoader.load_threaded_request(_chemin, "", true) != OK:
		_echec()
		return
	_attente = 0.0
	set_process(true)


func recharger() -> Error:
	var scene := get_tree().current_scene
	if scene == null or scene.scene_file_path.is_empty():
		return ERR_UNAVAILABLE
	return aller_a(scene.scene_file_path)


func _process(delta: float) -> void:
	_attente += delta
	if _attente >= DELAI_BARRE:
		_boite.visible = true
	var progression := []
	match ResourceLoader.load_threaded_get_status(_chemin, progression):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			if not progression.is_empty():
				_barre.value = progression[0] * 100.0
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			_barre.value = 100.0
			_entrer(ResourceLoader.load_threaded_get(_chemin))
		_:
			set_process(false)
			_echec()


func _entrer(scene: PackedScene) -> void:
	get_tree().change_scene_to_packed(scene)

	await get_tree().process_frame
	await get_tree().process_frame
	_boite.visible = false
	var tween := create_tween()
	tween.tween_property(_voile, "color:a", 0.0, DUREE_FONDU_ENTREE)
	await tween.finished
	_terminer()


func _echec() -> void:
	push_error("Impossible de charger la scène : " + _chemin)
	_boite.visible = false
	var tween := create_tween()
	tween.tween_property(_voile, "color:a", 0.0, DUREE_FONDU_ENTREE)
	await tween.finished
	_terminer()


func _terminer() -> void:
	_calque.visible = false
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_en_cours = false
	ecran_revele.emit()


func _construire() -> void:
	_calque = CanvasLayer.new()
	_calque.layer = 120
	_calque.visible = false
	add_child(_calque)

	_voile = ColorRect.new()
	_voile.color = Color(0.02, 0.06, 0.055, 0.0)
	_voile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_calque.add_child(_voile)
	_voile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_voile.add_child(centre)
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var colonne := VBoxContainer.new()
	colonne.add_theme_constant_override("separation", 12)
	colonne.mouse_filter = Control.MOUSE_FILTER_IGNORE
	centre.add_child(colonne)
	_boite = colonne

	var texte := Label.new()
	texte.text = "Chargement…"
	texte.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	texte.add_theme_font_size_override("font_size", 24)
	texte.add_theme_color_override("font_color", StyleMenu.COULEUR_TEXTE)
	colonne.add_child(texte)

	_barre = ProgressBar.new()
	_barre.custom_minimum_size = Vector2(320, 14)
	_barre.show_percentage = false
	var fond := StyleBoxFlat.new()
	fond.bg_color = StyleMenu.COULEUR_FOND
	fond.border_color = StyleMenu.COULEUR_BORDURE
	fond.set_border_width_all(1)
	fond.set_corner_radius_all(7)
	var rempli := StyleBoxFlat.new()
	rempli.bg_color = StyleMenu.COULEUR_FOCUS
	rempli.set_corner_radius_all(7)
	_barre.add_theme_stylebox_override("background", fond)
	_barre.add_theme_stylebox_override("fill", rempli)
	colonne.add_child(_barre)
