extends Node

## Données pour le débogage  F12

enum Mode { ETEINT, PANNEAU, PANNEAU_ET_MONDE }

const INTERVALLE_TEXTE := 0.1 
const MAX_ENNEMIS_LISTES := 8
const COULEUR_DETECTION := Color(1.0, 0.85, 0.2, 0.35)
const COULEUR_ATTAQUE := Color(1.0, 0.3, 0.3, 0.45)
const COULEUR_VOIT := Color(0.2, 1.0, 0.4, 0.9)
const COULEUR_BLOQUE := Color(1.0, 0.25, 0.25, 0.7)
const COULEUR_JOUEUR := Color(0.3, 0.9, 1.0, 0.9)

var mode := Mode.ETEINT

var _calque: CanvasLayer
var _panneau: PanelContainer
var _texte: Label
var _dessin: Node2D
var _attente := 0.0
var _memoire_min := INF
var _memoire_max := 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_construire_panneau()
	_dessin = Node2D.new()
	_dessin.z_index = 100
	_dessin.draw.connect(_dessiner_monde)
	add_child(_dessin)
	_appliquer_mode()


func _input(event: InputEvent) -> void:
	var touche := event as InputEventKey
	if touche == null or not touche.pressed or touche.echo:
		return
	match touche.physical_keycode:
		KEY_F12:
			mode = ((mode + 1) % Mode.size()) as Mode
			_appliquer_mode()
			get_viewport().set_input_as_handled()
		KEY_F3, KEY_F4:
			var niveau := get_tree().get_first_node_in_group(&"niveau")
			if niveau != null and niveau.has_method("forcer_fin"):
				niveau.forcer_fin(touche.physical_keycode == KEY_F3)
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	var memoire := Performance.get_monitor(Performance.MEMORY_STATIC)
	_memoire_min = minf(_memoire_min, memoire)
	_memoire_max = maxf(_memoire_max, memoire)
	if mode == Mode.ETEINT:
		return
	_attente -= delta
	if _attente <= 0.0:
		_attente = INTERVALLE_TEXTE
		_texte.text = _texte_donnees()
	if mode == Mode.PANNEAU_ET_MONDE:
		_dessin.queue_redraw()


func _appliquer_mode() -> void:
	_calque.visible = mode != Mode.ETEINT
	_dessin.visible = mode == Mode.PANNEAU_ET_MONDE
	_attente = 0.0
	_dessin.queue_redraw()
	# Boîtes de collision de Godot : l'option est lue au moment de dessiner chaque forme.
	var tree := get_tree()
	tree.debug_collisions_hint = mode == Mode.PANNEAU_ET_MONDE
	for forme in tree.root.find_children("*", "CollisionShape2D", true, false) 			+ tree.root.find_children("*", "CollisionPolygon2D", true, false):
		(forme as CanvasItem).queue_redraw()


# --- Panneau ------

func _construire_panneau() -> void:
	_calque = CanvasLayer.new()
	_calque.layer = 50
	add_child(_calque)
	_panneau = PanelContainer.new()
	_panneau.position = Vector2(16, 190)
	_panneau.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0.72)
	style.border_color = Color(1.0, 0.85, 0.2, 0.8)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_panneau.add_theme_stylebox_override("panel", style)
	_calque.add_child(_panneau)
	_texte = Label.new()
	_texte.add_theme_font_size_override("font_size", 13)
	_texte.add_theme_color_override("font_color", Color(0.92, 0.95, 0.9))
	_texte.add_theme_constant_override("line_spacing", -2)
	_texte.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panneau.add_child(_texte)


