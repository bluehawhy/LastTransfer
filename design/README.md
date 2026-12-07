# 최후의 환승역 지역별 지도 시안

| 지역 | PNG 시안 | 역 좌표·연결 | 범위 | 공식 기준 |
| --- | --- | --- | --- | --- |
| 수도권 | [PNG](capital-osm.png) | [JSON](capital-stations.json) | 24개 노선 · 607역 · 707연결 | [서울교통공사](https://www.seoulmetro.co.kr/kr/cyberStation.do) |
| 서울특별시 | [PNG](seoul-city-osm.png) | [JSON](seoul-city-stations.json) | 시 경계 안 19개 노선 · 308역 · 384연결 | [서울교통공사](https://www.seoulmetro.co.kr/kr/cyberStation.do) |
| 부산권 | [PNG](busan-osm.png) | [JSON](busan-stations.json) | 부산 1~4호선, 부산김해경전철, 동해선 부전~태화강 · 147역 · 152연결 | [부산교통공사](https://data.humetro.busan.kr/homepage/cyberstation/map.do) |
| 부산광역시 | [PNG](busan-city-osm.png) | [JSON](busan-city-stations.json) | 시 경계 안 6개 노선 · 124역 · 129연결 | [부산교통공사](https://data.humetro.busan.kr/homepage/cyberstation/map.do) |
| 대구권 | [PNG](daegu-osm.png) | [JSON](daegu-stations.json) | 대구 1~3호선, 하양 연장 포함 · 91역 · 91연결 | [대구교통공사](https://www.data.go.kr/data/15119035/fileData.do) |
| 인천 | [PNG](incheon-osm.png) | [JSON](incheon-stations.json) | 인천 1·2호선, 7호선 까치울~석남 · 68역 · 68연결 | [인천교통공사](https://www.ictr.or.kr/main/railway/guidance/map.jsp) |
| 광주 | [PNG](gwangju-osm.png) | [JSON](gwangju-stations.json) | 1호선 평동~녹동 · 20역 · 19연결 | [광주교통공사](https://www.grtc.co.kr/cyber?timetable=19) |
| 대전 | [PNG](daejeon-osm.png) | [JSON](daejeon-stations.json) | 1호선 판암~반석 · 22역 · 21연결 | [대전교통공사](https://www.djtc.kr/kor/stationInfo.do?stationCode=102) |

부산권의 서면, 대구권의 반월당, 인천의 인천시청은 방어 목표 후보다. 단일 노선 맵인 광주와 대전에는 각각 화정과 정부청사를 임시 거점으로 표시했다.

[맵별 목표역과 난이도](stage-difficulty.md) · [유입점별 거리 및 목표역 데이터](stage-difficulty.json)

## 지하·지상·고가 선로 시안

| 지도 | 선로 유형 PNG | 지하 | 지상 | 고가·교량 | 혼합 | 미확인 |
| --- | --- | ---: | ---: | ---: | ---: | ---: |
| 수도권 광역 | [PNG](capital-track.png) | 445 | 113 | 70 | 77 | 23 |
| 서울특별시 | [PNG](seoul-city-track.png) | 297 | 36 | 19 | 25 | 15 |
| 부산권 | [PNG](busan-track.png) | 85 | 4 | 45 | 18 | 0 |
| 부산광역시 | [PNG](busan-city-track.png) | 85 | 4 | 28 | 12 | 0 |
| 대구권 | [PNG](daegu-track.png) | 58 | 1 | 29 | 3 | 0 |
| 인천 | [PNG](incheon-track.png) | 58 | 1 | 2 | 7 | 0 |
| 광주 | [PNG](gwangju-track.png) | 17 | 0 | 0 | 2 | 0 |
| 대전 | [PNG](daejeon-track.png) | 21 | 0 | 0 | 0 | 0 |

노선별 역간 연결을 집계했다. 같은 두 역을 여러 노선이 연결하면 노선마다 분류한다. PNG에는 역간 연결을 유형별로 색칠했다. 각 지도 JSON의 `track_profile`에는 노선별 유형과 근거가 된 OpenStreetMap 선로 ID를 기록했다.

OpenStreetMap의 연결된 철도 선로를 역과 대조했다. 터널이나 지하 표기가 있는 부분은 **지하**, 교량 또는 고가로 표시된 부분은 **고가·교량**, 그 외 경로는 태그 기준 **지상**으로 분류했다. 터널을 포함하지 않는 지상·교량 연결은 길이 비중이 큰 쪽을 대표 유형으로 표시하고, 세부 구간은 `osm_parts`에 남겼다. 선로 일치 여부가 모호하면 **미확인**으로 표시했다. 교량에는 하천을 건너는 짧은 교량도 포함된다. [Geofabrik 한국 추출본](https://download.geofabrik.de/asia/south-korea.html) · [OSM 터널 태그](https://wiki.openstreetmap.org/wiki/Key:tunnel) · [OSM 교량 태그](https://wiki.openstreetmap.org/wiki/Key:bridge)

**혼합 구간**은 지하와 지상 또는 고가가 한 역간 연결에 있는 경우다. 게임에서는 역간 이동 거리의 **50% 지점**에서 전환한다. `game_sections`의 두 유형은 `connections.stations`에 적힌 순서 기준이고, 역방향은 순서를 뒤집는다. 터널을 여러 차례 드나들면 지하 비중이 큰 쪽을 지하 절반으로 정했다. PNG의 색이 바뀌는 점은 게임 기준이며, 실제 태그 순서는 `osm_parts`에서 확인할 수 있다.

## 서울특별시와 부산광역시

서울특별시는 종로3가, 부산광역시는 서면을 방어 목표 후보로 삼았다. 도시 시안에는 기존 광역 시안에서 역 대표 좌표가 행정구역 경계 안에 들어오는 역을 사용했다. 두 역 모두 시 안에 있는 연결을 그렸으며, 시 밖의 다음 역으로 이어지는 내부 역은 분홍색 테두리로 표시했다. 연결 데이터의 `boundary_entries`에는 해당 노선과 시 밖의 다음 역 이름이 들어 있다. 부산 PNG는 철도망을 중심으로 잡아 먼바다 행정구역 일부가 화면 밖에 있다. [서울특별시 경계](https://www.openstreetmap.org/relation/2297418) · [부산광역시 경계](https://www.openstreetmap.org/relation/2396450)

## 수도권

서울교통공사 사이버스테이션의 역명, 역 식별자, 노선별 정차 순서를 기준으로 수도권 철도 24개 노선을 표시했다. 지도 화면에는 서울·인천·경기 주요 구간의 역 607개와 역간 연결 707개가 들어 있다. 연천, 신창, 춘천 등 화면 범위 밖으로 이어지는 구간은 지도 경계에서 잘린다. 서울역은 방어 목표 후보다. [서울교통공사 사이버스테이션](https://www.seoulmetro.co.kr/kr/cyberStation.do)

역의 위치와 지형은 OpenStreetMap에서 가져왔다. 지도는 북쪽이 위인 Web Mercator 투영을 사용한다. 노선 색 선분은 게임에서 역 사이의 이동 관계를 표시한다. 한 역에 여러 노선이 모이면 환승역으로 표시하고, 화면에 표시된 연결이 한 방향뿐인 역은 좀비 유입점 후보로 표시했다.

## 연결 데이터

- `stations`는 게임 맵의 역 목록이다. 수도권의 `seoulmetro_ids`와 지역별 파일의 `official_ids`는 공식 역 식별자를 담는다. `osm_nodes`는 좌표 대응에 사용한 OpenStreetMap 노드를 담는다.
- `connections`는 화면 범위에 들어오는 두 역의 연결과 해당 노선을 기록한다. 같은 두 역을 여러 노선이 연결하면 한 항목에 함께 기록한다.
- 대구교통공사 원본 표에서 중앙로와 방촌에 중복 기재된 역번호 140은 노선 순서에 맞춰 중앙로를 131로 정리했다. 부산 1호선과 동해선의 부전·동래·좌천은 서로 다른 위치의 역으로 표시했다.
- 서울역은 사이버스테이션에서 나뉜 지도 식별자 두 개를 방어 게임용 역 하나에 연결했다. GTX-A의 두 운행 구간은 사이버스테이션 표기에 맞춰 각각 그렸다.

지형 및 역 좌표 © OpenStreetMap contributors. OpenStreetMap 파생 위치 데이터는 ODbL 1.0으로 제공한다. 배경 벡터 타일은 OpenFreeMap과 OpenMapTiles를 사용했다. [OpenStreetMap 저작권 및 라이선스](https://www.openstreetmap.org/copyright) · [OpenFreeMap](https://openfreemap.org/) · [OpenMapTiles](https://openmaptiles.org/)
