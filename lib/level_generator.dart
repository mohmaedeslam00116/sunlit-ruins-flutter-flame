import 'dart:math';

class BiomeTheme {
  const BiomeTheme({
    required this.nameEn,
    required this.nameAr,
    required this.bgAsset,
    required this.material,
  });
  final String nameEn;
  final String nameAr;
  final String bgAsset;
  final String material;
}

/// High-efficiency deterministic procedural level generator for Sunlit Ruins v5.0.
/// Generates wide side-scrolling stages (1400px -> 2600px+) guaranteed to be
/// jump-reachable, cycling across all 8 UHD Nano Banana biomes, with mid-level
/// checkpoints and a scaling Goblin Chieftain Boss Arena every 4th stage.
class ProceduralLevelGenerator {
  static const List<BiomeTheme> biomes = [
    BiomeTheme(
      nameEn: 'Sunlit Ruins',
      nameAr: 'أطلال الشروق',
      bgAsset: 'bg',
      material: 'dirt_grass',
    ),
    BiomeTheme(
      nameEn: 'Emerald Forest',
      nameAr: 'الغابة الزمردية',
      bgAsset: 'bg_emerald_forest',
      material: 'dirt_grass',
    ),
    BiomeTheme(
      nameEn: 'Mossy Ramparts',
      nameAr: 'الأسوار الطحلبية',
      bgAsset: 'bg_level2',
      material: 'stone_ruin',
    ),
    BiomeTheme(
      nameEn: 'Crystal Cavern',
      nameAr: 'كهف البلورات',
      bgAsset: 'bg_crystal_cavern',
      material: 'stone_ruin',
    ),
    BiomeTheme(
      nameEn: 'Frostfang Peaks',
      nameAr: 'قمم الصقيع',
      bgAsset: 'bg_frost_peaks',
      material: 'stone_ruin',
    ),
    BiomeTheme(
      nameEn: 'Skyward Sanctum',
      nameAr: 'المعبد السماوي',
      bgAsset: 'bg_sky_sanctum',
      material: 'stone_ruin',
    ),
    BiomeTheme(
      nameEn: 'Ember Citadel',
      nameAr: 'قلعة الجمر',
      bgAsset: 'bg_volcanic_citadel',
      material: 'stone_ruin',
    ),
    BiomeTheme(
      nameEn: 'High Castle Gate',
      nameAr: 'بوابة القلعة العليا',
      bgAsset: 'bg_level3',
      material: 'stone_ruin',
    ),
  ];

