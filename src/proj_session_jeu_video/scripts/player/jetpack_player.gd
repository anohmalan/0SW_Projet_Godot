class_name JetpackPlayer
extends Node2D

## Jetpack du joueur (réservoir, flamme, son). Le vol lui-même est l'état PlayerFly :
## en l'air, maintenir Saut l'allume quand la montée du saut ralentit (ou dès qu'on rappuie
## sur Saut en l'air). Le réservoir ne se recharge qu'après un long moment passé au sol.
## Placé dans le dos du joueur : c'est de là que sort la flamme.

const SON_BOUCLE := "res://assets/audio/effets/jetpack.wav"
const VOLUME_SON_DB := -8.0

@export var actif := true
## Durée de vol (secondes de poussée) avec un réservoir plein.
@export var carburant_max := 4.0
## Accélération vers le haut ; la gravité (1400) est compensée et dépassée.
@export var poussee := 2600.0
## Vitesse de montée maximale en vol.
@export var vitesse_montee_max := 300.0
## Le jetpack prend le relais quand la montée du saut ralentit sous cette vitesse.
@export var relais_saut := 120.0
## Vol libre (stick droit pendant le vol) : vitesse visée dans la direction du stick, et
## accélération pour l'atteindre. La gravité est compensée : on vole dans tous les sens.
@export var vitesse_vol_libre := 380.0
@export var acceleration_vol_libre := 2200.0
## Temps sans voler avant que le réservoir commence à se recharger (la recharge elle-même ne
## se fait qu'au sol ; un saut ou un coup reçu ne remet pas ce délai à zéro, un vol oui).
@export var delai_recharge := 7.0
## Carburant regagné par seconde une fois la recharge commencée.
@export var recharge := 2.0

var carburant := 0.0
var en_marche := false

var _player: Player
var _rappui_en_l_air := false
var _attente_recharge := 0.0
var _vide_signale := false
var _flamme: CPUParticles2D
var _son: AudioStreamPlayer2D


func initialiser(player: Player) -> void:
	_player = player
	carburant = carburant_max
	_creer_flamme()
	_creer_son()
	signaler()


## À chaque tick physique, quel que soit l'état : suivi de l'appui sur Saut, recharge au sol,
## toussotement si on essaie de voler réservoir vide.
func mettre_a_jour(delta: float) -> void:
	var au_sol := _player.is_on_floor()
	var appui := Input.is_action_pressed("saut")
	if au_sol or not appui:
		_rappui_en_l_air = false
	elif Input.is_action_just_pressed("saut") and _player.a_quitte_le_sol_depuis_longtemps():
		_rappui_en_l_air = true
	if not appui:
		_vide_signale = false
	elif actif and not au_sol and carburant <= 0.0 and not _vide_signale and _veut_voler():
		_vide_signale = true
		Audio.jouer("jetpack_vide", global_position, -4.0)

	if en_marche:
		_attente_recharge = 0.0
		return
	_attente_recharge += delta
	if au_sol and _attente_recharge >= delai_recharge and carburant < carburant_max:
		carburant = minf(carburant + recharge * delta, carburant_max)
		signaler()


## Vrai quand le joueur, en l'air, demande à voler et qu'il reste du carburant.
## Les états Jump et Fall passent alors dans l'état PlayerFly.
func peut_decoller() -> bool:
	return actif and carburant > 0.0 and not _player.is_on_floor() and _veut_voler()


## Vrai tant que le vol peut continuer (Saut maintenu, carburant, en l'air).
func peut_continuer() -> bool:
	return actif and carburant > 0.0 and not _player.is_on_floor() and Input.is_action_pressed("saut")


## Direction demandée au stick droit pendant le vol (Vector2.ZERO si le stick est au repos).
func direction_vol() -> Vector2:
	return Input.get_vector("vol_gauche", "vol_droite", "vol_haut", "vol_bas")


