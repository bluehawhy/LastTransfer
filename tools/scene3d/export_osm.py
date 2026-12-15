"""Bake regional ODbL data packs from a pinned South Korea Geofabrik extract.

python -m pip install osmium==4.4.0 shapely==2.2.0
python tools/scene3d/export_osm.py /path/to/south-korea-261211.osm.pbf
"""
from collections import defaultdict
import argparse
import gzip
import hashlib
import json
import math
from pathlib import Path
import re

import osmium
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import unary_union
from shapely.prepared import prep

ROOT = Path(__file__).resolve().parents[2]
TILE = 640  # projected game meters
BUDGET = 480_000  # max compressed bytes per fetch
DESIGN = ROOT / 'design'
SOURCES = ROOT / 'web/scene3d/osm'
SOURCE_SHA = '45ce055874c6e4d6ffa0b1536fbc355c'
HEIGHT = 1672 * 22528 / 40960
DAEGU_FACTOR = .967699190398124
ROADS = {
    'motorway': (3, 14), 'trunk': (3, 14), 'primary': (3, 13),
    'secondary': (2, 11), 'tertiary': (2, 9), 'residential': (1, 6),
    'unclassified': (1, 6), 'living_street': (1, 5), 'service': (0, 4),
}
APARTMENTS = {'apartments', 'dormitory'}
NON_RES = {'office', 'commercial', 'retail', 'industrial', 'warehouse', 'transportation',
           'train_station', 'hospital', 'school', 'university', 'public', 'civic', 'stadium'}
OUTBUILDINGS = {'no', 'roof', 'shed', 'garage', 'garages', 'carport', 'ruins', 'construction'}


def daegu(lon, lat):
    return ((lon + 180) / 360 * 16384 - 14036) * 2048 * DAEGU_FACTOR, \
        ((1 - math.asinh(math.tan(math.radians(lat))) / math.pi) * 8192 - 6435) * 2048 * DAEGU_FACTOR


def encode(value):
    return json.dumps(value, separators=(',', ':'), ensure_ascii=False).encode()


def number(text):
    # A tagged single real-world value in metres or unitless levels.
    if text and re.fullmatch(r'\d+(?:[.,]\d+)?\s*(?:m)?', text.strip()):
        return float(text.replace('m', '').replace(',', '.').strip())
    return None


def approx_height(tags, code, area):
    h = number(tags.get('height'))
    levels = number(tags.get('building:levels'))
    if h is not None and 2 <= h <= 650:
        return round(h * 2), 2
    if levels is not None and 1 <= levels <= 220:
        return round(min(650, levels * (3.5 if code == 2 else 2.95) + .8) * 2), 1
    if code == 1:
        h = 24 if area < 290 else 37
    elif code == 2:
        h = 9 if area < 660 else 15
    else:
        h = 6 if area < 350 else 11
    return h * 2, 0


