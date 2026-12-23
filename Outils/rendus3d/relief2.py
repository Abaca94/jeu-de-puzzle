from relief import *; import tifffile
class Cop(Relief):
    """Copernicus GLO-30 : deux tuiles d'un degré superposées, N45 et N46."""
    def __init__(s, lat, lon):
        s.lat, s.lon, s.R = lat, lon, 6371000 * math.pi / 180
        s.a = np.vstack([tifffile.imread(f'{D}/Copernicus_DSM_COG_10_N{n}_00_E007_00_DEM.tif', key=0) for n in (46, 45)]); s.w = s.a.shape[1]
    def h(s, x, y, order=3):
        lo = s.lon + np.asarray(x, float) / (s.R * math.cos(math.radians(s.lat))); la = s.lat + np.asarray(y, float) / s.R
        return map_coordinates(s.a, [(47 - la) * 3600, (lo - 7) * s.w], order=order, mode='nearest', output=np.float32)