  static Map<String, dynamic> generate({
    required int stageNumber,
    int? customSeed,
  }) {
    final bool isBoss = stageNumber % 4 == 0;
    final int tier = (stageNumber - 1) ~/ 4;
    final int seed = customSeed ?? (stageNumber * 7919 + 1337);
    final rng = Random(seed);

    final BiomeTheme biome = isBoss
        ? (stageNumber % 8 == 0 ? biomes[6] : biomes[7])
        : biomes[(stageNumber - 1 + (customSeed != null ? customSeed % biomes.length : 0)) % (biomes.length - 1)];

    if (isBoss) {
      return _buildBossArena(stageNumber, tier, seed, biome);
    }

    final solids = <Map<String, dynamic>>[];
    final platforms = <Map<String, dynamic>>[];
    final ladders = <Map<String, dynamic>>[];
    final hazards = <Map<String, dynamic>>[];
    final bridges = <Map<String, dynamic>>[];
    final torches = <Map<String, dynamic>>[];
    final props = <Map<String, dynamic>>[];
    final enemies = <Map<String, dynamic>>[];
    final coins = <Map<String, dynamic>>[];
    final checkpoints = <Map<String, dynamic>>[];

    final mat = biome.material;
    double cursorX = 0;

    // 1. Safe Starting Platform
    solids.add({'x': 0, 'y': 212, 'w': 190, 'h': 58, 'material': mat});
    torches.add({'x': 120, 'y': 188});
    props.add({'type': 'crate', 'x': 82, 'y': 196, 'w': 16, 'h': 16});
    props.add({'type': 'barrel', 'x': 142, 'y': 194, 'w': 16, 'h': 18});
    cursorX = 190;

    // Number of procedural chunks scales with stageNumber (5 -> 10 giant chunks!)
    final int chunkCount = (5 + min(stageNumber ~/ 2, 4) + rng.nextInt(2)).clamp(5, 10).toInt();
    final int midCheckpointIndex = chunkCount ~/ 2;

    for (var i = 0; i < chunkCount; i++) {
      final int pick = rng.nextInt(5);

      if (pick == 0) {
        // Bridge Chasm over water spikes
        final double gapW = 86.0 + rng.nextInt(24);
        hazards.add({'x': cursorX, 'y': 228, 'w': gapW, 'h': 42, 'type': 'water_spikes'});
        bridges.add({'x': cursorX - 4, 'y': 170, 'w': gapW + 8, 'h': 38});
        platforms.add({'x': cursorX - 4, 'y': 194, 'w': gapW + 8, 'h': 8, 'type': 'rope_bridge'});
        // Coin arc over bridge
        for (var c = 0; c < 4; c++) {
          final t = c / 3.0;
          coins.add({'x': cursorX + 12 + t * (gapW - 24), 'y': 152 - sin(t * pi) * 20});
        }
        cursorX += gapW;
        final double landW = 140.0 + rng.nextInt(40);
        solids.add({'x': cursorX, 'y': 212, 'w': landW, 'h': 58, 'material': mat});
        enemies.add({
          'type': rng.nextBool() ? 'goblin' : 'slime',
          'x': cursorX + landW * 0.5,
          'y': 184,
          'patrol_min_x': cursorX + 14,
          'patrol_max_x': cursorX + landW - 24,
        });
        cursorX += landW;
      } else if (pick == 1) {
        // Elevated Tower Climb with Ladder + Reward Coins
        final double w = 180.0 + rng.nextInt(40);
        solids.add({'x': cursorX, 'y': 212, 'w': w, 'h': 58, 'material': mat});
        final double platY = 142.0;
        platforms.add({'x': cursorX + 34, 'y': platY, 'w': w - 68, 'h': 8, 'type': 'wood'});
        ladders.add({'x': cursorX + 36, 'y': platY, 'w': 16, 'h': 70});
        enemies.add({
          'type': 'goblin',
          'x': cursorX + w * 0.62,
          'y': 184,
          'patrol_min_x': cursorX + 20,
          'patrol_max_x': cursorX + w - 26,
        });
        enemies.add({
          'type': 'slime',
          'x': cursorX + w * 0.56,
          'y': platY - 16,
          'patrol_min_x': cursorX + 42,
          'patrol_max_x': cursorX + w - 48,
        });
        for (var c = 0; c < 3; c++) {
          coins.add({'x': cursorX + 64 + c * 22, 'y': platY - 22});
        }
        torches.add({'x': cursorX + w - 26, 'y': 188});
        props.add({'type': 'crate', 'x': cursorX + 16, 'y': 196, 'w': 16, 'h': 16});
        cursorX += w;
      } else if (pick == 2) {
        // Stepping Spike Gap (guaranteed jumpable)
        final double gapW = 54.0;
        hazards.add({'x': cursorX, 'y': 228, 'w': gapW, 'h': 42, 'type': 'water_spikes'});
        coins.add({'x': cursorX + gapW / 2, 'y': 168});
        cursorX += gapW;
        final double midW = 110.0;
        solids.add({'x': cursorX, 'y': 188, 'w': midW, 'h': 82, 'material': mat});
        enemies.add({
          'type': 'slime',
          'x': cursorX + 48,
          'y': 172,
          'patrol_min_x': cursorX + 12,
          'patrol_max_x': cursorX + midW - 22,
        });
        cursorX += midW;
        hazards.add({'x': cursorX, 'y': 228, 'w': gapW, 'h': 42, 'type': 'water_spikes'});
        coins.add({'x': cursorX + gapW / 2, 'y': 162});
        cursorX += gapW;
        solids.add({'x': cursorX, 'y': 212, 'w': 130, 'h': 58, 'material': mat});
        props.add({'type': 'barrel', 'x': cursorX + 44, 'y': 194, 'w': 16, 'h': 18});
        cursorX += 130;
      } else if (pick == 3) {
        // Enemy Combat Arena with Crates & Upper Bonus Ledge
        final double w = 220.0;
        solids.add({'x': cursorX, 'y': 212, 'w': w, 'h': 58, 'material': mat});
        platforms.add({'x': cursorX + 58, 'y': 152, 'w': 104, 'h': 8, 'type': 'wood'});
        enemies.add({
          'type': 'goblin',
          'x': cursorX + 70,
          'y': 184,
          'patrol_min_x': cursorX + 16,
          'patrol_max_x': cursorX + w - 28,
        });
        enemies.add({
          'type': rng.nextBool() ? 'goblin' : 'slime',
          'x': cursorX + 150,
          'y': 184,
          'patrol_min_x': cursorX + 40,
          'patrol_max_x': cursorX + w - 26,
        });
        for (var c = 0; c < 4; c++) {
          coins.add({'x': cursorX + 72 + c * 22, 'y': 126});
        }
        props.add({'type': 'crate', 'x': cursorX + 22, 'y': 196, 'w': 16, 'h': 16});
        props.add({'type': 'crate', 'x': cursorX + 38, 'y': 196, 'w': 16, 'h': 16});
        torches.add({'x': cursorX + w * 0.5, 'y': 188});
        cursorX += w;
      } else {
        // Double Tiered Floating Ledges
        final double gapW = 136.0;
        hazards.add({'x': cursorX, 'y': 228, 'w': gapW, 'h': 42, 'type': 'water_spikes'});
        platforms.add({'x': cursorX + 16, 'y': 180, 'w': 46, 'h': 8, 'type': 'wood'});
        platforms.add({'x': cursorX + 78, 'y': 150, 'w': 46, 'h': 8, 'type': 'wood'});
        coins.add({'x': cursorX + 39, 'y': 158});
        coins.add({'x': cursorX + 101, 'y': 128});
        cursorX += gapW;
        final double landW = 148.0;
        solids.add({'x': cursorX, 'y': 212, 'w': landW, 'h': 58, 'material': mat});
        enemies.add({
          'type': 'slime',
          'x': cursorX + 64,
          'y': 196,
          'patrol_min_x': cursorX + 16,
          'patrol_max_x': cursorX + landW - 24,
        });
        props.add({'type': 'barrel', 'x': cursorX + landW - 36, 'y': 194, 'w': 16, 'h': 18});
        cursorX += landW;
      }

      // Drop a glowing mid-level checkpoint halfway through the giant map!
      if (i == midCheckpointIndex) {
        checkpoints.add({'x': cursorX - 64, 'y': 184});
      }
    }

    // Final Sanctuary Goal Platform (Chest + Archway Exit)
    final double endW = 200.0;
    solids.add({'x': cursorX, 'y': 212, 'w': endW, 'h': 58, 'material': 'stone_ruin'});
    torches.add({'x': cursorX + 42, 'y': 188});
    torches.add({'x': cursorX + 158, 'y': 188});
    final double doorX = cursorX + 124;
    final double chestX = cursorX + 72;
    cursorX += endW;

    return {
      'id': 'proc_stage_$stageNumber',
      'number': stageNumber,
      'seed': seed,
      'name': biome.nameEn,
      'name_ar': '${biome.nameAr} — $stageNumber',
      'background': biome.bgAsset,
      'world_width': cursorX,
      'is_boss_level': false,
      'spawn': {'x': 44, 'y': 182},
      'solids': solids,
      'one_way_platforms': platforms,
      'ladders': ladders,
      'hazards': hazards,
      'bridges': bridges,
      'torches': torches,
      'checkpoints': checkpoints,
      'door': {'x': doorX, 'y': 158, 'w': 34, 'h': 54},
      'chest': {'x': chestX, 'y': 194, 'w': 24, 'h': 18},
      'props': props,
      'enemies': enemies,
      'coins': coins,
    };
  }

