import 'dart:js_interop';
import 'dart:typed_data';

@JS('Blob')
extension type _Blob._(JSObject _) implements JSObject {
  external _Blob(JSArray<JSUint8Array> parts);
  external _Stream stream();
}

extension type _Stream(JSObject _) implements JSObject {
  external _Stream pipeThrough(_DecompressionStream transform);
}

@JS('DecompressionStream')
extension type _DecompressionStream._(JSObject _) implements JSObject {
  external _DecompressionStream(JSString mode);
}

@JS('Response')
extension type _Response._(JSObject _) implements JSObject {
  external _Response(_Stream stream);
  external JSPromise<JSArrayBuffer> arrayBuffer();
}

Future<Uint8List> inflate(Uint8List bytes) async {
  final stream = _Blob([bytes.toJS].toJS)
      .stream()
      .pipeThrough(_DecompressionStream('gzip'.toJS));
  return (await _Response(stream).arrayBuffer().toDart).toDart.asUint8List();
}
