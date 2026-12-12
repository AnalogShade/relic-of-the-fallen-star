# Maelor — préparation Blender, version 4

Fichier de travail : `Maelor_004.blend`. Aucun export ni changement Godot.
Copie intacte avant intervention : `validation_v4/Maelor_004_avant.blend`.

## Géométrie et pondération

| Élément | Avant | Après |
|---|---:|---:|
| Maelor, triangles | 1 850 204 | 74 008 |
| Bâton, triangles | 113 368 | 4 534 |
| Influences maximales par sommet du personnage | 13 | 4 |

Réduction de 96 % des triangles, UV et textures existantes conservées.
Décimation appliquée sur le maillage au repos, avant le modificateur Armature.
Les vues `reference_repos_*` et `optimise_repos_*` documentent la comparaison.

Les jambes du pantalon ont été identifiées par connectivité du maillage : une
simple séparation par le plan central traversait la jambe droite asymétrique.
Correction des influences de la jambe opposée, des mains et des bras sur le bas
du vêtement. Trois os de manteau séparent sa déformation des genoux. Nettoyage des
influences aux épaules et coudes; position du poignet droit revue.

Le squelette comporte 36 os, dont une racine, les os du manteau, les doigts droits
et le bâton. Les doigts de la main gauche restent solidaires de sa main.
La prise droite a été reprise après le signalement d'une mauvaise torsion du bras :
le coude amène la main au bâton, sans imposer une rotation globale du poignet.

## Animations disponibles

| Action | Images à 24 i/s | Usage |
|---|---|---|
| `Maelor_Attente_Baton_Loop` | 1–97 | Attente et respiration, boucle de 4 s |
| `Maelor_Marche_Baton_Loop` | 1–49 | Marche sur place avec bâton, boucle de 2 s |
| `Maelor_Prendre_Baton` | 1–73 | Approche de la main et saisie du bâton déjà debout |
| `Maelor_Appui_Baton` | 1–73 | Inclinaison du torse avec maintien de la prise |

Pour lire une boucle sans doubler sa dernière image, utiliser respectivement
les plages 1–96 et 1–48. Choisir l'action dans l'éditeur d'actions Blender.
Le fichier s'ouvre sur l'attente avec bâton. Les anciennes actions sont conservées
pour référence et leurs pistes NLA sont muettes.

La marche est prévue pour une translation future du personnage à **0,4 m/s**.
Sa vitesse et celle du déplacement devront être synchronisées dans le jeu.
Le bâton est déformé rigidement par son os dans le même squelette; sa relation à
la main est enregistrée dans les clips. Les poses ont été calculées avec résolution
des chaînes de membres puis inscrites dans les clés, sans solveur externe nécessaire
à leur lecture. Ce n'est pas un rig de contrôle IK interactif complet.

## Vérifications

- Comparaisons visuelles au repos, de face et de profil.
- Test de l'ancienne pose écartée après correction du pantalon.
- Gros plans de la prise et contrôle du bras de plusieurs côtés.
- Vues des phases de marche, saisie, attente et appui.
- Aucun sommet sans poids; sommes des poids normalisées; maximum de quatre influences.
- Fermeture des boucles contrôlée sur les positions du maillage évalué.
- Appuis contrôlés sur la géométrie réelle des semelles et du bout du bâton.
- Relation main/bâton stable dans les clips où la prise est fermée.

Mesures : `validation_v4/validation_finale.json`.
Aperçus : `validation_v4/Maelor_marche_baton.mp4` et `Maelor_prise_baton.mp4`.

La géométrie est allégée, mais aucune mesure de FPS ni validation d'import dans
Godot n'a été effectuée à cette étape. La saisie fournie ne ramasse pas un bâton
couché au sol. Le manteau est animé par os, sans simulation de tissu.

`maelor_prepare.py` contient les fonctions utilisées durant la préparation, dont
des étapes intermédiaires. Ne pas relancer les étapes d'optimisation ou de création
du squelette sur le fichier final : elles sont déjà appliquées.
