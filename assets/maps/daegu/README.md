# Daegu map layers

The Daegu concept map is split into three aligned assets so each visual layer can be shown, hidden, scaled, and replaced independently:

| Layer | Asset | Contents |
| --- | --- | --- |
| Background | `background.png` | Illustrated dusk city map, 1672 × 941 px |
| Rail routes | `routes.svg` | Three route strokes only: Line 1 red, Line 2 green, Line 3 yellow |
| Stations | `stations.svg` | Major station markers, names, and transfer markers |

Both SVG files use the same 1672 × 941 viewBox as the background. Stack them in this order: background, routes, stations. The artwork is a zoomable game-map concept; routes are simplified and only selected station names are shown. The station layer names the three transfer points: 반월당 (Lines 1 and 2), 청라언덕 (Lines 2 and 3), and 명덕 (Lines 1 and 3). The 이월드 tower remains part of the background and is not a station.

The route layout follows Daegu Metro's three-line structure. This concept uses representative station names to keep labels legible at the map's default scale, with smaller unlabeled stops for visual continuity; it is not a replacement for the full 91-station gameplay network in `design/daegu-stations.json`. References: [Daegu Transportation Corporation](https://www.dtro.or.kr/) · [Korea Railroad Research Institute transfer information](https://www.data.go.kr/data/15041084/fileData.do).
