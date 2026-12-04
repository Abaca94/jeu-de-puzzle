# Puzzle

Un jeu de puzzle pour Mac et iPad, pensé pour les puzzles difficiles avec beaucoup de pièces (de 100 à 2000).

## Lancer l'app

1. Ouvrir `Puzzle.xcodeproj` avec Xcode 16 ou plus récent.
2. Dans *Signing & Capabilities*, choisir votre équipe (Team) pour la cible **Puzzle**.
3. Choisir la destination **My Mac** ou un iPad (ou un simulateur iPad), puis ⌘R.

## Comment on joue

- **Glisser une pièce** pour la déplacer. Lâchée près d'une voisine bien orientée, elle s'aimante et les deux pièces bougent ensuite ensemble.
- **Glisser sur la table vide** pour se déplacer, **pincer** (trackpad ou iPad) pour zoomer, ou ⌘+ / ⌘− / ⌘0.
- **Clic / tap** sur une pièce pour la tourner d'un quart de tour. Sur Mac, la touche **R** tourne la pièce sous le pointeur (⇧R dans l'autre sens), et les boutons de la barre d'outils tournent la dernière pièce touchée.
- Les pièces commencent tournées au hasard. L'option « Pièces tournées » du menu **Nouveau puzzle** permet de la désactiver pour le puzzle suivant.
- **Le modèle** (l'image complète) s'affiche en haut à droite : clic pour l'agrandir, touche **M** ou bouton de la barre d'outils pour le masquer.
- Menu **Nouveau puzzle** : nombre de pièces, rotation, mélanger à nouveau, ou choisir sa propre image.

## Organisation du code

```
Puzzle/                      L'app (SwiftUI, une seule cible Mac + iPad)
Packages/PuzzleKit/
  Sources/PuzzleCore/        Le modèle, sans interface, testé
    PuzzleCut.swift          Découpe en grille et forme de chaque bord
    EdgeShape.swift          Forme d'un bord (tenon/mortaise) avec variations aléatoires
    PuzzleState.swift        Position des pièces, groupes, aimantation, rotation (Codable)
  Sources/PuzzleUI/          Le plateau
    PuzzleBoardView.swift    Dessin de toutes les pièces dans un Canvas + gestes
    PuzzleGameModel.swift    Lien entre gestes et modèle
    PieceRenderer.swift      Découpe de l'image en une image par pièce
  Tests/PuzzleCoreTests/     Tests unitaires
```

Les tests se lancent avec `swift test --package-path Packages/PuzzleKit`, ou ⌘U sur le schéma `PuzzleKit` dans Xcode.

## Pour la suite

- **Puzzles plus durs** : `PuzzleCut` est la seule chose à remplacer pour des découpes plus variées (pièces irrégulières, formes de tenons plus diverses).
- **Sauvegarde et iCloud** : `PuzzleState` est `Codable`, il suffit de l'enregistrer et de le synchroniser.
