# Château — version 10

Source du monde : `Foret_des_lueurs9.blend`, dernière version numérotée trouvée le 13 septembre 2026. Copie initiale vérifiée identique par SHA256 : `435EF9DE8B17A295CD99F05F4243A8710E5B34E993FE89C1AB0637E35549C6A5`.

Fichier de travail : `Foret_des_lueurs10.blend`. La scène `Scene` conserve les 4453 objets du monde. La scène dédiée `Château • Douves et cité` contient le château importé depuis `3D MODELS/chateau/chateau_mcp_gemini_003.blend` et ses raffinements. Les fichiers sources 9 et château 003 sont conservés.

Ajouts : îlot et bassin polygonal, eau, berges, couronnements, pont en bois à piles de pierre, tablier continu, garde-corps, maçonnerie des courtines, bandeaux des tours, consoles du donjon, colombages, fenêtres ambrées, volets, rangs de couverture, bannières et roseaux. Le sol carré original est conservé dans une collection masquée. Les ajouts sont organisés sous `50 • Château — raffinements`.

La cité et ses abords restent dans une scène distincte du même fichier. Aucun emplacement dans la carte n'a été imposé ; aucun export ou changement Godot n'a été effectué. Les futurs raccords de terrain, l'optimisation des objets et les collisions Godot restent à réaliser lors de l'intégration en jeu. Les rampes intérieures sont celles du modèle source et n'ont pas été validées pour le gameplay.

Vérification Blender : rendu `chateau_v10_apercu.png` inspecté, raccord extérieur de l'eau corrigé, 121 rayons verticaux sur l'axe d'accès du pont sans surface manquante ou sous le seuil de -0,5 m. Rapport : `chateau_v10_validation.json`. Ce contrôle géométrique ne remplace pas une validation du personnage dans Godot.

`refine_castle_v10.py` conserve le constructeur initial et refuse de doubler les raffinements. Ne pas le relancer sur le résultat : retoucher le fichier Blender sauvegardé. Les ajustements de présentation et la validation ont été exécutés via MCP après la construction.
