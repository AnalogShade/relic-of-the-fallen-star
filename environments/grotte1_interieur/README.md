# Grotte 01 — La descente des échos

Modélisation Blender inspirée de `concepts/misc/grotte1_interieur.png` : roche suspendue au-dessus du vide, stalagmites, flaques, éboulis et minéraux cyan/ambre. La création initiale a été réalisée sans modifier Godot ; l'intégration a ensuite été autorisée et ajoutée dans `godot/scenes/interiors/cave_depths.tscn`.

## Livrables

- `grotte1_interieur_003.blend` : version raffinée, scène principale éditable et scène d'export regroupée. Le point de départ original est conservé dans la scène `Scene` et dans le fichier `_001.blend`.
- `grotte1_interieur_export.glb` : modèle regroupé par zone et famille, avec matériaux et textures embarqués. Pas de caméra ou d'éclairage de présentation exporté.
- `grotte1_ensemble_final.png` et `grotte1_detail_final.png` : rendus de contrôle.
- `schiste_couleur.png` et `schiste_normale.png` : textures minérales répétables, également intégrées au Blender.

## Organisation

Six paliers à +8, +5, +1, -2, -5 et -7 mètres. Cinq rampes larges de 5,4 à 6 mètres, de pente approximative 10 à 19 degrés. Les sols, falaises, rampes, formations, pierres et eaux sont séparés en collections. Les marqueurs indiquent les zones d'entrée et de combat prévues. Les caméras ensemble, plan et immersion sont disponibles dans la collection de présentation.

Les surfaces des rampes ont été contrôlées par échantillonnage vertical sur leur axe (61 points par rampe) : aucune interruption détectée. Cela ne remplace pas un essai avec le contrôleur de personnage. Les sols sont volontairement ouverts sur le vide, comme le concept.

## Export et intégration

L'export utilise des matériaux PBR, des UV et des textures couleur/normale. La géométrie représente environ 49 000 triangles. Les objets sont regroupés dans une scène d'export afin de limiter les surfaces de rendu tout en conservant la scène de travail détaillée.

Les collisions simplifiées, les barrières invisibles, l'éclairage de jeu, l'accès depuis la salle existante et le coffre ont été intégrés. Voir `godot/assets/environment/cave_depths/README.md`. La navigation des futurs ennemis n'est pas ajoutée. Les flaques sont statiques. L'éclairage Godot reprend les accents cyan et ambre avec des lumières adaptées au moteur.

## Scripts

`build_cave.py` construit la géométrie initiale ; `refine_cave.py` affine les formations et la palette ; `surface_finish.py` crée les textures et les détails. `export_cave.py` régénère la scène d'export à partir de la scène principale. Les scripts de finition ajoutent des détails : ne pas les relancer successivement sur la même scène sans repartir de l'étape précédente. Le fichier `.blend` livré fait foi pour les derniers réglages.
