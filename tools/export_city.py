"""python tools/export_city.py south-korea.osm.pbf (osmium, shapely)."""
import json, math, sys
from pathlib import Path
import osmium
from shapely.geometry import Polygon, LineString

root = Path('assets/maps/daegu/osm/city')
root.mkdir(exist_ok=True)
tiles = {(x,y): [[],[]] for y in range(22) for x in range(40)}
widths = dict(motorway=14,trunk=14,primary=13,secondary=11,tertiary=9,
              residential=6,unclassified=6,living_street=5,service=4)
def project(n):
    return (round(((n.lon+180)/360*16384-14036)*2048,1),
            round(((1-math.asinh(math.tan(math.radians(n.lat)))/math.pi)*8192-6435)*2048,1))

def add(points, layer, data, pad):
    x,y=zip(*points)
    for i in range(max(0,int((min(x)-pad)//1024)),min(40,int((max(x)+pad)//1024)+1)):
        for j in range(max(0,int((min(y)-pad)//1024)),min(22,int((max(y)+pad)//1024)+1)):
            tiles[i,j][layer].append(data)

counts=[0,0]
ways=osmium.FileProcessor(sys.argv[1]).with_locations().with_filter(osmium.filter.EntityFilter(osmium.osm.WAY)).with_filter(osmium.filter.KeyFilter('highway','building'))
for w in ways:
    road=w.tags.get('highway','').removesuffix('_link')
    apt=w.tags.get('building')=='apartments'
    if not apt and (road not in widths or w.tags.get('area')=='yes' or w.tags.get('tunnel')=='yes'): continue
    if len(w.nodes)<2 or not w.nodes[0].location.valid(): continue
    n=w.nodes[0]
    if not (128.35<n.lon<128.91 and 35.73<n.lat<36.03): continue
    pts=[project(n) for n in w.nodes if n.location.valid()]
    if apt:
        if len(pts)<4 or pts[0]!=pts[-1]: continue
        shape=Polygon(pts)
        rect=shape.minimum_rotated_rectangle
        if rect.area<100 or shape.area<rect.area*.53: continue
        a,b,c,*_=rect.exterior.coords
        if math.dist(a,b)<math.dist(b,c): a,b,c=b,c,_[0]
        l,h=math.dist(a,b),math.dist(b,c)
        if h<6 or l>200: continue
        angle=(math.atan2(b[1]-a[1],b[0]-a[0])+math.pi/2)%math.pi-math.pi/2
        add(pts,1,[round(rect.centroid.x,1),round(rect.centroid.y,1),round(l,1),round(h,1),round(angle,5),*sum((list(p) for p in pts[:-1]),[])],1)
    else:
        if len(pts)<2: continue
        pts=list(LineString(pts).simplify(.6).coords)
        width=widths[road]
        lanes=w.tags.get('lanes','')
        if lanes.isdigit(): width=max(width,min(32,int(lanes)*3.3+1))
        add(pts,0,[round(width,1),*sum((list(p) for p in pts),[])],width)
    counts[int(apt)]+=1
for (x,y), layers in tiles.items():
    layers[0].sort(key=lambda r:r[0])
    (root/f'{x}_{y}.json').write_text(json.dumps(layers,separators=(',',':')))
print(counts, [sum(len(t[i]) for t in tiles.values()) for i in range(2)])
