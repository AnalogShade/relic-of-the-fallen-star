# Intérieur de la cabane — suivi

Source autorisée : **Foret_des_lueurs2.blend**, confirmée via MCP le 9 septembre 2026.
Versions précédentes à conserver. Zone originale finale à conserver.

Terminé : coque habitable, foyer à arche en pierre, fauteuil en bois et laine, tapis, table, livres, coffre et charpente. Export du secteur 04 uniquement, plus cabin_shell.glb, cabin_interior.glb et cabin_door.glb.

Choix final confirmé par l’utilisateur : **intérieur dans une scène Godot séparée avec courte transition**, après avoir momentanément envisagé une entrée continue. F entre / sort à proximité de la porte. La forêt reste conservée en mémoire, puis retrouve son instance et sa position au retour.

Scène Blender isolée : `Cabane • Intérieur`, objets partagés avec les collections du monde.
Scène Godot : `res://scenes/interiors/cabin_room.tscn` ; autoload `CabinTravel`.
Feu animé par `cozy_fire.gd`, cinq flammes et lumière fluctuante. Caméra intérieure plus courte, pièce élargie de 25 % sur X/Z.

Validation via MCP Godot : **26 contrôles réussis, aucun échec, aucune erreur Godot**. Deux cycles entrée / sortie, scène courante, proximité F, collision porte / murs / fauteuil, arrivée au sol, déplacement, animation et conservation de l’instance extérieure. Rendu intérieur examiné et corrigé (lumière, volige sous toiture, intersections de cheminée, bords du fauteuil).
Rapport : `godot/tests/cabin_validation_report.json`. Images : `cabin_room_detail.png`, `cabin_room_gameplay.png`, `cabin_entrance.png`.
Empreinte de forest.glb inchangée : 70e1ff327f33470ac6e66b0a1ee8349e730bca5f9b328e5ed7622fed9868b5d2.

Construction initiale : `cabin_interior.py`, à exécuter dans Blender via MCP. Garde explicite sur le nom du fichier actif. Les retouches de finition sont enregistrées dans le Blend ; utiliser les fonctions d’export sur ces objets, ne pas régénérer l’intérieur. Versions 1 et originale conservées.
