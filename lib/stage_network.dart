import 'dart:convert';

import 'package:flutter/services.dart';

import 'ui/game_style.dart';

/// Resolve the briefing against the same campaign's arrival data. Station IDs
/// are opaque (including leading zeros), even where the ID happens to be a name.
Future<Map<String, dynamic>> loadStageNetwork(int stage) async {
  final key = stageMapKey(stage);
  final name = stageTargetStation(stage);
  final plan = jsonDecode(
    await rootBundle.loadString('design/stage-difficulty.json'),
  ) as Map<String, dynamic>;
  final region = plan['maps'][key] as Map<String, dynamic>;
  final target = (region['targets'] as List).singleWhere(
    (entry) => entry['name'] == name,
    orElse: () => throw FormatException('목표역 정보 없음: $key / $name'),
  );
  final network = jsonDecode(
    await rootBundle.loadString('design/${region['network']}'),
  ) as Map<String, dynamic>;
  final id = target['station_id'] as String;
  final stations = network['stations'] as Map<String, dynamic>;
  if (stations[id]?['name'] != name) {
    throw FormatException('목표역 불일치: $key / $id');
  }
  network['target_candidate'] = id;
  network['spawn_station_ids'] = <String>[
    for (final arrival in target['arrivals'] as List)
      arrival['spawn_station_id'] as String,
  ];
  return network;
}
