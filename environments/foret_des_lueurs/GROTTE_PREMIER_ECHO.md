# Grotte du Premier Écho — 12 septembre 2026

Intérieur modélisé dans Blender puis exporté vers Godot. La source éditable est
`Grotte_Premier_Echo.blend`, également présente comme scène « Grotte • Premier Écho »
dans `Foret_des_lueurs9.blend`. Une caméra et quatre lumières permettent un aperçu Blender.

## Dans le jeu

- La grotte existante conserve son modèle extérieur. Dans `open_world.tscn`, son
  emplacement est (39.42, 2.95, -48.26), rotation Y −50°.
- L'arrière est enfoui dans le relief : les 27 sommets du modèle principal situés
  à plus de 5 mètres de profondeur ont été comparés au terrain et sont sous sa surface.
- 18 champignons individuels remplacent les trois instances de colonies complètes.
  Leur base est projetée sur le terrain, sans prendre les arbres pour le sol.
- Trois arbres et deux rochers ont été déplacés sur les côtés pour dégager l'accès.
  Les positions avant/après sont dans `cave_clearing_placements.json`.
- Le seuil noir possède une collision. F ouvre la transition vers `cave_room.tscn`.
- F ouvre le coffre avec une animation du couvercle. Une seconde pression prend
  l'Éclat du Premier Écho. I ouvre l'inventaire ; cliquer sur l'icône équipe la relique.
- Le coffre ouvert, son contenu récupéré et l'inventaire sont conservés pendant
  les visites, selon le système existant de la cabane. Cette mémoire dure la session
  de jeu ; aucune sauvegarde entre lancements ni pouvoir n'a été ajouté.
- La sortie de la grotte utilise également F et restaure la même forêt.

## Assets

`cave_interior.py` est le script de construction initiale Blender ; il refuse
volontairement de remplacer une scène déjà construite. Pour retoucher, ouvrir la source Blender.
Les collections séparent la roche, le coffre, le couvercle, la relique et l'aperçu.

Les exports dans `godot/assets/environment/world` sont `cave_interior.glb`,
`echo_chest.glb`, `echo_chest_lid.glb` et `first_echo.glb`. Le coffre est exporté autour
de l'origine, le couvercle autour de sa charnière arrière ; Godot applique les positions
finales. L'icône vectorielle `godot/assets/ui/items/first_echo.svg` reste éditable et
reprend les couleurs du petit modèle 3D. Le champignon réutilise un spécimen du modèle existant.

## Vérification

- `godot/tests/cave_validation.tscn` : 22 vérifications réussies, dont l'approche à
  pied, les transitions F, le sol, l'ouverture avant récupération, l'inventaire plein,
  les visites répétées et l'absence de duplication. Captures dans `godot/tests/cave_*.png`.
- `godot/tests/inventory_validation.tscn` : 27 vérifications réussies, dont la cabane,
  l'équipement de la canne, les récoltes et la pêche.
- Les exécutions autonomes peuvent signaler à la fermeture une ressource encore en
  usage ; les assertions de jeu passent. Le journal de l'éditeur ne rapporte aucune erreur.

Les fichiers Godot remplacés et l'ancien export du secteur sont conservés dans
`godot/backups/cave_before_20260912`.
