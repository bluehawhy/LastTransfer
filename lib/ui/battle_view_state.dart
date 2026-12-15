import 'package:flutter/widgets.dart';

/// Dialogs and lifecycle pauses do not overwrite a player's manual pause.
class BattlePause {
  bool manual = false;
  int _dialogs = 0;
  int backgroundCount = 0;
  bool get suspended => manual || _dialogs > 0;

  void openDialog() => _dialogs++;
  void closeDialog() {
    assert(_dialogs > 0);
    if (_dialogs > 0) _dialogs--;
  }

  void background() {
    backgroundCount++;
    manual = true;
  }

  void startFromGuide(int before) {
    if (before == backgroundCount) manual = false;
  }
}

enum BattleMapDisplay { flat, loading3d, city3d, unavailable3d }

/// An unset preference defaults to 3D on the web. Failure is scoped to
/// the current battle, never written over the player's preference.
class BattleMapMode {
  BattleMapMode({required bool supports3d, bool? saved3d})
    : _display = supports3d && saved3d != false
          ? BattleMapDisplay.loading3d
          : BattleMapDisplay.flat;

  BattleMapDisplay _display;
  BattleMapDisplay get display => _display;
  bool get wants3d => switch (_display) {
    BattleMapDisplay.loading3d || BattleMapDisplay.city3d => true,
    _ => false,
  };

  bool toggle() {
    _display = wants3d ? BattleMapDisplay.flat : BattleMapDisplay.loading3d;
    return wants3d;
  }

  void ready() {
    if (_display == BattleMapDisplay.loading3d) {
      _display = BattleMapDisplay.city3d;
    }
  }

  void fail() {
    if (wants3d) _display = BattleMapDisplay.unavailable3d;
  }
}

/// Translates the common fit-contain plane without changing its world anchor.
class BattleViewport {
  BattleViewport(this.viewport, this.map)
    : image = applyBoxFit(BoxFit.contain, map, viewport).destination;

  final Size viewport, map, image;
  double get fit => image.width / map.width;
  Offset get center => viewport.center(Offset.zero);
  Offset get _inset => Offset(
    (viewport.width - image.width) / 2,
    (viewport.height - image.height) / 2,
  );

  Offset mapAt(Matrix4 matrix, Offset point) =>
      ((point - Offset(matrix[12], matrix[13])) / matrix.getMaxScaleOnAxis() -
          _inset) /
      fit;

  Matrix4 centered(Offset anchor, double scale) {
    final p = center - (_inset + anchor * fit) * scale;
    return Matrix4.identity()
      ..translateByDouble(p.dx, p.dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  Matrix4 preserve(BattleViewport old, Matrix4 matrix, double max) {
    final scale = matrix.getMaxScaleOnAxis();
    if (scale <= 1.00001 || old.fit <= 0 || fit <= 0) return Matrix4.identity();
    final next = (scale * old.fit / fit).clamp(1.0, max).toDouble();
    return next <= 1
        ? Matrix4.identity()
        : centered(old.mapAt(matrix, old.center), next);
  }
}
