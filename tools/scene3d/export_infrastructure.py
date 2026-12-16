"""Export visual railway centerlines and explicitly marked OSM crosswalks.

Run with the same osmium/Shapely environment and pinned Korea extract as
export_osm.py. This is a visual regional layer, not the game routing graph.
"""
import argparse
import gzip
import hashlib
import json
import math
from collections import defaultdict
from pathlib import Path

import osmium
from shapely.geometry import LineString, Point

from export_osm import DAEGU_FACTOR, DESIGN, ROADS, ROOT, SOURCE_SHA, Region, encode, number

OUT = ROOT / 'web/scene3d/infrastructure'
RAILS = {'rail', 'light_rail', 'subway', 'tram'}
CARRIAGEWAYS = set(ROADS) - {'motorway', 'trunk'}
MAX_COMPRESSED = 320_000


def depth(tags):
    try:
        layer = int(tags.get('layer', '0'))
    except (ValueError, TypeError):
        layer = 0
    if (tags.get('tunnel') not in (None, '', 'no') or layer < 0
            or tags.get('location') == 'underground'):
        return 2
    if (tags.get('bridge') not in (None, '', 'no') or layer > 0
            or tags.get('location') in {'elevated', 'overground'}):
        return 1
    # Missing subway depth does not justify drawing visible surface rails.
    if tags.get('railway') == 'subway' and tags.get('location') not in {'surface', 'at_grade'}:
        return 2
    return 0


def marked_crossing(tags):
    if tags.get('highway') != 'crossing' or depth(tags) != 0:
        return False
    markings = tags.get('crossing:markings', '')
    if markings in {'no', 'unmarked'} or tags.get('crossing') == 'unmarked':
        return False
    return (tags.get('crossing') == 'zebra'
            or markings in {'yes', 'zebra', 'zebra:double', 'lines', 'ladder'})


def regions_from(daegu_rail):
    net = json.loads(daegu_rail.read_text())
    data = json.loads((DESIGN / 'stage-difficulty.json').read_text())['maps']
    keyed = {
        frozenset(edge['stations']): [(x * DAEGU_FACTOR, z * DAEGU_FACTOR) for x, z in edge['points']]
        for edge in net['edges']
    }
    return [Region(key, row['network'], keyed if key == 'daegu' else {}) for key, row in data.items()]


def choose_regions(loc, regions):
    if not loc:
        return []
    xs, ys = zip(*loc)
    west, east, south, north = min(xs), max(xs), min(ys), max(ys)
    return [
        r for r in regions
        if (west <= r.bounds[2] and east >= r.bounds[0]
            and south <= r.bounds[3] and north >= r.bounds[1])
    ]


def rail_rows(region, raw, kind):
    line = LineString([region.project(*point) for point in raw]).simplify(0.8)
    if not region.prepared.intersects(line):
        return
    clipped = line if region.prepared.covers(line) else region.coverage.intersection(line)
    for segment in getattr(clipped, 'geoms', (clipped,)):
        if segment.geom_type != 'LineString' or segment.length < 3:
            continue
        points = []
        for x, z in segment.coords:
            q = (round(x, 1), round(z, 1))
            if not points or points[-1] != q:
                points.append(q)
        if len(points) < 2:
            continue
        for i in range(0, len(points) - 1, 95):
            coords = tuple(points[i:i + 96])
            if len(coords) > 1:
                yield (kind, min(coords, tuple(reversed(coords))))


def road_heading(nodes, index, project):
    x, z = project(nodes[index].lon, nodes[index].lat)
    a = nodes[max(0, index - 1)]
    b = nodes[min(len(nodes) - 1, index + 1)]
    if not a.location.valid() or not b.location.valid():
        return None
    ax, az = project(a.lon, a.lat)
    bx, bz = project(b.lon, b.lat)
    dx, dz = bx - ax, bz - az
    if math.hypot(dx, dz) < 1.2:
        return None
    # The crosswalk is bidirectional: normalize opposite way orientations.
    return round(x, 1), round(z, 1), math.atan2(dx, dz) % math.pi


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('extract', type=Path)
    parser.add_argument('--rail', type=Path, default=ROOT / 'assets/maps/daegu/osm/rail-geometry.json')
    parser.add_argument('--out', type=Path, default=OUT)
    args = parser.parse_args()
    with args.extract.open('rb') as src:
        digest = hashlib.file_digest(src, 'md5').hexdigest()
    if digest != SOURCE_SHA:
        raise SystemExit('Pinned Geofabrik extract MD5 mismatch.')
    regions = regions_from(args.rail)
    rail = defaultdict(set)
    cross = defaultdict(lambda: defaultdict(list))
    marked = set()
    inputs = (osmium.FileProcessor(str(args.extract)).with_locations()
              .with_filter(osmium.filter.KeyFilter('railway', 'highway')))
    for entity in inputs:
        tags = entity.tags
        if entity.is_node():
            if marked_crossing(tags) and choose_regions([(entity.lon, entity.lat)], regions):
                marked.add(entity.id)
            continue
        if not entity.is_way() or len(entity.nodes) < 2:
            continue
        rail_type = tags.get('railway', '')
        if rail_type in RAILS and tags.get('area') != 'yes':
            if any(not node.location.valid() for node in entity.nodes):
                continue  # missing vertices must not create a straight fictional rail segment
            route = [(node.lon, node.lat) for node in entity.nodes]
            for region in choose_regions(route, regions):
                rail[region.key].update(rail_rows(region, route, depth(tags)))
        road_type = tags.get('highway', '').removesuffix('_link')
        if road_type not in CARRIAGEWAYS or tags.get('area') == 'yes' or depth(tags) != 0:
            continue
        nodes = entity.nodes
        for i, n in enumerate(nodes):
            if n.ref not in marked or not n.location.valid():
                continue
            width = number(tags.get('width'))
            lanes = number(tags.get('lanes'))
            if width is None:
                suggested = ROADS[road_type][1]
                width = max(suggested, min(36, lanes * 3.1 + 1)) if lanes else suggested
            width = round(min(18, max(3., width)), 1)
            for r in choose_regions([(n.lon, n.lat)], regions):
                pos = road_heading(nodes, i, r.project)
                if pos and r.prepared.covers(Point(*pos[:2])):
                    cross[r.key][n.ref].append((*pos, width))
    args.out.mkdir(parents=True, exist_ok=True)
    for r in regions:
        rows = [[kind, *(p for pair in path for p in pair)]
                for kind, path in sorted(rail[r.key])]
        crossings = []
        for refs in cross[r.key].values():
            x, z, angle, width = refs[0]
            # At non-collinear road forks there's no single trustworthy road yaw.
            if any(abs(math.sin(row[2] - angle)) > 0.45 for row in refs[1:]):
                continue
            crossings.append([x, z, round(angle, 4), width])
        raw = {
            'version': 1, 'region': r.key, 'meters': r.meters,
            'source': 'Geofabrik South Korea 2026-12-11 / OpenStreetMap ODbL',
            'rails': rows, 'crossings': sorted(crossings),
        }
        data = gzip.compress(encode(raw), compresslevel=8, mtime=0)
        if not rows or len(data) > MAX_COMPRESSED:
            raise RuntimeError(f'{r.key}: bad rail pack size ({len(rows)} rows, {len(data)} bytes)')
        (args.out / f'{r.key}.json.gz').write_bytes(data)
        print(r.key, len(rows), len(crossings), len(data), flush=True)


if __name__ == '__main__':
    main()
