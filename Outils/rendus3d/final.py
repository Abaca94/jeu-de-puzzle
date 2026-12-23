"""PNG → JPEG livré dans l'app, avec un léger étalonnage."""
import sys; from PIL import Image, ImageEnhance
N=dict(paris='eiffel',taj='tajMahal',cervin='cervin',canyon='grandCanyon',fuji='fuji',mont='montSaintMichel')
for k in sys.argv[2:]:
    a=Image.open(f'F-{k}.png').convert('RGB'); a=ImageEnhance.Color(ImageEnhance.Contrast(a).enhance(1.07)).enhance(1.10); a.save(f'{sys.argv[1]}/dessin-{N[k]}.jpg',quality=90,subsampling=0,optimize=True)
