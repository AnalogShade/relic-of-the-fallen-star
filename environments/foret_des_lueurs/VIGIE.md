# Ruines de la vigie — version 3

Source éditable : `Foret_des_lueurs3.blend`.
Ajout dans les Monts de schiste, centre Blender (64, 75, 44.221).
La géométrie et les matériaux de l'environnement précédent sont conservés.

Collection `20 • Ruines de la vigie` : maçonnerie et arche, fondations et
belvédère, éboulis et mousse, ascension et paliers, répartis en cinq collections.
Les matériaux Schiste 0/1/2 et Mousse velours sont ceux de la forêt.

Scènes disponibles :
- `Scene` : monde complet avec les ajouts.
- `Vigie • Modèle isolé` : tour seule, scène affichée à l'ouverture.
- `Vigie • Parcours en montagne` : secteur montagne et parcours.

73 pierres forment une ascension depuis (49,49) jusqu'à l'entrée de la tour.
Surfaces planes, largeur nominale 2.65 m, paliers élargis 3.3 m.
Écart vertical maximal entre marches : 0.52 m. Espacement maximal des centres :
0.833 m. Huit marches intérieures donnent accès au petit belvédère.
Ces mesures géométriques ne remplacent pas une validation de déplacement en jeu.

Vérification visuelle : `vigie_modele.png` et `vigie_parcours.png`.
Rapport de géométrie : `vigie_validation.json`.
Intégration Godot terminée : `godot/assets/environment/world/vigie.glb`, enveloppe
`res://scenes/world/vigie.tscn`, instance `Vigie` dans la scène principale
`res://scenes/world/open_world.tscn`. Coordonnées monde conservées à l'export :
centre de la tour Godot (64, 44.221379, -75), départ des marches vers (49, 9.79, -49).
Le modèle est exporté en six maillages regroupés, dont cinq avec collisions
statiques ; mousse décorative sans collision. Aucun déplacement du monde existant.

`export_vigie.py` réexporte les ajouts depuis le Blend enregistré, dans un processus
Blender en arrière-plan, sans sauvegarder ni modifier la source.

Vérification Godot : `res://tests/vigie_validation.tscn` charge le monde principal.
Contrôles réussis : présence des six maillages et cinq groupes de collision,
collision aux 73 centres des marches, murs solides, passage central de l'arche
libre, sol du belvédère, Nael debout sur cinq sections et saut réel entre marches.
Rapport : `godot/tests/vigie_integration_report.json` (aucun échec).
Capture réelle : `godot/tests/vigie_ingame.png`. Aucun message d'erreur en exécution.
Le saut testé est un échantillon, pas une traversée automatique complète du parcours.

`build_watchtower.py` conserve le constructeur initial, avec correction de la
montée. Les mousses murales et la scène d'aperçu du parcours ont été ajoutées
ensuite dans Blender. La source finale est le Blend : ne pas reconstruire
par-dessus les objets existants. Le constructeur refuse les doublons.
