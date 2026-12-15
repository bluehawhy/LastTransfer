import 'dart:js_interop';

const audioAvailable = true;

@JS('LastTransferSound.preferences')
external String platformPreferences();
@JS('LastTransferSound.configure')
external void platformConfigure(bool enabled, double music, double effects);
@JS('LastTransferSound.begin')
external void platformBegin(int id, String region);
@JS('LastTransferSound.pause')
external void platformPause(int id, bool value);
@JS('LastTransferSound.end')
external void platformEnd(int id, bool won);
@JS('LastTransferSound.leave')
external void platformLeave(int id);
@JS('LastTransferSound.play')
external void platformPlay(int id, String cue);
