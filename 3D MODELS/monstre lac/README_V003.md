# Crystalmaw — Monstre Lac V003, préparation Blender

Modèle source : `C:/Users/Utilisateur/Downloads/Meshy_AI_Crystalmaw_Leviathan_1020111606_texture.blend`. Importé dans le fichier de travail `monstre_lac_v003.blend`, via le MCP de la session Blender ouverte. Le téléchargement original reste inchangé. La scène antérieure est sauvegardée dans `monstre_lac_v003_avant_import.blend`; le prototype V002 reste conservé et masqué dans V003.

Après une interruption de la connexion MCP pendant la préparation finale de l'interface, la sauvegarde, le guide embarqué et le dernier rendu ont été finalisés avec l'exécutable Blender local, puis le fichier a été rouvert dans Blender. Le rig, les poids et les animations avaient déjà été créés et sauvegardés via le MCP. Le script de reprise est `finalize_crystalmaw_v003.py`; le journal est `diagnostics/crystalmaw_v003_finalize.log`.

**Mise à jour : cette version remplace maintenant le prototype dans Godot, à la demande de l'utilisateur.** Le `.blend` source reste inchangé par l'export. Modèle de jeu : `godot/assets/enemies/lake_monster/crystalmaw_v003.glb`. Voir `godot/assets/enemies/lake_monster/README_V003.md` pour les réglages et les 27 contrôles réussis. Le lanceur `Voir le monstre du lac.cmd` ouvre l'essai avec la V3.

## Regarder le résultat

- `crystalmaw_v003_demonstration.mp4` : 31,5 secondes, surgissement, préparation et crachat, marche, demi-tour et immersion.
- `crystalmaw_v003_marche.mp4` : cycle de marche sur place pour observer les petites pattes.
- `crystalmaw_v003_apercu.png` : vue texturée avec l'éclairage de présentation.

Dans Blender, **Espace** lit la démonstration complète. Le fichier s'ouvre à l'image 145 pour montrer immédiatement le modèle hors du sol. Revenir à l'image 1 pour regarder le surgissement dès son début. Le sol de studio sert de masque pendant l'immersion; ce n'est pas une simulation d'eau.

Pour isoler un clip : sélectionner `V3 • RIG Crystalmaw`, ouvrir l'éditeur NLA et n'activer qu'une seule piste à la fois. Le rig est placé dans la collection `V3 • Crystalmaw — modèle importé`; le maillage source non déformé y est conservé masqué. Le studio et les guides d'effet sont dans des collections séparées.

| Piste | Images | Durée à 24 i/s |
|---|---|---|
| V3_01_Idle | 1–97 | 4 s |
| V3_02_Emerge | 1–121 | 5 s |
| V3_03_Spit | 1–109 | 4,5 s |
| V3_04_WalkSlow_InPlace | 1–97 | 4 s |
| V3_05_WalkSlow_Forward | 1–193 | 8 s |
| V3_06_ReturnToLake | 1–289 | 12 s |
| V3_07_Demo_Complete | 1–757 | 31,5 s |

## Rig et marche

26 os : racine, bassin, colonne et poitrine, tête, mâchoire, gorge, trois segments de queue, les deux grands membres avant et les deux petites pattes arrière. Les contrôles `CTRL_foot.L/R` pilotent les pattes en cinématique inverse; `CTRL_knee.L/R` orientent les genoux. Les grands bras servent à l'équilibre dans cette première marche; ils ne sont pas traités comme des pieds en appui.

La marche est lourde et lente : environ **0,45 m/s**, avec des appuis alternés, une petite levée des pattes, du balancement des bras et une queue qui accompagne le mouvement. Le clip avec déplacement avance de 3,6 m en 8 secondes. La version sur place permet de prévoir ensuite un déplacement géré par le moteur du jeu.

Le maillage n'est pas remeshingé : **7 973 sommets, 15 741 triangles**, UV d'origine conservés. Trois images de texture 2048 × 2048 sont empaquetées dans le `.blend`. Le modèle a été agrandi uniformément à environ 26 m de longueur pour conserver son caractère colossal. Avant du modèle : -Y Blender; sol : Z = 0.

La pondération automatique a été complétée sur les sommets oubliés puis corrigée localement sur le visage et la main asymétrique. Tous les sommets ont des poids normalisés, avec quatre influences au maximum. Contrôle dans `validation_crystalmaw_v003.json` : 35 poses réparties sur les sept clips, coordonnées finies, topologie et UV conservés. Les semelles restent approximativement à 0,03–0,05 m pendant les appuis testés; elles montent pendant les phases de pas.

## Attaque et démonstration

La tête, la mâchoire et la gorge préparent le tir, puis produisent un mouvement de recul. Le départ du projectile est à l'image **57** du clip d'attaque, soit à l'image **225** de la démonstration complète. `V3 • Muzzle — départ du tir` suit la tête. La collection `V3 • FX aperçu du tir — hors modèle` ajoute une charge lumineuse et un projectile de démonstration; ses pilotes répondent à la charge de la gorge et n'affichent pas de tir pendant la marche.

Ces effets servent à juger la synchronisation dans Blender. Il n'y a pas d'IA, de collision de projectile, de sons ou d'éclaboussures de jeu dans ce fichier.

## Comportement envisagé pour la suite

La proposition de l'utilisateur est cohérente : le monstre émerge à l'approche du lac, avance lentement vers Naël, s'arrête ou prépare ses tirs, puis fait demi-tour et retourne à l'eau lorsque Naël s'éloigne suffisamment. Une poursuite limitée aux abords du lac permettra de conserver l'identité aquatique du monstre et de laisser au joueur une retraite lisible.

La séquence de retour reste disponible dans Blender à des fins d'évaluation. Depuis l'autorisation d'intégration suivante, Godot gère aussi le retour réel au point d'origine : marche vers le lac, arrêt des tirs et immersion. Le relief des berges et les appuis resteront à affiner. Le verrou de progression « caverne → boule de feu → victoire » est conservé dans le jeu.

Ce rig est une première préparation animable, pas un rig de production définitif : les tissus autour des épaules, de la mâchoire et des petites pattes pourront encore être affinés. Les contraintes IK et les pilotes d'aperçu devront être cuits ou remplacés avant un éventuel export.

`rig_crystalmaw_v003.py` conserve les étapes techniques de création et de validation. C'est un script de travail pour la scène préparée, pas un bouton à relancer sur le fichier final : il créerait un autre rig et d'autres clips. Les ajustements manuels de poids du fichier sauvegardé font foi.
