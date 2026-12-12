# Versions à partager

- `Windows/RelicOfTheFallenStar.exe` (742 Mo) : exécutable autonome Windows x86_64, données intégrées (double-cliquer pour jouer).
- `Linux/RelicOfTheFallenStar.x86_64` (709 Mo) : binaire autonome Linux x86_64, données intégrées.
- `Mac/RelicOfTheFallenStar-macOS.zip` (569 Mo) : application universelle macOS (Apple Silicon et Intel), signature ad hoc.
- `LISEZ-MOI.txt` : instructions à transmettre aux joueurs.

## Réexporter après des modifications

Depuis PowerShell, exécuter `./builds/export-playtest.ps1` à la racine du projet.
Le script utilise Godot 4.6.1 et les modèles officiels installés dans
`%APPDATA%/Godot/export_templates/4.6.1.stable`.
Il prépare une copie propre du projet, retire l'autoload MCP et les extensions
d'éditeur, active la compression de textures nécessaire, et exporte automatiquement
les trois plateformes (Windows, Linux, macOS). Les fichiers sources du jeu ne sont pas modifiés.
Chaque export remplace les fichiers précédents dans Windows et Mac.
Les copies de préparation, modèles et journaux ne sont pas à envoyer aux joueurs.

## Vérifications de cette version

Le véritable exécutable Windows a démarré seul depuis son dossier, sans fichier
PCK séparé, en mode sans affichage puis avec le moteur OpenGL sur RTX 2060.
Les deux lancements se sont terminés avec le code 0.
Les ressources intégrées à l'exécutable ont aussi été chargées par Godot avec
`--main-pack`, puis vérifiées avec `verify-export.gd` : déplacement, inventaire,
musique, chargement et instanciation des intérieurs cabane et grotte, absence
du runtime MCP. Aucune de ces vérifications n'a échoué.
Cela constitue un test de démarrage et de fonctions de base, pas une validation
complète de toutes les interactions ni de tous les ordinateurs.

Les journaux signalent un objet/une ressource encore référencés à la fermeture.
Aucune erreur de chargement ou de script n'a été observée pendant ces tests.
La version Mac a été exportée avec succès et sa structure d'application vérifiée,
mais elle nécessite encore un essai sur un vrai Mac.
