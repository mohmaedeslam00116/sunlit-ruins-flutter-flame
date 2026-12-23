import 'dart:convert';

import 'models.dart';

/// Pure-data versioned save snapshot for Sunlit Ruins.
/// Follows atomic/defensive JSON schema guidelines: plain IDs, primitives,
/// integer schema version, and forward-safe migration chain.
class SaveData {
  static const int currentVersion = 1;

  const SaveData({
    required this.version,
    required this.bankCoins,
    required this.bestScore,
    required this.highestStage,
    required this.totalKills,
    required this.totalCoinsLifetime,
    required this.bossesDefeated,
    required this.heroLevel,
    required this.heroXp,
    required this.swordLevel,
    required this.vitalityLevel,
    required this.staminaLevel,
    required this.agilityLevel,
    required this.magnetLevel,
    required this.ownedGearIds,
    required this.equippedGear,
    required this.unlockedAchievements,
    required this.stageStars,
    required this.hapticsEnabled,
    required this.reduceShake,
    required this.controlsOpacity,
    required this.joystickSize,
  });

  final int version;
  final int bankCoins;
  final int bestScore;
  final int highestStage;
  final int totalKills;
  final int totalCoinsLifetime;
  final int bossesDefeated;
  final int heroLevel;
  final int heroXp;
  final int swordLevel;
  final int vitalityLevel;
  final int staminaLevel;
  final int agilityLevel;
  final int magnetLevel;
  final List<String> ownedGearIds;
  final Map<String, String?> equippedGear;
  final List<String> unlockedAchievements;
  final Map<String, int> stageStars;
  final bool hapticsEnabled;
  final bool reduceShake;
  final double controlsOpacity;
  final double joystickSize;

  Map<String, dynamic> toMap() => {
        'version': version,
        'bankCoins': bankCoins,
        'bestScore': bestScore,
        'highestStage': highestStage,
        'totalKills': totalKills,
        'totalCoinsLifetime': totalCoinsLifetime,
        'bossesDefeated': bossesDefeated,
        'heroLevel': heroLevel,
        'heroXp': heroXp,
        'swordLevel': swordLevel,
        'vitalityLevel': vitalityLevel,
        'staminaLevel': staminaLevel,
        'agilityLevel': agilityLevel,
        'magnetLevel': magnetLevel,
        'ownedGearIds': ownedGearIds,
        'equippedGear': equippedGear,
        'unlockedAchievements': unlockedAchievements,
        'stageStars': stageStars,
        'hapticsEnabled': hapticsEnabled,
        'reduceShake': reduceShake,
        'controlsOpacity': controlsOpacity,
        'joystickSize': joystickSize,
      };

  String toJsonString() => jsonEncode(toMap());

  static SaveData? tryParse(String raw) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) return null;
      var v = (decoded['version'] as num?)?.toInt() ?? 1;
      if (v > currentVersion) return null; // Refuse unknown future schema
      final map = Map<String, dynamic>.from(decoded);
      while (v < currentVersion) {
        _migrateStep(v, map);
        v++;
        map['version'] = v;
      }
      return SaveData.fromMap(map);
    } catch (_) {
      return null;
    }
  }

  static void _migrateStep(int fromVersion, Map<String, dynamic> d) {
    // Future schema migrations go here (e.g. fromVersion == 1 -> v2).
    if (fromVersion < 1) {
      d.putIfAbsent('heroLevel', () => 1);
      d.putIfAbsent('heroXp', () => 0);
    }
  }

  factory SaveData.fromMap(Map<String, dynamic> m) {
    final ownedRaw = (m['ownedGearIds'] as List<dynamic>?)
            ?.map((e) => e.toString())
            .where((id) => findGearById(id) != null)
            .toList() ??
        ['blade_iron', 'armor_scout'];
    if (!ownedRaw.contains('blade_iron')) ownedRaw.add('blade_iron');

    final eqRaw = <String, String?>{};
    final eqMap = m['equippedGear'];
    if (eqMap is Map) {
      for (final slot in GearSlot.values) {
        final v = eqMap[slot.name]?.toString();
        eqRaw[slot.name] =
            (v != null && ownedRaw.contains(v) && findGearById(v) != null)
                ? v
                : null;
      }
    } else {
      eqRaw['weapon'] = 'blade_iron';
      eqRaw['armor'] = ownedRaw.contains('armor_scout') ? 'armor_scout' : null;
    }

    final starsRaw = <String, int>{};
    final sm = m['stageStars'];
    if (sm is Map) {
      sm.forEach((k, v) {
        starsRaw[k.toString()] = ((v as num?)?.toInt() ?? 0).clamp(0, 3).toInt();
      });
    }

    return SaveData(
      version: (m['version'] as num?)?.toInt() ?? currentVersion,
      bankCoins: ((m['bankCoins'] as num?)?.toInt() ?? 0).clamp(0, 9999999).toInt(),
      bestScore: ((m['bestScore'] as num?)?.toInt() ?? 0).clamp(0, 9999999).toInt(),
      highestStage: ((m['highestStage'] as num?)?.toInt() ?? 1).clamp(1, 9999).toInt(),
      totalKills: ((m['totalKills'] as num?)?.toInt() ?? 0).clamp(0, 9999999).toInt(),
      totalCoinsLifetime:
          ((m['totalCoinsLifetime'] as num?)?.toInt() ?? 0).clamp(0, 9999999).toInt(),
      bossesDefeated:
          ((m['bossesDefeated'] as num?)?.toInt() ?? 0).clamp(0, 9999999).toInt(),
      heroLevel: ((m['heroLevel'] as num?)?.toInt() ?? 1).clamp(1, 999).toInt(),
      heroXp: ((m['heroXp'] as num?)?.toInt() ?? 0).clamp(0, 9999999).toInt(),
      swordLevel: ((m['swordLevel'] as num?)?.toInt() ?? 1).clamp(1, 5).toInt(),
      vitalityLevel: ((m['vitalityLevel'] as num?)?.toInt() ?? 1).clamp(1, 4).toInt(),
      staminaLevel: ((m['staminaLevel'] as num?)?.toInt() ?? 1).clamp(1, 4).toInt(),
      agilityLevel: ((m['agilityLevel'] as num?)?.toInt() ?? 1).clamp(1, 3).toInt(),
      magnetLevel: ((m['magnetLevel'] as num?)?.toInt() ?? 1).clamp(1, 3).toInt(),
      ownedGearIds: ownedRaw,
      equippedGear: eqRaw,
      unlockedAchievements: (m['unlockedAchievements'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      stageStars: starsRaw,
      hapticsEnabled: m['hapticsEnabled'] is bool ? m['hapticsEnabled'] as bool : true,
      reduceShake: m['reduceShake'] is bool ? m['reduceShake'] as bool : false,
      controlsOpacity:
          ((m['controlsOpacity'] as num?)?.toDouble() ?? 0.85).clamp(0.45, 1.0).toDouble(),
      joystickSize:
          ((m['joystickSize'] as num?)?.toDouble() ?? 132.0).clamp(112.0, 172.0).toDouble(),
    );
  }
}
