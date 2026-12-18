<h1 align="center">Relic of the Fallen Star</h1>

<p align="center">
  <strong>Une aventure en 3D à la troisième personne</strong><br>
  Français et anglais · Windows · macOS · Linux
</p>

<p align="center">
  <a href="https://github.com/AnalogShade/relic-of-the-fallen-star/releases/latest"><strong>Télécharger le jeu</strong></a> ·
  <a href="#installation">Installation</a> ·
  <a href="#commandes">Commandes</a> ·
  <a href="#developpement">Développement</a>
</p>

[![Naël déploie l’Onde primordiale face aux araignées de la forêt maléfique](docs/galerie/onde-primordiale.webp)](https://github.com/AnalogShade/relic-of-the-fallen-star/releases/latest)

Une étoile s’est brisée au-dessus de la vallée. Dans la peau de **Naël**, pars sur la piste de ses fragments. Suis le ruisseau jusqu’à la mer, écoute les racines sous tes pas et découvre ce qui veille sur le coffre des profondeurs.

## À découvrir dans la version 0.3.0

| Le marais de la forêt maléfique | Le Colosse de braise |
| :--- | :--- |
| [![Naël traverse la vase entre les fanaux du marais](docs/galerie/marais.webp)](docs/galerie/marais.webp) | [![Le Colosse de braise garde le coffre du sanctuaire](docs/galerie/colosse-de-braise.webp)](docs/galerie/colosse-de-braise.webp) |
| Repère les remous des Mordeuses. D’un îlot à l’autre, rejoins Soline et rallume les fanaux. | Guette le mouvement de son poing, saute par-dessus l’onde de choc et profite du répit pour riposter. |

| La baie de Nacre | Les embuscades de la forêt |
| :--- | :--- |
| [![Astrolabe et récifs de la baie de Nacre](docs/galerie/baie-de-nacre.webp)](docs/galerie/baie-de-nacre.webp) | [![Des bandits quittent leur feu de camp pour poursuivre Naël](docs/galerie/embuscade.webp)](docs/galerie/embuscade.webp) |
| Retrouve les aiguilles de l’astrolabe parmi les récifs. La carte céleste te mènera jusqu’à la vigie. | Un campement tranquille peut s’animer au premier faux pas. Les patrouilles changent de place à chaque partie. |

**Chapitre II · Les battements de la terre.** Une fois *L’Écho des Profondeurs* et *La voix sous l’écorce* terminées, retourne voir le Gardien de la forêt. Trois pulsations t’attendent dans la vallée. À toi de choisir laquelle suivre en premier.

<a id="installation"></a>
## Télécharger et jouer

Ouvre la [dernière version officielle](https://github.com/AnalogShade/relic-of-the-fallen-star/releases/latest) et choisis le fichier de ton système dans **Assets**. Le jeu inclut tout ce qu’il faut pour jouer sans installer Godot ni Git.

| Système | Fichier | Installation |
| --- | --- | --- |
| **Windows 64 bits** | `RelicOfTheFallenStar-Setup-*.exe` | Lance l’installateur, puis ouvre le jeu depuis le menu Démarrer. |
| **macOS · Apple Silicon et Intel** | `*-macOS.dmg` | Ouvre l’image disque et glisse le jeu dans **Applications**. |
| **Linux / SteamOS · x86-64** | `*.AppImage` | Dans les propriétés du fichier, autorise son exécution puis lance-le. |
| **Linux · x86-64 avec installation** | `*-Linux-x86_64.tar.gz` | Extrais l’archive et lance `./install.sh` depuis le dossier extrait. |

Windows peut afficher un avertissement SmartScreen. Sur Mac, la signature est locale et l’application n’est pas notariée. En cas de blocage, vérifie la provenance du fichier et consulte les indications de la [page de publication](https://github.com/AnalogShade/relic-of-the-fallen-star/releases/latest). Le fichier `SHA256SUMS.txt` contient les empreintes des quatre téléchargements.

<a id="commandes"></a>
## Commandes

| Touche | Action |
| --- | --- |
| WASD / ZQSD | Se déplacer |
| Souris / molette | Orienter la caméra et régler la distance |
| Espace | Sauter, sauter une seconde fois ou maintenir pour planer |
| Maj | Courir |
| Clic gauche | Attaquer avec les griffes |
| Q | Déclencher l’Onde primordiale une fois débloquée |
| F | Interagir, ramasser ou cueillir |
| I / J | Ouvrir l’inventaire ou le journal de quêtes |
| Échap | Sauvegarder, changer de langue ou régler les options |

Pour personnaliser les touches, ouvre **Options → Commandes**.

<a id="developpement"></a>
## Développement

<details>
<summary><strong>Ouvrir le projet dans Godot</strong></summary>

1. Installe [Godot 4.6.1](https://godotengine.org/download/archive/4.6.1-stable/) et [Git LFS](https://git-lfs.com/).
2. Clone le dépôt et exécute `git lfs pull` à sa racine.
3. Importe [godot/project.godot](godot/project.godot) et appuie sur **F5** pour accéder au menu principal.

Le [guide du projet Godot](godot/README.md) décrit les scènes, les systèmes de jeu et les vérifications locales.

</details>

<details>
<summary><strong>Publier une version</strong></summary>

Après validation des changements, lance `.\scripts\release.bat` et saisis le numéro souhaité. Le tag `vX.Y.Z` déclenche la [construction des installateurs](.github/workflows/release.yml) et leur publication sur GitHub. Les nouveautés de chaque version figurent dans [docs/releases](docs/releases/).

</details>

Pour [signaler un bogue](https://github.com/AnalogShade/relic-of-the-fallen-star/issues), indique la version du jeu, ton système et les étapes qui reproduisent le problème.

## Licence et crédits

Le jeu est gratuit pour un usage personnel et non commercial. Tu peux le télécharger, y jouer et le modifier pour ton usage privé. Toute exploitation commerciale des éléments protégés du jeu exige une autorisation écrite préalable. Les conditions complètes figurent dans la [licence bilingue](LICENSE).

Les composants sous licence distincte conservent leurs propres conditions, notamment [Godot](https://godotengine.org/license/), [Godot MCP](godot/addons/godot_mcp/LICENSE) et les polices [Cinzel](godot/assets/ui/title/OFL-Cinzel.txt) et [Cinzel Decorative](godot/assets/ui/title/OFL-CinzelDecorative.txt). Pour une autorisation ou un partenariat, communique avec l’équipe sur [luiconumérique.ca](https://luiconumérique.ca).
