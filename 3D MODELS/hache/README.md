# Hache du camp — 13 octobre 2026

Source retrouvée : `3D MODELS/camp de bandits/camp de bandit_003_optimise.blend`, objet `Camp_Billot_Hache_Rochers`.
Original conservé ; copie supplémentaire : `camp_backup_avant_hache.blend`.
Version modifiée du camp : `camp_billot_sans_hache.blend`.
Modèle indépendant : `hache_simple.blend`.
Les scripts Python utilisent Blender 5.1 ; Blender 4.4 ne lit pas ce fichier source.

Le maillage source est entièrement connecté. La découpe retire la partie supérieure contenant la hache, bouche les ouvertures avec du bois et supprime les fragments détachés. Le dessus du billot est légèrement abaissé. Le modèle original avec sa hache reste visible avant la première prise. Au ramassage réussi seulement, le maillage du billot est remplacé par la variante sans hache. Au chargement d'une partie où elle a déjà été prise, la variante sans hache apparaît directement. La collision existante est conservée. Le modèle simple est réservé à la main et au projectile ; il est masqué au billot avant la prise.

F : prendre ou récupérer. I : sac, cliquer sur la hache pour équiper/ranger.
Clic gauche : coup de hache (35 PV). Ctrl + clic gauche : lancer (40 PV).
Le lancer vise le réticule central de la caméra, aide légèrement la visée vers le centre d'un ennemi visible proche du réticule (cône d'environ 10 degrés, portée de 25 m) et compense la gravité pour atteindre le point visé. Il décrit un arc, tourne bout sur bout autour d'un axe horizontal perpendiculaire à sa trajectoire et s'arrête à la première collision. Le modèle tourne autour de son centre plutôt qu'autour de la prise en main. Sur un ennemi vivant, la hache suit son déplacement. Sur le sol ou un obstacle, elle reste récupérable. Elle quitte le sac au lancer. Sa scène et sa position sont sauvegardées ; après chargement elle retombe depuis la position enregistrée.

La hache utilise RightHand et suit le squelette, y compris le salto, avec compensation de l'échelle du rig. Aucun nouvel os. La canne à pêche conserve son comportement existant.
Animation de prototype : mouvement de griffe droite pour frapper et lancer ; pas encore de clip dédié ni de fermeture des doigts autour du manche.

Validation : `godot/tests/axe_regression.gd` et captures `godot/tests/axe_camp_before.png`, `axe_equipped.png`. Résultats détaillés : `test_aim.log` (y compris visée et impact réel). Les avertissements de ressources à la fermeture existent aussi dans les tests du monde antérieurs.
Sauvegarde des scripts et de la scène Godot avant modification : `godot/backups/axe_20261013`.
