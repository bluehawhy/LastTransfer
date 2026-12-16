import 'dart:math' as math;

/// World scale, not an InteractiveViewer zoom multiplier: all eight regional
/// maps start at different fit scales. A small viewport may cap below 2.5 px/m.
double fieldThreshold(double maxPixelsPerMeter) =>
    math.min(2.5, maxPixelsPerMeter * .9);

/// Only deliberate zoom-in can enter the field. Pans, automatic camera
/// updates, resize, station search and returning to the map never do.
String? zoomStation({
  required double previous,
  required double current,
  required double maxPixelsPerMeter,
  required double width,
  required double height,
  required double focusX,
  required double focusY,
  required Iterable<({String id, double x, double y})> stations,
  required String selected,
}) {
  if (current <= previous + .00001 ||
      current < fieldThreshold(maxPixelsPerMeter) ||
      width <= 0 ||
      height <= 0) {
    return null;
  }
  // Do not teleport across town when inspecting open terrain. The cursor
  // takes priority; a central station is a fallback for offset pinches.
  String? primary, central;
  double cursor = math.min(165, .4 * math.min(width, height));
  double center = math.min(92, .24 * math.min(width, height));
  for (final s in stations) {
    if (s.x < 0 || s.x >= width || s.y < 0 || s.y >= height) continue;
    final point = math.sqrt(
      math.pow(s.x - focusX, 2) + math.pow(s.y - focusY, 2),
    );
    final middle = math.sqrt(
      math.pow(s.x - width / 2, 2) + math.pow(s.y - height / 2, 2),
    );
    if (point < cursor || (point == cursor && s.id == selected)) {
      primary = s.id;
      cursor = point;
    }
    if (middle < center || (middle == center && s.id == selected)) {
      central = s.id;
      center = middle;
    }
  }
  return primary ?? central;
}
