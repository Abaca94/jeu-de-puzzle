# Lieux célèbres en 3D

Ces scripts calculent les six images `dessin-*` et les six croquis `croquis-*` de `Packages/PuzzleKit/Sources/PuzzleUI/Dessins` avec Blender (moteur Cycles).

```sh
python3 -m venv v && v/bin/pip install bpy numpy scipy pillow tifffile imagecodecs
v/bin/python fuji.py 1100 16 fuji.png    # essai : largeur, échantillons, fichier
v/bin/python fuji.py 4096 26 fuji.png    # image finale (environ 15 minutes, 10 Go de mémoire)
```

- `studio.py`, `archi.py` : outils communs (ciel, brume, eau, arbres, terrain, architecture).
- `relief.py` : relief réel, téléchargé depuis les Terrain Tiles (AWS Open Data) dans `dem/`.
- `relief2.py` : relief Copernicus GLO-30 pour le Cervin. Placer dans `dem/` les tuiles `N45_00_E007_00` et `N46_00_E007_00` de `copernicus-dem-30m.s3.amazonaws.com`.
- `ZONE=x0,y0,x1,y1` ne calcule qu'une partie de l'image (de 0 à 1, depuis le bas à gauche).

## Croquis

`croquis.py` trace chaque croquis trait par trait (crayon gris, lavis sépia) à partir du rendu final `F-<scène>.png` et d'un fichier `P-<scène>.exr`, qui donne la profondeur et l'orientation des surfaces. Il faut en plus `pip install opencv-python-headless OpenEXR numba`.

```sh
PASSES=1 v/bin/python fuji.py 4096 1 P-fuji.exr    # profondeur et orientation
v/bin/python croquis.py fuji croquis-fuji.jpg      # environ 20 secondes
```

## Conversion

Les images PNG des rendus sont ensuite converties en JPEG de 4096 × 2731 pixels.
