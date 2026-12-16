#!/usr/bin/env python3
"""Offline geodata exporter. Source terms, exact snapshots and commands: web/scene3d/pilot/README.md."""
import argparse
from collections import Counter
import csv
import gzip
import hashlib
import io
import json
import math
from pathlib import Path
import re
import sys

import osmium
from shapely.geometry import LineString, Point, Polygon, shape
from shapely.geometry.polygon import orient
from shapely.validation import make_valid
from shapely.ops import transform

LON, LAT = 128.5934097, 35.8655108  # design/daegu-stations.json, 반월당
RADIUS = 500.0
R = 6378137.0
K = R * math.cos(math.radians(LAT))
OSM_URL = 'https://download.geofabrik.de/asia/south-korea/south-korea-261211.osm.pbf'
OSM_MD5 = '45ce055874c6e4d6ffa0b1536fbc355c'
OV_DATA_SHA = '4f9f786ec79f7f7c86b053ecc892d694101122d7a781ea1808fd125cb16c095b'
OV_RELEASE = '2026-11-18.0'
OV_SHARD = ('https://overturemapswestus2.blob.core.windows.net/release/' + OV_RELEASE +
            '/theme=buildings/type=building/part-00497-a96e1b30-8259-53eb-9460-c1c0e48be835-c000.zstd.parquet')
EXIT_SHA = 'fc7f3c5a1f6194b5bd1cde68e43ad5bc2c8ffb19a46901b3dcac3ef3e4c73eea'
HYUNDAI = 'https://e-hyundai.com/newPortal/DP/WC/WC000000_V.do?branchCd=B00146000&n=2'
HYUNDAI_FLOORS = 'https://e-hyundai.com/newPortal/DP/FG/FG000000_V.do?branchCd=B00146000'
BOUNDARY = Point(0, 0).buffer(RADIUS, quad_segs=96)
WIDTH = {
    'motorway': 18, 'trunk': 15, 'primary': 13, 'secondary': 10, 'tertiary': 8,
    'motorway_link': 7, 'trunk_link': 6, 'primary_link': 6, 'secondary_link': 6,
    'tertiary_link': 5, 'residential': 5.5, 'unclassified': 5, 'living_street': 4,
    'service': 3.4, 'pedestrian': 3.5, 'footway': 1.8, 'path': 1.5, 'steps': 2.0,
    'cycleway': 2, 'track': 2.4, 'corridor': 1.8,
}
def mercator_y(lat):
    return math.asinh(math.tan(math.radians(lat)))


BASE_Y = mercator_y(LAT)


def project(lon, lat):
    return K * math.radians(lon - LON), K * (mercator_y(lat) - BASE_Y)


def xyz(lon, lat):
    return [
        ((lon + 180) / 360 * 16384 - 14036) * 2048 / (40960 / 1672),
        ((1 - mercator_y(lat) / math.pi) / 2 * 16384 - 6435) * 2048 / (40960 / 1672),
    ]


def nearby(lon, lat):
    return abs(lon - LON) < .015 and abs(lat - LAT) < .012


def any_intersects_box(coords):
    a = [x[0] for x in coords]
    b = [x[1] for x in coords]
    return (a and min(a) < LON + .009 and max(a) > LON - .009
            and min(b) < LAT + .007 and max(b) > LAT - .007)


def encode(points):
    return [[round(a, 2), round(b, 2)] for a, b in points]


def parts(geometry, klass):
    if geometry.is_empty:
        return
    if isinstance(geometry, klass):
        yield geometry
    elif hasattr(geometry, 'geoms'):
        for item in geometry.geoms:
            yield from parts(item, klass)


def reading_number(raw, *, minimum=.1, maximum=400):
    val = re.fullmatch(r'(\d+(?:\.\d+)?)\s*(?:m)?', (raw or '').strip())
    if val:
        out = float(val.group(1))
        if minimum <= out <= maximum:
            return out
    return None


def domain_text(tags, key):
    return (tags.get(key) or '').strip()


def is_open(tags):
    return (domain_text(tags, 'tunnel') in ('', 'no')
            and domain_text(tags, 'covered') in ('', 'no')
            and not domain_text(tags, 'layer').startswith('-')
            and not domain_text(tags, 'level').startswith('-')
            and domain_text(tags, 'location') not in ('underground', 'indoor')
            and domain_text(tags, 'indoor') in ('', 'no'))


def coords(nodes):
    return [(n.lon, n.lat) for n in nodes if n.location.valid()]


