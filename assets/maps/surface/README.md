# 8개 권역 2D·3D 공용 지면

이 폴더의 미리 압축한 `*.json.gz` 파일은 © [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)의 파생 데이터베이스로 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/)에 따라 제공합니다. 앱 코드·음악·게임 아트의 라이선스에는 영향이 없습니다.

- 원본: [Geofabrik 남한 2026-12-11](https://download.geofabrik.de/asia/south-korea/south-korea-261211.osm.pbf), MD5 `45ce055874c6e4d6ffa0b1536fbc355c`.
- 광역 화면에는 실제 주요 도로와 노출된 수면·하천·해안을 표시합니다. 복개·터널·음수 레이어 수로는 숨기며, 겹치는 수면에서도 해당 구간을 잘라냅니다. 해안은 OSM 방향과 실제 해안선이 닫는 영역으로 계산하고 원본이 충분하지 않으면 그리지 않습니다. 폭은 태그를 우선하고 누락 시 종류별 추정 폭을 사용합니다. 광역에서 줄어드는 디테일을 감안해 선과 작은 지물을 단순화합니다.
- 확대하면 역/선로 주변의 OSM 지역도로·건물 외곽선이 표시됩니다. 광주는 역 약 745m, 선로 약 340m, 나머지는 기존 도시 상세팩 범위입니다. 대구의 기존 지형/수계/도로/건물 래스터 타일은 계속 우선하고, 타일 로딩 전에는 공용 개요를 표시합니다. 도로/건물이 기록되지 않은 곳은 임의로 그리지 않습니다.
- `roads=[구분, 폭×2, x, y, …]`, `water=[폴리곤(외곽선과 홀들), …]`, `streams=[폭×2, x, y, …]`는 지도 원점 기준 정수 미터입니다. 광주의 `tiles`는 같은 투영의 640m 격자이며 다른 권역은 [기존 도시 상세팩](../../../web/scene3d/osm/README.md)을 확대 시 필요한 부분만 읽습니다. 잠긴 게임 스테이지나 다른 권역은 함께 내려받지 않습니다.
- 웹 평면/3D는 같은 배포 내부의 개요를 읽습니다. 형식이 안 맞거나 선택 데이터가 빠지면 기존 지면·역·선로와 조작은 유지됩니다. 수계와 도로는 배경만 바꾸며, 철도 경로와 게임 판정에는 영향이 없습니다.

저장소 루트에서 재생성:

```sh
python -m pip install osmium==4.4.0 shapely==2.2.0
python tools/scene3d/export_surfaces.py /path/to/south-korea-261211.osm.pbf
node --test tools/scene3d/*.mjs
```
