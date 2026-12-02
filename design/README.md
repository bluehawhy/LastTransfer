# 최후의 환승역 수도권 지도 시안

[수도권 지도 PNG](capital-osm.png) · [역 좌표와 연결 데이터](capital-stations.json)

서울교통공사 사이버스테이션의 역명, 역 식별자, 노선별 정차 순서를 기준으로 수도권 철도 24개 노선을 표시했다. 지도 화면에는 서울·인천·경기 주요 구간의 역 607개와 역간 연결 707개가 들어 있다. 연천, 신창, 춘천 등 화면 범위 밖으로 이어지는 구간은 지도 경계에서 잘린다. 서울역은 방어 목표 후보다. [서울교통공사 사이버스테이션](https://www.seoulmetro.co.kr/kr/cyberStation.do)

역의 위치와 지형은 OpenStreetMap에서 가져왔다. 지도는 북쪽이 위인 Web Mercator 투영을 사용한다. 노선 색 선분은 게임에서 역 사이의 이동 관계를 표시한다. 한 역에 여러 노선이 모이면 환승역으로 표시하고, 화면에 표시된 연결이 한 방향뿐인 역은 좀비 유입점 후보로 표시했다.

## 연결 데이터

- `stations`의 키는 사이버스테이션 역 식별자다. `seoulmetro_ids`는 원본 식별자를, `osm_nodes`는 좌표 대응에 사용한 OpenStreetMap 노드를 담는다.
- `connections`는 화면 범위에 들어오는 두 역의 연결과 해당 노선을 기록한다. 같은 두 역을 여러 노선이 연결하면 한 항목에 함께 기록한다.
- 서울역은 사이버스테이션에서 나뉜 지도 식별자 두 개를 방어 게임용 역 하나에 연결했다. GTX-A의 두 운행 구간은 사이버스테이션 표기에 맞춰 각각 그렸다.

지형 및 역 좌표 © OpenStreetMap contributors. OpenStreetMap 파생 위치 데이터는 ODbL 1.0으로 제공한다. 배경 벡터 타일은 OpenFreeMap과 OpenMapTiles를 사용했다. [OpenStreetMap 저작권 및 라이선스](https://www.openstreetmap.org/copyright) · [OpenFreeMap](https://openfreemap.org/) · [OpenMapTiles](https://openmaptiles.org/)
