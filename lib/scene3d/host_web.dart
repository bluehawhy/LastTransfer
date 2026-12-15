import 'dart:js_interop';

import 'package:flutter/rendering.dart' show PlatformViewHitTestBehavior;
import 'package:flutter/widgets.dart';

import '../daegu_map_geometry.dart';
import 'host.dart';

const enabled = true;
const _mapViewKey = 'last-transfer.map-view.v1';

@JS('window.localStorage')
external _LocalStorage get _storage;

extension type _LocalStorage(JSObject _) implements JSObject {
  external JSString? getItem(JSString key);
  external void setItem(JSString key, JSString value);
}

bool? readPreference() {
  // Privacy modes may deny storage without making the 3D renderer unusable.
  try {
    return switch (_storage.getItem(_mapViewKey.toJS)?.toDart) {
      '3d' => true,
      '2d' => false,
      _ => null,
    };
  } catch (_) {
    return null;
  }
}

void savePreference(bool use3d) {
  try {
    _storage.setItem(_mapViewKey.toJS, (use3d ? '3d' : '2d').toJS);
  } catch (_) {
    // A choice still applies immediately to the current battle.
  }
}

@JS('LastTransfer3D.mount')
external _Session _mount(
  JSObject host,
  JSString world,
  JSFunction ready,
  JSFunction failed,
);

extension type _Session(JSObject _) implements JSObject {
  external void frame(JSString json);
  external void camera(double x, double y, double scale);
  external void dispose();
}

class CityViewState extends State<CityView> {
  _Session? _session;
  Size? _size;

  void _status(bool ready) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) (ready ? widget.onReady : widget.onFailure)();
    });
    WidgetsBinding.instance.scheduleFrame();
  }

  void _create(Object element) {
    if (!mounted) return;
    try {
      _session = _mount(
        element as JSObject,
        widget.model.world.toJS,
        (() => _status(true)).toJS,
        (() => _status(false)).toJS,
      );
      _camera();
      _frame();
    } catch (_) {
      _status(false);
    }
  }

  void _camera() {
    final size = _size;
    if (size == null || size.isEmpty || _session == null) return;
    final image = applyBoxFit(
      BoxFit.contain,
      const Size(DaeguMapGeometry.mapWidth, DaeguMapGeometry.mapHeight),
      size,
    ).destination;
    final m = image.width / DaeguMapGeometry.mapWidth;
    final center =
        widget.transform.toScene(size.center(Offset.zero)) -
        Offset(
          (size.width - image.width) / 2,
          (size.height - image.height) / 2,
        );
    _session!.camera(
      center.dx / m,
      center.dy / m,
      m * widget.transform.value.getMaxScaleOnAxis(),
    );
  }

  void _frame() => _session?.frame(
    widget.model.frame(widget.selected, paused: widget.paused,
        fieldCamera: widget.fieldCamera).toJS,
  );

  @override
  void initState() {
    super.initState();
    widget.transform.addListener(_camera);
  }

  @override
  void didUpdateWidget(CityView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.transform != oldWidget.transform) {
      oldWidget.transform.removeListener(_camera);
      widget.transform.addListener(_camera);
    }
    _frame();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, box) {
      if (_size != box.biggest) {
        _size = box.biggest;
        _camera();
      }
      return IgnorePointer(
        child: HtmlElementView.fromTagName(
          tagName: 'div',
          hitTestBehavior: PlatformViewHitTestBehavior.transparent,
          onElementCreated: _create,
        ),
      );
    },
  );

  @override
  void dispose() {
    widget.transform.removeListener(_camera);
    _session?.dispose();
    _session = null;
    super.dispose();
  }
}
