#!/usr/bin/env python3
"""Recreate the pinned Banwoldang Overture bbox input from its public Azure shard."""
import argparse
import hashlib
import json
from pathlib import Path
import tempfile
from urllib.request import Request, urlopen

import pyarrow.parquet as pq
from shapely import from_wkb, to_geojson

URL = ('https://overturemapswestus2.blob.core.windows.net/release/2026-11-18.0/'
       'theme=buildings/type=building/part-00497-a96e1b30-8259-53eb-9460-c1c0e48be835-c000.zstd.parquet')
ETAG = '0x8DF4597A843A058'
LENGTH = 521392328
RANGES = [
    (520343752, 521392327, 'f24fcdfef9d3150bbc1d172a1f507e4e1f4f53239f15f2979a34b9df10d4e409'),
    (229597355, 238311617, '09d066d9d01660f8b622c79b6c83cd84a61c9b3163c3b2f6fc84823cd6aa0752'),
]
HASH = '4f9f786ec79f7f7c86b053ecc892d694101122d7a781ea1808fd125cb16c095b'
COLS = ['id', 'names', 'sources', 'height', 'num_floors', 'subtype', 'class',
        'facade_material', 'roof_shape', 'roof_color', 'geometry', 'bbox',
        'has_parts', 'is_underground']
BBOX = (128.5866, 35.8601, 128.6002, 35.8709)


def fetch(start, end, digest):
    value = f'bytes={start}-{end}'
    request = Request(URL, headers={'Range': value, 'x-ms-range': value})
    with urlopen(request, timeout=60) as response:
        content_range = response.headers.get('Content-Range')
        if (response.status != 206 or content_range != f'bytes {start}-{end}/{LENGTH}'
                or (response.headers.get('ETag') or '').strip('"') != ETAG):
            raise RuntimeError('Unexpected Overture shard or range response')
        content = response.read(end - start + 2)
    if len(content) != end - start + 1 or hashlib.sha256(content).hexdigest() != digest:
        raise RuntimeError('Overture byte range checksum mismatch')
    return content


def export(shard, output):
    tab = pq.ParquetFile(shard).read_row_groups([57, 58], columns=COLS)
    features = []
    w, s, e, n = BBOX
    for batch in tab.to_batches(max_chunksize=2000):
        for row in batch.to_pylist():
            b = row['bbox']
            if not (b['xmin'] < e and b['xmax'] > w and b['ymin'] < n and b['ymax'] > s):
                continue
            names = row.pop('names', None)
            row['name'] = names.get('primary') if names else None
            geom = json.loads(to_geojson(from_wkb(row.pop('geometry'))))
            features.append({'type': 'Feature', 'geometry': geom, 'properties': row})
    raw = json.dumps({'type': 'FeatureCollection', 'features': features},
                     ensure_ascii=False, separators=(',', ':')).encode()
    if len(features) != 2317 or hashlib.sha256(raw).hexdigest() != HASH:
        raise RuntimeError('Local pyarrow/shapely did not reproduce the pinned geometry input')
    output.write_bytes(raw)
    print('Validated 2,317 inputs from Overture 2026-11-18.0:', HASH)


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('output', type=Path)
    p.add_argument('--parquet', type=Path, help='use a local verified copy of the same Parquet shard')
    a = p.parse_args()
    if a.parquet:
        with a.parquet.open('rb') as f:
            f.seek(0, 2)
            if f.tell() != LENGTH:
                raise RuntimeError('Wrong Overture Parquet length')
            for start, end, digest in RANGES:
                f.seek(start)
                if hashlib.sha256(f.read(end - start + 1)).hexdigest() != digest:
                    raise RuntimeError('Local Overture Parquet checksum mismatch')
        export(a.parquet, a.output)
        return
    with tempfile.NamedTemporaryFile(suffix='.parquet') as shard:
        shard.write(b'PAR1')
        shard.truncate(LENGTH)
        for start, end, digest in RANGES:
            shard.seek(start)
            shard.write(fetch(start, end, digest))
        shard.flush()
        export(shard.name, a.output)


if __name__ == '__main__':
    main()
