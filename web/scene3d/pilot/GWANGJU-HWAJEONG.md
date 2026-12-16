# 광주 화정역 500m 3D 지리 데이터 파일럿

노멀 캠페인의 **STAGE 01 · 광주 · 화정 방어선**에 사용하는 실제 지리 데이터다.
다른 역·권역과 대구 반월당 파일럿의 원본을 그대로 유지한다. 역·노선·타워·좀비의
게임 좌표와 규칙을 추가하거나 변경하는 데이터가 아니다.

| 레이어 | 파일 범위 · 출처 |
| --- | --- |
| 건물 | 1,307개 윤곽: OpenStreetMap 유래 207개, 동아시아 지붕 경계 추출 자료 1,100개. 500m 원과 교차하는 원본 1,310개 중 작은 잘림 조각은 제외했다. 중심이 500m 안인 표시 윤곽은 1,279개다. 실제 목록에는 화정동서부시장, 해피투모루주상복합, 광주서석중·고등학교 건물이 포함된다. |
| 도로 | 186개 실제 구간의 중심선. 상무대로, 화운로, 군분로와 이면도로·보행로. 폭은 9개 차로 태그 추정 + 177개 도로 유형 추정이며 실측 값이 아니다. 차로 수·일방통행은 지도에서 확인된 태그만 보존한다. |
| 횡단보도·신호 | OSM에 표시된 횡단 경로 3개와 화정사거리 일대 신호 노드 2개. 신호 노드는 실제 지도 표지 지점이지 개별 신호등 구조의 측량이 아니다. 도색과 집기는 게임용 재구성이다. |
| 지하철 출구 | OSM에 화정역으로 명시된 1·2·3·4번 지상 출입구 좌표. [광주교통공사 승강기 안내](https://www.grtc.co.kr/subway/faq/board/13?page=3)는 2번 출구 및 화정공원 쪽의 엘리베이터 위치 관계만 확인한다. 엘리베이터의 별도 실측 좌표나 계단 방향·출입구 모양으로 사용하지 않는다. |
| 녹지·수계 | 화정근린공원 등 OSM 공원 경계 2개. 500m 원 안에는 해당 OSM 원본의 노출 수계가 없으며, 광주천이라는 이름을 가진 가장 가까운 노출 구간은 약 1.48km 떨어져 있다. 화정역에 하천을 그려 넣지 않는다. 기존 광주 권역 지도에서는 실제 광주천을 그대로 본다. |

건물 높이에는 확인된 실측·층수 값이 없어 모든 높이가 게임용 추정이다.
정확한 외벽 재질·형태·상가 간판의 재현을 뜻하지 않는다.
광주교통공사 [사이버스테이션](https://www.grtc.co.kr/cyber?timetable=10)과
국가철도공단 [광주 에스컬레이터 15041362](https://www.data.go.kr/data/15041362/fileData.do)는
시설 사실의 참고 출처이며 출입구의 경위도 측량이 아니다.
[국토부 GIS 건물 통합 정보 15083092](https://www.data.go.kr/data/15083092/fileData.do)는
VWorld 로그인이 필요한 원자료를 받지 못했고,
[전국신호등표준데이터 15028198](https://www.data.go.kr/data/15028198/standard.do)는
화정역 주변 원본 위치를 검증하지 못해 둘 다 사용하지 않았다.
[서구 가로등 위치 15113446](https://www.data.go.kr/data/15113446/fileData.do?recommendDataYn=Y)는
공개 목록과 좌표 필드만 확인했으나 원본 다운로드를 검증하지 못해 포함하지 않았다.

## 좌표·라이선스

`gwangju-hwajeong.json.gz`는 로컬 `[동쪽 m, 북쪽 m]` 좌표, 스키마 1,
`regional-linear` 투영이다. 중심은 `design/gwangju-stations.json`의
화정역 좌표(경도 126.8768469, 위도 35.1519537). 모든 광주 노선역 경계에서
`DaeguMapGeometry.fromNetwork`와 동일한 투영·배율을 계산한다:
`x = gameCenter[0] + e / metersPerGameUnit`,
`y = gameCenter[1] - n / metersPerGameUnit`.
대구 파일럿의 EPSG:3857 아틀라스 보정을 화정역에 사용하지 않는다.
건물·공원의 `rings` 첫 배열은 외곽, 나머지는 실제 내부 빈 구역이다.
`water`와 `greens`는 선택적 지리 레이어다. 기존 광주 권역 지도와
다른 권역의 타일은 이 파일을 필요로 하지 않는다.

- 도로·출구·신호·녹지: **© OpenStreetMap contributors**,
  [ODbL 1.0](https://www.openstreetmap.org/copyright),
  [Geofabrik South Korea](https://download.geofabrik.de/asia/south-korea.html)
  2026-12-11 추출. 원본 위치에서 반경에 맞게 가공했다.
- 건물: [Overture Maps Foundation 2026-11-18.0 Buildings](https://docs.overturemaps.org/attribution/#buildings),
  ODbL 1.0. 원본 © OpenStreetMap contributors 및 Qian Shi 외
  [Large-scale building extraction dataset in East Asia](https://doi.org/10.5281/zenodo.8174931)
  (업스트림 CC BY 4.0)의 지붕 윤곽. 건물별 출처·높이 근거를 패키지에 남긴다.
- 출구 주변 승강기 연결 사실: 광주교통공사. 지도 출처 표기는 3D 화면에서도 확인할 수 있다.

## 오프라인 재생성

Python 3.12, `osmium==4.4.0`, `shapely==2.2.0`, `pyarrow==26.0.1`.
반월당용 CSV는 필요하지 않다. 다운로드한 한국 PBF/Parquet/GeoJSON 원본은 앱에
포함하지 않는다. 브라우저는 배포된 같은 출처의 작은 gzip만 읽으며
Overture 또는 Geofabrik에 게임 실행 중 요청하지 않는다.

1. Geofabrik의 `south-korea-261211.osm.pbf` (MD5
   `45ce055874c6e4d6ffa0b1536fbc355c`)를 받는다.
2. 화정 bbox의 공개 Overture 원자료를 추출한다.
   ```sh
   python tools/scene3d/fetch_gwangju_hwajeong_overture.py hwajeong-buildings.geojson
   ```
   원본 [공개 Azure Parquet](https://overturemapswestus2.blob.core.windows.net/release/2026-11-18.0/theme=buildings/type=building/part-00497-a96e1b30-8259-53eb-9460-c1c0e48be835-c000.zstd.parquet),
   ETag `0x8DF4597A843A058`, 원본 길이 521,392,328 B.
   두 HTTP 범위의 SHA-256을 검증한다:
   `520343752–521392327` (footer),
   `127742927–131531799` (row group 32, SHA-256
   `e11e4e7729efccc652d1acbd710ab0acd68d132689c897f035bffaacbd03f1c8`).
   같은 원본이 로컬에 있으면 `--parquet`로 지정할 수 있다.
   추출된 2,385건 bbox GeoJSON SHA-256:
   `cfe3b24d5879a52e7dba12bd7b2738edc756923d480da5c5cb638f910a2ca116`.
3. 앱 패키지를 생성하고 검증한다.
   ```sh
   python tools/scene3d/export_gwangju_hwajeong.py \
     --osm south-korea-261211.osm.pbf \
     --overture hwajeong-buildings.geojson
   python tools/scene3d/check_gwangju_hwajeong.py
   ```
   고정 결과 SHA-256:
   `e1c18cf67b4e36ab45a22fc7753432c84ac857756ae62b69e3d33355ea2da95e`.

## 게임 화면에서 검수

홈에서 **방어 작전 시작 → 작전 준비 → 현재 작전 출전 → 작전 시작**을 누르면
Stage 01 기본 3D 전술 지도에서 파일럿을 바로 볼 수 있다. **현장 시점**에서
상무대로·화운로 일대에 맞춘 지상 관측으로 바뀌고, **출입구 보기**가
화정근린공원 쪽의 2번 출구 관측점으로 이동한다. **역 중심**으로 복귀한다.

화정역과 인접 두 선로 구간은 실제 지하이므로 이 관측에서는 기존 가상의
지상 승강장과 열차를 사용하지 않는다. 새 데이터 요청이 실패해도 기존 도시
타일을 사용한 지상 관측과 평면 지도가 계속 작동한다.
출구의 표식·나무·파편·점포 셔터는 출처에 기록된 실제 위치나 용도에 얹은
게임 연출이며, 현실의 지상 계단·승강기 구조에 대한 안내가 아니다.

대구 반월당과 같은 640m 셀과 근거리 외벽 54동 상한으로 렌더링한다.
타워 배치 위치와 사거리는 그대로이고, 지상에 발이 파묻히지 않도록 3D
그림의 수직 위치만 보정한다. 추가 브라우저 렌더러 검증:
`node --test tools/scene3d/hwajeong.test.mjs tools/scene3d/banwoldang.test.mjs`.
