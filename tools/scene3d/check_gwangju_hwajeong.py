#!/usr/bin/env python3
"""Independent QA for the pinned Stage 1 Hwajeong pilot geometry and provenance."""
from collections import Counter
import gzip
import json
import math
from pathlib import Path
import unittest

from shapely.geometry import LineString, Point, Polygon

ROOT = Path(__file__).resolve().parents[2]
PACK = ROOT / 'web/scene3d/pilot/gwangju-hwajeong.json.gz'
BOARD = ROOT / 'design/gwangju-stations.json'
OSM_EXIT_POINTS = {
    '1': ('osm-n8256501509', [27.19, -7.86]),
    '2': ('osm-n8256501510', [-40.43, -17.47]),
    '3': ('osm-n8256501511', [-38.23, 15.82]),
    '4': ('osm-n8256501512', [8.26, 21.07]),
}


class HwajeongTest(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.data = json.loads(gzip.decompress(PACK.read_bytes()))

    def test_anchor_matches_existing_campaign_map(self):
        net = json.loads(BOARD.read_text())
        self.assertEqual(net['target_candidate'], '화정')
        c = net['stations']['화정']
        d = self.data
        self.assertEqual((d['schema'], d['region'], d['station'], d['projection'], d['radiusMeters']),
                         (1, 'gwangju', '화정', 'regional-linear', 500.0))
        self.assertEqual(d['center'], {'lon': c['lon'], 'lat': c['lat']})
        # Golden positions of Stage 1's real campaign rail station, not a new marker.
        for got, expected in zip(d['gameCenter'], [1065.3330947991471, 221.8298517553105]):
            self.assertAlmostEqual(got, expected, places=9)
        self.assertAlmostEqual(d['metersPerGameUnit'], 9.945958892145669, places=9)

    def test_complete_geometry_fits_real_region_and_browser_budget(self):
        d = self.data
        self.assertLess(PACK.stat().st_size, 160_000)
        for layer, size in d['counts'].items():
            rows = d[layer]
            self.assertEqual(len(rows), size)
            self.assertEqual(len({r['id'] for r in rows}), size)
            for r in rows:
                all_points = [r['p']] if 'p' in r else r.get('pts', [])
                for ring in r.get('rings', []):
                    all_points = all_points + ring
                    self.assertTrue(4 <= len(ring) <= 384)
                self.assertTrue(all_points)
                self.assertTrue(all(math.isfinite(x) and math.isfinite(y) and math.hypot(x, y) <= 500.015
                                    for x, y in all_points), (layer, r['id']))
        self.assertEqual(len(d['buildings']), 1307)
        self.assertEqual(d['coverage']['overtureFootprintsIntersectingRadius'], 1310)
        self.assertIn('화정동서부시장', {r.get('name') for r in d['buildings']})
        self.assertGreater(sum(r['use'] == 'apartments' for r in d['buildings']), 10)
        self.assertEqual(Counter(r['sourceDataset'] for r in d['buildings']),
                         {'OpenStreetMap': 207, 'doi:10.5281/zenodo.8174931': 1100})
        for b in d['buildings']:
            outline = Polygon(b['rings'][0], b['rings'][1:])
            self.assertTrue(outline.is_valid, b['id'])
            self.assertGreater(outline.area, 5.8)
            self.assertIn(b['heightSource'], {'estimated', 'levels-estimate', 'osm-height', 'dataset-height'})
            self.assertTrue(1.8 <= b['h'] <= 360)
            if b['heightSource'] == 'levels-estimate':
                self.assertGreaterEqual(b['levels'], 1)
                self.assertIn(b['levelsSource'], {'osm', 'overture'})

    def test_roads_signals_named_station_exits_and_greens(self):
        d = self.data
        named = [r for r in d['roads'] if r['name'] == '상무대로' and r['class'] == 'primary']
        self.assertGreaterEqual(len(named), 2)
        self.assertTrue(all(r['source'] == 'osm' for r in d['roads']))
        self.assertIn(1, {r['oneway'] for r in named})
        self.assertLess(min(LineString(r['pts']).distance(Point(0, 0)) for r in named), 20)
        self.assertEqual({r['id'] for r in d['signals']}, {'osm-n436485496', 'osm-n4923697758'})
        self.assertEqual({row['ref']: (row['id'], row['p']) for row in d['exits']}, OSM_EXIT_POINTS)
        for row in d['exits']:
            self.assertEqual(row['source'], 'osm')
            self.assertNotIn('heading', row)
            self.assertNotIn('form', row)
        park = next(r for r in d['greens'] if r['id'].startswith('osm-w1383563956:'))
        self.assertEqual((park['name'], park['kind'], park['source']), ('화정근린공원', 'park', 'osm'))
        self.assertTrue(Polygon(park['rings'][0], park['rings'][1:]).is_valid)
        x2 = next(r for r in d['exits'] if r['ref'] == '2')
        self.assertEqual(x2['landmarkSource'], 'grtc-faq')
        self.assertTrue(x2['nearbyElevator'])

    def test_open_water_and_licensing(self):
        d = self.data
        self.assertEqual(d['water'], [])
        self.assertGreater(d['coverage']['nearestMappedNamedRiverMeters']['광주천'], 1400)
        self.assertEqual(d['provenance']['overture']['license'], 'ODbL-1.0')
        self.assertEqual(d['provenance']['osm']['license'], 'ODbL-1.0')
        self.assertIn('not a point survey', d['provenance']['grtc-faq']['scope'])


if __name__ == '__main__':
    unittest.main()
