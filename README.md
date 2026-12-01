# Relic of the Fallen Star

*Relic of the Fallen Star* est un jeu d’aventure fantastique en 3D à la troisième personne. Incarne Nael et remonte la piste des fragments d’une étoile tombée. Explore la Forêt des lueurs, les cavernes et les abords du lac, rencontre les habitants de la vallée et débloque des pouvoirs au fil des quêtes.

![Nael affronte le monstre du lac depuis un ponton](docs/nael-monstre-du-lac.webp)

## Télécharger et jouer

Le jeu est en développement actif. Les versions prêtes à jouer (sans installation de Godot ni de Git) sont disponibles sur la page **[Releases](https://github.com/AnalogShade/relic-of-the-fallen-star/releases/latest)** :

| Système d'exploitation | Format | Installation |
| --- | --- | --- |
| **Windows (64 bits)** | Installateur officiel `RelicOfTheFallenStar-Setup-*.exe` | Télécharge et double-clique sur l'installateur (Menu Démarrer, raccourci Bureau et désinstallateur inclus). |
| **macOS (Apple Silicon & Intel)** | Image disque `RelicOfTheFallenStar-*-macOS.dmg` | Ouvre le `.dmg` et glisse **Relic of the Fallen Star.app** dans **Applications**. |
| **Linux / SteamOS (64 bits)** | `.AppImage` ou `.tar.gz` avec `install.sh` | Double-clique sur l'AppImage (après `chmod +x`) ou extrais le `.tar.gz` et lance `./install.sh`. |

> **Note macOS (premier lancement)** : L'application utilise une signature locale ad hoc (sans notarisation Apple). Si macOS affiche un avertissement, exécute dans **Terminal** :
> ```bash
> xattr -dr com.apple.quarantine "/Applications/Relic of the Fallen Star.app"
> ```
>
> **Note Windows SmartScreen** : Si Windows affiche un avertissement « Windows a protégé votre ordinateur », clique sur **Informations complémentaires** → **Exécuter quand même**.

### Publier une nouvelle version (mainteneurs)

Exécute `.\scripts\release.bat` (ou `.\scripts\release.ps1 0.2.0`) : le script crée et pousse le tag Git `vX.Y.Z`, puis GitHub Actions construit et publie automatiquement les installateurs Windows, macOS et Linux.

### Commandes principales

| Commande | Action |
| --- | --- |
| WASD / ZQSD | Se déplacer selon la position physique des touches |
| Souris / molette | Orienter la caméra / régler sa distance |
| Espace / Maj | Sauter / courir |
| Clic gauche | Attaquer avec les griffes |
| F | Interagir, ramasser ou cueillir |
| I / J | Ouvrir l’inventaire / le journal de quêtes |
| Échap | Ouvrir le menu pause et accéder aux options ou à la sauvegarde |

Le menu **Options → Commandes / Raccourcis clavier** affiche les autres commandes.

## Ouvrir le projet dans Godot

1. Installe [Godot 4.6.1](https://godotengine.org/download/archive/4.6.1-stable/) et [Git LFS](https://git-lfs.com/).
2. Après avoir cloné le dépôt, lance `git lfs pull` à sa racine pour récupérer les ressources.
3. Dans le gestionnaire de projets Godot, importe [godot/project.godot](godot/project.godot). Ouvre le projet, puis appuie sur **F5** pour lancer le menu principal.

Le [guide du projet Godot](godot/README.md) décrit les scènes, les systèmes principaux et les vérifications locales.

## Signaler un bogue

Si tu as accès au dépôt, utilise les [Issues GitHub](https://github.com/AnalogShade/relic-of-the-fallen-star/issues). Indique la version du jeu, ton système d’exploitation, l’endroit où le problème se produit et les étapes pour le reproduire.

## Licence et crédits

Le jeu est gratuit pour un usage personnel et non commercial. Tu peux le télécharger, y jouer et le modifier pour ton usage privé. Toute exploitation commerciale des éléments protégés du jeu exige une autorisation écrite préalable. Les conditions complètes figurent dans la [licence bilingue](LICENSE).

Les composants sous licence distincte conservent leurs propres conditions, notamment [Godot](https://godotengine.org/license/), l’extension [Godot MCP (MIT)](godot/addons/godot_mcp/LICENSE) et les polices [Cinzel](godot/assets/ui/title/OFL-Cinzel.txt) et [Cinzel Decorative](godot/assets/ui/title/OFL-CinzelDecorative.txt) (SIL Open Font License).

Pour une autorisation ou un partenariat, communique avec l’équipe du jeu sur [luiconumérique.ca](https://luiconumérique.ca).
