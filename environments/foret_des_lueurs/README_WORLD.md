## Accès à la vigie — version 14 (17 octobre 2026)

Source actuelle de cette modification : `Foret_des_lueurs14.blend`. Escalier extérieur sinueux, raccord au seuil et collisions locales retravaillés. Ruine et marches intérieures conservées. Montée sans saut, entrée dans la ruine et descente vérifiées avec le personnage. Voir `ASCENSION_V14.md`.

# Monde étendu — Relic of the fallen star

Ouvrir `godot/project.godot`, puis lancer le projet (F6 lance seulement la scène ouverte ; F5 lance le monde complet).
Scène principale : `res://scenes/world/open_world.tscn`.

## Oasis du nord — version 12 (source actuelle)

`Foret_des_lueurs12.blend` ajoute deux rangées de huit tuiles derrière les montagnes : monde de 64 tuiles, 512 × 512 m. Oasis alimentant visuellement la rivière par une perte sous la crête et une source rocheuse, trois refuges, treize palmiers, fougères et ponton où la pêche existante fonctionne. Intégré dans `open_world.tscn`. Voir `OASIS_V12.md`.

## Plaines et château — version 11

`Foret_des_lueurs11.blend`, scène `Scene`, réunit le monde et le château à l'ouest. Dix-huit nouvelles tuiles prolongent la forêt par des plaines, une approche vers le pont et un littoral continu. Le monde compte 48 tuiles (512 × 384 m). Le château et ses douves sont intégrés dans Godot ; accès à pied jusqu'à la porte et raccords validés. Voir `CHATEAU_INTEGRATION_V11.md` pour les fichiers et vérifications.

## Littoral — version 6 (étape précédente)

`Foret_des_lueurs6.blend` ajoute deux rangées de cinq tuiles au sud : transition forêt–plage, fond marin, océan et embouchure de la rivière. Les modèles sont créés dans Blender puis exportés dans Godot. Le monde compte 30 tuiles (320 × 384 m). Voir `COAST.md` pour les exports, les matériaux et la validation.

## Extension montagnes et désert — version 4 (étape précédente)

La source de cette étape était `Foret_des_lueurs4.blend`. Onze nouvelles tuiles de relief sont assemblées dans `open_world.tscn` : 20 tuiles au total, 320 × 256 m (8,192 hectares). Deux colonnes à l’est et une rangée au nord prolongent la montagne des ruines. Les sentiers sont des textures du terrain. Voir `MOUNTAINS_DESERT.md` pour les fichiers, la carte et les vérifications.

## Source Blender
`Foret_des_lueurs3.blend` est la source de la précédente étape, avec l’intérieur de la cabane et les ruines de la vigie. Les versions précédentes sont conservées.
- `00 • Zone originale — finale` : géométrie originale conservée.
- `10 • Monde — huit secteurs` : chaque secteur contient Terrain, Eau, Arbres, Canopée, Rochers, Sous-bois, Sentiers et Repères. La cabane est dans le secteur 04.
- `80 • Caméras de présentation` : vue d’ensemble et cabane.
- `90 • Bibliothèque — assets réutilisés` : quatre modèles d’arbres, quatre rochers et une touffe d’herbe. Collection masquée ; instances liées pour arbres et rochers. L’herbe est adaptée individuellement aux pentes.

## Carte de la première extension
Chaque secteur mesure 64 × 64 m. Monde total : 192 × 192 m, environ 3,69 hectares.

| Nord-ouest | Nord | Nord-est |
|---|---|---|
| 01 Crêtes des brumes | 02 Vallée des sources | 03 Monts de schiste |
| 04 Bois du foyer — cabane | Zone originale — sanctuaire | 05 Collines du levant |
| 06 Vallons des fougères | 07 Méandres du sud | 08 Hauts prés |

Blender : X est/ouest, Y nord/sud, Z altitude. Godot : position (x, z, -y).
Cabane : environ `Vector3(-56, 11.72, -1)` dans Godot. Une clairière et un sentier la relient à la sortie ouest de la zone initiale.
Cabane extérieure : colombages, torchis, bardeaux, cheminée en pierre, fenêtres ambrées, volets, banc, bûches et clôture. Approcher la porte puis appuyer sur **F** pour entrer avec une courte transition. **F** près de la porte intérieure permet de ressortir.

