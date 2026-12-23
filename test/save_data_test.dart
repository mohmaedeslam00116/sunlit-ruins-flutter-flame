import 'package:flutter_test/flutter_test.dart';
import 'package:sunlit_ruins/save_data.dart';

void main() {
  group('SaveData', () {
    test('round-trips progress and settings through JSON', () {
      final original = SaveData.fromMap({
        'version': SaveData.currentVersion,
        'bankCoins': 275,
        'bestScore': 940,
        'highestStage': 8,
        'totalKills': 31,
        'totalCoinsLifetime': 420,
        'bossesDefeated': 3,
        'heroLevel': 12,
        'heroXp': 85,
        'swordLevel': 4,
        'vitalityLevel': 3,
        'staminaLevel': 2,
        'agilityLevel': 2,
        'magnetLevel': 3,
        'ownedGearIds': ['blade_iron', 'blade_dawn', 'armor_scout'],
        'equippedGear': {
          'weapon': 'blade_dawn',
          'armor': 'armor_scout',
          'boots': null,
          'relic': null,
        },
        'unlockedAchievements': ['first_boss', 'treasure_hunter'],
        'stageStars': {'1': 3, '2': 2, '8': 1},
        'hapticsEnabled': false,
        'reduceShake': true,
        'controlsOpacity': 0.7,
        'joystickSize': 148.0,
      });

      final restored = SaveData.tryParse(original.toJsonString());

      expect(restored, isNotNull);
      expect(restored!.toMap(), original.toMap());
    });

    test('rejects malformed JSON and unsupported future versions', () {
      expect(SaveData.tryParse('{not-json'), isNull);
      expect(
        SaveData.tryParse('{"version": ${SaveData.currentVersion + 1}}'),
        isNull,
      );
    });

    test('clamps numeric values and removes invalid gear references', () {
      final data = SaveData.fromMap({
        'bankCoins': -20,
        'heroLevel': 5000,
        'swordLevel': 99,
        'controlsOpacity': 4.0,
        'joystickSize': 20.0,
        'ownedGearIds': ['not_a_real_item'],
        'equippedGear': {
          'weapon': 'not_a_real_item',
          'armor': 'armor_scout',
        },
        'stageStars': {'1': 9, '2': -4},
      });

      expect(data.bankCoins, 0);
      expect(data.heroLevel, 999);
      expect(data.swordLevel, 5);
      expect(data.controlsOpacity, 1.0);
      expect(data.joystickSize, 112.0);
      expect(data.ownedGearIds, ['blade_iron']);
      expect(data.equippedGear['weapon'], isNull);
      expect(data.equippedGear['armor'], isNull);
      expect(data.stageStars, {'1': 3, '2': 0});
    });

    test('uses safe defaults for missing fields', () {
      final data = SaveData.fromMap({});

      expect(data.version, SaveData.currentVersion);
      expect(data.heroLevel, 1);
      expect(data.heroXp, 0);
      expect(data.highestStage, 1);
      expect(data.hapticsEnabled, isTrue);
      expect(data.reduceShake, isFalse);
    });
  });
}