def road_width(tags, cls, lanes):
    direct = reading_number(tags.get('width'), minimum=.5, maximum=50)
    if direct is not None:
        return direct, 'osm-width'
    if lanes:
        return lanes * (3.25 if cls in ('motorway', 'trunk', 'primary') else 2.85), 'lanes-estimate'
    return WIDTH[cls], 'class-estimate'


def use_tag(tags):
    explicit = domain_text(tags, 'building:use')
    if explicit and explicit != 'yes':
        return explicit
    typ = domain_text(tags, 'building')
    if typ and typ != 'yes':
        return typ
    if domain_text(tags, 'shop') not in ('', 'no', 'vacant'):
        return 'retail'
    return 'unknown'


def implied_height(id, kind, area, tags, source):
    exact = reading_number(tags.get('height'), minimum=1.5, maximum=300)
    levels = reading_number(tags.get('building:levels'), minimum=1, maximum=70)
    if exact is not None:
        h, source = exact, 'osm-height' if source == 'osm' else 'dataset-height'
    elif levels is not None:
        h, source = levels * (3.3 if kind in ('retail', 'commercial', 'office', 'hotel') else 3.0), 'levels-estimate'
    else:
        if kind in ('garage', 'garages', 'shed', 'roof', 'kiosk'):
            h = 3.2
        elif kind in ('house', 'detached', 'terrace'):
            h = 6 if area > 70 else 3.2
        elif kind in ('warehouse', 'industrial'):
            h = 6.5
        elif kind == 'apartments':
            h = 9.5 + min(math.sqrt(area) / 4, 12)
        else:
            h = (3.6 if area < 25 else 6.0 if area < 85 else
                 8.5 if area < 280 else 12.0 if area < 800 else 17.5)
        h += (int(hashlib.sha256(id.encode()).hexdigest()[:4], 16) % 11 - 5) * .10
        source = 'estimated'
    return round(h, 2), source, levels


def add_polygon(out, geometry, *, id, source, tags, details):
    # Keep real geometry/courtyards. Never fill gaps with synthetic parcels.
    clipped = make_valid(geometry).intersection(BOUNDARY)
    multi = list(parts(clipped, Polygon))
    for i, part in enumerate(multi):
        p = orient(part.simplify(.13, preserve_topology=True), sign=1)
        if p.area < 6:
            continue
        kind = use_tag(tags)
        h, height_source, levels = implied_height(id, kind, geometry.area, tags, details.get('heightAttribution', source))
        if details.get('levelsSource') == 'hyundai-floors' and height_source == 'levels-estimate':
            h = round(levels * details['floorToFloorAssumptionM'], 2)
        row = {
            'id': id if len(multi) == 1 else f'{id}:{i}',
            'source': source,
            'rings': [encode(p.exterior.coords), *[encode(r.coords) for r in p.interiors]],
            'h': h,
            'heightSource': height_source,
            'use': kind,
            **details,
            'centroidInRadius': geometry.centroid.distance(Point(0, 0)) <= RADIUS,
        }
        name = domain_text(tags, 'name:ko') or domain_text(tags, 'name')
        if name:
            row['name'] = name
        if levels is not None:
            row['levels'] = levels
        base = reading_number(tags.get('min_height'), minimum=.1, maximum=300)
        if base is not None and base < h:
            row['startM'] = base
        out.append(row)


