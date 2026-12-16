# 3D infrastructure data

© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright), ODbL 1.0.
These are visual-data extracts from the same [Geofabrik South Korea](https://download.geofabrik.de/asia/south-korea.html)
2026-12-11 snapshot used by [the building and road atlas](../osm/README.md).
The exporter rejects a different source checksum. The source PBF is not
bundled with the game.

Each gzip JSON contains a region, its atlas metres-per-map-unit, mapped
rail/light-rail/subway/tram centerlines, and explicitly marked road pedestrian
crossings. Rows use the existing projected city coordinates in metres:

- `rails`: `[placement,x,z,x,z,...]`; 0 is on grade, 1 is elevated,
  2 is underground. Layer/bridge/tunnel tags determine placement. A subway
  without explicit surface evidence is shown underground rather than as a
  fictional surface line.
- `crossings`: `[x,z,roadYawRadians,estimatedWidthMetres]`. An OSM
  crossing must be explicitly marked and share a node with an eligible
  at-grade road. Width comes from the width/lane tags where present, otherwise
  the existing road-class estimate. Divergent junction headings are skipped.

The corridor clip is the same station/track coverage envelope used by the
atlas. These visual centerlines **do not** change the game's defensive routes,
stop coordinates, or gameplay. Nearby road and rail dressing is not a survey
of the current street, and bridge/structure heights may be estimates.

Regenerate with the environment and extract listed in `tools/scene3d/export_osm.py`:

```sh
python tools/scene3d/export_infrastructure.py /path/to/south-korea-261211.osm.pbf
```
