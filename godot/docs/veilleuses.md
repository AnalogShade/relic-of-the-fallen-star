# Les veilleuses de Maëlor

Les deux quêtes sont facultatives. Elles prolongent la purification de la caverne et la relation entre Naël et Maëlor. Elles ne donnent ni relique ni pouvoir.

## Parcours

1. Terminer **L’Écho des Profondeurs**, puis reparler à Maëlor à la sortie de la caverne. Refuser ou fermer sa proposition laisse la quête disponible.
2. Dans **Le réveil des veilleuses**, examiner les fleurs dans l’ordre voulu. Les bleues sont sur la rive est, environ trente pas au nord du pont. Les dorées se trouvent juste au sud du pont, sur la rive ouest. Revenir auprès de Maëlor pour obtenir 45 XP.
3. Lui reparler pour **Une lumière à la fenêtre**. Revenir aux fleurs dorées et chercher une graine au sol. Le journal conserve la graine même si le sac est plein.
4. Devant la maison de Maëlor, choisir le parterre sous la fenêtre ou celui près de la clôture. On peut changer d’avis avant de confirmer. La plantation accorde 35 XP. Les fleurs restent au lieu choisi.

## Sauvegarde et vérification

Les identifiants de quête sont `stream_bloom` et `home_seed`. La sauvegarde enregistre le parterre dans `story/home_seed/bed` avec la valeur `window` ou `fence`. Les anciennes sauvegardes ayant déjà terminé le Premier Écho donnent accès à la première proposition.

Depuis la racine du dépôt, avec Godot 4.6.1 dans le PATH, le test suivant vérifie les interactions dans le monde ouvert, le placement des fleurs, les collisions des racines du ruisseau, le choix du parterre et la restauration de la partie.

```powershell
godot --headless --path godot --script res://tests/test_stream_blooms.gd
```
