@tool
class_name Corniche
extends StaticBody2D

## Petite plateforme métallique solide (on ne la traverse pas par dessous), fixée au mur par
## une équerre. La position est le milieu du dessus de la plaque ; la largeur se règle ici et
## ajuste la collision et le dessin.

const COULEUR_DESSUS := Color(0.80, 0.83, 0.86)
const COULEUR_PLAQUE := Color(0.56, 0.60, 0.64)
const COULEUR_EQUERRE := Color(0.40, 0.43, 0.47)
const COULEUR_CONTOUR := Color(0.13, 0.15, 0.17)
const COULEUR_RIVET := Color(0.27, 0.30, 0.33)

@export var largeur := 48.0:
	set(valeur):
		largeur = maxf(8.0, valeur)
		_mettre_a_jour()
@export var epaisseur := 10.0:
	set(valeur):
		epaisseur = maxf(4.0, valeur)
		_mettre_a_jour()


func _ready() -> void:
	_mettre_a_jour()


func _mettre_a_jour() -> void:
	var forme := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if forme != null:
		var rectangle := RectangleShape2D.new()  # propre à chaque corniche (largeurs différentes)
		rectangle.size = Vector2(largeur, epaisseur)
		forme.shape = rectangle
		forme.position = Vector2(0.0, epaisseur * 0.5)
	queue_redraw()


func _draw() -> void:
	var demi := largeur * 0.5
	# Équerre sous la plaque (triangle), du côté du centre.
	var equerre := PackedVector2Array([
		Vector2(-demi * 0.6, epaisseur), Vector2(demi * 0.6, epaisseur), Vector2(0.0, epaisseur + largeur * 0.35)])
	draw_colored_polygon(equerre, COULEUR_EQUERRE)
	draw_polyline(equerre + PackedVector2Array([equerre[0]]), COULEUR_CONTOUR, 1.0)
	# Plaque.
	draw_rect(Rect2(-demi, 0.0, largeur, epaisseur), COULEUR_PLAQUE)
	draw_rect(Rect2(-demi, 0.0, largeur, 2.0), COULEUR_DESSUS)
	draw_rect(Rect2(-demi, 0.0, largeur, epaisseur), COULEUR_CONTOUR, false, 1.0)
	for x in [-demi + 4.0, demi - 4.0]:
		draw_circle(Vector2(x, epaisseur * 0.6), 1.2, COULEUR_RIVET)