class OSM:
    def __init__(self, building_ids):
        self.roads, self.signals, self.crossings, self.exits = ([] for _ in range(4))
        self.building_ids = building_ids
        self.attributes = {}

    def read(self, source):
        detector = osmium.filter.KeyFilter('highway', 'railway', 'public_transport', 'building', 'building:levels', 'height')
        for item in osmium.FileProcessor(source).with_locations('flex_mem').with_filter(detector):
            if item.is_node():
                self.node(item)
            elif item.is_way():
                self.way(item)
            elif item.is_relation() and f'r{item.id}' in self.building_ids:
                self.attributes[f'r{item.id}'] = self.building_attributes(item.tags)

    @staticmethod
    def building_attributes(tags):
        keys = ('building', 'building:levels', 'building:use', 'height', 'min_height', 'name', 'name:ko',
                'roof:shape', 'building:material', 'wheelchair', 'shop')
        return {k: tags.get(k) for k in keys if tags.get(k)}

    def node(self, node):
        if not node.tags or not node.location.valid() or not nearby(node.lon, node.lat):
            return
        xy = project(node.lon, node.lat)
        if not BOUNDARY.covers(Point(xy)):
            return
        t = node.tags
        label = domain_text(t, 'highway')
        crossing = domain_text(t, 'crossing')
        marking = domain_text(t, 'crossing:markings')
        id = f'osm-n{node.id}'
        p = encode([xy])[0]
        if label == 'traffic_signals':
            self.signals.append({'id': id, 'p': p, 'kind': 'traffic-signal', 'source': 'osm'})
        if label == 'crossing' and crossing != 'no':
            kind = 'signalized' if crossing in ('traffic_signals', 'pelican', 'toucan') else 'unspecified'
            if kind == 'unspecified' and (crossing in ('zebra', 'marked') or marking not in ('', 'no')):
                kind = 'marked'
            if kind == 'unspecified' and (crossing == 'unmarked' or marking == 'no'):
                kind = 'unmarked'
            self.crossings.append({'id': id, 'p': p, 'kind': kind, 'source': 'osm',
                                   **({'marking': marking} if marking else {})})
        ref = domain_text(t, 'ref') or domain_text(t, 'local_ref')
        is_exit = t.get('railway') == 'subway_entrance' or t.get('public_transport') == 'entrance'
        description = domain_text(t, 'description:ko') or domain_text(t, 'description')
        if '중앙로역' in description:
            return
        # Nearby stations are outside this 500m disc. Still require a mapped address/identifier
        # and prefer explicit naming when there isn't a simple exit number.
        if is_exit and (re.fullmatch(r'\d+[A-Za-z]?', ref) or '반월당' in domain_text(t, 'name')):
            row = {'id': id, 'ref': ref, 'p': p, 'source': 'osm', 'kind': 'subway-entrance'}
            heading = reading_number(t.get('direction'), minimum=0, maximum=360)
            if heading is not None:
                row['heading'] = math.radians(heading)
            if t.get('entrance') in ('staircase', 'building'):
                row['form'] = t.get('entrance')
            self.exits.append(row)

    def way(self, way):
        tags = way.tags
        if f'w{way.id}' in self.building_ids:
            self.attributes[f'w{way.id}'] = self.building_attributes(tags)
        cls = domain_text(tags, 'highway')
        if cls not in WIDTH or not is_open(tags):
            return
        raw = coords(way.nodes)
        if len(raw) < 2 or not any_intersects_box(raw):
            return
        lines = list(parts(LineString([project(*p) for p in raw]).intersection(BOUNDARY), LineString))
        lanes = reading_number(tags.get('lanes'), minimum=1, maximum=16)
        lanes_f = reading_number(tags.get('lanes:forward'), minimum=1, maximum=16)
        lanes_b = reading_number(tags.get('lanes:backward'), minimum=1, maximum=16)
        width, width_source = road_width(tags, cls, lanes or ((lanes_f or 0) + (lanes_b or 0)))
        way_dir = {'yes': 1, 'true': 1, '1': 1, '-1': -1, 'reverse': -1, 'no': 0}.get(tags.get('oneway'))
        for i, line in enumerate(lines):
            if line.length < .7:
                continue
            row = {'id': f'osm-w{way.id}:{i}', 'pts': encode(line.simplify(.10).coords),
                   'class': cls, 'source': 'osm', 'width': round(width, 2), 'widthSource': width_source,
                   'lanes': lanes, 'lanesF': lanes_f, 'lanesB': lanes_b, 'oneway': way_dir}
            for k, key in [('name', 'name'), ('bridge', 'bridge'), ('surface', 'surface'),
                           ('bridgeLayer', 'layer'), ('footway', 'footway')]:
                item = domain_text(tags, key)
                if item:
                    row[k] = item
            self.roads.append(row)

def csv_rows(path):
    raw = Path(path).read_bytes()
    for enc in ['utf-8-sig', 'cp949']:
        try:
            return list(csv.DictReader(io.StringIO(raw.decode(enc))))
        except UnicodeDecodeError:
            pass
    raise ValueError(f'unsupported public CSV encoding: {path}')


def official_exits(path):
    rows = csv_rows(path)
    required = {'호선번호', '역사명', '출구번호', '위도', '경도'}
    if not rows or not required.issubset(rows[0]):
        raise ValueError('expected 15162006 line 2 escalator schema')
    out = []
    for row in rows:
        if re.sub(r'역$', '', row['역사명'].strip()) != '반월당' or row['호선번호'].strip() not in ('2', '2호선'):
            continue
        ref = re.sub(r'\s*(?:번\s*)?(?:출구)?\s*$', '', row['출구번호'].strip())
        xy = project(float(row['경도']), float(row['위도']))
        if BOUNDARY.covers(Point(xy)):
            out.append({'id': f'dtc-2-ban-{ref}-{len(out)}', 'ref': ref, 'p': encode([xy])[0],
                        'source': 'dtc-15162006', 'kind': 'escalator-location'})
    return out


