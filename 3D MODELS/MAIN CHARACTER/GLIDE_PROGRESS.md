# Déplacement et vol plané — 10 septembre 2026

Source autorisée : `nael_low_poly_with_animations_004.blend`. Modifications via MCP Blender et MCP Godot.

Choix définitif demandé pendant le travail : conserver la géométrie originale de la cape, remonter seulement un peu les bras depuis la pose de base, corps horizontal pendant le vol et mains alignées sur les avant-bras. Les tentatives de déformation de cape ont été entièrement retirées ; aucun shape key n’est conservé.

Animations ajoutées : `Nael_Glide_Loop` et `Nael_Fall_Loop` (Godot retire le suffixe Loop). Chute : bras fléchis, jambes asymétriques ; retour aux animations au sol à l’atterrissage. Toutes les anciennes actions conservées, empreintes vérifiées dans `glide_original_action_hashes.json`.

Godot : marche 2 → 2,16 m/s (+8 %), impulsion de saut 6,5 → 6,88 m/s. Hauteur mesurée 1,11145 → 1,24168 m (+11,72 %). Course inchangée.
Espace : premier appui saute ; relâcher puis rappuyer et maintenir en l’air déclenche le vol plané. Pas de seconde impulsion verticale. Relâcher arrête immédiatement le mode et reprend la gravité. Possibilité de redéployer en l’air ; atterrissage et réapparition réinitialisent l’état.
Vol : avance 4,2 m/s, descente stabilisée à 1,3 m/s, freinage vertical progressif. Déplacement guidé par la caméra et les touches de mouvement.

Fichiers : `godot/scripts/player.gd`, `godot/scripts/nael_animation.gd`, `godot/scenes/player.tscn`, `godot/assets/characters/nael.glb`.
Export : charger `build_glide.py` dans Blender MCP et appeler `export_ready()` sur le fichier 004 actif. Le constructeur initial ne doit pas être relancé sur les actions existantes. Export temporairement à l’échelle 0,1, neuf pistes NLA ; état de Blender restauré et sauvegardé après export.
Sauvegarde GLB avant modifications : `nael_before_glide.glb`.

Tests : `res://tests/glide_validation.tscn`, rapport `godot/tests/glide_validation_report.json`. Capture en contexte : `res://tests/glide_world_preview.tscn` écrit `godot/tests/nael_glide_world.png`.
Terminé : **19 contrôles réussis, aucun échec, aucune erreur Godot**. Horizontalité du corps et alignement des deux poignets vérifiés dans le squelette réimporté, ainsi que saut, activation, maintien, relâchement, redéploiement, atterrissage et réapparition. Le rendu a été examiné dans Blender et Godot. Version 004 et fichiers Godot sauvegardés.
