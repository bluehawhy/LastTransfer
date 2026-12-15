import 'package:flutter/material.dart';

import 'model.dart';
import 'host_stub.dart'
    if (dart.library.js_interop) 'host_web.dart'
    as platform;

const supportsCityView = platform.enabled;
bool? readCityPreference() => platform.readPreference();
void saveCityPreference(bool use3d) => platform.savePreference(use3d);

class CityView extends StatefulWidget {
  const CityView({
    super.key,
    required this.model,
    required this.transform,
    required this.selected,
    required this.paused,
    this.fieldCamera,
    required this.onReady,
    required this.onFailure,
  });

  final SceneModel model;
  final TransformationController transform;
  final String selected;
  final bool paused;
  final List<double>? fieldCamera;
  final VoidCallback onReady;
  final VoidCallback onFailure;

  @override
  State<CityView> createState() => platform.CityViewState();
}
