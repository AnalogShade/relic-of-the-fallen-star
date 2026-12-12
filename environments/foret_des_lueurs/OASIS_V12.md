# Oasis du nord — version 12

Source éditable : `Foret_des_lueurs12.blend`, scène `Scene`, collection `75 • Nord — oasis des ermites`. Cette version a été enregistrée directement dans la session fournie par l’utilisateur.

Deux rangées de huit tuiles de 64 m prolongent le nord : Blender X=-288..224, Y=168..296. Le monde compte 64 tuiles, sur 512 × 512 m. Les terrains précédents restent conservés ; le nouveau bord reprend les hauteurs de leur maillage sauvegardé.

Le réservoir est centré sur Blender (7,213,5.5), environ 48 × 36 m, dans une cuvette de sable. Il alimente visuellement un trop-plein qui se perd dans les rochers au pied du versant nord. L’eau ressort côté forêt, autour de (6.4,104,0.045), dans le chaos rocheux ajouté à l’extrémité de la rivière. La traversée sous la crête est implicite : aucun tunnel visitable ni simulation hydrologique n’est ajouté.

Treize palmiers originaux (troncs courbés et annelés, palmes et folioles), fougères, blocs de grès, trois refuges rustiques avec auvents, volets, bancs et jarres. Une cabane possède une cheminée, une autre un toit plus sombre, la troisième un séchoir. Les cabanes sont des extérieurs de décor. Le ponton possède pilotis, plateforme et banc ; son support continu sous les planches assure la marche.

Le parcours part du col nord, passe par Godot (34, altitude terrain, -158), (37, altitude terrain, -184), puis (36,6.3,-213). Le ponton mène à (18,6.47,-213). La canne existante permet de pêcher avec F et d’ajouter une truite à l’inventaire. L’équipement s’obtient comme auparavant dans la cabane de la forêt.

## Intégration et retouches

- `godot/assets/environment/world/oasis_du_nord.glb` : terrains et décor avec collisions, regroupés à l’export.
- `godot/scenes/world/oasis_du_nord.tscn` : enveloppe instanciée sous `Sectors/OasisDuNord` dans `open_world.tscn`.
- `open_world.gd` : limites agrandies, matériau d’eau spécifique au lac.
- `world_ground.gdshader` : transition sable, sentiers et rive humide ; `oasis_water.gdshader` : rides irrégulières plus calmes sur le réservoir.
- `stream_fishing.gd` : points de pêche extraits de la géométrie réelle du lac, dédoublonnés.

`expand_oasis_v12.py` contient la construction initiale et `export_all()`. Ne pas relancer `build()` sur le résultat sauvegardé : les finitions (pignons, cheminée, séchoir, support du ponton, assouplissement des abords des cabanes et validation des maillages) sont dans le Blend final. Pour réexporter, charger le module avec `__file__` défini puis appeler `export_all()` depuis la scène `Scene`. Les copies temporaires d’export sont supprimées ; les éléments Blender restent éditables.

Validation : `godot/tests/oasis_validation.tscn`, rapport `oasis_validation_report.json` et captures `oasis_overview.png`, `oasis_pier.png`, `oasis_spring.png`, `oasis_world.png`, `oasis_atmosphere.png`. Le test vérifie la couverture du terrain, les raccords, le support du ponton, le trajet réel du personnage et une pêche complète avec F. Les vues d’inspection retirent temporairement la brume ; la capture `atmosphere` conserve le réglage du jeu.

Résultat : aucun échec, 4 096 rayons sans trou, 951 paires de raccord sans défaut, 33 supports de ponton valides, marche depuis le col et pêche avec ajout du poisson à l’inventaire réussies. Aucun message d’erreur Godot sur la dernière validation.

`godot/tests/oasis_preview.tscn` permet une visite directe sur le ponton, canne équipée pour cette session seulement. Le point de départ de F5 dans le monde principal reste celui de la forêt.