## Poussée d'un tick : appelée par l'état PlayerFly. Stick droit incliné : vol libre dans sa
## direction (gravité compensée) ; sinon, poussée verticale.
func pousser(delta: float) -> void:
	var cap := direction_vol()
	if cap != Vector2.ZERO:
		_player.velocity.y -= _player.gravite * delta
		_player.velocity = _player.velocity.move_toward(cap * vitesse_vol_libre, acceleration_vol_libre * delta)
		_flamme.direction = -cap.normalized()
	else:
		_player.velocity.y = maxf(_player.velocity.y - poussee * delta, -vitesse_montee_max)
		_flamme.direction = Vector2.DOWN
	carburant = maxf(carburant - delta, 0.0)
	_player.reprendre_mesure_chute()
	signaler()
	if carburant <= 0.0:
		_vide_signale = true
		Audio.jouer("jetpack_vide", global_position, -4.0)


func allumer() -> void:
	_basculer(true)


## Coupe la flamme et le son (fin du vol, coup reçu, mort, réapparition).
func eteindre() -> void:
	_basculer(false)


func remplir() -> void:
	carburant = carburant_max
	_attente_recharge = 0.0
	signaler()


## Temps restant (secondes) avant que la recharge ne commence ; 0 si elle a commencé.
func attente_avant_recharge() -> float:
	return maxf(delai_recharge - _attente_recharge, 0.0)


## Envoie le niveau de carburant au HUD.
func signaler() -> void:
	if _player != null:
		_player.carburant_change.emit(carburant, carburant_max)


func _veut_voler() -> bool:
	return Input.is_action_pressed("saut") and (_player.velocity.y >= -relais_saut or _rappui_en_l_air)


func _basculer(allume: bool) -> void:
	if allume == en_marche:
		return
	en_marche = allume
	_flamme.emitting = allume
	if allume:
		_son.volume_db = VOLUME_SON_DB
		_son.play()
	else:
		_son.stop()


func _creer_flamme() -> void:
	_flamme = CPUParticles2D.new()
	_flamme.emitting = false
	_flamme.amount = 70
	_flamme.lifetime = 0.22
	_flamme.local_coords = false
	_flamme.direction = Vector2.DOWN
	_flamme.spread = 8.0
	_flamme.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_flamme.emission_sphere_radius = 4.0
	_flamme.gravity = Vector2.ZERO
	_flamme.initial_velocity_min = 320.0
	_flamme.initial_velocity_max = 440.0
	# Petite boule lumineuse floue, dessinée en mode additif : la flamme « brille ».
	var boule := GradientTexture2D.new()
	boule.width = 32
	boule.height = 32
	boule.fill = GradientTexture2D.FILL_RADIAL
	boule.fill_from = Vector2(0.5, 0.5)
	boule.fill_to = Vector2(0.5, 0.0)
	var douceur := Gradient.new()
	douceur.set_color(0, Color.WHITE)
	douceur.set_color(1, Color(1, 1, 1, 0))
	boule.gradient = douceur
	_flamme.texture = boule
	var materiau := CanvasItemMaterial.new()
	materiau.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_flamme.material = materiau
	_flamme.scale_amount_min = 0.7
	_flamme.scale_amount_max = 1.1
	var taille := Curve.new()
	taille.add_point(Vector2(0.0, 1.0))
	taille.add_point(Vector2(1.0, 0.2))
	_flamme.scale_amount_curve = taille
	var degrade := Gradient.new()
	degrade.set_color(0, Color(1.0, 0.97, 0.7, 1.0))
	degrade.set_color(1, Color(0.9, 0.15, 0.05, 0.0))
	degrade.add_point(0.35, Color(1.0, 0.6, 0.15, 0.9))
	_flamme.color_ramp = degrade
	add_child(_flamme)


func _creer_son() -> void:
	_son = AudioStreamPlayer2D.new()
	_son.bus = &"Effets"
	_son.max_distance = 1400.0
	var flux := load(SON_BOUCLE) as AudioStreamWAV
	if flux != null:
		# Copie propre au joueur, jouée en boucle sur toute sa durée.
		flux = flux.duplicate()
		flux.loop_mode = AudioStreamWAV.LOOP_FORWARD
		flux.loop_begin = 0
		flux.loop_end = int(flux.get_length() * flux.mix_rate)
	_son.stream = flux
	add_child(_son)
