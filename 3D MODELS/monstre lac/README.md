# Monstre du lac — prototype Blender V002

Version Blender active : **`monstre_lac_v003.blend`**, modèle Meshy Crystalmaw importé, texturé, riggé et animé. Voir `README_V003.md`, `crystalmaw_v003_marche.mp4` et `crystalmaw_v003_demonstration.mp4`. La V3 remplace maintenant le prototype dans Godot, avec marche lente et retour au lac. Détails : `godot/assets/enemies/lake_monster/README_V003.md`.

Les sections suivantes décrivent le **prototype V002**, conservé comme historique et solution de retour arrière.

**Mise à jour : prototype intégré dans Godot à la demande de l'utilisateur.** Lancer `Voir le monstre du lac.cmd` pour démarrer près de la rive : avancer pour le réveiller, F8 pour recommencer, F9 pour activer ou désactiver le feu dans cet essai uniquement. Le monstre actuel a 320 PV et tombe après quatre boules de feu dans la gueule; le corps ne prend aucun dégât. Détails à jour dans `godot/assets/enemies/lake_monster/README_V003.md`. Les sections de conception ci-dessous décrivent la préparation Blender initiale; les états, projectiles, collisions, éclaboussures et dégâts sont maintenant implémentés.

## Direction validée par la demande

Un monstre colossal issu de la mutation d'une truite par un fragment de relique, et non une simple truite agrandie. Tête démesurée, branchies, yeux de prédateur, quelques motifs ancestraux de truite; épaules cuirassées, membres palmés griffus, défenses, barbillons, crête et contamination cristalline. La moitié inférieure reste immergée. Aucune queue dans V002. V001 conserve uniquement la première piste, abandonnée après clarification.

Lac observé dans le monde Godot actuel : oasis, eau turquoise, ponton, palmiers et rochers à facettes. Référence enregistrée dans `lac_reference_actuelle.png`, par un lancement de lecture sans modification des scènes. Le serveur MCP Godot étant indisponible, cette capture utilise l'exécutable local. Le modelage et les changements de l'interface Blender utilisent le MCP interactif.

## Échelle et collections

Blender en mètres. Ligne d'eau de présentation : **Z = 0**. Le torse descend jusqu'à environ -12 m; la couronne culmine vers +15 m. Le repère de lac représente un diamètre de 27 m, d'après le rayon de nage de 13,5 m du script `godot/scripts/truite.gd`; il s'agit d'un guide de taille, pas d'un relevé exact de la rive. L'encombrement et la profondeur réelle du lac devront être ajustés lors de l'intégration, notamment pour éviter les intersections avec le fond peu profond et le ponton.

- `01 • LE DEVOREUR DU LAC — modèle` : créature, squelette et repère de bouche.
- `02 • APERÇU tir — hors export` : projectile de démonstration Blender.
- `03 • STUDIO — hors export` : caméra, éclairage et surface d'eau de présentation.

Le cube, la caméra et la lampe initiaux ont été conservés masqués. Le fichier initial `monstre lac_001.blend` est conservé.

## Rig et lecture

14 os, 204 éléments de maillage, environ 5 400 triangles pour la créature; contrôle des poids dans `validation_v002.json` : aucun sommet sans poids, sommes normalisées. Rig mécanique et déformation du torse adaptés à une première version; pas encore un rig de production avec contrôleurs d'animation dédiés.

Les trois clips sont conservés en pistes NLA. Une seule piste doit être active à la fois : couper le bouton Muet de la piste voulue, rendre muettes les deux autres. Dans l'éditeur NLA, `ML_03` est active à l'ouverture.

| Clip | Images | Durée à 24 i/s |
|---|---|---|
| ML_01 • Veille à la surface | 1–97 | 4 s |
| ML_02 • Surgissement du lac | 1–96 | environ 4 s |
| ML_03 • Tir — charge, crachat, recul | 1–108 | environ 4,5 s |

Tir : anticipation à 12, point faible exposé à 24, charge maximale à 43, départ du projectile à **57**, recul à 60, fin de vulnérabilité proposée à 72, retour au repos à 108. Le fichier s'ouvre à 43. Appuyer sur Espace pour lire l'animation. Le projectile possède sa propre animation de démonstration : masquer la collection `02` pour regarder la veille ou le surgissement.

`Muzzle • départ projectile` est contraint à la tête et sert de futur point de création. Avant = -X Blender, haut = +Z. L'animation de projectile n'est pas une logique de combat ni un effet de jeu final; elle montre le crachat et sa synchronisation. Aucun son n'a été créé.

## Progression et combat à intégrer plus tard

**Exigences utilisateur :** le joueur doit d'abord traverser la caverne pour obtenir les boules de feu. Le monstre surgit à l'approche du lac, tire des projectiles capables de tuer Naël en un ou deux impacts et ne doit pas pouvoir être vaincu aux griffes, même en s'approchant. Beaucoup de PV ne garantit pas à elle seule ce verrou.

**Solution proposée, documentée mais non codée :**

- Carapace et membres : dégâts de griffe nuls, quelle que soit la durée du combat; même règle pour les autres armes ordinaires afin de conserver le verrou demandé.
- Organe lumineux dans la gueule : seule cible qui diminue les PV, uniquement avec le type de dégâts `fireball`, pendant la fenêtre de préparation/récupération du tir. L'ouverture, la charge et la fermeture donnent un signal lisible.
- Les tirs du monstre restent esquivables : annonce claire, visée verrouillée avant départ, cadence et vitesse permettant d'éviter le projectile depuis les berges. Un joueur sans pouvoir peut battre en retraite.
- Valeurs initiales proposées : Naël actuel 100 PV; projectile ennemi 60 dégâts (deux impacts), variante lourde 100 (un impact). Boss 800 PV; boule de feu actuelle 40 dégâts, multiplicateur de point faible proposé x2 = 10 impacts réussis. Ces valeurs demandent des essais de jouabilité.
- Ne pas conditionner artificiellement les dégâts au drapeau de quête de la caverne : le pouvoir acquis et le type de dégâts assurent la progression de façon cohérente. La récompense du monstre et le fragment du lac restent à décider.

La première intégration implémente désormais les états, les hitboxes, le filtrage des dégâts, les projectiles, les collisions, les éclaboussures et le surgissement. La récompense et une quête propre au lac restent à décider; la relique de feu utilise son acquisition existante dans la caverne.

## Fichiers techniques

`build_monster.py` construit la première piste en trois étapes; `revise_creature.py` effectue la révision demandée depuis cet état. Ces scripts de travail nécessitent cet ordre dans Blender et ne sont pas des addons à relancer sur le fichier final. `capture_lake.gd` ne fait qu'ouvrir le monde, positionner une caméra, capturer puis quitter.
