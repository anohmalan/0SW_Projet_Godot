class_name EtoilesNote
extends Control

## Note sur trois étoiles. Chaque étoile se remplit de gauche à droite selon une fraction
## (0 à 1) ; animer() les remplit l'une après l'autre, avec un son quand une étoile est pleine.

const COULEUR_PLEINE := Color("#FFD23F")
const COULEUR_REFLET := Color("#FFF1A8")
const COULEUR_VIDE := Color(0.04, 0.16, 0.15, 0.9)
const COULEUR_CONTOUR := Color(1.0, 0.82, 0.25, 0.55)

@export var taille_etoile := 46.0
## L'étoile du milieu est un peu plus grande, comme sur un podium.
@export var bonus_milieu := 1.2
@export var espacement := 16.0
@export var duree_par_etoile := 0.45

var _remplissage: Array[float] = [0.0, 0.0, 0.0]
var _tween: Tween


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var largeur := taille_etoile * (2.0 + bonus_milieu) + espacement * 2.0
	custom_minimum_size = Vector2(largeur, taille_etoile * bonus_milieu + 6.0)


## Remplit les étoiles jusqu'aux fractions données, l'une après l'autre.
func animer(fractions: Array) -> void:
	if _tween:
		_tween.kill()
	_remplissage = [0.0, 0.0, 0.0]
	queue_redraw()
	_tween = create_tween()
	_tween.tween_interval(0.35)
	for i in 3:
		var cible := clampf(float(fractions[i]) if i < fractions.size() else 0.0, 0.0, 1.0)
		if cible <= 0.0:
			break
		_tween.tween_method(_regler.bind(i), 0.0, cible, duree_par_etoile * cible)
		if cible >= 1.0:
			_tween.tween_callback(Audio.jouer.bind("menu_validation", Vector2.INF, 0.0, 0.0))


## Nombre d'étoiles entièrement pleines pour un total et des seuils (ex. [1000, 2000, 3000]).
static func nombre_etoiles(total: int, seuils: Array) -> int:
	var n := 0
	for seuil in seuils:
		if total >= int(seuil):
			n += 1
	return n


## Fraction de remplissage de chaque étoile : l'étoile k se remplit entre le seuil k-1 et le seuil k.
static func fractions(total: int, seuils: Array) -> Array:
	var resultat := []
	var precedent := 0.0
	for seuil in seuils:
		var plage := maxf(1.0, float(seuil) - precedent)
		resultat.append(clampf((float(total) - precedent) / plage, 0.0, 1.0))
		precedent = float(seuil)
	return resultat


func _regler(valeur: float, index: int) -> void:
	_remplissage[index] = valeur
	queue_redraw()


func _draw() -> void:
	var x := 0.0
	for i in 3:
		var taille := taille_etoile * (bonus_milieu if i == 1 else 1.0)
		var centre := Vector2(x + taille * 0.5, size.y - taille * 0.5 - 2.0)
		_dessiner_etoile(centre, taille * 0.5, _remplissage[i])
		x += taille + espacement


func _dessiner_etoile(centre: Vector2, rayon: float, fraction: float) -> void:
	var etoile := _forme_etoile(centre, rayon)
	draw_colored_polygon(etoile, COULEUR_VIDE)
	if fraction > 0.0:
		# Partie pleine : l'étoile coupée par un rectangle qui avance de gauche à droite.
		var gauche := centre.x - rayon
		var droite := gauche + rayon * 2.0 * fraction
		var bande := PackedVector2Array([
			Vector2(gauche, centre.y - rayon), Vector2(droite, centre.y - rayon),
			Vector2(droite, centre.y + rayon), Vector2(gauche, centre.y + rayon)])
		for morceau in Geometry2D.intersect_polygons(etoile, bande):
			draw_colored_polygon(morceau, COULEUR_PLEINE)
		if fraction >= 1.0:
			draw_colored_polygon(_forme_etoile(centre + Vector2(-rayon * 0.08, -rayon * 0.08), rayon * 0.45), COULEUR_REFLET)
	draw_polyline(etoile + PackedVector2Array([etoile[0]]), COULEUR_PLEINE if fraction >= 1.0 else COULEUR_CONTOUR, 2.0, true)


static func _forme_etoile(centre: Vector2, rayon: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	for k in 10:
		var angle := -PI / 2.0 + k * PI / 5.0
		var r := rayon if k % 2 == 0 else rayon * 0.45
		points.append(centre + Vector2(cos(angle), sin(angle)) * r)
	return points
