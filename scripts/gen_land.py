"""Write apple/Shared/land.json: the world's coastlines for the native World Clock map.

Source is Natural Earth 1:110m land (public domain). Flat [lon, lat, lon, lat, ...] rings, one decimal,
without Antarctica, which is below the map's bottom edge.
Run: python3 scripts/gen_land.py
"""
import json, urllib.request
from pathlib import Path

URL = 'https://raw.githubusercontent.com/nvkelso/natural-earth-vector/master/geojson/ne_110m_land.geojson'
rings = []
for f in json.load(urllib.request.urlopen(URL))['features']:
    g = f['geometry']
    for poly in ([g['coordinates']] if g['type'] == 'Polygon' else g['coordinates']):
        if max(p[1] for p in poly[0]) > -60:
            rings.append([round(v, 1) for p in poly[0] for v in p[:2]])
out = Path(__file__).resolve().parent.parent / 'apple/Shared/land.json'
out.write_text(json.dumps(rings, separators=(',', ':')))
print(len(rings), 'rings', out.stat().st_size, 'bytes')
