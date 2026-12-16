#!/usr/bin/env python3
"""Check only the packaged pilot geography and explicit source claims (no network)."""
import gzip
import json
import math
from pathlib import Path
import sys
import unittest

from shapely.geometry import Point, Polygon

ASSET = Path(sys.argv.pop(1) if len(sys.argv) > 1 else 'web/scene3d/pilot/banwoldang.json.gz')
RAW = gzip.decompress(ASSET.read_bytes())
PACK = json.loads(RAW)


class Audit(unittest.TestCase):
    def test_bounded_schema_and_projection(self):
        self.assertEqual((PACK['schema'], PACK['region'], PACK['radiusMeters']), (1, 'daegu', 500))
        self.assertEqual(PACK['center'], {'lon': 128.5934097, 'lat': 35.8655108})
        self.assertEqual(PACK['projection'], 'EPSG:3857-center-scale')
        self.assertAlmostEqual(PACK['gameCenter'][0], 704.6608063146617, places=6)
        self.assertAlmostEqual(PACK['gameCenter'][1], 528.5312121168583, places=6)
        self.assertGreater(PACK['metersPerGameUnit'], 23)
        self.assertLess(PACK['metersPerGameUnit'], 24)
        self.assertLess(ASSET.stat().st_size, 150_000)
        self.assertLess(len(RAW), 600_000)
        for key in ('buildings', 'roads', 'signals', 'crossings', 'exits'):
            rows = PACK[key]
            self.assertEqual(PACK['counts'][key], len(rows))
            self.assertEqual(len({row['id'] for row in rows}), len(rows))
            for row in rows:
                self.assertIn(row['source'], PACK['provenance'])
                points = ([p for r in row['rings'] for p in r] if key == 'buildings'
                          else row['pts'] if key == 'roads' else [row['p']])
                for x, y in points:
                    self.assertTrue(math.isfinite(x) and math.isfinite(y))
                    self.assertLessEqual(math.hypot(x, y), 500.02)

    def test_density_and_height_provenance(self):
        self.assertGreaterEqual(len(PACK['buildings']), 1300)
        self.assertIn('ODbL', PACK['provenance']['overture']['license'])
        self.assertEqual({b['sourceDataset'] for b in PACK['buildings']},
                         {'OpenStreetMap', 'doi:10.5281/zenodo.8174931'})
        for b in PACK['buildings']:
            poly = Polygon(b['rings'][0], b['rings'][1:])
            self.assertTrue(poly.is_valid, b['id'])
            self.assertGreater(poly.area, 5.8, b['id'])
            self.assertGreaterEqual(b['h'], 1.8)
            self.assertIn(b['heightSource'], ('estimated', 'levels-estimate', 'osm-height', 'dataset-height'))
            if b['heightSource'] == 'levels-estimate':
                self.assertGreaterEqual(b['levels'], 1)
                self.assertIn(b['levelsSource'], ('osm', 'overture', 'hyundai-floors'))
        h = [x for x in PACK['buildings'] if x.get('landmark') == '더현대 대구']
        self.assertEqual(len(h), 1)
        self.assertEqual(h[0]['osmRecord'], 'w221820720')
        self.assertEqual((h[0]['heightSource'], h[0]['levelsSource'], h[0]['publicFloors'], h[0]['h']),
                         ('levels-estimate', 'hyundai-floors', 9, 37.8))

    def test_local_roads_crossings_not_guessed_signal_coordinates(self):
        self.assertGreaterEqual(len(PACK['roads']), 150)
        roads = {x.get('name') for x in PACK['roads']}
        self.assertTrue({'중앙대로', '달구벌대로', '동성로'} <= roads)
        for r in PACK['roads']:
            self.assertGreater(r['width'], 0)
            self.assertIn(r['widthSource'], ('osm-width', 'lanes-estimate', 'class-estimate'))
            self.assertGreaterEqual(len(r['pts']), 2)
        self.assertEqual(len(PACK['crossings']), 10)
        self.assertEqual(sum(c['kind'] == 'signalized' for c in PACK['crossings']), 7)
        self.assertFalse(PACK['signals'])

    def test_official_exit_sources_and_hyundai_reference(self):
        exit_refs = {x['ref'] for x in PACK['exits'] if x['source'] == 'dtc-15162006'}
        self.assertEqual(exit_refs, {'1', '5', '9', '10', '13', '18', '19', '21'})
        all_refs = [x['ref'] for x in PACK['exits']]
        self.assertEqual(len(all_refs), len(set(all_refs)))
        exits = [x for x in PACK['exits'] if x['ref'] == '18']
        self.assertEqual(len(exits), 1)
        x = exits[0]
        self.assertEqual(x['source'], 'dtc-15162006')
        self.assertEqual(x['p'], [-222.83, 74.14])
        self.assertEqual(x['landmark'], '더현대 대구')
        self.assertTrue(x['usesAsPassage'])
        self.assertEqual(x['connectionSource'], 'hyundai-access')
        self.assertNotIn('heading', x)
        self.assertLess(Point(x['p']).distance(Point(x['entrance']['p'])), 8)

if __name__ == '__main__':
    unittest.main()