func _texte_donnees() -> String:
	var l: PackedStringArray = []
	l.append("DÉBOGAGE  (F12 : %s)   F3 / F4 : fin gagnante / perdante" % ["", "panneau", "panneau + monde"][mode])
	l.append("FPS %d   image %.1f ms   nœuds %d   objets %d" % [
		Engine.get_frames_per_second(),
		Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		Performance.get_monitor(Performance.OBJECT_NODE_COUNT),
		Performance.get_monitor(Performance.OBJECT_COUNT)])
	l.append("Mémoire  actuelle %.1f Mo   min %.1f Mo   max %.1f Mo" % [
		Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0,
		_memoire_min / 1048576.0, _memoire_max / 1048576.0])
	var scene := get_tree().current_scene
	l.append("Scène : %s%s" % [scene.name if scene else "?", "   [PAUSE]" if get_tree().paused else ""])

	var player := get_tree().get_first_node_in_group(&"joueur") as Player
	if player != null:
		var etat: Node = player.state_machine.current_state
		l.append("")
		l.append("JOUEUR  état %s   %s%s" % [
			etat.name if etat else "?", "au sol" if player.is_on_floor() else "en l'air",
			"   accroupi" if player.accroupi else ""])
		l.append("  position (%d, %d)   vitesse (%d, %d)" % [
			player.global_position.x, player.global_position.y, player.velocity.x, player.velocity.y])
		l.append("  vie %d/%d   cœurs %d/%d   invincible %.1f s" % [
			player.sante.vie, player.sante.vie_max, player.sante.coeurs, player.sante.coeurs_max,
			maxf(player.sante.invincible, 0.0)])
		var arsenal := player.arsenal
		if not arsenal.armes.is_empty():
			var m := arsenal.munitions[arsenal.index_arme]
			l.append("  arme %s   munitions %s" % [arsenal.armes[arsenal.index_arme].nom, "∞" if m < 0 else str(m)])
		l.append("  jetpack %.2f / %.2f s%s" % [player.jetpack.carburant, player.jetpack.carburant_max,
			"   EN MARCHE" if player.jetpack.en_marche else ""])
		l.append("  dernière position sûre (%d, %d)" % [player.derniere_position_sure.x, player.derniere_position_sure.y])

	var niveau := get_tree().get_first_node_in_group(&"niveau")
	if niveau != null and niveau.has_method("donnees_debogage"):
		var d: Dictionary = niveau.donnees_debogage()
		l.append("")
		l.append("NIVEAU %s   temps %.1f s   score %d   vaincus %d   morts %d" % [
			d.get("identifiant", "?"), d.get("temps", 0.0), d.get("score", 0),
			d.get("ennemis_vaincus", 0), d.get("morts", 0)])
	var projectiles: PackedStringArray = []
	for pool in get_tree().get_nodes_in_group(&"pools"):
		projectiles.append("%s %d" % [pool.name, pool.nombre_actives()])
	if not projectiles.is_empty():
		l.append("  projectiles actifs : " + "   ".join(projectiles))

	var ennemis := get_tree().get_nodes_in_group(&"ennemis")
	var vivants := ennemis.filter(func(e: Node) -> bool: return e is Enemy and e.vie > 0)
	l.append("")
	l.append("ENNEMIS  %d vivants" % vivants.size())
	for i in mini(vivants.size(), MAX_ENNEMIS_LISTES):
		var ennemi: Enemy = vivants[i]
		var etat_e: Node = ennemi.state_machine.current_state
		var distance := "-"
		var vue := ""
		if player != null:
			distance = "%d" % ennemi.global_position.distance_to(player.global_position)
			vue = "voit" if ennemi.voit_joueur(player) else "ne voit pas"
		l.append("  %-12s %-13s vie %3d/%-3d dist %5s  %s" % [
			ennemi.name, etat_e.name if etat_e else "?", ennemi.vie, ennemi.vie_max, distance, vue])
	if vivants.size() > MAX_ENNEMIS_LISTES:
		l.append("  … et %d autres" % (vivants.size() - MAX_ENNEMIS_LISTES))
	return "\n".join(l)


# --- Dessins dans le monde ----------

func _dessiner_monde() -> void:
	if mode != Mode.PANNEAU_ET_MONDE:
		return
	var player := get_tree().get_first_node_in_group(&"joueur") as Player
	for noeud in get_tree().get_nodes_in_group(&"ennemis"):
		var ennemi := noeud as Enemy
		if ennemi == null or ennemi.vie <= 0:
			continue
		var p := ennemi.global_position
		_dessin.draw_arc(p, ennemi.portee_detection, 0.0, TAU, 64, COULEUR_DETECTION, 1.5)
		_dessin.draw_arc(p, ennemi.portee_attaque, 0.0, TAU, 48, COULEUR_ATTAQUE, 1.5)
		if player != null and p.distance_to(player.global_position) <= ennemi.portee_detection * 1.6:
			var oeil := p + ennemi.sprite.position
			var cible := ennemi.point_vise(player)
			_dessin.draw_line(oeil, cible, COULEUR_VOIT if ennemi.voit_joueur(player) else COULEUR_BLOQUE, 2.0)
		var etat: Node = ennemi.state_machine.current_state
		_texte_monde(p + Vector2(-30, -70), etat.name if etat else "?", Color(1, 0.9, 0.4))
	if player != null:
		var centre := player.global_position + Vector2(0, -50)
		_dessin.draw_line(centre, centre + player.velocity * 0.2, COULEUR_JOUEUR, 2.5)
		var sure := player.derniere_position_sure
		_dessin.draw_line(sure + Vector2(-8, -8), sure + Vector2(8, 8), COULEUR_VOIT, 2.0)
		_dessin.draw_line(sure + Vector2(-8, 8), sure + Vector2(8, -8), COULEUR_VOIT, 2.0)
		var etat_j: Node = player.state_machine.current_state
		_texte_monde(player.global_position + Vector2(-30, -140), etat_j.name if etat_j else "?", COULEUR_JOUEUR)


func _texte_monde(position: Vector2, texte: String, couleur: Color) -> void:
	var police := ThemeDB.fallback_font
	_dessin.draw_string_outline(police, position, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0, 0, 0, 0.8))
	_dessin.draw_string(police, position, texte, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, couleur)
