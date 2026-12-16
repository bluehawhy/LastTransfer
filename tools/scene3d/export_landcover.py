"""Bake the optional tactical land-cover masks (Pillow, osmium, Shapely).

One regional texture at a time on the client. Uses the same ODbL source,
metre grid and special Daegu projection as the street/rail layers. These
are materials/density masks, NOT satellite photos or new building data.
"""
import argparse
import hashlib
from pathlib import Path

import osmium
from PIL import Image, ImageChops, ImageDraw, ImageFilter

from export_infrastructure import regions_from, depth
from export_osm import HEIGHT, OUTBUILDINGS, ROADS, ROOT, SOURCE_SHA

SIZE = 2048, round(2048 * HEIGHT / 1672)


class Cover:
    def __init__(self, region):
        self.region = region
        self.scale = SIZE[0] / 1672 / region.meters
        self.layers = [Image.new('L', SIZE) for _ in range(4)]
        self.draw = [ImageDraw.Draw(layer) for layer in self.layers]
        self.count = 0

    def add(self, points, layer, value):
        project = self.region.project
        polygon = [(round(x*self.scale),round(y*self.scale))
                   for x,y in (project(*p) for p in points)]
        if layer == 2:
            self.draw[layer].line(polygon, fill=value, width=max(1,round(7*self.scale)))
        else:
            self.draw[layer].polygon(polygon,fill=value)
        self.count += 1

    def save(self, out):
        urban, forest, roads, roofs = self.layers
        nearby = ImageChops.lighter(roads, roofs).filter(
            ImageFilter.GaussianBlur(max(1.5, 47*self.scale)))
        developed = ImageChops.lighter(urban,nearby.point(lambda v:min(255,v*3)))
        tree = forest.filter(ImageFilter.GaussianBlur(.55))
        relief = ImageChops.subtract(roofs.point(lambda v:136+v*.43),
                                     roads.point(lambda v:v*.41))
        data = Image.merge('RGB', (developed, tree, relief))
        file = out / (self.region.key+'.webp')
        data.save(file, quality=80, method=6)
        print(self.region.key,self.count,file.stat().st_size,flush=True)


def category(way):
    t = way.tags
    kind = t.get('highway','').removesuffix('_link')
    if kind in ROADS and t.get('area') != 'yes' and depth(t) == 0:
        return 2, (125,175,210,245)[ROADS[kind][0]]
    if not way.is_closed() or len(way.nodes)<4:
        return
    if t.get('building') and t['building'] not in OUTBUILDINGS:
        return 3, 146+(way.id%101)
    land = t.get('landuse')
    if land in {'residential','industrial','commercial','retail','construction','railway'}:
        return 0, 168 if land=='residential' else 210
    if land in {'forest','orchard'} or t.get('natural') in {'wood','scrub'}:
        return 1, 255
    if (land in {'grass','meadow','village_green','cemetery'}
            or t.get('leisure') in {'park','garden','golf_course','recreation_ground'}
            or t.get('natural') in {'grassland','heath'}):
        return 1, 169
    if land in {'farmland','farmyard','plant_nursery'}:
        return 1, 82


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('extract', type=Path)
    p.add_argument('--rail', type=Path, default=ROOT/'assets/maps/daegu/osm/rail-geometry.json')
    p.add_argument('--out', type=Path, default=ROOT/'web/scene3d/landcover')
    args = p.parse_args()
    with args.extract.open('rb') as src:
        if hashlib.file_digest(src,'md5').hexdigest()!=SOURCE_SHA:
            raise SystemExit('Pinned Geofabrik extract MD5 mismatch')
    maps=[Cover(r) for r in regions_from(args.rail)]
    # Include the whole letterboxed game plane, not just the route corridor.
    boxes=[]
    for cover in maps:
        r=cover.region
        x,y=r.project(128,36)
        rate_x=r.project(129,36)[0]-x
        # Give the slightly nonlinear Mercator projection a margin at the edges.
        rate_y=y-r.project(128,37)[1]
        boxes.append((128-x/rate_x-.03,36+(y-HEIGHT*r.meters)/rate_y-.03,
                      128+(1672*r.meters-x)/rate_x+.03,36+y/rate_y+.03))
    ways=(osmium.FileProcessor(str(args.extract)).with_locations()
          .with_filter(osmium.filter.EntityFilter(osmium.osm.WAY))
          .with_filter(osmium.filter.KeyFilter('highway','building','natural','landuse','leisure')))
    for way in ways:
        if len(way.nodes)<2: continue
        node=way.nodes[0]
        if not node.location.valid(): continue
        x,y=node.lon,node.lat
        matches=[m for m,(a,b,c,d) in zip(maps,boxes) if a<=x<=c and b<=y<=d]
        if not matches: continue
        style=category(way)
        if style is None: continue
        points=[(n.lon,n.lat) for n in way.nodes if n.location.valid()]
        if len(points)!=len(way.nodes): continue
        for m in matches:
            m.add(points,*style)
    args.out.mkdir(exist_ok=True,parents=True)
    for m in maps: m.save(args.out)


if __name__ == '__main__':
    main()