def merge_exits(mapped, official):
    # One Banwoldang entrance per numbered ref, not the nearby Junangno Exit 1.
    # If a duplicate OSM ref enters the circle, retain the one nearest the subject station.
    mapped = sorted(mapped, key=lambda row: (math.hypot(*row['p']), row['id']))
    seen = set()
    out = []
    for row in mapped:
        if row['ref'] and row['ref'] in seen:
            continue
        seen.add(row['ref'])
        out.append(dict(row))
    for coord in official:
        matching = [item for item in out if item['ref'] == coord['ref'] and item['source'] == 'osm']
        closest = min(matching, key=lambda x: math.dist(x['p'], coord['p'])) if matching else None
        if closest and math.dist(closest['p'], coord['p']) <= 30:
            out.remove(closest)
            entrance = {k: closest[k] for k in ['id', 'p', 'source', 'form', 'heading'] if k in closest}
            out.append({**coord, 'entrance': entrance})
        else:
            out.append(coord)
    for item in out:
        if item['ref'] == '18':
            item['landmark'] = '더현대 대구'
            item['usesAsPassage'] = True
            item['connectionSource'] = 'hyundai-access'
    return out


def feature_osm_record(props):
    for src in props.get('sources') or []:
        if src.get('dataset') == 'OpenStreetMap':
            return (src.get('record_id') or '').split('@', 1)[0]
    return ''


def overture_buildings(features, osm):
    rows = []
    atlas_count = 0
    unique = set()
    for feature in features:
        props = feature['properties']
        if props.get('is_underground') or not feature.get('geometry') or not props.get('id'):
            continue
        record = feature_osm_record(props)
        id = props['id']
        if id in unique or (record and record in unique):
            continue
        known = osm.attributes.get(record, {})
        dims = {k: v for k, v in (
            ('building', props.get('class') or props.get('subtype')),
            ('height', props.get('height')), ('building:levels', props.get('num_floors')),
            ('name', props.get('name')),
        ) if v is not None}
        dims.update(known)
        dims = {k: str(v) for k, v in dims.items()}
        geometry = make_valid(transform(project, shape(feature['geometry'])))
        if not geometry.intersects(BOUNDARY):
            continue
        atlas_count += 1
        unique.add(id)
        if record:
            unique.add(record)
        upstream = (props.get('sources') or [{}])[0]
        dataset = upstream.get('dataset') or 'unspecified'
        source_tags = {
            'sourceDataset': dataset,
            'upstreamLicense': upstream.get('license') or 'unknown',
            **({'osmRecord': record} if record else {}),
            **({'heightAttribution': 'osm'} if 'height' in known else {}),
            **({'levelsSource': 'osm' if 'building:levels' in known else 'overture'}
               if reading_number(dims.get('building:levels'), minimum=1, maximum=70) else {}),
        }
        if known.get('building:material'):
            source_tags['facadeMaterial'] = known['building:material']
            source_tags['facadeSource'] = 'osm'
        if known.get('roof:shape'):
            source_tags['roofShape'] = known['roof:shape']
            source_tags['roofSource'] = 'osm'
        if id == '1902bde0-14bb-4048-97bd-68c467557248':
            source_tags['landmark'] = '더현대 대구'
            source_tags['publicFloors'] = 9
            # Store guide says 1F–9F; 4.2m per floor is a visual estimate, not surveyed.
            source_tags['levelsSource'] = 'hyundai-floors'
            source_tags['floorToFloorAssumptionM'] = 4.2
            dims['building:levels'] = '9'
        add_polygon(rows, geometry, id=f'ov-{id}', source='overture', tags=dims, details=source_tags)
    return rows, atlas_count


