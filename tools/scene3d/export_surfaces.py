"""Bake shared 2D/3D overviews from the pinned South Korea Geofabrik extract."""
from collections import defaultdict
from pathlib import Path
from math import atan, exp, pi, cos, radians
import gzip
import hashlib
import json
import sys

import osmium
from shapely import wkb
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import polygonize, unary_union
from shapely.prepared import prep
from shapely.strtree import STRtree

from export_osm import (
    DAEGU_FACTOR, HEIGHT, OUTBUILDINGS, ROADS, Region, SOURCE_SHA, TILE, encode, number,
)

SRC = 'https://download.geofabrik.de/asia/south-korea/south-korea-261211.osm.pbf'


def parts(g, shape):
    if g.geom_type == shape:
        if not g.is_empty:
            yield g
    elif hasattr(g, 'geoms'):
        for part in g.geoms:
            yield from parts(part, shape)


def flat(coords):
    return [round(n) for p in coords for n in p]


def open_feature(tags):
    return (tags.get('tunnel', 'no') == 'no' and tags.get('covered', 'no') == 'no'
            and not tags.get('layer', '0').startswith('-'))


def is_water(tags):
    return (tags.get('natural') == 'water' or tags.get('waterway') == 'riverbank'
            or tags.get('landuse') in ('basin', 'reservoir'))


class Surface:
    def __init__(self,key,name):
        self.key=key
        self.r=Region(key,name,{})
        m=self.r.meters
        self.boundary=box(0,0,1672*m,HEIGHT*m)
        self.prepared=prep(self.boundary)
        stations=json.loads(Path('design',name).read_text())['stations']
        nodes=list(stations.values())
        west,east=min(s['lon'] for s in nodes),max(s['lon'] for s in nodes)
        south,north=min(s['lat'] for s in nodes),max(s['lat'] for s in nodes)
        if key=='daegu':
            lon=lambda x: (14036+x/2048/DAEGU_FACTOR)*360/16384-180
            lat=lambda z: (atan(exp((1-2*(6435+z/2048/DAEGU_FACTOR)/16384)*pi))*2-pi/2)*180/pi
            self.bounds=lon(0),lat(HEIGHT*m),lon(1672*m),lat(0)
        else:
            cx,cy=(west+east)/2,(south+north)/2
            dx=836*m/(111320*cos(radians(cy)))
            dz=HEIGHT/2*m/111320
            self.bounds=cx-dx,cy-dz,cx+dx,cy+dz
        if key=='gwangju':
            edges=json.loads(Path('design',name).read_text())['connections']
            corridors=[LineString([self.r.points[s] for s in e['stations']]).buffer(340,quad_segs=5)
                       for e in edges]
            districts=[Point(p).buffer(745,quad_segs=8) for p in self.r.points.values()]
            self.r.coverage=unary_union(corridors+districts).intersection(self.boundary)
            self.r.prepared=prep(self.r.coverage)
            self.r.station_query=prep(unary_union(districts))
        self.road=[]; self.water=[]; self.rivers=[];self.hidden=[];self.coast=[]
        self.hydro=defaultdict(lambda:[0,0])

    def near(self, first, pad):
        a,b,c,d=self.bounds
        x,y=first
        return a-pad<x<c+pad and b-pad<y<d+pad

    def add_area(self, geom):
        a,b,c,d=geom.bounds
        w,s,e,n=self.bounds
        if a>e or c<w or b>n or d<s:return
        for poly in parts(geom,'Polygon'):
            p=Polygon([self.r.project(x,y) for x,y in poly.exterior.coords],
                      [[self.r.project(x,y) for x,y in ring.coords] for ring in poly.interiors])
            if p.is_valid and p.area>=100 and self.prepared.intersects(p):
                self.water.extend(parts(p.intersection(self.boundary),'Polygon'))

    def add_way(self, loc, tags, building, road, river, coast, surface_open):
        urban=self.key=='gwangju'
        klass=ROADS[road][0] if road else -1
        if urban and building and len(loc)>=4:
            self.r.way(loc,tags,building,None)
        elif urban and road and klass<2:
            self.r.way(loc,tags,None,road)
        if not (river or coast or klass>=2):return
        # Full trunks and primary/secondary streets at wide scale; taper very
        # dense metro-wide tertiary lines to the playable corridors.
        line=LineString([self.r.project(*p) for p in loc]).simplify(1.2 if urban else 3.2)
        if self.key in ('capital','busan','seoul-city','incheon'):
            contextual = road and road not in ('motorway','trunk') or (river=='stream' and surface_open)
            if contextual and not self.r.prepared.intersects(line):
                return
        if not self.prepared.intersects(line):return
        if coast:
            # Retain the original OSM orientation (land left). River/waterway
            # centre lines use the regular path below.
            for p in parts(line.intersection(self.boundary),'LineString'):
                cs=list(p.coords)
                if line.project(Point(cs[0]))>line.project(Point(cs[-1])):cs.reverse()
                self.coast.append(LineString(cs))
            return
        for s in parts(line.intersection(self.boundary),'LineString'):
            if s.length<3:continue
            if river:
                name=tags.get('name') or ''
                if surface_open:
                    w=number(tags.get('width')) or {'river':22,'stream':5,'canal':10}[river]
                    self.rivers.append((min(80,max(2,w)),s))
                    if name:self.hydro[name][0]+=round(s.length)
                else:
                    self.hidden.append(s.buffer(18,cap_style='flat'))
                    if name:self.hydro[name][1]+=round(s.length)
            else:
                default=ROADS[road][1]
                lanes=number(tags.get('lanes'))
                if lanes:default=max(default,min(36,lanes*3.1+1))
                width=number(tags.get('width')) or default
                pts=flat(s.coords)
                if len(set(zip(pts[::2],pts[1::2])))>=2:
                    self.road.append([klass,round(min(48,max(3,width))*2),*pts])

    def seawater(self):
        if not self.coast:return []
        patches=list(polygonize(unary_union([self.boundary.boundary,*self.coast])))
        if len(patches)<2:return []  # not enough OSM coastline to enclose water
        segs=[LineString((a,b)) for cs in self.coast for a,b in zip(cs.coords,list(cs.coords)[1:]) if a!=b]
        if not segs:return []
        tree=STRtree(segs)
        water=[]
        for p in patches:
            q=p.representative_point()
            nearest=segs[tree.nearest(q)]
            a,b=nearest.coords
            # Projection has downward y, so the OSM water/right side is
            # positive cross-product here (standard y-up would be negative).
            if (b[0]-a[0])*(q.y-a[1])-(b[1]-a[1])*(q.x-a[0])>0:
                water.append(p)
        return water

    def output(self, dest):
        masked=unary_union(self.hidden)
        sea=self.seawater()
        wet=unary_union([*self.water,*sea]).difference(masked)
        wet=wet.simplify(5 if self.key in ('capital','busan','seoul-city','incheon') else 1.4)
        areas=[]
        for p in parts(wet,'Polygon'):
            minimum=1500 if self.key=='capital' else 150 if self.key=='gwangju' else 500
            if p.area<minimum or (p.area<4500 and self.key=='capital' and not self.r.prepared.intersects(p)):
                continue
            rings=[flat(p.exterior.coords[:-1]),*(flat(h.coords[:-1]) for h in p.interiors)]
            if len(rings[0])>=6:areas.append(rings)
        exclude=wet.buffer(1).union(masked)
        streams=[]
        for width,s in self.rivers:
            for p in parts(s.difference(exclude),'LineString'):
                coords=flat(p.coords)
                if p.length>=5 and len(set(zip(coords[::2],coords[1::2])))>=2:
                    streams.append([round(width*2),*coords])
        pack={'version':1,'source':SRC,'date':'2026-12-11','meters':self.r.meters,'tile':TILE,
              'roads':self.road,'water':areas,'streams':streams,
              'tiles':{f'{x},{z}':v for (x,z),v in sorted(self.r.parts.items())}}
        file=dest/(self.key+'.json.gz')
        file.write_bytes(gzip.compress(encode(pack)+b'\n',compresslevel=9,mtime=0))
        print(self.key,len(self.road),self.r.counts,len(areas),len(streams),len(sea),
              file.stat().st_size,flush=True)
        if self.key=='gwangju':print('광주천 source metres, open / excluded:',self.hydro['광주천'],flush=True)
        assert len(self.road)>200 and len(areas)>5 and len(streams)>5


