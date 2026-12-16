#!/usr/bin/env python3
"""Offline 500 m Stage 1 actual-world pilot. See web/scene3d/pilot/GWANGJU-HWAJEONG.md."""
import argparse
from collections import Counter
import gzip
import json
import math
from pathlib import Path
import re

import osmium
from shapely import transform
from shapely.geometry import LineString, Point, Polygon, box, shape
from shapely.geometry.polygon import orient
from shapely.validation import make_valid

# Reuse the exact common attribute and feature conventions, not Banwoldang's CRS,
# official sources or landmarks. Keep the Daegu generator and bytes unchanged.
from export_banwoldang import (
    OSM, OSM_MD5, OSM_URL, OV_RELEASE, RADIUS, WIDTH, coords, digest, domain_text,
    encode, feature_osm_record, implied_height, is_open, parts, reading_number, road_width, use_tag,
)
from fetch_gwangju_hwajeong_overture import BBOX, ETAG, EXTRACT_SHA, URL

ROOT = Path(__file__).resolve().parents[2]
STATION = '화정'
GRTC_CYBER = 'https://www.grtc.co.kr/cyber?timetable=10'
GRTC_ELEVATORS = 'https://www.grtc.co.kr/subway/faq/board/13?page=3'
STATION_ORIGIN = Point(0, 0)
BOUNDARY = STATION_ORIGIN.buffer(RADIUS, quad_segs=96)
WATER_LINES = {'river', 'stream', 'canal'}
WATER_AREAS = {'river', 'stream', 'canal', 'lake', 'pond', 'reservoir'}
GREEN_TAGS = {'park', 'garden', 'recreation_ground'}


class Projection:
    """Use the same regional fit, latitude and scale as DaeguMapGeometry.fromNetwork."""

    def __init__(self, net):
        stations = net['stations']
        s = stations[STATION]
        self.lon, self.lat = s['lon'], s['lat']
        lons = [s['lon'] for s in stations.values()]
        lats = [s['lat'] for s in stations.values()]
        west, east, south, north = min(lons), max(lons), min(lats), max(lats)
        lon0, lat0 = (west + east) / 2, (south + north) / 2
        width, height = 1672.0, 1672.0 * 22528 / 40960
        self.lon_m, self.lat_m = 111320 * math.cos(math.radians(lat0)), 111320
        self.meters = max(1, (east - west) * self.lon_m / (width * .9),
                          (north - south) * self.lat_m / (height * .84))
        self.game_center = [width / 2 + (self.lon - lon0) * self.lon_m / self.meters,
                            height / 2 - (self.lat - lat0) * self.lat_m / self.meters]
        self.bounds = (self.lon - RADIUS / self.lon_m, self.lat - RADIUS / self.lat_m,
                       self.lon + RADIUS / self.lon_m, self.lat + RADIUS / self.lat_m)
        w, s, e, n = self.bounds
        bw, bs, be, bn = BBOX
        if not (bw < w < e < be and bs < s < n < bn):
            raise ValueError('Gwangju game station geometry moved outside the pinned public bbox')

    def __call__(self, lon, lat):
        return (lon - self.lon) * self.lon_m, (lat - self.lat) * self.lat_m


def polygon_rows(geometry, minimum=6):
    geometry = make_valid(geometry).intersection(BOUNDARY)
    for p in parts(geometry, Polygon):
        p = orient(p.simplify(.13, preserve_topology=True), sign=1)
        if p.area < minimum:
            continue
        rings = [encode(p.exterior.coords), *[encode(r.coords) for r in p.interiors]]
        if len(rings) <= 10 and all(len(ring) <= 384 and len(set(map(tuple, ring))) >= 3 for ring in rings):
            yield rings


