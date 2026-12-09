import 'dart:ui' show Offset;

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:last_transfer/daegu_map_geometry.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Map<String, dynamic> network;
  late DaeguMapGeometry geometry;

  setUpAll(() async {
    network = Map<String, dynamic>.from(
      jsonDecode(
        await rootBundle.loadString('design/daegu-stations.json'),
      ) as Map,
    );
    geometry = DaeguMapGeometry.fromNetwork(network);
  });

  test('builds route geometry for the full 91-station network', () {
    expect(geometry.stationPoints, hasLength(91));
    expect(geometry.routePaths.keys, containsAll(['1호선', '2호선', '3호선']));
  });

  test('every network connection samples its endpoint stations', () {
    final connections = network['connections'] as List;
    for (final connection in connections) {
      final stations = connection['stations'] as List;
      final from = stations[0] as String;
      final to = stations[1] as String;

      expect(geometry.lineForConnection(from, to), isNotNull);
      expect(
        (geometry.pointAlongConnection(from, to, 0) -
                geometry.stationPoints[from]!)
            .distance,
        lessThan(.001),
      );
      expect(
        (geometry.pointAlongConnection(from, to, 1) -
                geometry.stationPoints[to]!)
            .distance,
        lessThan(.001),
      );
      expect(
        (geometry.pointAlongConnection(from, to, .5) -
                geometry.stationPoints[from]!)
            .distance,
        greaterThan(0),
      );
    }
  });

  test('station hit testing uses the projected map positions', () {
    final point = geometry.stationPoints['반월당']!;

    expect(geometry.nearestStation(point, radius: 1), '반월당');
    expect(
      geometry.nearestStation(const Offset(-1000, -1000), radius: 20),
      isNull,
    );
  });

  test('station names expand with zoom and stay visible for selection', () {
    final regularStation = (network['stations'] as Map<String, dynamic>)
        .entries
        .firstWhere((entry) {
          final station = entry.value as Map<String, dynamic>;
          return (station['lines'] as List).length == 1 &&
              station['degree'] != 1;
        })
        .key;

    expect(
      geometry.shouldShowStationName(regularStation, zoom: 1),
      isFalse,
    );
    expect(
      geometry.shouldShowStationName(regularStation, zoom: 2),
      isFalse,
    );
    expect(
      geometry.shouldShowStationName(regularStation, zoom: 6.5),
      isFalse,
    );
    expect(
      geometry.shouldShowStationName(
        regularStation,
        zoom: 1,
        selected: true,
      ),
      isTrue,
    );
    expect(
      geometry.shouldShowStationName('반월당', zoom: 1),
      isTrue,
    );
  });
}
