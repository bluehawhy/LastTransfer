# 3D 도시 상세 데이터

이 폴더의 `index.json`과 `*.json.gz`는 **© [OpenStreetMap contributors](https://www.openstreetmap.org/copyright)** 데이터를 바탕으로 만든 파생 데이터베이스로 [ODbL 1.0](https://opendatacommons.org/licenses/odbl/1-0/)에 따라 제공합니다. 앱 코드와 게임 연출의 라이선스를 변경하지 않습니다.

[Geofabrik South Korea 2026-12-11 스냅샷](https://download.geofabrik.de/asia/south-korea/south-korea-261211.osm.pbf), MD5 `45ce055874c6e4d6ffa0b1536fbc355c`.

- 게임의 각 역 440m 주변과 선로 205m 주변을 대상으로 도로와 건물을 뽑습니다. 실제 철도 곡선이 있는 대구는 기존 선로 지오메트리를 사용합니다. 나머지 철도 선은 게임의 연결 데이터입니다. 도로 중심선과 사용한 건물 외곽선은 OSM을 단순화하고 정수 m로 기록합니다. 관계로만 묘사된 다중 폴리곤, 작은 건물, 보행로, 터널 등은 생략합니다. 지도 상세가 없는 곳은 가짜 건물·도로로 채우지 않습니다.
- 도로는 등록된 폭, 차선 수 또는 도로 분류에 따라 폭을 설정합니다. 건물 높이는 `height`, `building:levels`, 면적·종류 기반 추정 순입니다. 아파트 분류는 원본 태그에 따릅니다. 창문·조명·재질은 연출이며 실제 건축 외관·시설로 사용하면 안 됩니다.
- 각 지도는 게임 지도와 같은 미터 좌표계에 정렬합니다. 640m 격자마다 도로는 `[도로구분, 폭×2, x, z, x, z]`, 건물은 `[건물구분, 높이×2, 출처(0=추정, 1=층수, 2=height), x, z, …]`로 보관합니다. 도로 분류는 0(서비스)–3(간선), 건물 분류는 0(기타), 1(아파트/기숙사), 2(주요 업무·시설)입니다. 점은 격자 원점 기준이며 외곽선이 격자 경계를 넘는 경우 전체 형태를 유지합니다.
- 같은 출처의 필요한 파일만 읽습니다. 처음 선택하기 전에는 다운로드가 없고, 축소하거나 범위 밖에서는 기존 노선만 표시합니다.

## 재생성

저장소 루트에서 실행:
```sh
python -m pip install osmium==4.4.0 shapely==2.2.0
python tools/scene3d/export_osm.py /path/to/south-korea-261211.osm.pbf
node --test tools/scene3d/*.mjs
```
출처를 갱신할 때는 스냅샷 URL·MD5와 생성 데이터, 투영 및 크기 테스트를 함께 갱신합니다.