class MapOSM:
    def __init__(self, projection, building_ids):
        self.project = projection
        self.building_ids = building_ids
        self.attributes = {}
        self.roads, self.signals, self.crossings, self.exits, self.greens, self.water = ([] for _ in range(6))
        self.stream_distances = {}

    def read(self, file):
        detector = osmium.filter.KeyFilter(
            'highway', 'railway', 'building', 'building:levels', 'height', 'natural', 'waterway', 'water', 'leisure', 'landuse',
        )
        for item in osmium.FileProcessor(file).with_locations('flex_mem').with_filter(detector):
            if item.is_node():
                self.node(item)
            elif item.is_way():
                self.way(item)
            elif item.is_relation() and f'r{item.id}' in self.building_ids:
                self.attributes[f'r{item.id}'] = OSM.building_attributes(item.tags)

    @staticmethod
    def crossing(id, p, tags):
        crossing, marking = domain_text(tags, 'crossing'), domain_text(tags, 'crossing:markings')
        if crossing == 'no':
            return None
        kind = 'signalized' if crossing in ('traffic_signals', 'pelican', 'toucan') else 'unspecified'
        if kind == 'unspecified' and (crossing in ('zebra', 'marked') or marking not in ('', 'no')):
            kind = 'marked'
        if kind == 'unspecified' and (crossing == 'unmarked' or marking == 'no'):
            kind = 'unmarked'
        return {'id': id, 'p': list(p), 'kind': kind, 'source': 'osm',
                **({'marking': marking} if marking else {})}

    def node(self, node):
        if not node.location.valid():
            return
        w, s, e, n = self.project.bounds
        if not (w <= node.lon <= e and s <= node.lat <= n):
            return
        xy = self.project(node.lon, node.lat)
        if not BOUNDARY.covers(Point(xy)):
            return
        t = node.tags
        id, p = f'osm-n{node.id}', encode([xy])[0]
        highway = domain_text(t, 'highway')
        name = domain_text(t, 'name:ko') or domain_text(t, 'name')
        if highway == 'traffic_signals':
            self.signals.append({'id': id, 'p': p, 'kind': 'traffic-signal', 'source': 'osm',
                                 **({'name': name} if name else {})})
        elif highway == 'crossing':
            row = self.crossing(id, p, t)
            if row is not None:
                self.crossings.append(row)
        if domain_text(t, 'railway') == 'subway_entrance':
            desc = domain_text(t, 'description:ko') or domain_text(t, 'description')
            ref = domain_text(t, 'ref')
            if not ('화정역' in desc and re.fullmatch(r'[1-4]', ref)):
                return
            row = {'id': id, 'p': p, 'kind': 'subway-entrance', 'source': 'osm', 'ref': ref}
            heading = reading_number(t.get('direction'), minimum=0, maximum=360)
            if heading is not None:
                row['heading'] = math.radians(heading)
            if t.get('entrance') in ('staircase', 'building'):
                row['form'] = t.get('entrance')
            if ref == '2':
                row.update(landmark='화정근린공원', nearbyElevator=True, landmarkSource='grtc-faq')
            self.exits.append(row)

    def way(self, way):
        t = way.tags
        record = f'w{way.id}'
        if record in self.building_ids:
            self.attributes[record] = OSM.building_attributes(t)
        road = domain_text(t, 'highway')
        waterway, water = domain_text(t, 'waterway'), domain_text(t, 'water')
        green = domain_text(t, 'leisure') or domain_text(t, 'landuse')
        water_area = (water in WATER_AREAS or domain_text(t, 'natural') == 'water')
        name = domain_text(t, 'name:ko') or domain_text(t, 'name')
        is_water = (waterway in WATER_LINES or water_area) and domain_text(t, 'intermittent') != 'yes'
        if not is_open(t) or not (road in WIDTH or is_water or green in GREEN_TAGS):
            return
        raw = coords(way.nodes)
        if len(raw) < 2:
            return
        w, s, e, n = self.project.bounds
        lons, lats = zip(*raw)
        candidate = (min(lons) <= e and max(lons) >= w and min(lats) <= n and max(lats) >= s)
        if not candidate and not (name == '광주천' and is_water):
            return
        q = [self.project(*p) for p in raw]
        id = f'osm-{record}'
        if name == '광주천' and is_water:
            d = LineString(q).distance(STATION_ORIGIN)
            self.stream_distances[name] = min(d, self.stream_distances.get(name, math.inf))
        if not candidate:
            return
        if len(q) > 3 and q[0] == q[-1] and (water_area or green in GREEN_TAGS):
            rows, kind = ((self.water, water or 'water') if water_area else (self.greens, green))
            for i, rings in enumerate(polygon_rows(Polygon(q), minimum=10)):
                rows.append({'id': f'{id}:{i}', 'rings': rings, 'name': name, 'kind': kind, 'source': 'osm'})
        if road not in WIDTH and waterway not in WATER_LINES:
            return
        for i, line in enumerate(parts(LineString(q).intersection(BOUNDARY), LineString)):
            if line.length < .7:
                continue
            row_id = f'{id}:{i}'
            pts = encode(line.simplify(.10).coords)
            if len(set(map(tuple, pts))) < 2 or len(pts) > 384:
                continue
            if is_water and waterway in WATER_LINES and not water_area:
                self.water.append({'id': row_id, 'pts': pts, 'name': name, 'kind': waterway, 'source': 'osm'})
            if road not in WIDTH:
                continue
            lanes = reading_number(t.get('lanes'), minimum=1, maximum=16)
            lanes_f = reading_number(t.get('lanes:forward'), minimum=1, maximum=16)
            lanes_b = reading_number(t.get('lanes:backward'), minimum=1, maximum=16)
            width, width_source = road_width(t, road, lanes or ((lanes_f or 0) + (lanes_b or 0)))
            one = {'yes': 1, 'true': 1, '1': 1, '-1': -1, 'reverse': -1, 'no': 0}.get(t.get('oneway'))
            r = {'id': row_id, 'pts': pts, 'source': 'osm', 'class': road, 'name': name,
                 'width': round(width, 2), 'widthSource': width_source, 'oneway': one,
                 'lanes': lanes, 'lanesF': lanes_f, 'lanesB': lanes_b}
            for field in ('bridge', 'surface', 'layer', 'footway'):
                if t.get(field):
                    r[field] = t.get(field)
            self.roads.append(r)
            if t.get('footway') == 'crossing' and BOUNDARY.covers(line.interpolate(.5, normalized=True)):
                p = encode(line.interpolate(.5, normalized=True).coords)[0]
                c = self.crossing(row_id, p, t)
                if c and all(math.dist(p, node['p']) > 5 for node in self.crossings):
                    self.crossings.append(c)