def main(source):
    with open(source,'rb') as f:
        if hashlib.file_digest(f,'md5').hexdigest()!=SOURCE_SHA:
            raise SystemExit('Expected Geofabrik Korea 2026-12-11')
    plan=json.loads(Path('design/stage-difficulty.json').read_text())['maps']
    surfaces=[Surface(key,m['network']) for key,m in plan.items()]
    factory=osmium.geom.WKBFactory()
    p=osmium.FileProcessor(source).with_locations().with_areas()
    p.with_filter(osmium.filter.EntityFilter(osmium.osm.WAY|osmium.osm.AREA))
    p.with_filter(osmium.filter.KeyFilter('highway','building','waterway','natural','landuse'))
    for obj in p:
        tags=obj.tags
        if obj.is_area():
            if not is_water(tags) or not open_feature(tags):continue
            try:g=wkb.loads(factory.create_multipolygon(obj),hex=True)
            except (RuntimeError,ValueError):continue
            for s in surfaces:s.add_area(g)
            continue
        nodes=obj.nodes
        if len(nodes)<2 or not nodes[0].location.valid():continue
        first=(nodes[0].lon,nodes[0].lat)
        building=tags.get('building','')
        building=building if building and building not in OUTBUILDINGS and len(nodes)>=4 and obj.is_closed() else None
        road=tags.get('highway','').removesuffix('_link')
        exposed=open_feature(tags)
        road=road if road in ROADS and tags.get('area')!='yes' and exposed else None
        river=tags.get('waterway')
        river=river if river in ('river','stream','canal') else None
        coast=tags.get('natural')=='coastline'
        related=[s for s in surfaces if s.near(first,.19 if river or coast else .045) and
                 (river or coast or (road and ROADS[road][0]>=2) or (s.key=='gwangju' and (building or road)))]
        if not related:continue
        loc=[(n.lon,n.lat) for n in nodes if n.location.valid()]
        if len(loc)<2:continue
        for s in related:s.add_way(loc,tags,building,road,river,coast,exposed)

    dest=Path('assets/maps/surface')
    dest.mkdir(parents=True,exist_ok=True)
    for s in surfaces:s.output(dest)


if __name__=='__main__':
    main(sys.argv[1])