class Region:
    def __init__(self, key, name, rail):
        self.key = key
        net = json.loads((DESIGN / name).read_text())
        coords = {i: (s['lon'], s['lat']) for i, s in net['stations'].items()}
        xs, ys = zip(*coords.values())
        west, east, south, north = min(xs), max(xs), min(ys), max(ys)
        self.bounds = west - .013, south - .012, east + .013, north + .012
        if key == 'daegu':
            self.project = daegu
            self.meters = 40960 / 1672 * DAEGU_FACTOR
        else:
            lon0, lat0 = (west + east) / 2, (south + north) / 2
            rate = 111320 * math.cos(math.radians(lat0))
            self.meters = max(1., (east - west) * rate / (1672 * .9),
                              (north - south) * 111320 / (HEIGHT * .84))
            self.project = lambda lon, lat: (836 * self.meters + (lon - lon0) * rate,
                                             HEIGHT / 2 * self.meters - (lat - lat0) * 111320)
        self.points = {k: self.project(*p) for k, p in coords.items()}
        links = []
        seen = set()
        for edge in net['connections']:
            a, b = edge['stations']
            pair = frozenset([a, b])
            if pair in seen:
                continue
            seen.add(pair)
            guide = rail.get(pair)
            links.append(LineString(guide or [self.points[a], self.points[b]]).buffer(205, quad_segs=4))
        # At junctions you can inspect adjacent blocks; along tracks avoid
        # shipping buildings from neighborhoods the game does not use.
        self.coverage = unary_union(links + [Point(p).buffer(440, quad_segs=6) for p in self.points.values()])
        self.prepared = prep(self.coverage)
        self.station_query = prep(unary_union([Point(p).buffer(380, quad_segs=4) for p in self.points.values()]))
        self.parts = defaultdict(lambda: [[], []])
        self.counts = [0, 0, 0, 0, 0]
        self.seen = set()

    def add(self, points, kind, attrs, center):
        x, z = math.floor(center.x / TILE), math.floor(center.y / TILE)
        relative = [round(p - i * TILE) for xy in points for p, i in zip(xy, (x, z))]
        if len(set(zip(relative[::2], relative[1::2]))) < (3 if kind else 2):
            return
        self.parts[x, z][kind].append([*attrs, *relative])
        self.counts[kind] += 1
        if kind:
            self.counts[2] += attrs[0] == 1
            self.counts[3] += attrs[2] > 0
            self.counts[4] += attrs[2] == 2

    def way(self, locations, tags, building, road):
        points = [self.project(*p) for p in locations]
        if building:
            poly = Polygon(points)
            if not poly.is_valid or not self.prepared.intersects(poly):
                return
            # OSM height/levels take precedence. Only material/ornament is fiction.
            code = 1 if building in APARTMENTS else 2 if building in NON_RES else 0
            if poly.area < (45 if code == 1 else 64 if code == 2 else 100):
                return
            if not code and poly.area < 190 and not self.station_query.intersects(poly):
                return
            simplified = poly.simplify(1.25)
            coords = list(simplified.exterior.coords)[:-1]
            if len(coords) > 160:
                coords = list(simplified.simplify(2.8).exterior.coords)[:-1]
            # Duplicate way outlines sometimes occur in regional edits.
            token = frozenset((round(x), round(y)) for x, y in coords)
            if token in self.seen:
                return
            self.seen.add(token)
            h, provenance = approx_height(tags, code, poly.area)
            self.add(coords, 1, [code, h, provenance], simplified.centroid)
        else:
            line = LineString(points).simplify(1.1)
            if line.length < 4 or not self.prepared.intersects(line):
                return
            klass, default = ROADS[road]
            width = number(tags.get('width'))
            lanes = number(tags.get('lanes'))
            if width is None:
                width = max(default, min(36, lanes * 3.1 + 1)) if lanes else default
            width = min(48, max(2.5, width))
            # Clip at the measured corridor and split long ways onto grid owners.
            result = line if self.prepared.covers(line) else self.coverage.intersection(line)
            for segment in (result.geoms if hasattr(result, 'geoms') else (result,)):
                if segment.geom_type != 'LineString':
                    continue
                for a, b in zip(segment.coords, list(segment.coords)[1:]):
                    length = math.dist(a, b)
                    if length <= 1.2:
                        continue
                    count = math.ceil(length / 128)
                    pts = [(a[0]+(b[0]-a[0])*i/count, a[1]+(b[1]-a[1])*i/count) for i in range(count+1)]
                    for p, q in zip(pts, pts[1:]):
                        self.add([p, q], 0, [klass, round(width*2)], Point((p[0]+q[0])/2, (p[1]+q[1])/2))


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('extract', type=Path)
    p.add_argument('--rail', type=Path, default=ROOT/'assets/maps/daegu/osm/rail-geometry.json')
    args = p.parse_args()
    with args.extract.open('rb') as source:
        assert hashlib.file_digest(source, 'md5').hexdigest() == SOURCE_SHA, 'Pinned Geofabrik MD5 mismatch'
    railway = json.loads(args.rail.read_text())
    region_data = json.loads((DESIGN/'stage-difficulty.json').read_text())['maps']
    regions = [Region(key, spec['network'], {
        frozenset(edge['stations']): [(p[0]*DAEGU_FACTOR, p[1]*DAEGU_FACTOR) for p in edge['points']]
        for edge in railway['edges']
    } if key == 'daegu' else {}) for key, spec in region_data.items()]
    S = [r.bounds for r in regions]
    ways = osmium.FileProcessor(str(args.extract)).with_locations().with_filter(
        osmium.filter.EntityFilter(osmium.osm.WAY)).with_filter(osmium.filter.KeyFilter('highway','building'))
    print('Reading verified PBF for', ', '.join(r.key for r in regions), flush=True)
    for w in ways:
        t = w.tags
        building = t.get('building', '')
        is_building = building and building not in OUTBUILDINGS and len(w.nodes) >= 4 and w.is_closed()
        road = t.get('highway','').removesuffix('_link')
        is_road = road in ROADS and t.get('area') != 'yes' and not t.get('tunnel') in ('yes','building_passage')
        if len(w.nodes) < 2 or not (is_building or is_road):
            continue
        n = w.nodes[0]
        if not n.location.valid():
            continue
        lon,lat = n.lon,n.lat
        chosen = [r for r, (a,b,c,d) in zip(regions,S) if a <= lon <= c and b <= lat <= d]
        if not chosen:
            continue
        loc = [(n.lon,n.lat) for n in w.nodes if n.location.valid()]
        if len(loc) < (4 if is_building else 2):
            continue
        for r in chosen:
            r.way(loc,t,building if is_building else None,road)
    SOURCES.mkdir(parents=True,exist_ok=True)
    manifest = {'version': 1, 'source': 'Geofabrik South Korea, 2026-12-11', 'tile': TILE, 'regions': {}}
    for r in regions:
        chunks = {}
        tiles = sorted(r.parts.items(), key=lambda t: (t[0][0]//4,t[0][1]//4,*t[0]))
        files = []
        pack = {}
        pack_bytes = 0
        def flush(pack):
            if not pack: return
            raw = gzip.compress(encode(pack), compresslevel=8, mtime=0)
            if len(raw) > BUDGET:
                raise RuntimeError(f'compressed pack exceeds budget: {r.key} / {len(raw)}')
            path = f'{r.key}-{len(files)}.json.gz'
            (SOURCES/path).write_bytes(raw)
            for key in pack:
                chunks[key] = len(files)
            files.append(path)
        for (x,z), rows in tiles:
            n = len(encode(rows))
            if pack and pack_bytes+n>1_100_000:
                flush(pack)
                pack = {}
                pack_bytes = 0
            pack[f'{x},{z}'] = rows
            pack_bytes += n
        flush(pack)
        manifest['regions'][r.key] = {'meters':r.meters,'files':files,'chunks':chunks,'counts':r.counts}
        print(r.key, r.counts, len(tiles), len(files), flush=True)
    value = encode(manifest)
    with (SOURCES/'index.json').open('wb') as f:
        f.write(value+b'\n')


if __name__ == '__main__':
    main()
