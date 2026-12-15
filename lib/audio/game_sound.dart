import 'dart:convert';

import '../battle.dart';
import 'platform_stub.dart'
    if (dart.library.js_interop) 'platform_web.dart'
    as platform;

const audioAvailable = platform.audioAvailable;

void _safe(void Function() command) {
  try {
    command();
  } catch (_) {
    // Audio playback is optional; unavailable scripts, policy or media cannot
    // change a battle result or disable the settings screen.
  }
}

class SoundPreferences {
  const SoundPreferences({
    this.enabled = true,
    this.music = .52,
    this.effects = .70,
  });
  final bool enabled;
  final double music, effects;

  static SoundPreferences load() {
    try {
      final raw = jsonDecode(platform.platformPreferences()) as Map;
      return SoundPreferences(
        enabled: raw['enabled'] as bool? ?? true,
        music: (raw['music'] as num?)?.clamp(0, 1).toDouble() ?? .52,
        effects: (raw['effects'] as num?)?.clamp(0, 1).toDouble() ?? .70,
      );
    } catch (_) {
      return const SoundPreferences();
    }
  }

  SoundPreferences update({bool? enabled, double? music, double? effects}) {
    final next = SoundPreferences(
      enabled: enabled ?? this.enabled,
      music: music ?? this.music,
      effects: effects ?? this.effects,
    );
    _safe(
      () => platform.platformConfigure(next.enabled, next.music, next.effects),
    );
    return next;
  }
}

void playMenuSound(String cue) => _safe(() => platform.platformPlay(0, cue));

/// A read-only snapshot of committed battle events, never a second simulation.
class AudioBattleFrame {
  AudioBattleFrame(
    this.spawned,
    this.defeated,
    this.lives,
    this.towers,
    this.shots,
  );
  factory AudioBattleFrame.of(Battle b) => AudioBattleFrame(
    b.bossesSpawned,
    b.bossesDefeated,
    b.lives,
    b.placements.length,
    b.shots.where((shot) => !b.isHidden(shot.target)).toSet(),
  );

  final int spawned, defeated, lives, towers;
  final Set<BattleShot> shots;

  List<String> cuesSince(AudioBattleFrame before, {required bool live}) => [
    if (defeated > before.defeated)
      'boss-down'
    else if (spawned > before.spawned && live)
      'boss-arrival'
    else if (live)
      if (lives < before.lives)
        'breach'
      else if (towers < before.towers)
        'tower-lost'
      else if (shots.any((shot) => !before.shots.contains(shot)))
        'hit',
  ];
}

class OperationSound {
  OperationSound(String region) : _id = ++_serial {
    _safe(() => platform.platformBegin(_id, region));
  }
  static int _serial = 0;
  final int _id;
  bool _paused = true, _started = false, _ended = false;

  void sync({required bool paused}) {
    if (_ended || paused == _paused) return;
    _paused = paused;
    _safe(() => platform.platformPause(_id, paused));
    if (!paused && !_started) {
      _started = true;
      play('dispatch');
    }
  }

  void play(String cue) => _safe(() => platform.platformPlay(_id, cue));

  void observe(AudioBattleFrame before, Battle battle) {
    final current = AudioBattleFrame.of(battle);
    for (final cue in current.cuesSince(
      before,
      live: battle.status == 'playing',
    )) {
      play(cue);
    }
  }

  void finish(bool won) {
    if (_ended) return;
    _ended = true;
    _safe(() => platform.platformEnd(_id, won));
  }

  void dispose() => _safe(() => platform.platformLeave(_id));
}
