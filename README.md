# Puzzle

Un jeu de puzzle pour Mac et iPad, pensé pour les puzzles difficiles avec beaucoup de pièces (de 100 à 2000).

## Lancer l'app

1. Ouvrir `Puzzle.xcodeproj` avec Xcode 16 ou plus récent.
2. Dans *Signing & Capabilities*, choisir votre équipe (Team) pour la cible **Puzzle**.
3. Choisir la destination **My Mac** ou un iPad (ou un simulateur iPad), puis ⌘R.

## Comment on joue

- Au départ, les pièces sont **mélangées tout autour** d'un centre laissé libre (cadre en pointillés) : c'est là qu'on monte le puzzle.
- **Glisser une pièce** pour la déplacer. Lâchée près d'une voisine bien orientée, elle s'aimante et les deux pièces bougent ensuite ensemble.
- **Glisser sur la table vide** pour se déplacer, **pincer** (trackpad ou iPad) pour zoomer, ou ⌘+ / ⌘− / ⌘0.
- **Clic / tap** sur une pièce pour la tourner d'un quart de tour. Sur Mac, la touche **R** tourne la pièce sous le pointeur (⇧R dans l'autre sens), et les boutons de la barre d'outils tournent la dernière pièce touchée.
- Les pièces commencent tournées au hasard. L'option « Pièces tournées » du menu **Nouveau puzzle** permet de la désactiver pour le puzzle suivant.
- **Le modèle** (l'image complète) s'affiche en haut à droite : clic pour l'agrandir, touche **M** ou bouton de la barre d'outils pour le masquer.

### Ranger et classer les pièces

- Bouton **Ranger** de la barre d'outils, ou menu **Pièces** de la barre de menus du Mac (⌘1 bords, ⌘2 couleurs, ⌘3 étaler, ⌘L aligner la sélection) : les pièces libres sont rangées dans des **bacs** étiquetés, sous la table, sans être tournées ni assemblées.
  - *Séparer les bords* : un bac « Coins et bords » (coins en premier) et un bac « Intérieur ».
  - *Classer par couleur* : les bords à part, puis un bac par couleur dominante (rouges, bleus, verts, clairs, sombres…), les teintes proches côte à côte.
  - *Étaler sans trier* : toutes les pièces libres en rangées, sans chevauchement.
  - *Annuler le rangement* remet les pièces où elles étaient (tant qu'aucune pièce n'a bougé depuis), *Effacer les bacs* retire les étiquettes.
- **Rangement manuel** : *Nouveau bac* (⌘B) pose un bac vide au milieu de l'écran. Une pièce lâchée dans un bac s'y range toute seule, à la place libre la plus proche (le bac s'agrandit quand il est plein). On déplace un bac, avec ses pièces, en le tenant par sa bande de titre. Un clic sur le titre le sélectionne pour le *renommer* ou le *supprimer* (menu Ranger ou Pièces ; les pièces restent sur la table). Les rangements automatiques laissent tes bacs et leurs pièces en place.
- **Afficher** (menu Ranger, ou touche **E**) : bords seulement ou intérieur seulement. Les autres pièces libres sont estompées et ne gênent plus la prise.
- **Sélection multiple** : bouton **Sélectionner** (touche **S**) puis glisser sur la table pour entourer des pièces, ou toucher une pièce pour l'ajouter. Sur Mac, **⇧-glisser** et **⇧-clic** font la même chose sans changer de mode. Glisser une pièce sélectionnée déplace toute la sélection ; *Aligner* la range en rangées sur place ; **Échap** désélectionne.
- Menu **Nouveau puzzle** : nombre de pièces, rotation, mélanger à nouveau, et le choix de l'image :
  - **Galerie d'images** : des tableaux du domaine public du Metropolitan Museum of Art (Monet, Van Gogh, Hokusai, Bruegel ; licence CC0, téléchargés au premier choix puis gardés sur l'appareil) et sept images dessinées par l'app, difficiles exprès et disponibles hors ligne (nébuleuse, ciel nuageux, pleine mer, forêt de sapins, mosaïque, confettis, dégradé), avec leur difficulté en étoiles ;
  - **Choisir dans Photos** : directement dans la photothèque, sur Mac comme sur iPad ;
  - **Choisir un fichier image** : n'importe quelle image du Finder ou de l'app Fichiers.

### Sauvegarde, reprise et chrono

- La partie se **sauvegarde toute seule** deux secondes après chaque geste, et aussitôt quand on quitte l'app ou qu'elle passe en arrière-plan : position et rotation de chaque pièce, groupes déjà assemblés, bacs, image et chrono.
- Au lancement, l'app **reprend la dernière partie non terminée**. Le menu **Nouveau puzzle › Mes parties…** (⌘O sur Mac, aussi dans le menu Fichier) liste toutes les parties avec leur aperçu, leur avancement et leur temps, pour en reprendre une ou en supprimer.
- Le **chrono** s'affiche à côté de l'avancement. Il ne compte que le temps de jeu : il s'arrête tout seul après deux minutes sans toucher à rien, quand l'app est en arrière-plan, et quand le puzzle est fini.

#### Continuer une partie sur l'autre appareil (AirDrop)

1. Sur l'appareil où on a joué : menu **Nouveau puzzle › Envoyer cette partie…** (ou le bouton flèche ↑ d'une partie dans **Mes parties**), puis **AirDrop** et choisir l'autre appareil.
2. Sur l'iPad, AirDrop propose d'enregistrer le fichier dans l'app **Fichiers** ; sur le Mac, il arrive dans **Téléchargements**.
3. Dans l'app sur l'autre appareil : **Mes parties › Ouvrir une partie reçue…** (⇧⌘O sur Mac) et choisir le fichier `.puzzle`. La partie s'ouvre telle qu'elle était, chrono compris.

