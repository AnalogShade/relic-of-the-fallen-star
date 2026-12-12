# Extension des montagnes vers le désert

Source éditable : `Foret_des_lueurs4.blend`, scène `Scene`, collection `30 • Extension — cols et désert`.
Scène jouable : `godot/scenes/world/open_world.tscn` (F5 dans Godot).

11 nouvelles tuiles de 64 × 64 m portent le monde à 20 tuiles : 320 × 256 m, soit 8,192 hectares. Les neuf tuiles précédentes et les ruines sont conservées. Deux colonnes prolongent l’est, une rangée prolonge le nord. Relief seulement, sans nouveaux arbres ni accessoires.

| Nord vers sud / Ouest vers est | | | | |
|---|---|---|---|---|
| 15 Crêtes du nord | 16 Porte des sources | 17 Hauts plateaux | 18 Marches arides | 19 Horizon ocre |
| 01 Crêtes des brumes | 02 Vallée des sources | 03 Monts de schiste et vigie | 11 Aiguilles grises | 14 Mesas dorées |
| 04 Bois du foyer | Zone originale | 05 Collines du levant | 10 Col des cendres | 13 Dunes du passage |
| 06 Vallons des fougères | 07 Méandres du sud | 08 Hauts prés | 09 Piémont du levant | 12 Mer de sable |

Le relief passe du piémont végétal à une chaîne rocheuse, puis à des dunes basses. Le shader partagé utilise les coordonnées mondiales pour mélanger herbe, schiste gris, strates, roche sèche et sable ocre sans coupure de texture entre tuiles. Le tracé du col et celui du nord sont intégrés au matériau du terrain. Le relief est abaissé et adouci autour du parcours, sans mesh de chemin ni remblai dans les dunes. Blender possède une couche de couleurs `Biome` pour prévisualiser ces régions ; le rendu procédural détaillé est appliqué dans Godot.

Le passage oriental prolonge le chemin des ruines vers `(96, -58)`, puis serpente jusqu’à `(217, -66)` dans Godot. Le passage nord part de `(22, -99)` et rejoint l’arrière des montagnes vers `(211, -132)`. Les limites jouables et la portée de caméra incluent l’extension.

Chaque tuile reste un objet éditable et un GLB indépendant avec collision triangulée. Les bords sont échantillonnés sur les maillages sauvegardés, et les normales des nouvelles jonctions proviennent du même champ de hauteur. Aucune régénération de l’ancien terrain n’est nécessaire.

## Fichiers et reprise

- Constructeur : `expand_mountains_desert.py`. Refuse une construction en double par défaut. `build(update=True)` régénère uniquement les onze terrains ajoutés ; ne pas l’utiliser après des retouches manuelles sans les préserver.
- Export : `godot/assets/environment/world/tile_09_*.glb` à `tile_19_*.glb`, scènes enveloppes correspondantes dans `godot/scenes/world/`.
- Paramètres et emprise : `mountains_desert_manifest.json`.
- Textures et chemins : `godot/shaders/world_ground.gdshader`.
- Sauvegarde des fichiers Godot modifiés avant cette étape : `backup_before_desert/`.

## Validation

Lancer `res://tests/desert_validation.tscn`. Le test contrôle les nouvelles collisions, les jonctions, les pentes des deux itinéraires et le franchissement de l’ancienne limite avec le personnage. Le bilan est écrit dans `godot/tests/desert_validation_report.json` ; les captures `desert_overview.png`, `desert_mountain_pass.png` et `desert_dunes.png` sont enregistrées à côté. Le test se termine automatiquement.

La vue générale désactive temporairement la brume pour présenter la carte entière ; les vues rapprochées gardent l’atmosphère du jeu. La scène jouable conserve son réglage de brume. Les secteurs restent chargés ensemble, comme dans la première extension ; le chargement progressif n’est pas encore implémenté.

Dernière validation : aucun échec. 2 816 points de couverture sans trou, 605 paires de jonction sans défaut, pente longitudinale maximale des chemins 28.8° et franchissement de l’ancienne limite avec le personnage réussi. Aucun message d’erreur à l’import ou au rendu de cette validation.