def buildings(features, projection, osm):
    out, seen = [], set()
    atlas_count = 0
    source_box = box(*projection.bounds)
    for feature in features:
        p = feature['properties']
        fid, record = p.get('id'), feature_osm_record(p)
        if not fid or not feature.get('geometry') or p.get('is_underground') or fid in seen or (record and record in seen):
            continue
        shape_src = shape(feature['geometry'])
        if not source_box.intersects(shape_src):
            continue
        geometry = make_valid(transform(shape_src, projection, interleaved=False))
        if not BOUNDARY.intersects(geometry):
            continue
        atlas_count += 1
        seen.update((fid, record))
        direct = osm.attributes.get(record, {})
        tags = {key: str(value) for key, value in (
            ('building', p.get('class') or p.get('subtype')), ('height', p.get('height')),
            ('building:levels', p.get('num_floors')), ('name', p.get('name')),
        ) if value is not None}
        tags.update(direct)
        name = domain_text(tags, 'name:ko') or domain_text(tags, 'name')
        kind = use_tag(tags)
        h, height_source, levels = implied_height(fid, kind, geometry.area, tags, 'osm' if 'height' in direct else 'overture')
        base = reading_number(tags.get('min_height'), minimum=.1, maximum=h - 1.5)
        provenance = (p.get('sources') or [{}])[0]
        rows = list(polygon_rows(geometry))
        for i, rings in enumerate(rows):
            row = {'id': f'ov-{fid}' + (f':{i}' if len(rows) > 1 else ''),
                   'source': 'overture', 'sourceDataset': provenance.get('dataset') or 'unspecified',
                   'upstreamLicense': provenance.get('license') or 'unknown', 'rings': rings,
                   'h': h, 'heightSource': height_source, 'use': kind,
                   'centroidInRadius': geometry.centroid.distance(STATION_ORIGIN) <= RADIUS}
            if record:
                row['osmRecord'] = record
            if levels is not None:
                row.update(levels=levels, levelsSource='osm' if 'building:levels' in direct else 'overture')
            if base is not None:
                row['startM'] = base
            if name:
                row['name'] = name
            if direct.get('building:material'):
                row.update(facadeMaterial=direct['building:material'], facadeSource='osm')
            if direct.get('roof:shape'):
                row.update(roofShape=direct['roof:shape'], roofSource='osm')
            out.append(row)
    return out, atlas_count


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--osm', type=Path, required=True)
    parser.add_argument('--overture', type=Path, required=True)
    parser.add_argument('--output', type=Path, default=ROOT / 'web/scene3d/pilot/gwangju-hwajeong.json.gz')
    args = parser.parse_args()
    if digest(args.osm, 'md5') != OSM_MD5 or digest(args.overture) != EXTRACT_SHA:
        parser.error('expected approved pinned OSM/Overture snapshots (see pilot README)')
    features = json.loads(args.overture.read_text())['features']
    projection = Projection(json.loads((ROOT / 'design/gwangju-stations.json').read_text()))
    osm = MapOSM(projection, {feature_osm_record(f['properties']) for f in features} - {''})
    osm.read(args.osm)
    buildings_rows, atlas_count = buildings(features, projection, osm)
    layers = {'buildings': buildings_rows, 'roads': osm.roads, 'signals': osm.signals,
              'crossings': osm.crossings, 'exits': osm.exits, 'greens': osm.greens, 'water': osm.water}
    for layer in layers.values():
        layer.sort(key=lambda row: row['id'])
    data = {
        'schema': 1, 'region': 'gwangju', 'station': STATION,
        'center': {'lon': projection.lon, 'lat': projection.lat},
        'gameCenter': projection.game_center, 'metersPerGameUnit': projection.meters,
        'radiusMeters': RADIUS, 'projection': 'regional-linear',
        'provenance': {
            'osm': {'url': OSM_URL, 'metadata': 'https://download.geofabrik.de/asia/south-korea.html',
                    'attribution': '© OpenStreetMap contributors', 'date': '2026-12-11',
                    'license': 'ODbL-1.0', 'licenseUrl': 'https://www.openstreetmap.org/copyright',
                    'md5': OSM_MD5},
            'overture': {'url': URL, 'metadata': 'https://docs.overturemaps.org/attribution/#buildings',
                         'attribution': 'Overture Maps Foundation · © OpenStreetMap contributors · Qian Shi et al.',
                         'date': OV_RELEASE, 'license': 'ODbL-1.0',
                         'licenseUrl': 'https://opendatacommons.org/licenses/odbl/1-0/',
                         'upstream': {'eastAsiaRoofprint': 'https://doi.org/10.5281/zenodo.8174931'},
                         'etag': ETAG, 'bboxExtractSha256': EXTRACT_SHA},
            'grtc-faq': {'url': GRTC_ELEVATORS, 'attribution': '광주교통공사', 'scope':
                         'Confirms the elevator is near exit 2 by the park; not a point survey, exit structure, or entrance geometry.'},
        },
        'referenceOnly': {
            'stationOperator': {'url': GRTC_CYBER, 'status': 'Service facts; no georeferenced exit geometries.'},
            'officialEscalators': {'url': 'https://www.data.go.kr/data/15041362/fileData.do',
                                  'status': 'Facility listings, not geographic entrance coordinates.'},
            'officialMolitBuildings': {'url': 'https://www.data.go.kr/data/15083092/fileData.do',
                                       'status': 'VWorld login required; not downloaded or included.'},
            'nationalTrafficSignals': {'url': 'https://www.data.go.kr/data/15028198/standard.do',
                                       'status': 'No Hwajeong official rows verified or included.'},
        },
        'counts': {name: len(rows) for name, rows in layers.items()},
        'coverage': {'overtureFootprintsIntersectingRadius': atlas_count,
                     'nearestMappedNamedRiverMeters': {k: round(v) for k, v in sorted(osm.stream_distances.items())}},
        **layers,
    }
    raw = (json.dumps(data, ensure_ascii=False, separators=(',', ':'), allow_nan=False) + '\n').encode()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    if args.output.suffix == '.gz':
        with args.output.open('wb') as f, gzip.GzipFile(fileobj=f, mode='wb', filename='', mtime=0) as stream:
            stream.write(raw)
    else:
        args.output.write_bytes(raw)
    print(data['counts'], data['coverage'], dict(Counter(b['heightSource'] for b in buildings_rows)),
          dict(Counter(b['sourceDataset'] for b in buildings_rows)), args.output.stat().st_size, 'bytes')


if __name__ == '__main__':
    main()
