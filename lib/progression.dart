const towerNames = [
  '경비 초소',
  '산탄 포대',
  '전자기 교란기',
  '신호 감시탑',
  '선로 차단기',
  '관통 포대',
  '조명탄 발사대',
];

class Progression {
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