Si l'appareil a déjà cette partie, c'est la version jouée le plus récemment qui est gardée : renvoyer un vieux fichier n'efface pas les progrès. On peut aussi passer par l'app Fichiers (iCloud Drive), Messages ou Mail au lieu d'AirDrop.

#### Synchro automatique par iCloud (compte développeur payant seulement)

Apple ne permet pas iCloud avec l'équipe gratuite « Personal Team ». Avec un compte Apple Developer payant : cible **Puzzle › Signing & Capabilities › + Capability › iCloud**, cocher **iCloud Documents** et ajouter un conteneur (bouton **+**, nom proposé). L'app enregistre alors les parties dans iCloud toute seule, sans rien changer d'autre.

## Organisation du code

```
Puzzle/                      L'app (SwiftUI, une seule cible Mac + iPad)
Packages/PuzzleKit/
  Sources/PuzzleCore/        Le modèle, sans interface, testé
    PuzzleCut.swift          Découpe en grille et forme de chaque bord
    EdgeShape.swift          Forme d'un bord (tenon/mortaise) avec variations aléatoires
    PuzzleState.swift        Position des pièces, groupes, aimantation, rotation (Codable)
    PieceSorting.swift       Bords, bacs de rangement, alignement, filtre d'affichage
    PieceColor.swift         Couleur dominante d'une pièce et familles de couleurs
    SavedGame.swift          Chrono, parties enregistrées (fichiers locaux ou iCloud), fichier d'envoi
  Sources/PuzzleUI/          Le plateau
    PuzzleBoardView.swift    Dessin de toutes les pièces dans un Canvas + gestes
    PuzzleGameModel.swift    Lien entre gestes et modèle
    PieceRenderer.swift      Découpe de l'image en une image par pièce
  Tests/PuzzleCoreTests/     Tests unitaires
```

Les tests se lancent avec `swift test --package-path Packages/PuzzleKit`, ou ⌘U sur le schéma `PuzzleKit` dans Xcode.

## Pour la suite

- **Puzzles plus durs** : `PuzzleCut` est la seule chose à remplacer pour des découpes plus variées (pièces irrégulières, formes de tenons plus diverses).