## Intérieur de la cabane
Scène Blender dédiée : **Cabane • Intérieur**, dans `Foret_des_lueurs2.blend`. Elle partage les objets avec le monde ; les collections 10 à 14 sous la cabane séparent structure intérieure, foyer, mobilier, porte et éclairage d’aperçu.
Scène Godot dédiée : `res://scenes/interiors/cabin_room.tscn`. Plancher en chêne, charpente, foyer à arche en pierre, bûches, fauteuil en bois et laine verte, tapis, table, livres et coffre. La pièce est élargie de 25 % horizontalement pour la circulation et la caméra.
`cozy_fire.gd` produit cinq flammes polygonales animées, les braises et une lumière chaude fluctuante dans Godot. L’éclairage intérieur est indépendant de celui de la forêt.
`cabin_travel.gd` (autoload CabinTravel) effectue les fondus de 0,28 seconde et conserve l’instance extérieure hors de l’arbre actif pendant la visite. Le retour restaure la position et le même monde. Ce stockage est limité à la session en cours, ce n’est pas un système de sauvegarde sur disque.
`cabin_portal.gd` gère F et les indications de proximité ; `cabin_door_art.gd` donne une collision au battant. Le battant s’entrouvre pendant la transition.
`cabin_interior.py` contient le constructeur initial et les exports `export_details()` / `export_shell()`. Les retouches de finition sont dans le Blend final : ne pas relancer `build()` sur la scène existante. Exécuter les exports via MCP Blender depuis la scène principale **Scene**, puis rescanner et laisser Godot terminer l’import avant de lancer.

## Export et réutilisation
Les huit GLB sont dans `godot/assets/environment/world/`. Chaque GLB a une scène enveloppe indépendante dans `godot/scenes/world/`.
`expand_world.py` contient les fonctions de construction initiale et `export_tile(index)` (index 0 à 7). Les retouches finales sont enregistrées dans le Blend ; exporter cette source finale, ne pas régénérer la scène originale.
Pour exporter une tuile depuis Blender MCP : charger le module dans un dictionnaire puis appeler `export_tile(index)`. L’export fusionne des copies temporaires par catégorie pour réduire les appels de rendu ; les collections sources restent éditables. Ne pas appliquer l’ancien `export_godot.py` à ce nouveau fichier.
Après export, lancer un rescan du système de fichiers avec MCP Godot.
Le fichier original `forest.glb` n’a été ni modifié ni réexporté (empreinte vérifiée).

## Assemblage Godot

La tour de garde et ses 73 marches sont intégrées par le nœud `Vigie` de
`open_world.tscn`, dans les Monts de schiste au nord-est. Centre de la tour :
`Vector3(64, 44.221379, -75)` ; départ du parcours vers `Vector3(49, 9.79, -49)`.
Source GLB séparée : `vigie.glb`, enveloppe `scenes/world/vigie.tscn`.
Voir `VIGIE.md` pour l'export et les contrôles de collision et de saut réussis.
`open_world.gd` applique le matériau de terrain adapté aux pentes et altitudes, le shader d’eau commun, la portée de caméra et les limites du personnage.
L’ancien relief de fond est masqué uniquement dans l’assemblage étendu : les nouvelles montagnes prennent sa place.
`world_legacy_cleanup.gd` filtre la surface Brume importée par erreur comme un cube solide dans Shrine-col et reconstruit sa collision sur une copie privée. Le sanctuaire et le GLB original restent conservés.
Les secteurs sont chargés ensemble pour cette première extension. Géométrie statique regroupée, LOD à l’import Godot, sous-bois masqué au-delà de 90 m. Pas encore de chargement à la demande d’un monde infini.
Les limites de récupération du personnage couvrent maintenant le monde agrandi ; elles restent configurables et la scène originale garde ses valeurs par défaut.

## Vérification
Exécuter `res://tests/world_validation.tscn` via MCP Godot. Le test contrôle les 8 secteurs, 2209 rayons de couverture du terrain, 372 paires de points sur les raccords, le franchissement de l’ancienne limite, la clairière et la collision de la cabane. Il écrit `world_validation_report.json` et deux captures dans `godot/tests/`.
Dernière validation : aucun échec, aucun trou détecté, aucun raccord en échec, aucune erreur Godot. Altitude maximale échantillonnée : 43,71 m (sommet du maillage environ 43,94 m).
`WORLD_EXPANSION_PROGRESS.md` et `world_expansion_state.json` conservent l’état de reprise ; `world_expansion_validation.json` contient le bilan.
Intérieur : `res://tests/cabin_validation.tscn` valide 26 points (F, proximité, collisions, déplacement, flammes, deux allers-retours, scène active et conservation du monde). Dernier résultat : 26 contrôles réussis, aucune erreur Godot. Rapport et captures dans `godot/tests/cabin_*` ; suivi dans `CABIN_INTERIOR_PROGRESS.md`.