  static Map<String, dynamic> _buildBossArena(
    int stageNumber,
    int tier,
    int seed,
    BiomeTheme biome,
  ) {
    const double worldW = 720.0;
    return {
      'id': 'proc_boss_$stageNumber',
      'number': stageNumber,
      'seed': seed,
      'name': 'Boss Arena',
      'name_ar': 'زعيم ${biome.nameAr} — $stageNumber',
      'background': biome.bgAsset,
      'world_width': worldW,
      'is_boss_level': true,
      'boss_hp': 12 + tier * 4,
      'spawn': {'x': 56, 'y': 182},
      'solids': [
        {'x': 0, 'y': 212, 'w': worldW, 'h': 58, 'material': 'stone_ruin'},
        {'x': 0, 'y': 110, 'w': 32, 'h': 102, 'material': 'stone_ruin_bg'},
        {'x': worldW - 32, 'y': 110, 'w': 32, 'h': 102, 'material': 'stone_ruin_bg'},
      ],
      'one_way_platforms': [
        {'x': 92, 'y': 156, 'w': 96, 'h': 8, 'type': 'wood'},
        {'x': 312, 'y': 122, 'w': 96, 'h': 8, 'type': 'wood'},
        {'x': 532, 'y': 156, 'w': 96, 'h': 8, 'type': 'wood'},
      ],
      'ladders': [],
      'hazards': [],
      'bridges': [],
      'torches': [
        {'x': 72, 'y': 188},
        {'x': 360, 'y': 188},
        {'x': 648, 'y': 188},
      ],
      'checkpoints': [],
      'door': {'x': 343, 'y': 158, 'w': 34, 'h': 54},
      'chest': {'x': 348, 'y': 104, 'w': 24, 'h': 18},
      'props': [
        {'type': 'crate', 'x': 120, 'y': 140, 'w': 16, 'h': 16},
        {'type': 'barrel', 'x': 580, 'y': 138, 'w': 16, 'h': 18},
      ],
      'enemies': [
        {
          'type': 'boss',
          'x': 520,
          'y': 156,
          'patrol_min_x': 44,
          'patrol_max_x': worldW - 78,
        },
        if (tier >= 1)
          {
            'type': 'slime',
            'x': 240,
            'y': 196,
            'patrol_min_x': 60,
            'patrol_max_x': 620,
          },
      ],
      'coins': [
        {'x': 112, 'y': 132},
        {'x': 140, 'y': 124},
        {'x': 168, 'y': 132},
        {'x': 552, 'y': 132},
        {'x': 580, 'y': 124},
        {'x': 608, 'y': 132},
      ],
    };
  }
}
