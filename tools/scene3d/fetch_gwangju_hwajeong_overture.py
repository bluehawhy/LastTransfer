#!/usr/bin/env python3
"""Extract the pinned public Overture 2026-11-18.0 Hwajeong building bbox."""
import argparse
import hashlib
import json
from pathlib import Path
import tempfile

import pyarrow.parquet as pq
from shapely import from_wkb, to_geojson

from fetch_banwoldang_overture import COLS, ETAG, LENGTH, RANGES as BANWOLDANG_RANGES, URL, fetch

BBOX = (126.869, 35.146, 126.884, 35.158)
ROW_RANGE = (127742927, 131531799, 'e11e4e7729efccc652d1acbd710ab0acd68d132689c897f035bffaacbd03f1c8')
RANGES = [BANWOLDANG_RANGES[0], ROW_RANGE]
EXTRACT_SHA = 'cfe3b24d5879a52e7dba12bd7b2738edc756923d480da5c5cb638f910a2ca116'


def extract(parquet, output):
    with open(parquet, 'rb') as f:
        if f.read(4) != b'PAR1' or f.seek(0, 2) != LENGTH:
            raise ValueError('Wrong Overture Parquet metadata')
        for start, end, digest in RANGES:
            f.seek(start)
            if hashlib.sha256(f.read(end - start + 1)).hexdigest() != digest:
                raise ValueError('Unexpected Overture Parquet range')
    table = pq.ParquetFile(parquet).read_row_groups([32], columns=COLS)
    rows = []
    w, s, e, n = BBOX
    for batch in table.to_batches(max_chunksize=2000):
        for row in batch.to_pylist():
            bbox = row['bbox']
            if not (bbox['xmin'] < e and bbox['xmax'] > w and bbox['ymin'] < n and bbox['ymax'] > s):
                continue
            names = row.pop('names', None)
            row['name'] = names.get('primary') if names else None
            geom = json.loads(to_geojson(from_wkb(row.pop('geometry'))))
            rows.append({'type': 'Feature', 'geometry': geom, 'properties': row})
    raw = json.dumps({'type': 'FeatureCollection', 'features': rows},
                     ensure_ascii=False, separators=(',', ':')).encode()
    if len(rows) != 2385 or hashlib.sha256(raw).hexdigest() != EXTRACT_SHA:
        raise RuntimeError('Did not reproduce the pinned Hwajeong bbox input; check pyarrow/shapely versions')
    output.write_bytes(raw)
    print(f'2,385 candidates · {ETAG} · {EXTRACT_SHA}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('output', type=Path)
    parser.add_argument('--parquet', type=Path, help='same local full shard or verified sparse copy')
    args = parser.parse_args()
    if args.parquet:
        extract(args.parquet, args.output)
    else:
        with tempfile.NamedTemporaryFile(suffix='.parquet') as shard:
            shard.write(b'PAR1')
            shard.truncate(LENGTH)
            for start, end, sha in RANGES:
                shard.seek(start)
                shard.write(fetch(start, end, sha))
            shard.flush()
            extract(shard.name, args.output)


if __name__ == '__main__':
    main()
