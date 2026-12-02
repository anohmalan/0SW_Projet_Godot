class_name StyleMenu
extends RefCounted

## Couleurs des menus et chaînage du focus. Le style des boutons est dans assets/menu/theme_menus.tres.

const COULEUR_TEXTE := Color("#F1F5DF")
const COULEUR_CONTOUR_TEXTE := Color("#073A32")
const COULEUR_FOND := Color("#073A35")
const COULEUR_FOCUS := Color("#00D995")
const COULEUR_BORDURE := Color("#48A991")


static func chainer_focus_horizontal(boutons: Array[Button]) -> void:
	for i in boutons.size():
		var bouton := boutons[i]
		var precedent := boutons[posmod(i - 1, boutons.size())]
		var suivant := boutons[(i + 1) % boutons.size()]
		bouton.focus_neighbor_left = bouton.get_path_to(precedent)
		bouton.focus_neighbor_right = bouton.get_path_to(suivant)
		bouton.focus_previous = bouton.get_path_to(precedent)
		bouton.focus_next = bouton.get_path_to(suivant)
		bouton.focus_neighbor_top = bouton.get_path()
		bouton.focus_neighbor_bottom = bouton.get_path()

static func chainer_focus_vertical(boutons: Array[Button]) -> void:
	for i in boutons.size():
		var bouton := boutons[i]
		var precedent := boutons[posmod(i - 1, boutons.size())]
		var suivant := boutons[(i + 1) % boutons.size()]
		bouton.focus_neighbor_top = bouton.get_path_to(precedent)
		bouton.focus_neighbor_bottom = bouton.get_path_to(suivant)
		bouton.focus_previous = bouton.get_path_to(precedent)
		bouton.focus_next = bouton.get_path_to(suivant)
		bouton.focus_neighbor_left = bouton.get_path()
		bouton.focus_neighbor_right = bouton.get_path()
