# The Red Flag

**Créateur :** Rodrigue Brim

The Red Flag est un jeu de plateforme et de tir en 2D réalisé avec Godot 4. Le joueur incarne un soldat de la marine plongé dans une simulation d'entraînement : il doit traverser chaque niveau et toucher le drapeau pour le terminer, en affrontant des ennemis simulés (tireurs, kamikazes et sentinelles). Le score dépend du temps, des ennemis vaincus et des cœurs restants, et donne une note sur trois étoiles.

L'aide du jeu est accessible depuis le menu principal (**Instructions**). Le document de conception complet se trouve dans [docs/document_de_conception.md](docs/document_de_conception.md).

## Concepts utilisés

1. Machine à états finis
2. Personnalisation du personnage par *character maps* Spriter
3. Bassin d'objets (*object pool*) pour les projectiles

### 1. Machine à états finis

Une machine à états finis découpe le comportement d'une entité en états exclusifs (marcher, sauter, poursuivre…). Un seul état est actif à la fois, et chaque état décide lui-même quand passer à un autre.

Dans le projet, la machine est générique : [state_machine.gd](src/proj_session_jeu_video/scripts/commun/state_machine.gd) gère l'état courant, et chaque état est un **nœud** enfant dont le script hérite de [base_state.gd](src/proj_session_jeu_video/scripts/commun/base_state.gd) (`enter`, `exit`, `update`, `physics_update`). Un état demande un changement en émettant le signal `Transitioned`. Le joueur a dix états ([joueur/etats](src/proj_session_jeu_video/scripts/joueur/etats)), dont `PlayerFly` pour le jetpack ; les ennemis en ont six ([ennemis/etats](src/proj_session_jeu_video/scripts/ennemis/etats)).

**Point saillant :** comme les états sont des nœuds, ils apparaissent dans l'arbre de scène et leurs paramètres se règlent dans l'inspecteur. Ajouter le vol au jetpack n'a demandé qu'un nouvel état et deux conditions d'entrée (depuis `PlayerJump` et `PlayerFall`), sans modifier les autres. La touche `F12` affiche l'état courant au-dessus de chaque personnage.

```mermaid
stateDiagram-v2
    direction LR
    [*] --> EnemyPatrol
    EnemyPatrol --> EnemyChase : joueur détecté
    EnemyChase --> EnemyPatrol : joueur perdu de vue
    EnemyChase --> EnemyAttack : à portée (tireur, sentinelle)
    EnemyChase --> EnemyExplode : à portée (kamikaze)
    EnemyAttack --> EnemyChase : tir terminé
    EnemyHurt --> EnemyChase : touché, puis reprise
    EnemyDead --> [*]
```

*Figure 1 : machine à états des ennemis (`EnemyHurt` et `EnemyDead` sont déclenchés par les dégâts, depuis n'importe quel état).*

**Source :** Robert Nystrom, *Game Programming Patterns*, chapitre « [State](https://gameprogrammingpatterns.com/state.html) ».

### 2. Personnalisation du personnage par *character maps* Spriter

Le soldat est animé avec Spriter : un squelette d'os porte des sprites (tête, casque, veste…). Une *character map* Spriter est une liste de règles « remplacer l'image X par l'image Y, ou la masquer » ; elle permet de changer l'apparence sans refaire les animations.

Le fichier `Spriter.scml` est importé par l'extension [godot_scml_importer](https://github.com/wojtossfm/godot_scml_importer), qui produit une scène et un `AnimationPlayer`. [visuel_player_customization.gd](src/proj_session_jeu_video/scripts/joueur/visuel_player_customization.gd) combine les *character maps* choisies dans l'écran **Soldat**, et [visuel_player_imported_adapter.gd](src/proj_session_jeu_video/scripts/joueur/visuel_player_imported_adapter.gd) remplace les textures après chaque mise à jour de l'animation. Le choix est sauvegardé dans `user://apparence_player.cfg`.

**Point saillant :** les animations importées réécrivent la texture **et la position (`offset`)** du sprite du casque à chaque image. Les chapeaux, plus petits que le casque d'origine, s'affichaient donc à côté de la tête et ne revenaient en place qu'une image par boucle, d'où un clignotement. L'adaptateur mémorise maintenant la position calculée de chaque chapeau et la repose quand l'animation l'écrase.

![Écran de personnalisation du soldat](docs/images/personnalisation.png)

*Figure 2 : écran de personnalisation, catégorie Casque, avec le béret vert appliqué à l'aperçu.*

**Sources :** documentation de l'extension [godot_scml_importer](https://github.com/wojtossfm/godot_scml_importer) ; [Spriter, BrashMonkey](https://brashmonkey.com/).

### 3. Bassin d'objets pour les projectiles

Créer et détruire un objet à chaque tir coûte du temps et peut provoquer des saccades. Un bassin d'objets crée les objets une seule fois, puis les réutilise.

[pool_balles.gd](src/proj_session_jeu_video/scripts/objets/pool_balles.gd) crée les projectiles au chargement du niveau : 64 balles pour le joueur et 32 orbes pour les ennemis. `tirer()` active la première balle inactive en parcourant le bassin de façon circulaire. Quand une balle touche un obstacle ou dépasse sa portée, `desactiver()` la cache et coupe ses collisions au lieu de la détruire. Les orbes ennemies ([orbe_ennemi.gd](src/proj_session_jeu_video/scripts/ennemis/orbe_ennemi.gd)) héritent de la balle et réutilisent le même mécanisme.

```mermaid
flowchart LR
    A[Chargement du niveau :<br/>64 balles créées, inactives] --> B{Tir}
    B --> C[1re balle inactive<br/>activée]
    C --> D[Vol]
    D -->|impact ou portée max| E[desactiver :<br/>cachée, collisions coupées]
    E --> B
```

*Figure 3 : cycle de vie d'une balle dans le bassin.*

**Source :** Robert Nystrom, *Game Programming Patterns*, chapitre « [Object Pool](https://gameprogrammingpatterns.com/object-pool.html) ».


## Inspiration et ressources

Le jeu s'inspire de **Mini Militia**, un jeu mobile de tir en 2D avec jetpack : le vol au jetpack, le combat à distance et au couteau, et les terrains des niveaux, repris des [cartes de Mini Militia](https://mini-militia-classic.fandom.com/wiki/Maps).

| Ressource | Auteur | Source |
|---|---|---|
| Sprites et animations Spriter du soldat (achetés) | Zuhria Alfitra (pzUH) | [pzuh.sellfy.store](https://pzuh.sellfy.store/p/w8szf9/) |
| Sprites des ennemis (*Flying Eye*) | Mattz Art | [xzany.itch.io](https://xzany.itch.io/flying-eye-2d-pixel-art) |
| Effets sonore | Myinstants | [myinstants.com](https://www.myinstants.com/fr/index/ca/) |
| Aide dans le code | Claude AI | |