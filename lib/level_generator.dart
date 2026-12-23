import 'dart:math';

class BiomeTheme {
  const BiomeTheme({
    required this.nameEn,
    required this.nameAr,
    required this.bgAsset,
    required this.material,
    required this.ambientParticle,
  });
  final String nameEn;
  final String nameAr;
  final String bgAsset;
  final String material;
  final String ambientParticle; // dust, firefly, crystal, snow, ember
}

/// Massive procedural level generator for Sunlit Ruins v8.0.
/// Generates wide scrolling stages (1500px -> 3000px+) with 8 distinct
/// non-repeating chunk templates, Spring Pads to secret gem ledges,
/// Moving Platforms, Skeleton Archers, Armored Dark Knights, Flying Bats,
/// Blessing Shrines, Rubies/Sapphires, mid-level checkpoints, and scaling Boss Arenas.
class ProceduralLevelGenerator {
  static const List<BiomeTheme> biomes = [
    BiomeTheme(
      nameEn: 'Sunlit Ruins',
      nameAr: 'أطلال الشروق',
      bgAsset: 'bg',
      material: 'dirt_grass',
      ambientParticle: 'dust',
    ),
    BiomeTheme(
      nameEn: 'Emerald Forest',
      nameAr: 'الغابة الزمردية',
      bgAsset: 'bg_emerald_forest',
      material: 'dirt_grass',
      ambientParticle: 'firefly',
    ),
    BiomeTheme(
      nameEn: 'Mossy Ramparts',
      nameAr: 'الأسوار الطحلبية',
      bgAsset: 'bg_level2',
      material: 'stone_ruin',
      ambientParticle: 'dust',
    ),
    BiomeTheme(
      nameEn: 'Crystal Cavern',
      nameAr: 'كهف البلورات',
      bgAsset: 'bg_crystal_cavern',
      material: 'stone_ruin',
      ambientParticle: 'crystal',
    ),
    BiomeTheme(
      nameEn: 'Frostfang Peaks',
      nameAr: 'قمم الصقيع',
      bgAsset: 'bg_frost_peaks',
      material: 'stone_ruin',
      ambientParticle: 'snow',
    ),
    BiomeTheme(
      nameEn: 'Skyward Sanctum',
      nameAr: 'المعبد السماوي',
      bgAsset: 'bg_sky_sanctum',
      material: 'stone_ruin',
      ambientParticle: 'firefly',
    ),
    BiomeTheme(
      nameEn: 'Ember Citadel',
      nameAr: 'قلعة الجمر',
      bgAsset: 'bg_volcanic_citadel',
      material: 'stone_ruin',
      ambientParticle: 'ember',
    ),
    BiomeTheme(
      nameEn: 'High Castle Gate',
      nameAr: 'بوابة القلعة العليا',
      bgAsset: 'bg_level3',
      material: 'stone_ruin',
      ambientParticle: 'ember',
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
        : biomes[(stageNumber - 1 + (customSeed != null ? customSeed % biomes.length : 0)) %
            (biomes.length - 1)];

    if (isBoss) {
      return _buildBossArena(stageNumber, tier, seed, biome);
    }

    final solids = <Map<String, dynamic>>[];
    final platforms = <Map<String, dynamic>>[];
    final movingPlatforms = <Map<String, dynamic>>[];
    final springs = <Map<String, dynamic>>[];
    final shrines = <Map<String, dynamic>>[];
    final gems = <Map<String, dynamic>>[];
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

    // 1. Safe Starting Sanctuary
    solids.add({'x': 0, 'y': 212, 'w': 194, 'h': 58, 'material': mat});
    torches.add({'x': 120, 'y': 188});
    props.add({'type': 'crate', 'x': 82, 'y': 196, 'w': 16, 'h': 16});
    props.add({'type': 'barrel', 'x': 142, 'y': 194, 'w': 16, 'h': 18});
    cursorX = 194;

    final int chunkCount =
        (6 + min(stageNumber ~/ 2, 4) + rng.nextInt(2)).clamp(6, 11).toInt();
    final int midCheckpointIndex = chunkCount ~/ 2;
    final bool allowBats = stageNumber >= 1;
    final bool allowKnights = stageNumber >= 2;
    int lastPick = -1;
    bool placedShrine = false;

    for (var i = 0; i < chunkCount; i++) {
      int pick = rng.nextInt(8);
      if (pick == lastPick) {
        pick = (pick + 1 + rng.nextInt(7)) % 8;
      }
      lastPick = pick;

      if (pick == 0) {
        // Chunk 0: Rope Bridge Chasm over water spikes + optional Bat
        final double gapW = 88.0 + rng.nextInt(26);
        hazards.add({
          'x': cursorX,
          'y': 228,
          'w': gapW,
          'h': 42,
          'type': 'water_spikes',
        });
        bridges.add({'x': cursorX - 4, 'y': 170, 'w': gapW + 8, 'h': 38});
        platforms.add({
          'x': cursorX - 4,
          'y': 194,
          'w': gapW + 8,
          'h': 8,
          'type': 'rope_bridge',
        });
        for (var c = 0; c < 4; c++) {
          final t = c / 3.0;
          coins.add({
            'x': cursorX + 12 + t * (gapW - 24),
            'y': 152 - sin(t * pi) * 20,
          });
        }
        if (allowBats && rng.nextBool()) {
          enemies.add({
            'type': 'bat',
            'x': cursorX + gapW * 0.5,
            'y': 126,
            'patrol_min_x': cursorX - 10,
            'patrol_max_x': cursorX + gapW + 10,
          });
        }
        cursorX += gapW;
        final double landW = 144.0 + rng.nextInt(38);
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
        // Chunk 1: Elevated Tower Climb with Ladder + Ruby Reward
        final double w = 188.0 + rng.nextInt(32);
        solids.add({'x': cursorX, 'y': 212, 'w': w, 'h': 58, 'material': mat});
        const double platY = 142.0;
        platforms.add({
          'x': cursorX + 34,
          'y': platY,
          'w': w - 68,
          'h': 8,
          'type': 'wood',
        });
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
        gems.add({'x': cursorX + w * 0.68, 'y': platY - 18, 'type': 'ruby'});
        for (var c = 0; c < 3; c++) {
          coins.add({'x': cursorX + 60 + c * 22, 'y': platY - 22});
        }
        torches.add({'x': cursorX + w - 26, 'y': 188});
        props.add({'type': 'crate', 'x': cursorX + 16, 'y': 196, 'w': 16, 'h': 16});
        cursorX += w;
      } else if (pick == 2) {
        // Chunk 2: Stepping Spike Gap (jumpable!)
        const double gapW = 54.0;
        hazards.add({
          'x': cursorX,
          'y': 228,
          'w': gapW,
          'h': 42,
          'type': 'water_spikes',
        });
        coins.add({'x': cursorX + gapW / 2, 'y': 168});
        cursorX += gapW;
        const double midW = 112.0;
        solids.add({'x': cursorX, 'y': 188, 'w': midW, 'h': 82, 'material': mat});
        enemies.add({
          'type': 'slime',
          'x': cursorX + 48,
          'y': 172,
          'patrol_min_x': cursorX + 12,
          'patrol_max_x': cursorX + midW - 22,
        });
        cursorX += midW;
        hazards.add({
          'x': cursorX,
          'y': 228,
          'w': gapW,
          'h': 42,
          'type': 'water_spikes',
        });
        coins.add({'x': cursorX + gapW / 2, 'y': 162});
        cursorX += gapW;
        solids.add({'x': cursorX, 'y': 212, 'w': 132, 'h': 58, 'material': mat});
        props.add({'type': 'barrel', 'x': cursorX + 44, 'y': 194, 'w': 16, 'h': 18});
        cursorX += 132;
      } else if (pick == 3) {
        // Chunk 3: Armored Knight Combat Arena!
        const double w = 236.0;
        solids.add({'x': cursorX, 'y': 212, 'w': w, 'h': 58, 'material': mat});
        platforms.add({
          'x': cursorX + 62,
          'y': 148,
          'w': 112,
          'h': 8,
          'type': 'wood',
        });
        enemies.add({
          'type': allowKnights ? 'knight' : 'goblin',
          'x': cursorX + 126,
          'y': 178,
          'patrol_min_x': cursorX + 20,
          'patrol_max_x': cursorX + w - 34,
        });
        enemies.add({
          'type': rng.nextBool() ? 'goblin' : 'slime',
          'x': cursorX + 68,
          'y': 184,
          'patrol_min_x': cursorX + 16,
          'patrol_max_x': cursorX + w - 28,
        });
        gems.add({'x': cursorX + 118, 'y': 126, 'type': 'sapphire'});
        for (var c = 0; c < 4; c++) {
          coins.add({'x': cursorX + 74 + c * 24, 'y': 122});
        }
        props.add({'type': 'crate', 'x': cursorX + 20, 'y': 196, 'w': 16, 'h': 16});
        props.add({'type': 'barrel', 'x': cursorX + w - 28, 'y': 194, 'w': 16, 'h': 18});
        torches.add({'x': cursorX + w * 0.5, 'y': 188});
        cursorX += w;
      } else if (pick == 4) {
        // Chunk 4: Double Tiered Floating Wood Ledges + Ruby
        const double gapW = 144.0;
        hazards.add({
          'x': cursorX,
          'y': 228,
          'w': gapW,
          'h': 42,
          'type': 'water_spikes',
        });
        platforms.add({
          'x': cursorX + 16,
          'y': 180,
          'w': 50,
          'h': 8,
          'type': 'wood',
        });
        platforms.add({
          'x': cursorX + 78,
          'y': 146,
          'w': 50,
          'h': 8,
          'type': 'wood',
        });
        coins.add({'x': cursorX + 41, 'y': 158});
        gems.add({'x': cursorX + 103, 'y': 122, 'type': 'ruby'});
        cursorX += gapW;
        const double landW = 152.0;
        solids.add({'x': cursorX, 'y': 212, 'w': landW, 'h': 58, 'material': mat});
        enemies.add({
          'type': 'slime',
          'x': cursorX + 64,
          'y': 196,
          'patrol_min_x': cursorX + 16,
          'patrol_max_x': cursorX + landW - 24,
        });
        cursorX += landW;
      } else if (pick == 5) {
        // Chunk 5: Spring Pad Bounce to Secret Sky Ledge with Gems!
        const double w = 220.0;
        solids.add({'x': cursorX, 'y': 212, 'w': w, 'h': 58, 'material': mat});
        springs.add({'x': cursorX + 42, 'y': 192, 'w': 22, 'h': 20});
        // Secret high treasure ledge
        platforms.add({
          'x': cursorX + 86,
          'y': 102,
          'w': 96,
          'h': 8,
          'type': 'wood',
        });
        gems.add({'x': cursorX + 114, 'y': 80, 'type': 'ruby'});
        gems.add({'x': cursorX + 152, 'y': 80, 'type': 'sapphire'});
        coins.add({'x': cursorX + 133, 'y': 74});
        enemies.add({
          'type': 'bat',
          'x': cursorX + 134,
          'y': 142,
          'patrol_min_x': cursorX + 40,
          'patrol_max_x': cursorX + w - 20,
        });
        enemies.add({
          'type': 'goblin',
          'x': cursorX + 150,
          'y': 184,
          'patrol_min_x': cursorX + 80,
          'patrol_max_x': cursorX + w - 28,
        });
        torches.add({'x': cursorX + 24, 'y': 188});
        props.add({'type': 'crate', 'x': cursorX + 186, 'y': 196, 'w': 16, 'h': 16});
        cursorX += w;
      } else if (pick == 6) {
        // Chunk 6 (NEW): Moving Platform Chasm over spike river!
        const double gapW = 196.0;
        hazards.add({
          'x': cursorX,
          'y': 228,
          'w': gapW,
          'h': 42,
          'type': 'water_spikes',
        });
        movingPlatforms.add({
          'x': cursorX + 64,
          'y': 176,
          'w': 56,
          'h': 8,
          'dx': 44,
          'dy': 0,
          'speed': 1.8,
        });
        movingPlatforms.add({
          'x': cursorX + 124,
          'y': 152,
          'w': 52,
          'h': 8,
          'dx': 0,
          'dy': 26,
          'speed': 2.0,
        });
        coins.add({'x': cursorX + 52, 'y': 148});
        coins.add({'x': cursorX + 96, 'y': 138});
        gems.add({'x': cursorX + 148, 'y': 114, 'type': 'ruby'});
        cursorX += gapW;
        const double landW = 148.0;
        solids.add({'x': cursorX, 'y': 212, 'w': landW, 'h': 58, 'material': mat});
        enemies.add({
          'type': 'goblin',
          'x': cursorX + 74,
          'y': 184,
          'patrol_min_x': cursorX + 18,
          'patrol_max_x': cursorX + landW - 26,
        });
        cursorX += landW;
      } else {
        // Chunk 7 (NEW): Skeleton Archer Fortress + Blessing Shrine!
        const double w = 232.0;
        solids.add({'x': cursorX, 'y': 212, 'w': w, 'h': 58, 'material': mat});
        platforms.add({
          'x': cursorX + 128,
          'y': 154,
          'w': 80,
          'h': 8,
          'type': 'wood',
        });
        enemies.add({
          'type': 'skeleton',
          'x': cursorX + 162,
          'y': 126,
          'patrol_min_x': cursorX + 132,
          'patrol_max_x': cursorX + 190,
        });
        if (!placedShrine) {
          shrines.add({'x': cursorX + 64, 'y': 212});
          placedShrine = true;
        } else {
          props.add({'type': 'barrel', 'x': cursorX + 64, 'y': 194, 'w': 16, 'h': 18});
        }
        enemies.add({
          'type': 'goblin',
          'x': cursorX + 148,
          'y': 184,
          'patrol_min_x': cursorX + 90,
          'patrol_max_x': cursorX + w - 24,
        });
        coins.add({'x': cursorX + 148, 'y': 134});
        coins.add({'x': cursorX + 186, 'y': 134});
        torches.add({'x': cursorX + 34, 'y': 188});
        cursorX += w;
      }

      if (i == midCheckpointIndex) {
        checkpoints.add({'x': cursorX - 58, 'y': 184});
      }
    }

    // Final Sanctuary Goal Platform (Chest + Archway Exit)
    const double endW = 224.0;
    solids.add({'x': cursorX, 'y': 212, 'w': endW, 'h': 58, 'material': 'stone_ruin'});
    torches.add({'x': cursorX + 38, 'y': 188});
    torches.add({'x': cursorX + 186, 'y': 188});
    props.add({'type': 'crate', 'x': cursorX + 20, 'y': 196, 'w': 16, 'h': 16});
    final double chestX = cursorX + 70;
    final double doorX = cursorX + 136;
    cursorX += endW;

    return {
      'id': 'proc_stage_$stageNumber',
      'number': stageNumber,
      'seed': seed,
      'name': biome.nameEn,
      'name_ar': '${biome.nameAr} — $stageNumber',
      'background': biome.bgAsset,
      'ambient_particle': biome.ambientParticle,
      'world_width': cursorX,
      'is_boss_level': false,
      'spawn': {'x': 44, 'y': 182},
      'solids': solids,
      'one_way_platforms': platforms,
      'moving_platforms': movingPlatforms,
      'springs': springs,
      'shrines': shrines,
      'gems': gems,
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
    const double worldW = 760.0;
    final int bossHp = 240 + tier * 80;
    return {
      'id': 'proc_boss_$stageNumber',
      'number': stageNumber,
      'seed': seed,
      'name': 'Boss Arena',
      'name_ar': 'زعيم ${biome.nameAr} — $stageNumber',
      'background': biome.bgAsset,
      'ambient_particle': biome.ambientParticle,
      'world_width': worldW,
      'is_boss_level': true,
      'boss_hp': bossHp,
      'spawn': {'x': 56, 'y': 182},
      'solids': [
        {'x': 0, 'y': 212, 'w': worldW, 'h': 58, 'material': 'stone_ruin'},
        {'x': 0, 'y': 110, 'w': 32, 'h': 102, 'material': 'stone_ruin_bg'},
        {'x': worldW - 32, 'y': 110, 'w': 32, 'h': 102, 'material': 'stone_ruin_bg'},
      ],
      'one_way_platforms': [
        {'x': 98, 'y': 156, 'w': 96, 'h': 8, 'type': 'wood'},
        {'x': 332, 'y': 122, 'w': 96, 'h': 8, 'type': 'wood'},
        {'x': 566, 'y': 156, 'w': 96, 'h': 8, 'type': 'wood'},
      ],
      'moving_platforms': [],
      'springs': [
        {'x': 212, 'y': 192, 'w': 22, 'h': 20},
        {'x': 526, 'y': 192, 'w': 22, 'h': 20},
      ],
      'shrines': [
        {'x': 122, 'y': 212},
      ],
      'gems': [
        {'x': 380, 'y': 92, 'type': 'sapphire'},
      ],
      'ladders': [],
      'hazards': [],
      'bridges': [],
      'torches': [
        {'x': 72, 'y': 188},
        {'x': 380, 'y': 188},
        {'x': 688, 'y': 188},
      ],
      'checkpoints': [],
      'door': {'x': 363, 'y': 158, 'w': 34, 'h': 54},
      'chest': {'x': 368, 'y': 104, 'w': 24, 'h': 18},
      'props': [
        {'type': 'crate', 'x': 120, 'y': 140, 'w': 16, 'h': 16},
        {'type': 'barrel', 'x': 614, 'y': 138, 'w': 16, 'h': 18},
      ],
      'enemies': [
        {
          'type': 'boss',
          'x': 550,
          'y': 156,
          'hp': bossHp,
          'patrol_min_x': 44,
          'patrol_max_x': worldW - 78,
        },
        if (tier >= 1)
          {
            'type': 'skeleton',
            'x': 612,
            'y': 126,
            'patrol_min_x': 572,
            'patrol_max_x': 642,
          },
      ],
      'coins': [
        {'x': 112, 'y': 132},
        {'x': 140, 'y': 124},
        {'x': 168, 'y': 132},
        {'x': 590, 'y': 132},
        {'x': 618, 'y': 124},
        {'x': 646, 'y': 132},
      ],
    };
  }
}
