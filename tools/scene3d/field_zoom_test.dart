import '../../lib/ui/field_zoom.dart';

void main() {
  final points = [
    (id: 'a', x: 200.0, y: 300.0),
    (id: 'b', x: 364.0, y: 185.0),
    (id: 'outside', x: 425.0, y: 299.0),
  ];
  String? zoom(
    double before,
    double after, {
    double x = 200,
    double y = 300,
    double max = 8,
    bool empty = false,
  }) => zoomStation(
    previous: before,
    current: after,
    maxPixelsPerMeter: max,
    width: 400,
    height: 600,
    focusX: x,
    focusY: y,
    selected: 'a',
    stations: empty ? points.skip(2) : points,
  );
  void expect(Object? actual, Object? expected) {
    if (actual != expected) throw StateError('$actual != $expected');
  }

  expect(zoom(.8, 2.49), null);
  expect(zoom(2.49, 2.5), 'a');
  expect(zoom(2.4, 2.8, x: 360, y: 189), 'b');
  expect(zoom(2.4, 2.8, x: 24, y: 510), 'a');
  expect(zoom(2.5, 2.5), null);
  expect(zoom(3, 2.8), null);
  expect(zoom(1.7, 1.81, max: 2), 'a');
  expect(zoom(2.4, 3, empty: true, x: 390), null);
  expect(zoom(3.1, 3.2), 'a');
}
