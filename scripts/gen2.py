import os, sys, base64, json, time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(Path(__file__).resolve().parent))
from lib import D, rotP, raster, pygplates, np

OUT_PATH = Path(os.environ.get('FRAMES_OUT', ROOT / 'drift' / 'frames.json'))
pp = pygplates.FeatureCollection(str(D / 'PALEOMAP_PlatePolygons.gpmlz'))
crust = pygplates.FeatureCollection([f for f in pp if f.get_valid_time()[0] > 0.5])
coastP = pygplates.FeatureCollection(str(D / 'PALEOMAP_coastlines.gpmlz'))
MAXT = 320; fr = []; T0 = time.time()
enc = lambda m: base64.b64encode(np.packbits(m.astype(np.uint8)).tobytes()).decode()
for t in range(0, MAXT + 1):
    c = raster(coastP, rotP, t); a = raster(crust, rotP, t) | c
    fr.append([enc(a), enc(c)])
    if t % 40 == 0: print(t, round(time.time() - T0), flush=True)
OUT_PATH.parent.mkdir(parents=True, exist_ok=True)
json.dump({'W': 256, 'H': 128, 'max': MAXT, 'frames': fr}, open(OUT_PATH, 'w'), separators=(',', ':'))
