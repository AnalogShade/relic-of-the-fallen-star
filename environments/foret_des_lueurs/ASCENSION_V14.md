# Accès extérieur à la vigie — 17 octobre 2026

Source du monde vérifiée : `Foret_des_lueurs13.blend`. Nouveau fichier éditable :
`Foret_des_lueurs14.blend`, scène `Scene`. La source 13 est conservée.

Le parcours extérieur serpente autour de la montagne sur environ 128,3 m.
Largeur nominale : 3,15 m. Ressaut maximal : 16 cm. Les soubassements sont
maçonnés par assises. Le raccord supérieur forme un virage arrondi puis un
palier horizontal sur l'axe X=64, à Z Blender=44,341379, jusqu'au seuil.
La montée atteint ce niveau avant de rejoindre le socle : elle ne passe plus
sous la ruine. La ruine n'a pas été tournée.

Les objets `Vigie_*`, y compris les huit marches intérieures, sont identiques
à la source : empreinte géométrie/transformation SHA256
`ac133b12ebe8c3f3da49398175ec40e88d3f1260b9f23310d726c78fa3adcd59`.
Neuf arbres empiétant sur l'accès ont été retirés, avec leurs feuillages,
dans le Blend 14 et dans l'export de la tuile 03. Les autres triangles de
cette tuile sont conservés. Les GLB originaux sont dans `stairs_backup_20261017/`.

## Godot

- `res://assets/environment/world/vigie.glb` : marches et paliers visibles,
  murs/sols/éboulis solides, ruban de collision réservé à l'escalier extérieur.
- `res://scenes/world/vigie.tscn` et `res://scripts/vigie_ascent.gd` : le ruban
  de collision reste invisible, ses collisions sont actives.
- `res://assets/environment/world/tile_03_monts_de_schiste.glb` : arbres dégagés.
- Le contrôleur du personnage et sa physique globale n'ont pas été modifiés.

## Vérification effective

`res://tests/vigie_walk_20261017.gd` charge le monde complet et dirige le vrai
personnage avec `move_forward`, sans saut, sans déplacement forcé pendant
la traversée. Placement initial uniquement, puis physique normale du joueur.

Résultats : montée complète depuis le pied jusqu'à l'intérieur de la tour,
essai séparé de la partie haute et de l'arche, puis descente complète.
Les trois rapports ont `failures: []` et `on_floor: true`.

Rapports : `godot/tests/vigie_walk_report.json`, `vigie_top_report.json`,
`vigie_descent_report.json`. Les journaux du monde complet signalent aussi
des ressources encore en usage à la fermeture de Godot ; ces messages de
fermeture sont distincts des vérifications de déplacement réussies.
Captures réelles : `godot/tests/vigie_exterior_20261017.png` et
`godot/tests/vigie_entry_20261017.png`.

## Reproduction

Blender 5.1 : exécuter `redesign_stairs_20261017.py` sur la source 13.
Le script écrit la copie 14 et appelle `export_vigie.py` (export isolé).
Puis `python godot/tests/vigie_remove_trees.py` retire uniquement les triangles
des arbres identifiés, en repartant des sauvegardes GLB originales.
Importer les ressources dans Godot 4.6.1 avant les essais.

Test : Godot `--headless --path godot --script res://tests/vigie_walk_20261017.gd
--fixed-fps 60`. Ajouter `-- --top` ou `-- --descend` pour les autres essais.
Les anciens documents VIGIE.md et tests datés de septembre décrivent le tracé
historique de 73 marches et ne décrivent pas cette version.
