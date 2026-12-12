# Littoral — deux rangées au sud

Source éditable : `Foret_des_lueurs6.blend`, scène `Scene`, collection `40 • Littoral — plage et océan`. La version 5 est conservée ; les anciens objets ne sont pas régénérés.

Dix tuiles de 64 × 64 m prolongent toute la largeur de la carte vers le sud. Le monde comporte 30 tuiles, soit 320 × 384 m. Blender : X de -96 à 224, Y de -216 à 168. Godot : X de -96 à 224, Z de -168 à 216.

La première rangée abaisse le relief sauvegardé vers la plage ; la seconde contient le rivage et le fond marin. L'herbe devient progressivement sable sec, puis sable humide. La rivière est prolongée depuis son bord existant (Y=-88 dans Blender), avec un lit creusé et une embouchure élargie. Le niveau marin de 0,045 m correspond à celui de la rivière. L'océan est un maillage Blender indépendant, étendu au-delà des tuiles pour former l'horizon.

Chaque tuile est exportée séparément dans `godot/assets/environment/world/tile_20_*.glb` à `tile_29_*.glb`. Le suffixe Blender `-col` génère sa collision Godot. `ocean.glb` contient la surface marine et l'embouchure, sans collision de surface. Les éléments sont assemblés dans `godot/scenes/world/open_world.tscn`. F5 lance le monde complet.

`expand_coast.py` conserve le constructeur déterministe et refuse de construire une deuxième fois. Après des retouches manuelles, exporter les objets existants avec `use_selection=True` et `use_active_scene=True`, sans relancer `build()`. Désélectionner tous les objets, y compris ceux masqués, avant de sélectionner l'objet à exporter.

Les couleurs Blender sont portées par l'attribut `Biome` (visible en aperçu matériau). Godot ajoute le grain et le mélange des textures via `world_ground.gdshader`, ainsi que les vaguelettes, l'écume et le dégradé de profondeur via `ocean.gdshader`. Les modèles proviennent de Blender ; Godot applique les matériaux animés et les réglages de jeu.

Validation réussie : `res://tests/coast_validation.tscn`. Le rapport `godot/tests/coast_validation_report.json` vérifie 2 560 points de collision, 570 paires de jonction, le lit immergé de la rivière, les limites jouables et le parcours du personnage depuis la forêt jusqu'à la plage. Captures : `coast_overview.png`, `coast_beach.png`, `coast_estuary.png`.

Le personnage conserve ses déplacements existants : aucune mécanique de nage n'est ajoutée. Le fond marin est collisionnable et les limites de récupération couvrent les deux nouvelles rangées.
