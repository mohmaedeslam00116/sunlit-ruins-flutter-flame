import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:sunlit_ruins/level_generator.dart';

void main() {
  group('ProceduralLevelGenerator', () {
    test('reproduces identical level data for the same seed', () {
      final first = ProceduralLevelGenerator.generate(
        stageNumber: 7,
        customSeed: 20261223,
      );
      final second = ProceduralLevelGenerator.generate(
        stageNumber: 7,
        customSeed: 20261223,
      );

      expect(jsonEncode(second), jsonEncode(first));
    });

    test('produces varied layouts across a 200-seed sweep', () {
      final layouts = <String>{};
      for (var seed = 0; seed < 200; seed++) {
        layouts.add(jsonEncode(ProceduralLevelGenerator.generate(
          stageNumber: 3,
          customSeed: seed,
        )));
      }

      expect(layouts.length, greaterThanOrEqualTo(190));
    });

    test('places the normal-stage spawn over the starting ground', () {
      for (var seed = 0; seed < 40; seed++) {
        final level = ProceduralLevelGenerator.generate(
          stageNumber: 5,
          customSeed: seed,
        );
        final spawn = level['spawn'] as Map<String, dynamic>;
        final firstSolid = (level['solids'] as List).first as Map;
        final spawnX = (spawn['x'] as num).toDouble();
        final solidX = (firstSolid['x'] as num).toDouble();
        final solidWidth = (firstSolid['w'] as num).toDouble();

        expect(spawnX, greaterThanOrEqualTo(solidX));
        expect(spawnX, lessThan(solidX + solidWidth));
        expect(level['world_width'], greaterThan(spawnX));
      }
    });

    test('creates boss encounters every fourth stage', () {
      for (final stage in [4, 8, 12, 16]) {
        final level = ProceduralLevelGenerator.generate(stageNumber: stage);
        final enemies = level['enemies'] as List;

        expect(level['is_boss_level'], isTrue);
        expect(enemies.any((enemy) => enemy['type'] == 'boss'), isTrue);
      }

      expect(
        ProceduralLevelGenerator.generate(stageNumber: 5)['is_boss_level'],
        isFalse,
      );
    });
  });
}