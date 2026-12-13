const towerNames = [
  '경비 초소',
  '산탄 포대',
  '전자기 교란기',
  '신호 감시탑',
  '선로 차단기',
  '관통 포대',
  '조명탄 발사대',
];

class OperationReport {
  const OperationReport(
    this.stage,
    this.won,
    this.reason,
    this.earned,
    this.bosses,
    this.lives,
  );
  final int stage, earned, bosses, lives;
  final bool won;
  final String reason;
}

class Progression {
  static const maxTickets = 12;
  static const recharge = Duration(minutes: 10);
  final history = <OperationReport>[];
  bool get complete => history.any((r) => r.stage == 160 && r.won);
  int _tickets = maxTickets;
  DateTime? _next;
  int get tickets {
    final now = DateTime.now();
    while (_next != null && !_next!.isAfter(now)) {
      _tickets++;
      _next = _tickets == maxTickets ? null : _next!.add(recharge);
    }
    return _tickets;
  }

  Duration get remaining =>
      tickets == maxTickets ? Duration.zero : _next!.difference(DateTime.now());

  bool startAttempt() {
    if (complete || tickets == 0) return false;
    _tickets--;
    _next ??= DateTime.now().add(recharge);
    return true;
  }

  void finish(OperationReport report) {
    history.insert(0, report);
    if (report.won && stage < 160) stage++;
  }

  int stage = 1;
  int coins = 120;
  final levels = <String, int>{towerNames[0]: 1, towerNames[1]: 1};
  bool sound = true;
  bool hasSeenBattleGuide = false;
  int get unlockCost => 100;
  int upgradeCost(String name) => (levels[name] ?? 0) * 50;

  bool unlock(String name) {
    if (!towerNames.contains(name) ||
        levels.containsKey(name) ||
        coins < unlockCost) {
      return false;
    }
    coins -= unlockCost;
    levels[name] = 1;
    return true;
  }

  bool upgrade(String name) {
    final level = levels[name];
    if (level == null || level >= 10 || coins < upgradeCost(name)) return false;
    coins -= upgradeCost(name);
    levels[name] = level + 1;
    return true;
  }
}