def digest(path, algorithm='sha256'):
    with Path(path).open('rb') as f:
        return hashlib.file_digest(f, algorithm).hexdigest()


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--osm', required=True)
    p.add_argument('--exit-csv', required=True)
    p.add_argument('--overture', required=True)
    p.add_argument('--output', default='web/scene3d/pilot/banwoldang.json.gz')
    a = p.parse_args()
    if digest(a.osm, 'md5') != OSM_MD5:
        p.error('expected the pinned Geofabrik snapshot 2026-12-11 (see README)')
    if digest(a.overture) != OV_DATA_SHA:
        p.error('expected the pinned Overture 2026-11-18.0 Banwoldang bbox extract (see README)')
    if digest(a.exit_csv) != EXIT_SHA:
        p.error('expected the pinned official Daegu Metro CSV (see README)')
    features = json.loads(Path(a.overture).read_text())['features']
    osm = OSM({feature_osm_record(f['properties']) for f in features} - {''})
    osm.read(a.osm)
    building, atlas_count = overture_buildings(features, osm)
    official = official_exits(a.exit_csv)
    sources = {
        'osm': {'url': OSM_URL, 'metadata': 'https://download.geofabrik.de/asia/south-korea.html',
                'attribution': '© OpenStreetMap contributors', 'date': '2026-12-11',
                'license': 'ODbL-1.0', 'licenseUrl': 'https://www.openstreetmap.org/copyright',
                'md5': OSM_MD5},
        'overture': {'url': OV_SHARD, 'metadata': 'https://docs.overturemaps.org/attribution/',
                     'attribution': 'Overture Maps Foundation · © OpenStreetMap contributors · Qian Shi et al.',
                     'date': OV_RELEASE, 'license': 'ODbL-1.0',
                     'licenseUrl': 'https://opendatacommons.org/licenses/odbl/1-0/',
                     'upstream': {'eastAsiaRoofprint': 'https://doi.org/10.5281/zenodo.8174931'},
                     'etag': '0x8DF4597A843A058', 'bboxExtractSha256': OV_DATA_SHA,
                     'scope': 'Source-derived footprints/roofprints; public asset clips geometry at 500m.'},
        'hyundai-access': {'url': HYUNDAI, 'attribution': '현대백화점 더현대 대구 오시는 길',
                           'scope': 'Exit 18 connection fact only; not coordinates, stair design or facade materials.'},
        'hyundai-floors': {'url': HYUNDAI_FLOORS, 'attribution': '더현대 대구 층별안내',
                           'scope': 'Public 1F–9F operating floors; neither statutory floors nor measured height.'},
        'dtc-15162006': {
            'url': 'https://www.data.go.kr/data/15162006/fileData.do',
            'attribution': '대구교통공사 도시철도 2호선 지상 에스컬레이터 위치정보',
            'license': '이용허락범위 제한 없음',
            'licenseUrl': 'https://www.data.go.kr/ugs/selectPortalPolicyView.do',
            'sha256': EXIT_SHA, 'scope': 'Line 2 escalator exits only; not every surface exit.',
        },
    }
    # Existing world coordinates use north-down axes; pilot coordinates are north-up.
    # R here is for projection only. Original game scale remains unchanged.
    exact_m_per_game_unit = 2 * math.pi * K / (16384 * 2048) * (40960 / 1672)
    layers = {'buildings': building, 'roads': osm.roads, 'signals': osm.signals,
              'crossings': osm.crossings, 'exits': merge_exits(osm.exits, official)}
    for rows in layers.values():
        rows.sort(key=lambda f: f['id'])
    data = {
        'schema': 1, 'region': 'daegu', 'center': {'lon': LON, 'lat': LAT},
        'gameCenter': xyz(LON, LAT), 'metersPerGameUnit': exact_m_per_game_unit,
        'radiusMeters': RADIUS, 'projection': 'EPSG:3857-center-scale',
        'provenance': sources,
        'referenceOnly': {
            'officialMolitBuildings': {'url': 'https://www.data.go.kr/data/15083092/fileData.do',
                                       'status': 'VWorld login required; data not downloaded or included.'},
            'nationalTrafficSignals': {'url': 'https://www.data.go.kr/data/15028198/standard.do',
                                       'status': 'No Banwoldang rows verified; not included.'},
            'daeguSignalControllers': {'url': 'https://www.data.go.kr/data/15145151/fileData.do',
                                       'status': 'CSV unavailable in this session; not included.'},
        },
        'counts': {name: len(rows) for name, rows in layers.items()},
        'coverage': {'overtureFootprintsIntersectingRadius': atlas_count},
        **layers,
    }
    out = Path(a.output)
    out.parent.mkdir(parents=True, exist_ok=True)
    raw = (json.dumps(data, ensure_ascii=False, separators=(',', ':'), allow_nan=False) + '\n').encode()
    if out.suffix == '.gz':
        with out.open('wb') as f, gzip.GzipFile(fileobj=f, mode='wb', filename='', mtime=0) as stream:
            stream.write(raw)
    else:
        out.write_bytes(raw)
    print(data['counts'], dict(Counter(r['source'] for r in building)),
          dict(Counter(r['heightSource'] for r in building)), 'bytes', out.stat().st_size, file=sys.stderr)


if __name__ == '__main__':
    main()
