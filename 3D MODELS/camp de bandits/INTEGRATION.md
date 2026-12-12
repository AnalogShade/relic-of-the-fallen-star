# Camp temporaire des bandits

Intégré dans `godot/scenes/world/open_world.tscn`, sous `Sectors/CampBandits`.
Scène éditable : `godot/scenes/world/camp_bandits.tscn`.
Centre du foyer en coordonnées Godot : `(22, 2.27, -59)` ; accès depuis le sentier vers `(17, 2, -56)`.
Emplacement : rive est, en remontant la rivière, dans la vallée des sources.

34 accessoires du pack optimisé et une tente originale, posés et inclinés individuellement sur le terrain existant. Le grand massif rocheux du pack n'est pas utilisé. Tente ocre ouverte, cordages, sardines et pièce de toile rapportée ; source `tente_bandits.blend` et générateur `build_tent.py`.

Le feu utilise directement `godot/scripts/cozy_fire.gd`, identique à la cabane : cinq flammes animées, braises et lumière vacillante. Les éléments principaux et les parois de la tente ont des collisions statiques ; le personnage peut entrer dans la tente.

Une variante du secteur, `tile_02_vallee_camp.glb`, dégage deux arbres complets, quatre rochers et neuf touffes d'herbe. Le terrain et la rivière sont conservés. Les fichiers Blender et GLB originaux de la forêt sont conservés ; voir `clearing_manifest.json`. Le shader du sol ajoute une zone de terre piétinée et un raccord au sentier.

Outils de préparation dans `godot/tests` : `build_bandit_camp.gd` pour refaire le placement, `camp_validation.gd` pour les contacts terrain, collisions, feu et trajet du vrai personnage, `camp_preview.tscn` pour les captures. Validation : aucun échec ; marche vérifiée depuis le sentier jusqu'à l'intérieur de la tente. Les processus de validation signalent aussi des ressources non libérées à la fermeture du monde ; ces avertissements de fin de processus n'empêchent pas les contrôles de passer.

Cette étape prépare le décor ; aucun ennemi ni comportement de combat ajouté.

## Optimisation des collisions

Les collisions des 16 accessoires principaux utilisent désormais 14 boîtes et 3 cylindres (socle et mât séparés pour la bannière). Seules les parois de la tente gardent leurs 21 triangles de collision, afin de préserver l'entrée. Aucun changement des maillages visibles. Le générateur utilise `godot/tests/camp_collision_shapes.gd` pour conserver cette optimisation lors des reconstructions.

Mesures reproductibles : `godot/tests/camp_collision_profile.gd`, 600 balayages du personnage par objet dans le monde chargé, sans rendu. Avant : 63 853 triangles de collision ; médianes de 4 262 et 9 014 microsecondes sur les deux bancs testés. Après : 21 triangles et 17 primitives ; médianes de 12 et 13 microsecondes. Le test près de la bannière reste vers 103 microsecondes ; ces mesures ciblées ne sont pas une mesure du nombre d'images par seconde. Rapports dans `godot/tests/camp_collision_before.json` et `camp_collision_after.json`. Validation du parcours, des collisions et du feu : aucun échec.
