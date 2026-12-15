// Native builds keep the existing silent behaviour; no new plugin is required.
const audioAvailable = false;
String platformPreferences() => '{}';
void platformConfigure(bool enabled, double music, double effects) {}
void platformBegin(int id, String region) {}
void platformPause(int id, bool value) {}
void platformEnd(int id, bool won) {}
void platformLeave(int id) {}
void platformPlay(int id, String cue) {}
