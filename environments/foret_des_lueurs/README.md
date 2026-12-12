# Forêt des lueurs

Étude d'environnement pour **Relic of the fallen star**, réalisée dans Blender 5.1.1 via MCP. Direction visuelle inspirée du concept de Nael : formes stylisées, tons naturels et contraste avec une relique lumineuse.

- `Foret_des_lueurs.blend` : scène finale éditable.
- `Foret_des_lueurs.png` : rendu principal, 1680 × 1200, Cycles, 128 échantillons avec débruitage.
- `preview_v01.png` à `preview_v04.png` : étapes de validation visuelle.
- Les scripts Python conservent les étapes initiales de construction ; le fichier Blender contient également les corrections de composition effectuées ensuite par MCP.

## Contenu

Terrain en grille de 32 400 quads, déformé pour les collines et le lit de la rivière, avec subdivision non appliquée. Rivière sinueuse avec matériau procédural et filets de reflets. 39 arbres ramifiés, racines en maillages, environ 140 400 feuilles pliées. Fougères découpées, herbes, champignons, galets et blocs moussus. Tronc couché au-dessus de l'eau. Arche de pierre avec angles adoucis, relique et particules lumineuses. Éclairage chaud, ciel coloré et brume volumétrique.

Les formes organiques ont été construites par scripts avec des anneaux de sommets reliés pour les branches et racines, et une déformation calculée du terrain. Il ne s'agit pas d'une démonstration d'opérations manuelles d'édition proportionnelle dans l'interface.

## Utilisation

La caméra principale est configurée à l'ouverture. Pavé numérique 0 pour entrer ou sortir de sa vue ; F12 pour recalculer le rendu. Les collections séparent terrain, eau, bois, feuillage, roches, sous-bois, sanctuaire et éclairage.

La brume est masquée dans la vue de travail mais active au rendu. Les volumes de construction des couronnes sont conservés masqués : le feuillage visible est composé de feuilles en géométrie. Les matériaux sont internes et procéduraux, sans textures externes nécessaires.

Cette scène est une étude visuelle, pas encore un niveau de jeu optimisé : pas de collisions, de LOD ou de navigation. Cycles utilise la carte graphique OPTIX détectée sur ce poste ; choisir CPU dans les propriétés de rendu si le fichier est ouvert sur une autre machine sans carte compatible.
