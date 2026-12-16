# Tactical land-cover textures

© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright),
ODbL 1.0. Derived from the [Geofabrik South Korea](https://download.geofabrik.de/asia/south-korea.html)
2026-12-11 snapshot already used for this game's regional map packs. See
[the original grid and data notes](../osm/README.md). These are approximate
visual masks for the game, NOT satellite photos, terrain elevations or a
new source of building coordinates. Map coverage varies by region.

One 2048 × 1126 WebP (north up, map x = 0..1672 and z = 0..919.6) per
campaign region, in the same metre projection as the vector atlas:
red = development and proximity to roads/buildings; green = vegetation
and farmland; blue = low-resolution road and roof relief. Derived from
tagged ways only, so missing objects and complex multipolygons can produce
gaps. Visual color/lighting, station concourses, trees, vehicles, rooftop
equipment and window arrangements are game art, not surveyed features.
The art never feeds the simulation or changes station hits.

To regenerate, use the Python dependencies in `tools/scene3d/export_osm.py`
plus Pillow with libwebp and the same pinned PBF:
```sh
python tools/scene3d/export_landcover.py /path/to/south-korea-261211.osm.pbf
```

A match decodes only its own region. Missing or unsupported textures
leave procedural ground and the original OSM geometry playable.
