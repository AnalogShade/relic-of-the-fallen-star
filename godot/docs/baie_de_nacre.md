# La baie de Nacre

Cette branche facultative des **Traces des Veilleurs** commence après **L’Écho des Profondeurs**, sur la rive ouest du ruisseau en direction de la mer, ou en arrivant directement à la baie. Elle reste accessible sur les anciennes parties. Les veilleuses et le Gardien de la forêt avancent indépendamment.

## Parcours jouable

1. Depuis le pont de bois, descendre vers le sud sur la rive de la maison de Maëlor. **Les aiguilles de nacre** apparaît dans le journal. Le repère suit la quête sélectionnée et s’efface à proximité de la cible.
2. Libérer le Tourteau de verre près de l’embouchure et la Raie d’éclipse à l’ouest, dans l’ordre voulu. L’aiguille correspondante se replace automatiquement sur l’astrolabe. Le tourteau lève ses pinces avant la fermeture. La raie vise pendant sa montée, plonge en ligne droite puis reste près du sol.
3. Examiner l’astrolabe entre les récifs. Chaque action tourne une aiguille d’un quart de tour. L’or vise le zénith, le bleu les profondeurs. Fermer le dialogue permet de reprendre plus tard. La carte s’allume, les deux créatures retrouvent la mer et **La nuit de la vigie** commence.
4. À l’est de la caverne, prendre l’escalier de pierre des monts de Schiste. Le repère suit les virages. Au sommet de la vigie, lire le registre et emporter la page.
5. Retrouver Maëlor devant la caverne et accepter le sceau après sa dernière réplique. Les deux cadrans permettent alors de voyager dans les deux sens ou de consulter à nouveau leurs souvenirs. Le passage demande d’avoir pied et reste fermé pendant une attaque, une esquive ou juste après un coup reçu.

Le registre établit qu’une seconde lumière suivait la première à onze battements d’intervalle. Maëlor a éteint les feux de la côte avant de descendre dans la forêt. La nature et les intentions de cette lumière restent inconnues.

## Données et récompenses

| Étape | Donnée persistante | XP |
| --- | --- | ---: |
| Tourteau | `nacre_tide.crab` | 55 |
| Raie | `nacre_tide.ray` | 70 |
| Alignement | `nacre_tide.align` | 80 |
| Registre | `watch_signal.summit` | 0 |
| Sceau et passage | `watch_signal.maelor` | 100 |

Le journal conserve les objectifs par identifiant. Les angles en cours sont les drapeaux `story/nacre/gold` et `story/nacre/blue`, comptés en quarts de tour depuis le haut. Le sceau dépend de la fin de la quête, sans occuper de place dans le sac.

## Modèles et exécution

Les sources Blender sont dans `3D MODELS/Baie de nacre/`. Les sauvegardes avant correction sont `Tourteau_003.blend`, `Raie_002.blend` et `Recif_002.blend`. Les versions jouables sont `Tourteau_004.blend`, `Raie_003.blend`, `Astrolabe_001.blend`, `Registre_001.blend`, `Recif_007.blend`, `Recif_Rosace_005.blend` et `Recif_Pourpre_005.blend`.

Le générateur `tools/build_nacre.py` accepte les arguments `crab`, `ray`, `shrine`, `reefs` et `book`. Chaque exécution crée des sources au numéro suivant et remplace les GLB correspondants dans `godot/assets/enemies/nacre`. Avant une nouvelle correction Blender, dupliquer la source au numéro suivant. Conserver les retouches manuelles dans le générateur si elles doivent survivre à une régénération.

Pour reconstruire uniquement les trois récifs, lancer `blender -b --factory-startup --python tools/build_nacre.py -- reefs`. Le module `tools/nacre_reefs.py` fixe les colonies sur la surface des rochers et calcule les ombres de contact dans les couleurs des sommets. Les douze instances partagent un matériau et utilisent les niveaux de détail générés par Godot. Les collisions restent indépendantes du maillage décoratif.

Le tourteau a 36 os et les animations Idle, Scuttle, Snap, Recoil et Collapse. La raie a 25 os et les animations Glide, Gather, Dive, Recoil et Settle. Les corps utilisent une capsule et une sphère. Les gros récifs utilisent des cylindres et les cadrans des boîtes. Les adversaires apparaissent à moins de 56 m du cadran et sont déchargés au-delà de 70 m. Après restauration, les animaux paisibles sont animés uniquement près du rivage et ne participent plus aux collisions.

## Vérification

Depuis la racine du projet, avec la console Godot 4.6.1 dans le chemin de recherche, exécuter `godot --path godot --headless --fixed-fps 60 --script res://tests/test_nacre.gd`. La scène complète est chargée trois fois. Le test crée puis supprime ses propres fichiers de sauvegarde. Les tests complémentaires sont `test_localization.gd`, `test_stream_blooms.gd`, `test_quest_system.gd` et `test_forest_guardian.gd`.
