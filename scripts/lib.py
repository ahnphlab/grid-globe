import os
from pathlib import Path
import pygplates, numpy as np
from PIL import Image, ImageDraw

D = Path(os.environ.get('PLATES_DATA_DIR', Path(__file__).resolve().parent / 'data'))
M19 = D / 'Muller_etal_2019_PlateMotionModel_v2.0_Tectonics'
rotM = pygplates.RotationModel([
    str(M19 / 'Global_250-0Ma_Rotations_2019_v2.rot'),
    str(M19 / 'Global_410-250Ma_Rotations_2019_v2.rot'),
])
rotP = pygplates.RotationModel(str(D / 'PALEOMAP_PlateModel.rot'))
static = pygplates.FeatureCollection(str(M19 / 'StaticGeometries/StaticPolygons/Global_EarthByte_GPlates_PresentDay_StaticPlatePolygons_2019_v1.shp'))
cont = pygplates.FeatureCollection([f for f in static if (f.get_shapefile_attributes() or {}).get('GPGIM_TYPE') in ('gpml:ClosedContinentalBoundary', 'gpml:IslandArc')])
coastM = pygplates.FeatureCollection(str(M19 / 'StaticGeometries/Coastlines/Global_coastlines_2019_v1_low_res.shp'))
NP = pygplates.PointOnSphere(90, 0)
SP = pygplates.PointOnSphere(-90, 0)

def ring_pts(g):
    pts = []; px = None
    for la, lo in g.to_lat_lon_list():
        if px is not None:
            while lo - px > 180: lo -= 360
            while lo - px < -180: lo += 360
        pts.append((lo, la)); px = lo
    lo0 = pts[0][0]; lo1 = pts[-1][0]; d = lo0 - lo1
    while d > 180: d -= 360
    while d < -180: d += 360
    if abs((lo1 + d) - lo0) > 180:
        if g.is_point_in_polygon(NP): pole = 90
        elif g.is_point_in_polygon(SP): pole = -90
        else: return pts
        pts += [(lo1 + d, pole), (lo0, pole)]
    return pts

def raster(fc, rot, t, GW=256, GH=128, SS=4, anchor=0):
    out = []; pygplates.reconstruct(fc, rot, out, t, anchor_plate_id=anchor)
    W, H = GW * SS, GH * SS; im = Image.new('L', (W, H), 0); dr = ImageDraw.Draw(im)
    for r in out:
        g = r.get_reconstructed_geometry()
        if not isinstance(g, pygplates.PolygonOnSphere): continue
        pts = ring_pts(g)
        for off in (-720, -360, 0, 360, 720):
            P = [((lo + off + 180) / 360 * W, (90 - la) / 180 * H) for lo, la in pts]
            dr.polygon(P, fill=255)
    a = np.asarray(im, dtype=np.float32).reshape(GH, SS, GW, SS).mean(axis=(1, 3))
    m = a >= 127
    if m[GH - 4].mean() >= 0.8: m[GH - 3:] = True
    if m[3].mean() >= 0.8: m[:3] = True
    return m

def tile(ms, labels, path, cols=2):
    ims = [Image.fromarray((~m * 255).astype(np.uint8)).resize((512, 256), Image.NEAREST) for m in ms]
    rows = (len(ims) + cols - 1) // cols; b = Image.new('L', (512 * cols, 256 * rows), 255); d = ImageDraw.Draw(b)
    for i, (im, l) in enumerate(zip(ims, labels)):
        b.paste(im, ((i % cols) * 512, (i // cols) * 256))
        d.rectangle([(i % cols) * 512, (i // cols) * 256, (i % cols) * 512 + 511, (i // cols) * 256 + 255], outline=128)
        d.text(((i % cols) * 512 + 6, (i // cols) * 256 + 4), l, fill=0)
    b.save(path)
