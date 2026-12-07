# 대구 방어 지도 프로토타입

대구 1~3호선 91개 역을 실제 위치에 배치한 기울어진 버드뷰 지도다. 지도를 확대하면 OpenStreetMap에 등록된 명소와 동 행정복지센터의 이름을 볼 수 있다. 동별 시설 표시는 OSM에 등록된 좌표 기준이며 모든 동의 대표 명소를 완전히 포함하지는 않는다. 선로 유형별로 지하·지상·고가·혼합을 볼 수 있다. 혼합 구간의 흰 점은 게임의 역간 50% 전환 지점이다. 역을 선택하면 인접 선로를 이동 방향 기준으로 확인할 수 있다.

저장소 루트에서 `python3 -m http.server 8000`을 시작한 뒤 브라우저에서 `http://localhost:8000/prototype/`을 연다.

타워 7종 중 하나를 골라 역당 1기, 대구 전역에 최대 12기까지 시험 배치할 수 있다. 배치 취소는 시안 확인용이다. 전투와 코인 소비는 구현 범위 밖에 있다.

역 위치와 선로 유형은 [대구 연결 데이터](../design/daegu-stations.json)를 사용한다. 배경 지형은 OpenFreeMap과 OpenMapTiles를 거쳐 OpenStreetMap에서 가져왔다. [OpenStreetMap 저작권](https://www.openstreetmap.org/copyright)
