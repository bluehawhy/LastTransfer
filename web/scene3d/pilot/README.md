# 반월당 실제 도시 파일럿, 500m

광주 Stage 01 자료는 [화정역 파일럿](GWANGJU-HWAJEONG.md)을 참고한다.

반월당역 하나에만 적용하는 시각화 데이터다. 역 중심 WGS84
**35.8655108, 128.5934097**은 기존 게임 `design/daegu-stations.json` 기준이다.
철도·전투 그래프, 출구 이동 가능성, 일반 도시 타일, 다른 권역 규칙은 바꾸지 않는다.
물리적으로 실측한 지도나 대피 안내용 자료가 아니다.

## 원본과 범위

| 레이어 | 데이터 / 실제로 확인한 내용 |
|---|---|
| 건물 윤곽 | [Overture Maps Foundation: Buildings](https://docs.overturemaps.org/attribution/#buildings) 2026-11-18.0. **1,345** 원본 도형 교차, **1,329** 도형 표시(500m 경계 자투리 6m² 미만 제외). **1,220**은 OpenStreetMap 유래, **109**는 Qian Shi et al.의 동아시아 위성영상 윤곽([Zenodo](https://doi.org/10.5281/zenodo.8174931), 출처 CC BY 4.0). Overture 제공 레이어는 ODbL 1.0. 기존 지역용 단순 모델에서 이 구역에 있던 13개뿐인 건물에 비해 국소 밀도를 크게 높인다. 13/1,296 비교는 동일한 중심점 기준의 기존 건물/원본 건물 비교이며, 표시 도형 교차 수와는 별개다. |
| 층·높이 | 원본 건물 실측 높이 **0**. 45개 데이터 태그 층수 + 더현대 대구 공개 층별 안내 1F~9F 한 건을 높이 추정에 사용하며 나머지 1,283개는 용도/바닥 면적 기반 게임 모델. 공개층수와 건축물대장 법정 층수는 같은 개념으로 보지 않는다. 더현대의 37.8m는 9×4.2m 가정이며 실측 높이가 아니다. |
| 도로 | [Geofabrik South Korea](https://download.geofabrik.de/asia/south-korea.html) 2026-12-11의 OpenStreetMap, ODbL 1.0. **171** 도로/보행 연결선. 달구벌대로·중앙대로·동성로와 실제 골목 형상을 사용. `widthSource`가 `osm-width`일 때만 OSM 폭 태그, 나머지는 차로 수/등급 기반 게임 추정. 지하·덮개·음수 위치의 선은 지상에 그리지 않는다. |
| 횡단보도·신호 | 동일 OSM의 **10** 횡단 지점: 신호형 7, 줄무늬 태그 3. **별도의 실제 신호등 기둥 포인트 0**. 렌더러가 횡단 위치에 조명·기둥을 그려도 위치·배치는 시각화 표식이지 신호등 실측점이 아니다. |
| 지하철 출구 | **23** 번호 중 **8**개(1·5·9·10·13·18·19·21)는 [대구교통공사 2호선 지상 에스컬레이터 위치정보 15162006](https://www.data.go.kr/data/15162006/fileData.do)의 실제 좌표를 우선 사용. 나머지는 OSM 출입구. 공공데이터포털 이용허락범위 제한 없음. 공식 자료는 에스컬레이터가 있는 위치일 뿐 전체 출구 목록이나 출구 방향·계단 구조를 제공하지 않는다. |
| 더현대 대구 | 건물 윤곽은 Overture/OSM의 GERS `1902bde0-14bb-4048-97bd-68c467557248`. [현대백화점 오시는 길](https://e-hyundai.com/newPortal/DP/WC/WC000000_V.do?branchCd=B00146000&n=2)의 18번 출구 연결 사실과 [층별 안내](https://e-hyundai.com/newPortal/DP/FG/FG000000_V.do?branchCd=B00146000)의 공개 영업층 사실만 썼다. 공식 18번 에스컬레이터는 35.8661768, 128.5909396이며 근처 OSM 출입구와 약 6.7m 차이 난다. 같은 지점에 별도 출입구를 중복 표시하지 않으며 통로의 실제 평면·외장재·측량 높이는 미확인이다. |

[국토교통부 GIS건물통합정보 15083092](https://www.data.go.kr/data/15083092/fileData.do)는
SHP·공공누리 제1유형으로 확인했으나 VWorld 원본 내려받기에서 로그인을
요구하여 SHP·CRS·세움터 속성은 이 버전에 포함되지 않았다.
[전국신호등표준데이터 15028198](https://www.data.go.kr/data/15028198/standard.do)와
[대구 교차로 신호제어기 15145151](https://www.data.go.kr/data/15145151/fileData.do)는
반월당 주변에 사용할 원본 공간 레코드를 확인하지 못해 포함하지 않았다.
별도 Esri 행안부 전자지도·Microsoft·비상업용 연구 데이터도 사용하지 않았다.
데이터 자체와 게임의 코드·재질을 구분하고, 지도 화면에서 Overture,
© OpenStreetMap contributors 및 공식 자료 출처를 확인할 수 있게 한다.

## 좌표와 스키마

`banwoldang.json.gz`는 `schema:1`이며 압축 전후 모두 오프라인 빌드 가능하다.
점은 `[동쪽 m, 북쪽 m]`. EPSG:3857 원점 차이에 반월당 중심 위도 보정
(`cos(lat)`)을 적용한다. 기존 대구 논리 맵으로 옮길 때
`x = gameCenter[0] + e / metersPerGameUnit`,
`y = gameCenter[1] - n / metersPerGameUnit`.
목록의 ID는 레이어별 고유. `rings`의 첫 링은 외곽, 나머지는 실제 빈 내부.
`h`는 렌더링 높이(m), `heightSource`/ `levelsSource`는 근거.
도로 `oneway`: 정방향 1, 역방향 -1, 명시적 양방향 0, 미확인 `null`.
공식 출구에 가까운 별도 OSM 좌표는 `entrance`에만 남긴다.
추가 원자료가 없으면 500m 밖에서는 기존 일반 지도 데이터가 표시된다.

## 재생성 / 검증

Python 3.11 이상. `osmium 4.4.0`, `shapely 2.2.0`, Overture 원본 추출에
`pyarrow`를 사용했다. 원본 토지/출구 전체 데이터는 이 앱에 저장하지 않으며
공식 소스는 빌드 때만 필요하다.

1. Geofabrik에서 `south-korea-261211.osm.pbf` (MD5
   `45ce055874c6e4d6ffa0b1536fbc355c`)를 받는다.
2. `python tools/scene3d/fetch_banwoldang_overture.py banwol-buildings.geojson`:
   고정 release·공개 Azure shard ETag·두 HTTP byte range의 SHA-256·정확한
   bbox GeoJSON SHA-256를 검증한다. 전체 Parquet가 있다면
   `--parquet path/to/shard.parquet`를 사용한다. 일반 Overture CLI도 같은
   지역을 조회할 수 있지만 속성 순서와 원본 필터 차이로 정확한 재현은 위
   검증 스크립트를 사용한다.
3. 공공데이터포털 15162006에서 `도시철도 2호선 역사별 지상 에스컬레이터 위치정보.csv`를
   받는다. 검증한 공개 다운로드의 `atchFileId=FILE_000000007630896`, `fileDetailSn=1`.
   SHA-256은 `fc7f3c5a1f6194b5bd1cde68e43ad5bc2c8ffb19a46901b3dcac3ef3e4c73eea`.
4. 실행:
   ```sh
   python tools/scene3d/export_banwoldang.py \
     --osm south-korea-261211.osm.pbf \
     --overture banwol-buildings.geojson \
     --exit-csv '도시철도 2호선 역사별 지상 에스컬레이터 위치정보.csv'
   python tools/scene3d/check_banwoldang.py
   ```

## 게임에서 확인하는 방법 / 검수 경계

노멀 캠페인의 **STAGE 04 → 반월당 방어선 → 현장 시점**에서
실제 도로와 건물 윤곽을 확인하고, **18번 출구 주변**으로 관측점을
옮긴다. **역 중심**과 **전술 지도**는 각각 원래 관측점과 지도로 되돌린다.
확대·드래그는 기존 현장 모드와 같다. 출구 관측점은 좀비·타워·방어 목표
좌표를 바꾸지도, 새 배치 장소를 만들지도 않는다.

건물 외장, 창호·셔터, 조명, 보도 높이, 차선 도색, 정차 차량·가로수·
잔해, 출구 주변 안내판은 실제 좌표 위에 만든 게임용 재구성이다.
특히 18번 안내판은 공개 좌표와 연결 사실을 나타내기 위한 **재구성 표지**이며,
현실의 표지 모양이나 출구 방향·계단 형태를 재현한 것이 아니다.
높이 값이 없는 건물을 실측으로 표현하지 않는다. 출처는 3D 화면 하단에도 표시한다.

기존 640m 도시 타일을 유지하고 한 지역 데이터만 추가로 불러온다.
근거리 외벽 디테일 최대 54동, 하나의 1024px 현장 그림자 프러스텀,
수평 뷰 범위 제한과 도형 배치로 웹 부하를 제어한다.
패키지 실패 시 기존 일반 도시/현장 표시로 계속 플레이할 수 있다.
자동 검증: `node --test tools/scene3d/banwoldang.test.mjs`.
