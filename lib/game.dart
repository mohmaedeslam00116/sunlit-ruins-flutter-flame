import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show FontWeight, LinearGradient, TextPainter, TextSpan, TextStyle;
import 'package:flutter/services.dart'
    show
        HapticFeedback,
        KeyDownEvent,
        KeyEvent,
        KeyUpEvent,
        LogicalKeyboardKey,
        rootBundle;
import 'package:flutter/widgets.dart' show KeyEventResult;

import 'level_generator.dart';
import 'models.dart';
import 'save_data.dart';
import 'save_store.dart';

class RuinsGame extends FlameGame with KeyboardEvents {
  static const int totalLevels = 4;
  static const double virtualW = 480;
  static const double virtualH = 270;

  static const Map<String, Map<String, String>> _runRewardCatalog = {
    'ember_edge': {
      'title': 'نصل اللهب',
      'description': 'يزيد ضرر هجماتك 18% طوال الجولة.',
    },
    'titan_heart': {
      'title': 'قلب العملاق',
      'description': 'يزيد أقصى صحة 25 نقطة ويعالجك بالمقدار نفسه.',
    },
    'wind_soles': {
      'title': 'خف الرياح',
      'description': 'يقلل انتظار الاندفاع بمقدار 0.05 ثانية.',
    },
    'warding_rune': {
      'title': 'رون الحماية',
      'description': 'يقلل الضرر الذي تتلقاه 10%.',
    },
    'swift_blood': {
      'title': 'دماء خاطفة',
      'description': 'يزيد سرعة الحركة 12 نقطة.',
    },
  };

  late Map<String, dynamic> c;
  late Map<String, dynamic> level;

  final phaseNotifier = ValueNotifier<GamePhase>(GamePhase.title);
  GamePhase get phase => phaseNotifier.value;
  set phase(GamePhase v) => phaseNotifier.value = v;

  final held = <String>{};
  final pressed = <String>{};
  double? analogX;

  final solids = <Rect>[];
  final platforms = <Rect>[];
  final ladders = <Rect>[];
  final hazards = <Rect>[];
  final bridges = <Rect>[];
  final torches = <Offset>[];
  final _hitThisSwing = <Foe>{};
  final _propsHitThisSwing = <PropItem>{};

  Rect door = Rect.zero;
  Rect chest = Rect.zero;
  String bgName = 'bg';
  String ambientKind = 'dust';
  bool isBossLevel = false;
  bool chestOpened = false;

  double worldWidth = virtualW;
  double cameraX = 0;
  double currentLookAhead = 0;
  double stageBannerTimer = 0;
  int stageNumber = 1;
  int highestStage = 1;
  int? runSeed;
  String stageTitleAr = 'أطلال الشروق';
  final checkpoints = <Offset>[];
  final activatedCheckpoints = <int>{};
  Offset? activeCheckpointSpawn;
  bool get hasActiveCheckpoint => activeCheckpointSpawn != null;

  int currentLevelIndex = 0;
  int score = 0;
  int bestScore = 0;
  int levelStartScore = 0;
  int levelCoinsEarned = 0;
  int levelKills = 0;
  int maxComboThisLevel = 0;
  double levelTime = 0;

  late Body hero;
  Offset safeSpawn = const Offset(44, 182);
  List<Foe> foes = [];
  List<Offset> coins = [];
  List<GemItem> gems = [];
  List<Projectile> projectiles = [];
  List<SpringPad> springs = [];
  List<MovingPlatform> movingPlatforms = [];
  List<Shrine> shrines = [];
  List<PropItem> props = [];
  List<DropItem> drops = [];
  List<Particle> particles = [];
  List<Afterimage> afterimages = [];
  List<SlashArc> slashArcs = [];
  List<FloatingText> texts = [];
  List<Shockwave> shockwaves = [];

  // v8.0 RPG Upgrade Shop & Achievements Progression
  int bankCoins = 0;
  int runCoins = 0;
  int runKills = 0;
  final pendingRunRewards = <String>[];
  final Map<String, int> runPerkStacks = {};
  double runAttackBonus = 0;
  double runDamageReduction = 0;
  double runDashCooldownBonus = 0;
  double runSpeedBonus = 0;
  int runMaxHpBonus = 0;
  GamePhase _rewardReturnPhase = GamePhase.levelClear;
  int totalKills = 0;
  int totalCoinsLifetime = 0;
  int bossesDefeated = 0;
  int swordLevel = 1; // 1..5
  int vitalityLevel = 1; // 1..4
  int staminaLevel = 1; // 1..4
  int agilityLevel = 1; // 1..3
  int magnetLevel = 1; // 1..3
  GamePhase _returnPhase = GamePhase.title;
  final Set<String> unlockedAchievements = {};

  int get swordCost => 20 + (swordLevel - 1) * 25;
  int get vitalityCost => 25 + (vitalityLevel - 1) * 30;
  int get staminaCost => 20 + (staminaLevel - 1) * 25;
  int get agilityCost => 30 + (agilityLevel - 1) * 35;
  int get magnetCost => 25 + (magnetLevel - 1) * 30;

  // v9.0 RPG Hero Level, XP & Equipment System
  int heroLevel = 1;
  int heroXp = 0;
  int get xpToNextLevel => 60 + (heroLevel - 1) * 45;
  final Set<String> ownedGearIds = {'blade_iron', 'armor_scout'};
  final Map<GearSlot, String?> equippedGear = {
    GearSlot.weapon: 'blade_iron',
    GearSlot.armor: 'armor_scout',
    GearSlot.boots: null,
    GearSlot.relic: null,
  };

  int get gearAtkBonus {
    int sum = 0;
    for (final id in equippedGear.values) {
      final g = findGearById(id);
      if (g != null) sum += g.atkBonus;
    }
    return sum;
  }

  int get gearHpBonus {
    int sum = 0;
    for (final id in equippedGear.values) {
      final g = findGearById(id);
      if (g != null) sum += g.hpBonus;
    }
    return sum;
  }

  double get gearSpeedBonus {
    double sum = 0;
    for (final id in equippedGear.values) {
      final g = findGearById(id);
      if (g != null) sum += g.speedBonus;
    }
    return sum;
  }

  double get gearStaminaBonus {
    double sum = 0;
    for (final id in equippedGear.values) {
      final g = findGearById(id);
      if (g != null) sum += g.staminaBonus;
    }
    return sum;
  }

  double get gearMagnetBonus {
    double sum = 0;
    for (final id in equippedGear.values) {
      final g = findGearById(id);
      if (g != null) sum += g.magnetBonus;
    }
    return sum;
  }

  double get gearDashCdReduction {
    double sum = 0;
    for (final id in equippedGear.values) {
      final g = findGearById(id);
      if (g != null) sum += g.dashCdReduction;
    }
    return sum.clamp(0.0, 0.5).toDouble();
  }

  int get totalAttackPower =>
      1 + ((swordLevel - 1) ~/ 2) + ((heroLevel - 1) ~/ 2) + gearAtkBonus;

  int get totalMaxHp =>
      ((c['player'] != null
                  ? toDoubleVal(c['player']['max_health_hearts'])
                  : 4.0) *
              25)
          .round() +
      (vitalityLevel - 1) * 20 +
      gearHpBonus * 20 +
      runMaxHpBonus;

  int get totalMaxStamina =>
      ((c['player'] != null
                  ? toDoubleVal(c['player']['max_stamina'])
                  : 100.0)
              .round()) +
      (staminaLevel - 1) * 25 +
      gearStaminaBonus.round();

  int get totalMoveSpeed =>
      ((c['player'] != null
                  ? toDoubleVal(c['player']['move_speed'])
                  : 152.0) +
              (agilityLevel - 1) * 18.0 +
              gearSpeedBonus +
              runSpeedBonus)
          .round();

  int get totalMagnetRange =>
      (magnetLevel == 1 ? 0 : (magnetLevel == 2 ? 48 : 88)) +
      gearMagnetBonus.round();

  double get totalDashCooldown {
    final base = c['player'] != null && c['player']['dash'] != null
        ? toDoubleVal(c['player']['dash']['cooldown_sec'])
        : 0.30;
    return max(
      0.12,
      (base - (agilityLevel - 1) * 0.06 - runDashCooldownBonus) *
          (1.0 - gearDashCdReduction),
    );
  }

  /// Exports all player progression, gear, achievements, and settings as versioned JSON.
  SaveData captureSave() => SaveData(
        version: SaveData.currentVersion,
        bankCoins: bankCoins,
        bestScore: bestScore,
        highestStage: highestStage,
        totalKills: totalKills,
        totalCoinsLifetime: totalCoinsLifetime,
        bossesDefeated: bossesDefeated,
        heroLevel: heroLevel,
        heroXp: heroXp,
        swordLevel: swordLevel,
        vitalityLevel: vitalityLevel,
        staminaLevel: staminaLevel,
        agilityLevel: agilityLevel,
        magnetLevel: magnetLevel,
        ownedGearIds: ownedGearIds.toList(),
        equippedGear: {
          for (final slot in GearSlot.values) slot.name: equippedGear[slot],
        },
        unlockedAchievements: unlockedAchievements.toList(),
        stageStars: {
          for (final e in stageStars.entries) '${e.key}': e.value,
        },
        hapticsEnabled: hapticsEnabled,
        reduceShake: reduceShake,
        controlsOpacity: controlsOpacity,
        joystickSize: joystickSize,
      );

  /// Restores a validated SaveData snapshot into live game state.
  void applySave(SaveData d) {
    bankCoins = d.bankCoins;
    bestScore = d.bestScore;
    highestStage = d.highestStage;
    totalKills = d.totalKills;
    totalCoinsLifetime = d.totalCoinsLifetime;
    bossesDefeated = d.bossesDefeated;
    heroLevel = d.heroLevel;
    heroXp = d.heroXp;
    swordLevel = d.swordLevel;
    vitalityLevel = d.vitalityLevel;
    staminaLevel = d.staminaLevel;
    agilityLevel = d.agilityLevel;
    magnetLevel = d.magnetLevel;
    ownedGearIds
      ..clear()
      ..addAll(d.ownedGearIds);
    for (final slot in GearSlot.values) {
      equippedGear[slot] = d.equippedGear[slot.name];
    }
    unlockedAchievements
      ..clear()
      ..addAll(d.unlockedAchievements);
    stageStars.clear();
    d.stageStars.forEach((k, v) {
      final idx = int.tryParse(k);
      if (idx != null) stageStars[idx] = v;
    });
    hapticsEnabled = d.hapticsEnabled;
    reduceShake = d.reduceShake;
    controlsOpacity = d.controlsOpacity;
    joystickSize = d.joystickSize;
    _recomputeVitals();
    settingsVersion.value++;
  }

  double hp = 100;
  double maxHp = 100;
  double st = 100;
  double maxSt = 100;
  double inv = 0;
  double atk = 0;
  double currentSlashDuration = 0.26;
  double dash = 0;
  double dashCool = 0;
  double coyote = 0;
  double jumpBuf = 0;
  double dashBuf = 0;
  double wallLockTimer = 0;
  double ladderJumpIgnore = 0;
  int wallDir = 0; // -1 touching left wall, 1 touching right wall, 0 none
  bool wallSliding = false;
  bool jumpCutDone = false;
  int airJumpsLeft = 1;
  double hitStop = 0;
  static const double _fixedDt = 1.0 / 60.0;
  double _accumulator = 0;
  double trauma = 0; // 0..1 squared shake (game-feel skill)
  double shakeMaxOffset = 6.5;
  double camFocusX = 0; // camera deadzone anchor (camera-systems skill)
  bool reduceShake = false;
  double dropThroughTimer = 0;
  double t = 0;
  bool climb = false;
  bool booted = false;
  String _lastHeroAnim = 'idle_0';

  // Combo, Stars, Juice & Settings
  int comboStep = 0; // 1, 2, or 3 (heavy finisher)
  double comboWindow = 0;
  int comboCount = 0;
  double comboStreakTimer = 0;
  double hurtFlash = 0;
  int lastLevelStars = 0;
  final Map<int, int> stageStars = {};
  bool hapticsEnabled = true;
  double controlsOpacity = 0.85;
  double joystickSize = 148;
  final settingsVersion = ValueNotifier<int>(0);

  // TextPainter cache to eliminate per-frame allocations on Android
  final Map<String, TextPainter> _textCache = {};

  final _rng = Random();
  final _paint = Paint()..filterQuality = FilterQuality.high;
  final _fxPaint = Paint(); // reusable paint to reduce per-frame GC allocations
  Future<void> _saveQueue = Future<void>.value();
  Timer? _saveDebounce;

  int getStarsForStage(int stage) => stageStars[stage] ?? 0;

  /// Persists snapshots in order so stale asynchronous writes cannot win.
  void scheduleSave() {
    if (!booted) return;
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 700), () {
      unawaited(saveProgress());
    });
  }

  Future<void> saveProgress() {
    _saveDebounce?.cancel();
    _saveDebounce = null;
    if (!booted) return Future<void>.value();
    _saveQueue = _saveQueue.then((_) async {
      try {
        await SaveStore.save(captureSave());
      } catch (error, stackTrace) {
        debugPrint('Sunlit Ruins: failed to save progress: $error');
        debugPrintStack(stackTrace: stackTrace);
      }
    });
    return _saveQueue;
  }

  void press(String action) {
    held.add(action);
    pressed.add(action);
  }

  void release(String action) => held.remove(action);

  @override
  Future<void> onLoad() async {
    await images.loadAllImages();
    c = jsonDecode(await rootBundle.loadString('assets/data/constants.json'))
        as Map<String, dynamic>;
    _loadLevel(0, resetTotalScore: true);
    phase = GamePhase.title;
    try {
      final saved = await SaveStore.load();
      if (saved != null) applySave(saved);
    } catch (error, stackTrace) {
      debugPrint('Sunlit Ruins: could not load saved progress: $error');
      debugPrintStack(stackTrace: stackTrace);
    }
    booted = true;
  }

  void startNewGame({int levelIndex = 0, int? customSeed}) {
    runSeed = customSeed ?? DateTime.now().millisecondsSinceEpoch % 999999999;
    runCoins = 0;
    runKills = 0;
    pendingRunRewards.clear();
    runPerkStacks.clear();
    runAttackBonus = 0;
    runDamageReduction = 0;
    runDashCooldownBonus = 0;
    runSpeedBonus = 0;
    runMaxHpBonus = 0;
    stageNumber = levelIndex + 1;
    _loadProceduralOrStage(stageNumber, resetTotalScore: true);
    phase = GamePhase.playing;
  }

  void nextLevel() {
    stageNumber++;
    if (stageNumber > highestStage) highestStage = stageNumber;
    _loadProceduralOrStage(stageNumber, resetTotalScore: false);
    phase = GamePhase.playing;
  }

  String runRewardTitle(String id) =>
      _runRewardCatalog[id]?['title'] ?? 'مكافأة مجهولة';

  String runRewardDescription(String id) =>
      _runRewardCatalog[id]?['description'] ?? '';

  void openRewardChoice() {
    if (pendingRunRewards.isEmpty) return;
    _rewardReturnPhase = phase;
    phase = GamePhase.rewardChoice;
  }

  void closeRewardChoice() {
    phase = _rewardReturnPhase;
  }

  void chooseRunReward(String id) {
    if (!pendingRunRewards.contains(id)) return;
    runPerkStacks[id] = (runPerkStacks[id] ?? 0) + 1;
    switch (id) {
      case 'ember_edge':
        runAttackBonus += 0.18;
        break;
      case 'titan_heart':
        runMaxHpBonus += 25;
        _recomputeVitals(healDelta: true);
        break;
      case 'wind_soles':
        runDashCooldownBonus = min(0.30, runDashCooldownBonus + 0.05);
        break;
      case 'warding_rune':
        runDamageReduction = min(0.40, runDamageReduction + 0.10);
        break;
      case 'swift_blood':
        runSpeedBonus += 12;
        break;
      default:
        return;
    }
    pendingRunRewards.clear();
    settingsVersion.value++;
    nextLevel();
  }

  void _rollRunRewards() {
    final options = _runRewardCatalog.keys.toList()
      ..shuffle(Random((runSeed ?? 0) ^ (stageNumber * 7919)));
    pendingRunRewards
      ..clear()
      ..addAll(options.take(3));
  }

  void _loadProceduralOrStage(int stg, {required bool resetTotalScore}) {
    final Map<String, dynamic> data = ProceduralLevelGenerator.generate(
      stageNumber: stg,
      customSeed: runSeed == null ? null : (runSeed! + stg * 313),
    );
    _applyLevelMap(data, stg - 1, resetTotalScore: resetTotalScore);
  }

  void togglePause() {
    if (phase == GamePhase.playing) {
      phase = GamePhase.paused;
    } else if (phase == GamePhase.paused) {
      phase = GamePhase.playing;
    }
  }

  void goToTitle() {
    analogX = null;
    held.clear();
    runCoins = 0;
    runKills = 0;
    pendingRunRewards.clear();
    runPerkStacks.clear();
    runAttackBonus = 0;
    runDamageReduction = 0;
    runDashCooldownBonus = 0;
    runSpeedBonus = 0;
    runMaxHpBonus = 0;
    runSeed = null;
    _loadLevel(0, resetTotalScore: true);
    phase = GamePhase.title;
  }

  void _loadLevel(int index, {required bool resetTotalScore}) {
    final stg = index + 1;
    stageNumber = stg;
    _applyLevelMap(
      ProceduralLevelGenerator.generate(stageNumber: stg),
      index,
      resetTotalScore: resetTotalScore,
    );
  }

  void _applyLevelMap(
    Map<String, dynamic> data,
    int index, {
    required bool resetTotalScore,
  }) {
    currentLevelIndex = index.clamp(0, 9999).toInt();
    level = data;
    worldWidth =
        data['world_width'] != null ? toDoubleVal(data['world_width']) : virtualW;
    cameraX = 0;
    currentLookAhead = 0;
    stageBannerTimer = 2.4;
    stageTitleAr = (data['name_ar'] as String?) ?? 'أطلال الشروق';
    ambientKind = (data['ambient_particle'] as String?) ?? 'dust';
    checkpoints
      ..clear()
      ..addAll(
        ((data['checkpoints'] as List<dynamic>?) ?? [])
            .map((e) => Offset(toDoubleVal(e['x']), toDoubleVal(e['y']))),
      );
    activatedCheckpoints.clear();
    activeCheckpointSpawn = null;
    bgName = (level['background'] as String?) ?? 'bg';
    isBossLevel = (level['is_boss_level'] as bool?) ?? false;

    if (resetTotalScore) {
      score = 0;
    }
    levelStartScore = score;
    levelCoinsEarned = 0;
    levelKills = 0;
    maxComboThisLevel = 0;
    levelTime = 0;
    chestOpened = false;

    solids.clear();
    for (final s in (level['solids'] as List<dynamic>)) {
      if (s['material'] != 'stone_ruin_bg') {
        solids.add(rectFromJson(s));
      }
    }

    platforms
      ..clear()
      ..addAll((level['one_way_platforms'] as List<dynamic>).map(rectFromJson));

    ladders
      ..clear()
      ..addAll(((level['ladders'] as List<dynamic>?) ?? []).map(rectFromJson));

    hazards
      ..clear()
      ..addAll(((level['hazards'] as List<dynamic>?) ?? []).map(rectFromJson));

    bridges
      ..clear()
      ..addAll(((level['bridges'] as List<dynamic>?) ?? []).map(rectFromJson));

    torches
      ..clear()
      ..addAll(
        ((level['torches'] as List<dynamic>?) ?? [])
            .map((e) => Offset(toDoubleVal(e['x']), toDoubleVal(e['y']))),
      );

    door = rectFromJson(level['door']);
    chest = rectFromJson(level['chest']);

    final sp = level['spawn'];
    safeSpawn = Offset(toDoubleVal(sp['x']), toDoubleVal(sp['y']));
    hero = Body(safeSpawn.dx, safeSpawn.dy, 14, 28);

    final p = c['player'];
    maxHp = toDoubleVal(p['max_health_hearts']) * 25 +
        (vitalityLevel - 1) * 20 + gearHpBonus * 20 + runMaxHpBonus;
    hp = maxHp;
    maxSt = toDoubleVal(p['max_stamina']) + (staminaLevel - 1) * 25.0 + gearStaminaBonus;
    st = maxSt;
    inv = atk = dash = dashCool = coyote = jumpBuf = hitStop = trauma = 0;
    dropThroughTimer = 0;
    dashBuf = 0;
    wallLockTimer = 0;
    ladderJumpIgnore = 0;
    wallDir = 0;
    wallSliding = false;
    jumpCutDone = false;
    airJumpsLeft = 1;
    comboStep = 0;
    comboWindow = 0;
    comboCount = 0;
    comboStreakTimer = 0;
    hurtFlash = 0;
    climb = false;

    final levelBossHp =
        data['boss_hp'] != null ? toIntVal(data['boss_hp']) : null;
    foes = [
      for (final e in (level['enemies'] as List<dynamic>))
        Foe(
          toDoubleVal(e['x']),
          toDoubleVal(e['y']),
          e['type'] == 'boss'
              ? FoeKind.boss
              : (e['type'] == 'goblin'
                  ? FoeKind.goblin
                  : (e['type'] == 'bat'
                      ? FoeKind.bat
                      : (e['type'] == 'skeleton'
                          ? FoeKind.skeleton
                          : (e['type'] == 'knight'
                              ? FoeKind.knight
                              : FoeKind.slime)))),
          toDoubleVal(e['patrol_min_x']),
          toDoubleVal(e['patrol_max_x']),
          hpOverride: e['hp'] != null
              ? toIntVal(e['hp'])
              : (e['type'] == 'boss' ? levelBossHp : null),
          hpScale: e['type'] == 'boss'
              ? (1.0 + min(0.65, index * 0.12))
              : (1.0 + min(0.75, index * 0.08)),
        )..phaseOffset = _rng.nextDouble() * pi * 2,
    ];

    coins = [
      for (final co in (level['coins'] as List<dynamic>))
        Offset(toDoubleVal(co['x']), toDoubleVal(co['y'])),
    ];

    props = [
      for (final pr in ((level['props'] as List<dynamic>?) ?? []))
        if (pr['type'] == 'crate' || pr['type'] == 'barrel')
          PropItem(
            type: pr['type'] as String,
            rect: rectFromJson(pr),
            hp: 1,
            maxHp: 1,
          ),
    ];

    gems = [
      for (final g in ((level['gems'] as List<dynamic>?) ?? []))
        GemItem(
          pos: Offset(toDoubleVal(g['x']), toDoubleVal(g['y'])),
          kind: g['type'] == 'sapphire' ? GemKind.sapphire : GemKind.ruby,
        ),
    ];
    springs = [
      for (final spItem in ((level['springs'] as List<dynamic>?) ?? []))
        SpringPad(rect: rectFromJson(spItem)),
    ];
    movingPlatforms = [
      for (final mp in ((level['moving_platforms'] as List<dynamic>?) ?? []))
        MovingPlatform(
          startX: toDoubleVal(mp['x']),
          startY: toDoubleVal(mp['y']),
          w: toDoubleVal(mp['w']),
          h: toDoubleVal(mp['h']),
          dxRange: toDoubleVal(mp['dx'] ?? 0),
          dyRange: toDoubleVal(mp['dy'] ?? 0),
          speed: toDoubleVal(mp['speed'] ?? 1.8),
        ),
    ];
    shrines = [
      for (final sh in ((level['shrines'] as List<dynamic>?) ?? []))
        Shrine(x: toDoubleVal(sh['x']), y: toDoubleVal(sh['y'])),
    ];
    projectiles.clear();
    drops.clear();
    particles.clear();
    afterimages.clear();
    slashArcs.clear();
    texts.clear();
    shockwaves.clear();
    held.clear();
    pressed.clear();
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    final isDown = event is KeyDownEvent;
    final isUp = event is KeyUpEvent;
    if (!isDown && !isUp) return KeyEventResult.ignored;

    final k = event.logicalKey;
    String? action;
    if (k == LogicalKeyboardKey.arrowLeft || k == LogicalKeyboardKey.keyA) {
      action = 'left';
    } else if (k == LogicalKeyboardKey.arrowRight ||
        k == LogicalKeyboardKey.keyD) {
      action = 'right';
    } else if (k == LogicalKeyboardKey.arrowDown ||
        k == LogicalKeyboardKey.keyS) {
      action = 'down';
    } else if (k == LogicalKeyboardKey.space ||
        k == LogicalKeyboardKey.arrowUp ||
        k == LogicalKeyboardKey.keyW ||
        k == LogicalKeyboardKey.keyZ) {
      action = 'jump';
    } else if (k == LogicalKeyboardKey.keyJ ||
        k == LogicalKeyboardKey.keyX ||
        k == LogicalKeyboardKey.enter) {
      action = 'attack';
    } else if (k == LogicalKeyboardKey.shiftLeft ||
        k == LogicalKeyboardKey.shiftRight ||
        k == LogicalKeyboardKey.keyK ||
        k == LogicalKeyboardKey.keyC) {
      action = 'dash';
    } else if (k == LogicalKeyboardKey.keyP ||
        k == LogicalKeyboardKey.escape) {
      if (isDown) togglePause();
      return KeyEventResult.handled;
    }

    if (action != null) {
      if (isDown) {
        if (!held.contains(action)) press(action);
      } else if (isUp) {
        release(action);
      }
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  void _haptic({bool heavy = false, bool light = false}) {
    if (!hapticsEnabled) return;
    if (heavy) {
      HapticFeedback.heavyImpact();
    } else if (light) {
      HapticFeedback.lightImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _completeLevel({required bool victory}) {
    int stars = 1;
    if (hp >= maxHp - 25) stars++;
    if (chestOpened || levelCoinsEarned >= 15) stars++;
    lastLevelStars = stars;
    final prev = stageStars[stageNumber] ?? 0;
    if (stars > prev) {
      stageStars[stageNumber] = stars;
    }
    if (stageNumber + 1 > highestStage) {
      highestStage = stageNumber + 1;
    }
    if (stageNumber >= 1) _unlockAchievement('stage1');
    _haptic(heavy: true);
    // Secure unbanked currency only after reaching the stage exit.
    bankCoins += runCoins;
    runCoins = 0;
    _rollRunRewards();
    phase = victory ? GamePhase.victory : GamePhase.levelClear;
    unawaited(saveProgress());
  }

  void toggleHaptics() {
    hapticsEnabled = !hapticsEnabled;
    settingsVersion.value++;
    unawaited(saveProgress());
  }

  void toggleReduceShake() {
    reduceShake = !reduceShake;
    if (reduceShake) trauma = 0;
    settingsVersion.value++;
    unawaited(saveProgress());
  }

  void openShop({GamePhase returnTo = GamePhase.title}) {
    _returnPhase = returnTo;
    phase = GamePhase.shop;
  }

  void openCharacter({GamePhase returnTo = GamePhase.title}) {
    _returnPhase = returnTo;
    phase = GamePhase.character;
  }

  void _recomputeVitals({bool healDelta = false}) {
    final prevMaxHp = maxHp;
    final prevMaxSt = maxSt;
    maxHp = toDoubleVal(c['player']['max_health_hearts']) * 25 +
        (vitalityLevel - 1) * 20 + gearHpBonus * 20 + runMaxHpBonus;
    maxSt = 100.0 + (staminaLevel - 1) * 25.0 + gearStaminaBonus;
    if (healDelta && maxHp > prevMaxHp) {
      hp = min(maxHp, hp + (maxHp - prevMaxHp));
    } else if (hp > maxHp) {
      hp = maxHp;
    }
    if (healDelta && maxSt > prevMaxSt) {
      st = min(maxSt, st + (maxSt - prevMaxSt));
    } else if (st > maxSt) {
      st = maxSt;
    }
  }

  bool buyGear(String gearId) {
    final g = findGearById(gearId);
    if (g == null || ownedGearIds.contains(gearId) || bankCoins < g.cost) {
      return false;
    }
    bankCoins -= g.cost;
    ownedGearIds.add(gearId);
    equippedGear[g.slot] = gearId;
    _recomputeVitals(healDelta: true);
    _unlockAchievement('upgrade');
    settingsVersion.value++;
    unawaited(saveProgress());
    return true;
  }

  void equipGear(String gearId) {
    final g = findGearById(gearId);
    if (g == null || !ownedGearIds.contains(gearId)) return;
    equippedGear[g.slot] = gearId;
    _recomputeVitals(healDelta: true);
    settingsVersion.value++;
    unawaited(saveProgress());
  }

  void unequipSlot(GearSlot slot) {
    if (slot == GearSlot.weapon) return;
    equippedGear[slot] = null;
    _recomputeVitals();
    settingsVersion.value++;
    unawaited(saveProgress());
  }

  void gainXp(int amount) {
    heroXp += amount;
    while (heroXp >= xpToNextLevel) {
      heroXp -= xpToNextLevel;
      heroLevel++;
      _recomputeVitals(healDelta: true);
      hp = maxHp;
      st = maxSt;
      _burst(
        x: hero.r.center.dx,
        y: hero.r.center.dy,
        count: 14,
        color: const Color(0xFFFAD158),
        speed: 90,
        gravity: -40,
      );
      _shake(2.4, 0.14);
      texts.add(FloatingText(
        text: 'مستوى $heroLevel!',
        x: hero.r.center.dx,
        y: hero.r.top - 14,
        color: const Color(0xFFFAD158),
        size: 11.5,
        life: 1.25,
      ));
      settingsVersion.value++;
      unawaited(saveProgress());
    }
  }

  void openAchievements() {
    _returnPhase = GamePhase.title;
    phase = GamePhase.achievements;
  }

  void closeSubOverlay() {
    phase = _returnPhase;
  }

  bool buyUpgrade(String id) {
    int cost = 0;
    bool bought = false;
    if (id == 'sword' && swordLevel < 5 && bankCoins >= swordCost) {
      cost = swordCost;
      swordLevel++;
      bought = true;
    } else if (id == 'vitality' && vitalityLevel < 4 && bankCoins >= vitalityCost) {
      cost = vitalityCost;
      vitalityLevel++;
      maxHp = toDoubleVal(c['player']['max_health_hearts']) * 25 +
        (vitalityLevel - 1) * 20 + gearHpBonus * 20 + runMaxHpBonus;
      hp = maxHp;
      bought = true;
    } else if (id == 'stamina' && staminaLevel < 4 && bankCoins >= staminaCost) {
      cost = staminaCost;
      staminaLevel++;
      maxSt = 100.0 + (staminaLevel - 1) * 25.0 + gearStaminaBonus;
      st = maxSt;
      bought = true;
    } else if (id == 'agility' && agilityLevel < 3 && bankCoins >= agilityCost) {
      cost = agilityCost;
      agilityLevel++;
      bought = true;
    } else if (id == 'magnet' && magnetLevel < 3 && bankCoins >= magnetCost) {
      cost = magnetCost;
      magnetLevel++;
      bought = true;
    }
    if (bought) {
      bankCoins -= cost;
      _unlockAchievement('upgrade');
      _haptic(light: true);
      settingsVersion.value++;
      unawaited(saveProgress());
    }
    return bought;
  }

  void _unlockAchievement(String id) {
    if (unlockedAchievements.add(id)) {
      final titles = {
        'stage1': 'إنجاز: أول خطوة ✓',
        'slayer': 'إنجاز: قاتل الوحوش ✓',
        'combo': 'إنجاز: سيد الكومبو ✓',
        'rich': 'إنجاز: جامع الكنوز ✓',
        'boss': 'إنجاز: صائد الزعماء ✓',
        'upgrade': 'إنجاز: قوة عظمى ✓',
      };
      final label = titles[id];
      if (label != null && booted) {
        _floatText(label, hero.r.center.dx, hero.r.top - 22, const Color(0xFFFAD158), size: 9.5);
      }
      settingsVersion.value++;
      scheduleSave();
    }
  }

  void toggleControlsOpacity() {
    controlsOpacity = controlsOpacity > 0.78 ? 0.62 : 0.92;
    settingsVersion.value++;
    unawaited(saveProgress());
  }

  void toggleJoystickSize() {
    joystickSize = joystickSize > 140 ? 124 : 156;
    settingsVersion.value++;
    unawaited(saveProgress());
  }

  void _triggerHitStop(double duration) {
    // Keep the longest active freeze across overlapping hits (game-feel skill)
    hitStop = max(hitStop, duration);
  }

  void _shake(double intensity, double duration) {
    if (reduceShake) return;
    // Map legacy intensity (2..6.5) onto normalized trauma (0..1)
    final addTrauma = (intensity / 6.5).clamp(0.18, 1.0);
    trauma = min(1.0, max(trauma, addTrauma));
  }

  void _burst({
    required double x,
    required double y,
    required int count,
    required Color color,
    double speed = 85,
    double gravity = 240,
    double size = 2.5,
    double life = 0.4,
  }) {
    for (var i = 0; i < count; i++) {
      final a = _rng.nextDouble() * pi * 2;
      final spd = speed * (0.35 + _rng.nextDouble() * 0.75);
      particles.add(
        Particle(
          x: x,
          y: y,
          vx: cos(a) * spd,
          vy: sin(a) * spd - 25,
          life: life * (0.6 + _rng.nextDouble() * 0.5),
          size: size * (0.7 + _rng.nextDouble() * 0.6),
          color: color,
          gravity: gravity,
        ),
      );
    }
  }

  void _floatText(
    String text,
    double x,
    double y,
    Color color, {
    double size = 10,
  }) {
    texts.add(FloatingText(text: text, x: x, y: y, color: color, size: size));
  }

  void _addScore(
    int pts,
    double x,
    double y, {
    Color color = const Color(0xFFFAD158),
  }) {
    score += pts;
    runCoins += pts;
    totalCoinsLifetime += pts;
    levelCoinsEarned += pts;
    if (score > bestScore) bestScore = score;
    if (totalCoinsLifetime >= 150) _unlockAchievement('rich');
    _floatText('+$pts', x, y, color, size: pts >= 5 ? 11 : 9);
    scheduleSave();
  }

  void _spawnDrop(double x, double y, DropKind kind) {
    final vx = (_rng.nextDouble() - 0.5) * 65;
    final vy = -110 - _rng.nextDouble() * 45;
    drops.add(DropItem(x - 5, y - 5, kind, vx, vy));
  }

  void _moveBody(
    Body b,
    double dt, {
    bool ghost = false,
    bool allowDrop = false,
  }) {
    b.place(
      (b.r.left + b.vx * dt).clamp(0.0, worldWidth - b.w).toDouble(),
      b.r.top,
    );
    if (!ghost) {
      for (final s in solids) {
        if (b.r.overlaps(s)) {
          b.place(b.vx > 0 ? s.left - b.w : s.right, b.r.top);
          b.vx = 0;
        }
      }
    }
    final oldBottom = b.r.bottom;
    b.place(b.r.left, b.r.top + b.vy * dt);
    b.floor = false;
    if (ghost) return;

    for (final s in solids) {
      if (!b.r.overlaps(s)) continue;
      if (b.vy >= 0 && oldBottom <= s.top + 4) {
        b.place(b.r.left, s.top - b.h);
        b.vy = 0;
        b.floor = true;
      } else if (b.vy < 0) {
        // Corner nudge forgiveness: slide around a 1-4px ceiling corner instead of bonking dead
        final leftOverlap = s.right - b.r.left;
        final rightOverlap = b.r.right - s.left;
        if (b == hero && leftOverlap > 0 && leftOverlap <= 5) {
          b.place(s.right, b.r.top);
        } else if (b == hero && rightOverlap > 0 && rightOverlap <= 5) {
          b.place(s.left - b.w, b.r.top);
        } else {
          b.place(b.r.left, s.bottom);
          b.vy = 0;
        }
      }
    }
    if (!allowDrop) {
      for (final p in platforms) {
        if (!b.r.overlaps(p)) continue;
        if (b.vy >= 0 && oldBottom <= p.top + 3) {
          b.place(b.r.left, p.top - b.h);
          b.vy = 0;
          b.floor = true;
        }
      }
      for (final mp in movingPlatforms) {
        final r = mp.rect;
        if (!b.r.overlaps(r)) continue;
        if (b.vy >= 0 && oldBottom <= r.top + 5) {
          b.place(b.r.left, r.top - b.h);
          b.vy = 0;
          b.floor = true;
          if (b == hero) {
            b.place(b.r.left + mp.deltaX, b.r.top);
          }
        }
      }
    }
  }

  void _damageHero(
    double fromX, {
    bool hazardHit = false,
    int damage = 18,
  }) {
    if (inv > 0 && !hazardHit) return;
    final p = c['player'];
    final k = p['knockback_velocity'];
    final runDamageScale = 1.0 + min(0.6, currentLevelIndex * 0.05);
    final effectiveDamage =
        (damage * runDamageScale * (1.0 - runDamageReduction)).round();
    hp = max(0, hp - effectiveDamage);
    inv = toDoubleVal(p['invulnerability_sec']);
    hero.vx = toDoubleVal(k['x']) * (hero.r.center.dx >= fromX ? 1 : -1);
    hero.vy = toDoubleVal(k['y']);
    hero.squashX = 0.82;
    hero.squashY = 1.2;
    climb = false;
    _triggerHitStop(0.045);
    hurtFlash = 0.35;
    comboCount = 0;
    comboStreakTimer = 0;
    _shake(4.2, 0.18);
    _burst(
      x: hero.r.center.dx,
      y: hero.r.center.dy,
      count: 12,
      color: const Color(0xFFE94641),
      speed: 95,
    );
    _haptic(heavy: true);
    if (hp <= 0) {
      phase = GamePhase.gameOver;
      // Persist profile statistics, but never serialize the active run.
      unawaited(saveProgress());
    }
  }

  void _spawnAmbientParticle() {
    if (ambientKind == 'snow') {
      particles.add(
        Particle(
          x: cameraX + _rng.nextDouble() * virtualW,
          y: -4,
          vx: -10 + _rng.nextDouble() * 14,
          vy: 20 + _rng.nextDouble() * 18,
          life: 4.5,
          size: 1.8,
          color: const Color(0xCCEEF7FF),
        ),
      );
    } else if (ambientKind == 'ember') {
      particles.add(
        Particle(
          x: cameraX + _rng.nextDouble() * virtualW,
          y: virtualH - 12,
          vx: -8 + _rng.nextDouble() * 16,
          vy: -26 - _rng.nextDouble() * 22,
          life: 2.2,
          size: 1.7,
          color: _rng.nextBool()
              ? const Color(0xCCF8A141)
              : const Color(0xCCE94641),
        ),
      );
    } else if (ambientKind == 'crystal') {
      particles.add(
        Particle(
          x: cameraX + _rng.nextDouble() * virtualW,
          y: _rng.nextDouble() * virtualH * 0.85,
          vx: -4 + _rng.nextDouble() * 8,
          vy: -6 + _rng.nextDouble() * 12,
          life: 1.8,
          size: 1.6,
          color: const Color(0xAA90E8E7),
        ),
      );
    } else if (ambientKind == 'firefly') {
      particles.add(
        Particle(
          x: cameraX + _rng.nextDouble() * virtualW,
          y: _rng.nextDouble() * virtualH * 0.82,
          vx: -6 + _rng.nextDouble() * 12,
          vy: -5 + _rng.nextDouble() * 10,
          life: 2.0,
          size: 1.6,
          color: const Color(0xBB9CEB7E),
        ),
      );
    } else {
      particles.add(
        Particle(
          x: cameraX + _rng.nextDouble() * virtualW,
          y: _rng.nextDouble() * virtualH * 0.78,
          vx: 4 + _rng.nextDouble() * 8,
          vy: -3 + _rng.nextDouble() * 6,
          life: 1.5,
          size: 1.4,
          color: const Color(0x88FFF6CC),
        ),
      );
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!booted) return;
    final clamped = min(dt, 1 / 30);
    t += clamped;

    // Gentle torch embers even on title screen
    if (_rng.nextDouble() < 0.28) {
      for (final torch in torches) {
        if (torch.dx < cameraX - 24 || torch.dx > cameraX + virtualW + 24) {
          continue;
        }
        particles.add(
          Particle(
            x: torch.dx + (_rng.nextDouble() - 0.5) * 6,
            y: torch.dy - 14,
            vx: (_rng.nextDouble() - 0.5) * 14,
            vy: -22 - _rng.nextDouble() * 18,
            life: 0.45 + _rng.nextDouble() * 0.35,
            size: 1.8,
            color: _rng.nextBool()
                ? const Color(0xFFF8A141)
                : const Color(0xFFFAD158),
          ),
        );
      }
    }

    if (phase == GamePhase.playing) {
      if (trauma > 0) {
        trauma = max(0.0, trauma - clamped * 2.2);
      }
      if (hitStop > 0) {
        hitStop = max(0, hitStop - clamped);
        pressed.clear();
        return;
      }
      // Fixed-timestep physics accumulator (physics-tuning skill):
      // identical jump/dash/collision physics on 60Hz, 90Hz & 120Hz screens!
      _accumulator = min(_accumulator + clamped, _fixedDt * 4);
      while (_accumulator >= _fixedDt) {
        _stepGameplay(_fixedDt);
        _accumulator -= _fixedDt;
        pressed.clear();
      }
    }

    _updateParticlesAndText(clamped);
    pressed.clear();
  }

  void _stepGameplay(double dt) {
    levelTime += dt;
    final p = c['player'];
    final ph = c['physics'];
    final s = c['combat']['sword_slash'];
    final d = p['dash'];
    final h = hero;

    inv = max(0, inv - dt);
    atk = max(0, atk - dt);
    dash = max(0, dash - dt);
    dashCool = max(0, dashCool - dt);
    coyote = max(0, coyote - dt);
    jumpBuf = max(0, jumpBuf - dt);
    dropThroughTimer = max(0, dropThroughTimer - dt);
    comboWindow = max(0, comboWindow - dt);
    comboStreakTimer = max(0, comboStreakTimer - dt);
    if (comboStreakTimer <= 0) comboCount = 0;
    hurtFlash = max(0, hurtFlash - dt);
    stageBannerTimer = max(0, stageBannerTimer - dt);

    // Smoothly recover squash & stretch toward (1, 1)
    h.squashX += (1.0 - h.squashX) * min(1.0, dt * 14);
    h.squashY += (1.0 - h.squashY) * min(1.0, dt * 14);

    // Camera rig (camera-systems skill):
    // horizontal deadzone (±16px) + exponential frame-rate independent smoothing!
    final maxCam = max(0.0, worldWidth - virtualW);
    final heroCx = hero.r.center.dx;
    if (heroCx > camFocusX + 16.0) {
      camFocusX = heroCx - 16.0;
    } else if (heroCx < camFocusX - 16.0) {
      camFocusX = heroCx + 16.0;
    }
    final targetLook = hero.dir * 38.0;
    currentLookAhead += (targetLook - currentLookAhead) * (1.0 - exp(-4.8 * dt));
    final targetCam = (camFocusX - virtualW * 0.44 + currentLookAhead)
        .clamp(0.0, maxCam);
    cameraX += (targetCam - cameraX) * (1.0 - exp(-8.5 * dt));

    // Decrement prop hit shake timers (BUG FIX)
    for (final pr in props) {
      if (pr.shakeTimer > 0) {
        pr.shakeTimer = max(0, pr.shakeTimer - dt);
      }
    }

    // Update oscillating Moving Platforms
    for (final mp in movingPlatforms) {
      final prevX = mp.x;
      final prevY = mp.y;
      final wave = sin(t * mp.speed + mp.phase);
      mp.x = mp.startX + wave * mp.dxRange;
      mp.y = mp.startY + wave * mp.dyRange;
      mp.deltaX = mp.x - prevX;
      mp.deltaY = mp.y - prevY;
    }

    // Spring Pad bounce timers
    for (final spPad in springs) {
      if (spPad.compressTimer > 0) {
        spPad.compressTimer = max(0, spPad.compressTimer - dt);
      }
      if (hero.vy >= 0 && hero.r.overlaps(spPad.rect)) {
        hero.vy = -515;
        hero.floor = false;
        hero.squashX = 0.72;
        hero.squashY = 1.32;
        airJumpsLeft = 1;
        spPad.compressTimer = 0.22;
        _burst(
          x: spPad.rect.center.dx,
          y: spPad.rect.top,
          count: 14,
          color: const Color(0xFF90E8E7),
          speed: 95,
          gravity: 80,
        );
        _shake(2.0, 0.12);
        _haptic(light: true);
      }
    }

    // Interactive Blessing Shrines
    for (final sh in shrines) {
      if (!sh.used && hero.r.overlaps(sh.rect.inflate(4))) {
        sh.used = true;
        hp = min(maxHp, hp + 25);
        st = maxSt;
        _addScore(15, sh.x, sh.y - 40, color: const Color(0xFF90E8E7));
        _floatText('بركة الأطلال! +❤', sh.x, sh.y - 52, const Color(0xFFFAD158), size: 10);
        _burst(
          x: sh.x,
          y: sh.y - 18,
          count: 22,
          color: const Color(0xFFFAD158),
          speed: 105,
          gravity: 40,
        );
        _haptic(heavy: true);
      }
    }

    // Mid-level healing checkpoint activation
    for (var ci = 0; ci < checkpoints.length; ci++) {
      if (activatedCheckpoints.contains(ci)) continue;
      final cp = checkpoints[ci];
      if ((hero.r.center.dx - cp.dx).abs() < 26 &&
          (hero.r.bottom - (cp.dy + 28)).abs() < 42) {
        activatedCheckpoints.add(ci);
        activeCheckpointSpawn = Offset(cp.dx, cp.dy);
        safeSpawn = Offset(cp.dx, cp.dy);
        if (hp < maxHp) {
          hp = min(maxHp, hp + 25);
          _floatText('نقطة حفظ +❤', cp.dx, cp.dy - 14, const Color(0xFF90E8E7),
              size: 10);
        } else {
          _floatText('نقطة حفظ ✓', cp.dx, cp.dy - 14, const Color(0xFF90E8E7),
              size: 10);
        }
        _burst(
          x: cp.dx,
          y: cp.dy + 8,
          count: 16,
          color: const Color(0xFFFAD158),
          speed: 75,
        );
        _haptic(light: true);
      }
    }

    // Biome-specific ambient particles
    if (_rng.nextDouble() < (ambientKind == 'snow' ? 0.18 : 0.10)) {
      _spawnAmbientParticle();
    }

    st = min(maxSt, st + (toDoubleVal(p['stamina_regen_per_sec']) + (staminaLevel - 1) * 7.0) * dt);

    dashBuf = max(0, dashBuf - dt);
    wallLockTimer = max(0, wallLockTimer - dt);
    ladderJumpIgnore = max(0, ladderJumpIgnore - dt);

    final keyX =
        ((held.contains('right') ? 1 : 0) - (held.contains('left') ? 1 : 0))
            .toDouble();
    final double xInput =
        analogX != null && analogX!.abs() > 0.01 ? analogX! : keyX;
    if (wallLockTimer <= 0 && xInput.abs() > 0.06) {
      h.dir = xInput > 0 ? 1 : -1;
    }

    // Ladder handling: ONLY up/down grabs a ladder (Jump cleanly exits it!)
    final onLadder = ladderJumpIgnore <= 0 &&
        ladders.any(
          (l) =>
              Rect.fromLTRB(l.left, l.top - 6, l.right, l.bottom).overlaps(h.r),
        );
    if (onLadder && (held.contains('up') || (held.contains('down') && !h.floor))) {
      climb = true;
      wallSliding = false;
    }
    if (!onLadder) climb = false;

    if (h.floor) {
      coyote = toDoubleVal(p['coyote_time_sec']);
      airJumpsLeft = 1;
      jumpCutDone = false;
      wallSliding = false;
      // Track safe ledge respawn away from edges
      final overSolid = solids.any(
        (sol) =>
            (h.r.bottom - sol.top).abs() < 3 &&
            h.r.left >= sol.left + 8 &&
            h.r.right <= sol.right - 8,
      );
      if (overSolid) {
        safeSpawn = Offset(h.r.left, h.r.top);
      }
    }

    if (pressed.contains('jump')) jumpBuf = toDoubleVal(p['jump_buffer_sec']);
    if (pressed.contains('dash')) dashBuf = 0.12;
    if (pressed.contains('down') && h.floor && !climb) {
      // Only drop through one-way platforms, never solid ground
      final onOneWay = platforms.any((pl) => (h.r.bottom - pl.top).abs() < 3);
      if (onOneWay) {
        dropThroughTimer = 0.18;
      }
    }

    // Detect touching a solid wall while airborne (for wall-slide & wall-jump)
    wallDir = 0;
    if (!h.floor && !climb) {
      final probeL = Rect.fromLTWH(h.r.left - 2, h.r.top + 4, 2, h.h - 8);
      final probeR = Rect.fromLTWH(h.r.right, h.r.top + 4, 2, h.h - 8);
      if (solids.any((sol) => sol.overlaps(probeL))) {
        wallDir = -1;
      } else if (solids.any((sol) => sol.overlaps(probeR))) {
        wallDir = 1;
      }
    }

    // Horizontal acceleration with snappy turnaround braking & crisp ground stop
    final targetVx = xInput *
        (toDoubleVal(p['move_speed']) +
            (agilityLevel - 1) * 18.0 +
            gearSpeedBonus +
            runSpeedBonus);
    final reversing =
        xInput.abs() > 0.05 && h.vx.abs() > 12 && (xInput * h.vx < 0);
    double baseAccel = toDoubleVal(h.floor ? p['accel_ground'] : p['accel_air']);
    if (reversing) {
      baseAccel *= h.floor ? 2.2 : 1.5;
    } else if (xInput.abs() <= 0.05) {
      baseAccel *= h.floor ? 1.85 : 0.85;
    }
    if (wallLockTimer <= 0) {
      final step = baseAccel * dt;
      h.vx += (targetVx - h.vx).clamp(-step, step);
      if (xInput.abs() <= 0.05 && h.vx.abs() < 4 && h.floor) {
        h.vx = 0;
      }
    }

    // Gravity with jump apex hang-time & weighted fast fall!
    double grav = toDoubleVal(ph['gravity']);
    if (!h.floor && !climb && dash <= 0) {
      if (h.vy.abs() < 48 && held.contains('jump')) {
        grav *= 0.65; // Crisp hang time at peak of jump
      } else if (h.vy > 0) {
        grav *= 1.65; // Tuned via jump_tuner.py for crisp descent
      }
    }
    h.vy = min(h.vy + grav * dt, toDoubleVal(ph['max_fall_speed']));

    // Wall Slide (holding toward wall while falling)
    wallSliding = false;
    if (!h.floor &&
        !climb &&
        dash <= 0 &&
        wallDir != 0 &&
        h.vy > 0 &&
        ((wallDir == -1 && xInput < -0.1) || (wallDir == 1 && xInput > 0.1))) {
      wallSliding = true;
      h.vy = min(h.vy, 68.0);
      airJumpsLeft = 1;
      if (_rng.nextDouble() < 0.35) {
        particles.add(
          Particle(
            x: wallDir == -1 ? h.r.left : h.r.right,
            y: h.r.top + 8 + _rng.nextDouble() * 14,
            vx: -wallDir * (12 + _rng.nextDouble() * 18),
            vy: -12,
            life: 0.24,
            size: 1.8,
            color: const Color(0xFFD6CBB0),
          ),
        );
      }
    }

    // A buffered jump released before becoming legal must fire as a short hop.
    // Keep this in the controller so keyboard and touch share identical behavior.
    void cutReleasedBufferedJump() {
      if (!held.contains('jump')) {
        h.vy *= toDoubleVal(p['jump_cut_multiplier']);
        jumpCutDone = true;
      }
    }

    // Jump / Ladder Jump / Wall Jump / Double Jump / Smooth Variable Cut
    if (climb) {
      final climbingUp = held.contains('up');
      h.vy = ((held.contains('down') ? 1 : 0) - (climbingUp ? 1 : 0)) *
          toDoubleVal(p['ladder_climb_speed']);
      if (jumpBuf > 0) {
        climb = false;
        ladderJumpIgnore = 0.18;
        h.vy = toDoubleVal(p['jump_velocity']) * 0.92;
        cutReleasedBufferedJump();
        h.squashX = 0.80;
        h.squashY = 1.22;
        jumpBuf = 0;
        jumpCutDone = false;
        _haptic(light: true);
      }
    } else if (jumpBuf > 0 && coyote > 0) {
      // Ground / Coyote Jump (also cancels dash cleanly with momentum!)
      if (dash > 0) {
        dash = 0;
        h.vx = h.dir * (toDoubleVal(p['move_speed']) + runSpeedBonus) * 1.18;
      }
      h.vy = toDoubleVal(p['jump_velocity']);
      cutReleasedBufferedJump();
      h.squashX = 0.78;
      h.squashY = 1.24;
      jumpBuf = coyote = 0;
      jumpCutDone = false;
      _burst(
        x: h.r.center.dx,
        y: h.r.bottom,
        count: 6,
        color: const Color(0xFFEAE2C9),
        speed: 45,
        gravity: 40,
        size: 2.0,
        life: 0.25,
      );
      _haptic(light: true);
    } else if (jumpBuf > 0 && wallDir != 0 && !h.floor) {
      // Crisp Wall Jump!
      final kickDir = -wallDir;
      h.dir = kickDir;
      h.vx = kickDir * toDoubleVal(p['move_speed']) * 1.15;
      h.vy = toDoubleVal(p['jump_velocity']) * 0.96;
      cutReleasedBufferedJump();
      h.squashX = 0.78;
      h.squashY = 1.24;
      wallLockTimer = 0.13;
      wallSliding = false;
      jumpBuf = 0;
      jumpCutDone = false;
      airJumpsLeft = 1;
      _burst(
        x: wallDir == -1 ? h.r.left : h.r.right,
        y: h.r.center.dy,
        count: 7,
        color: const Color(0xFFEAE2C9),
        speed: 55,
        gravity: 30,
        size: 2.0,
        life: 0.24,
      );
      _haptic(light: true);
    } else if (pressed.contains('jump') && airJumpsLeft > 0 && !h.floor) {
      // Crisp Double Jump. Consume the edge so it cannot turn into a
      // second wall/ground jump on the following frame.
      airJumpsLeft--;
      jumpBuf = 0;
      h.vy = toDoubleVal(p['jump_velocity']) * 0.92;
      h.squashX = 0.80;
      h.squashY = 1.22;
      jumpCutDone = false;
      _burst(
        x: h.r.center.dx,
        y: h.r.bottom,
        count: 8,
        color: const Color(0xFF90E8E7),
        speed: 62,
        gravity: 0,
        size: 2.1,
        life: 0.28,
      );
      _haptic(light: true);
    } else if (!held.contains('jump') && !jumpCutDone && h.vy < -95) {
      // Smooth variable jump height cut (instead of harsh -130 cliff!)
      h.vy *= toDoubleVal(p['jump_cut_multiplier']);
      jumpCutDone = true;
    }

    // Dash with input buffer & smooth momentum exit
    if (dashBuf > 0 &&
        dash <= 0 &&
        dashCool <= 0 &&
        st >= toDoubleVal(d['stamina_cost'])) {
      st -= toDoubleVal(d['stamina_cost']);
      dash = toDoubleVal(d['duration_sec']);
      dashCool = max(
        0.12,
        (toDoubleVal(d['cooldown_sec']) -
                (agilityLevel - 1) * 0.06 -
                runDashCooldownBonus) *
            (1.0 - gearDashCdReduction),
      );
      dashBuf = 0;
      h.squashX = 1.28;
      h.squashY = 0.76;
      climb = false;
      wallSliding = false;
      _burst(
        x: h.r.center.dx,
        y: h.r.center.dy,
        count: 8,
        color: const Color(0xFF90E8E7),
        speed: 65,
        gravity: 0,
        size: 2.5,
        life: 0.22,
      );
      _haptic();
    }
    if (dash > 0) {
      h.vx = h.dir * toDoubleVal(d['speed']);
      h.vy = 0;
      if (_rng.nextDouble() < 0.78) {
        afterimages.add(
          Afterimage(
            x: h.r.center.dx,
            feet: h.r.bottom + 1,
            dir: h.dir,
            sprite: 'hero_$_lastHeroAnim',
            life: 0.16,
            color: const Color(0x8890E8E7),
          ),
        );
      }
      // Smooth blend back when dash finishes
      if (dash - dt <= 0) {
        h.vx = h.dir * (toDoubleVal(p['move_speed']) + runSpeedBonus) * 1.12;
      }
    }

    final slashCooldown = toDoubleVal(s['cooldown_sec']);
    if (pressed.contains('attack') &&
        atk <= 0 &&
        st >= toDoubleVal(s['stamina_cost'])) {
      st -= toDoubleVal(s['stamina_cost']);
      comboStep = comboWindow > 0 ? (comboStep % 3) + 1 : 1;
      comboWindow = 0.58;
      currentSlashDuration =
          comboStep == 3 ? slashCooldown + 0.06 : slashCooldown;
      atk = currentSlashDuration;
      h.squashX = comboStep == 3 ? 1.18 : 1.08;
      h.squashY = comboStep == 3 ? 0.88 : 0.94;
      slashArcs.add(
        SlashArc(
          x: h.r.center.dx + h.dir * (comboStep == 3 ? 16 : 12),
          y: h.r.center.dy,
          dir: h.dir,
          comboStep: comboStep,
          life: comboStep == 3 ? 0.24 : 0.17,
        ),
      );
      _hitThisSwing.clear();
      _propsHitThisSwing.clear();
      _haptic(light: comboStep != 3, heavy: comboStep == 3);
    }

    final wasOnFloor = h.floor;
    final prevVy = h.vy;
    _moveBody(h, dt, ghost: climb, allowDrop: dropThroughTimer > 0);
    if (!wasOnFloor && h.floor && prevVy > 70) {
      h.squashX = 1.24;
      h.squashY = 0.78;
      _burst(
        x: h.r.center.dx,
        y: h.r.bottom,
        count: 5,
        color: const Color(0xFFD6CBB0),
        speed: 42,
        gravity: 40,
        size: 1.9,
        life: 0.22,
      );
    }

    // Sword hitbox
    final isFinisher = comboStep == 3;
    final hitW = isFinisher ? 40.0 : 32.0;
    final hitBox = Rect.fromLTWH(
      h.r.center.dx + (h.dir > 0 ? 4 : -(hitW + 4)),
      h.r.center.dy - (isFinisher ? 18 : 14),
      hitW,
      isFinisher ? 34 : 28,
    );
    final sinceSlash = currentSlashDuration - atk;
    final slashing = atk > 0 &&
        sinceSlash >= toDoubleVal(s['active_window_sec']['start']) &&
        sinceSlash <=
            toDoubleVal(s['active_window_sec']['end']) + (isFinisher ? 0.04 : 0);

    if (slashing) {
      for (final pr in props) {
        if (pr.broken ||
            !hitBox.overlaps(pr.rect) ||
            !_propsHitThisSwing.add(pr)) {
          continue;
        }
        pr.hp--;
        pr.shakeTimer = 0.15;
        _triggerHitStop(0.025);
        _shake(2.0, 0.1);
        _burst(
          x: pr.rect.center.dx,
          y: pr.rect.center.dy,
          count: 10,
          color: const Color(0xFF946640),
          speed: 95,
          size: 3.0,
        );
        if (pr.broken) {
          _addScore(1, pr.rect.center.dx, pr.rect.top - 4);
          final roll = _rng.nextDouble();
          if (pr.type == 'crate') {
            _spawnDrop(
              pr.rect.center.dx,
              pr.rect.center.dy,
              roll < 0.38 ? DropKind.heart : DropKind.coin,
            );
          } else {
            _spawnDrop(
              pr.rect.center.dx,
              pr.rect.center.dy,
              roll < 0.48 ? DropKind.stamina : DropKind.coin,
            );
          }
          _haptic(light: true);
        }
      }
      props.removeWhere((pr) => pr.broken);
    }

    // Enemies AI & Combat
    for (final f in foes) {
      if (!f.isAlive) {
        f.deadTimer += dt;
        continue;
      }
      f.hurtTimer = max(0, f.hurtTimer - dt);
      f.attackCooldown = max(0, f.attackCooldown - dt);
      f.squashX += (1.0 - f.squashX) * min(1.0, dt * 10);
      f.squashY += (1.0 - f.squashY) * min(1.0, dt * 10);

      final dx = h.r.center.dx - f.r.center.dx;
      final dist = dx.abs();

      if (f.isBat) {
        if (f.hurtTimer > 0) {
          f.vx *= 0.88;
          f.vy *= 0.88;
        } else {
          _stepBatAI(f, dx, dist, dt);
        }
        f.place(
          (f.r.left + f.vx * dt).clamp(0.0, worldWidth - f.w).toDouble(),
          (f.r.top + f.vy * dt).clamp(32.0, virtualH - 56.0).toDouble(),
        );
      } else {
        f.vy = min(
          f.vy + toDoubleVal(ph['gravity']) * dt,
          toDoubleVal(ph['max_fall_speed']),
        );
        if (f.hurtTimer > 0) {
          f.vx *= 0.88;
        } else if (f.isBoss) {
          _stepBossAI(f, dx, dist, dt);
        } else if (f.isGoblin) {
          _stepGoblinAI(f, dx, dist, dt);
        } else if (f.isSkeleton) {
          _stepSkeletonAI(f, dx, dist, dt);
        } else if (f.isKnight) {
          _stepKnightAI(f, dx, dist, dt);
        } else {
          _stepSlimeAI(f, dx, dist, dt);
        }
        final wasFoeFloor = f.floor;
        _moveBody(f, dt);
        if (f.isSlime && !wasFoeFloor && f.floor) {
          f.squashX = 1.28;
          f.squashY = 0.72;
        }

        if (f.state == FoeState.patrol && f.isGoblin) {
          if (f.r.left < f.minX) {
            f.place(f.minX, f.r.top);
            f.dir = 1;
          } else if (f.r.left > f.maxX) {
            f.place(f.maxX, f.r.top);
            f.dir = -1;
          }
        }
      }

      // Hero hits enemy
      if (slashing && hitBox.overlaps(f.r) && _hitThisSwing.add(f)) {
        final swordBonus = (swordLevel - 1) ~/ 2 + (heroLevel - 1) ~/ 2 + gearAtkBonus + ((swordLevel == 5 && isFinisher) ? 1 : 0);
        final baseDamage = (isFinisher ? 45 : 25) + swordBonus * 12;
        final dmg = (baseDamage * (1.0 + runAttackBonus)).round();
        f.hp -= dmg;
        comboCount++;
        if (comboCount > maxComboThisLevel) maxComboThisLevel = comboCount;
        if (comboCount >= 6) _unlockAchievement('combo');
        comboStreakTimer = 2.8;
        f.hurtTimer = f.isBoss ? 0.16 : 0.30;
        if (!f.isBoss) f.state = FoeState.hurt;
        f.squashX = 0.78;
        f.squashY = 1.24;
        f.vx = h.dir *
            (f.isBoss
                ? (isFinisher ? 72.0 : 48.0)
                : (isFinisher ? 155.0 : 115.0));
        f.vy = f.isBoss ? -55 : (isFinisher ? -120 : -90);
        _triggerHitStop(isFinisher ? 0.065 : 0.042);
        _shake(isFinisher ? 4.5 : (f.isBoss ? 3.5 : 2.5),
            isFinisher ? 0.18 : 0.14);
        _burst(
          x: f.r.center.dx,
          y: f.r.center.dy,
          count: isFinisher ? 18 : (f.isSlime ? 12 : 10),
          color: isFinisher
              ? const Color(0xFF90E8E7)
              : (f.isSlime
                  ? const Color(0xFF81CB69)
                  : (f.isBat
                      ? const Color(0xFFC074E8)
                      : const Color(0xFFFAD158))),
          speed: isFinisher ? 135 : 105,
        );
        _floatText(
          '-$dmg',
          f.r.center.dx,
          f.r.top - 4,
          isFinisher ? const Color(0xFFFAD158) : const Color(0xFFFFF6CC),
          size: isFinisher ? 12 : 10,
        );
        _haptic(heavy: isFinisher, light: !isFinisher);

        if (f.hp <= 0) {
          f.state = FoeState.dead;
          f.deadTimer = 0.001;
          levelKills++;
          totalKills++;
          runKills++;
          gainXp(f.isBoss ? 80 : ((f.isKnight || f.isSkeleton) ? 25 : 15));
          if (totalKills >= 15) _unlockAchievement('slayer');
          if (f.isBoss) {
            bossesDefeated++;
            _unlockAchievement('boss');
          }
          final reward = f.isBoss
              ? 60
              : (f.isKnight
                  ? 18
                  : (f.isSkeleton
                      ? 12
                      : (f.isGoblin ? 8 : (f.isBat ? 7 : 5))));
          _addScore(reward, f.r.center.dx, f.r.top - 10);
          _burst(
            x: f.r.center.dx,
            y: f.r.center.dy,
            count: f.isBoss ? 32 : 14,
            color: f.isSlime
                ? const Color(0xFF81CB69)
                : (f.isBat
                    ? const Color(0xFFC074E8)
                    : const Color(0xFFF4F1E8)),
            speed: f.isBoss ? 155 : 95,
          );
          final dropCount = f.isBoss ? 6 : (f.isGoblin ? 2 : 1);
          for (var i = 0; i < dropCount; i++) {
            _spawnDrop(f.r.center.dx, f.r.center.dy, DropKind.coin);
          }
          if (f.isBoss) {
            _shake(6.5, 0.45);
            _spawnDrop(f.r.center.dx, f.r.center.dy - 6, DropKind.heart);
            _floatText(
              'هزمت الزعيم! اتجه للبوابة',
              f.r.center.dx,
              f.r.top - 22,
              const Color(0xFFFAD158),
              size: 11,
            );
          }
        }
      } else if (f.hurtTimer <= 0 &&
          f.isAlive &&
          dash <= 0 &&
          h.r.overlaps(f.r.deflate(2))) {
        _damageHero(
          f.r.center.dx,
          damage: f.isBoss
              ? 30
              : (f.isKnight
                  ? 24
                  : (f.isSkeleton ? 21 : (f.isBat ? 19 : (f.isGoblin ? 18 : 16)))),
        );
      }
    }

    // Shockwaves (Boss attack)
    for (final sw in shockwaves) {
      sw.x += sw.vx * dt;
      sw.life -= dt;
      if (!sw.hitHero && dash <= 0 && sw.rect.overlaps(h.r)) {
        sw.hitHero = true;
        _damageHero(sw.x, damage: 30);
      }
    }
    shockwaves
        .removeWhere((sw) => !sw.alive || sw.x < -20 || sw.x > worldWidth + 20);

    // Enemy Arrows & Sword Deflection!
    for (final proj in projectiles) {
      proj.x += proj.vx * dt;
      proj.y += proj.vy * dt;
      proj.life -= dt;
      if (!proj.fromHero && slashing && hitBox.overlaps(proj.rect)) {
        proj.fromHero = true;
        proj.vx = h.dir * 210.0;
        proj.life = 1.8;
        _triggerHitStop(0.03);
        _shake(2.2, 0.1);
        _burst(x: proj.x, y: proj.y, count: 8, color: const Color(0xFFFAD158), speed: 85, gravity: 0);
        _floatText('صدّ!', proj.x, proj.y - 8, const Color(0xFF90E8E7), size: 9);
        _haptic(light: true);
      } else if (!proj.fromHero && dash <= 0 && proj.rect.overlaps(h.r.deflate(2))) {
        proj.life = 0;
        _damageHero(proj.x, damage: proj.damage);
      } else if (proj.fromHero) {
        for (final f in foes) {
          if (f.isAlive && proj.rect.overlaps(f.r)) {
            final reflectedDamage = f.isBoss ? 30 : 35;
            f.hp -= (reflectedDamage * (1.0 + runAttackBonus)).round();
            proj.life = 0;
            f.hurtTimer = 0.25;
            _burst(x: proj.x, y: proj.y, count: 10, color: const Color(0xFFFAD158), speed: 95);
            if (f.hp <= 0) {
              f.state = FoeState.dead;
              f.deadTimer = 0.001;
              levelKills++;
              totalKills++;
              runKills++;
              gainXp(f.isBoss ? 80 : ((f.isKnight || f.isSkeleton) ? 25 : 15));
              if (totalKills >= 15) _unlockAchievement('slayer');
              if (f.isBoss) {
                bossesDefeated++;
                _unlockAchievement('boss');
              }
              _addScore(12, f.r.center.dx, f.r.top - 10);
            }
            break;
          }
        }
      }
    }
    projectiles.removeWhere((p) => !p.alive || p.x < -30 || p.x > worldWidth + 30);

    // Coin Magnet pull
    if (magnetLevel > 1 || gearMagnetBonus > 0) {
      final range = (magnetLevel == 1 ? 0.0 : (magnetLevel == 2 ? 48.0 : 88.0)) + gearMagnetBonus;
      for (var ci = 0; ci < coins.length; ci++) {
        final co = coins[ci];
        final dVec = hero.r.center - co;
        final dLen = dVec.distance;
        if (dLen > 2 && dLen < range) {
          coins[ci] = co + Offset(dVec.dx / dLen, dVec.dy / dLen) * (160 * dt);
        }
      }
    }

    // Rare Ruby & Sapphire Gems
    gems.removeWhere((g) {
      final got = h.r.inflate(8).contains(g.pos);
      if (got) {
        if (g.kind == GemKind.ruby) {
          _addScore(10, g.pos.dx, g.pos.dy - 8, color: const Color(0xFFFF6B6B));
          _burst(x: g.pos.dx, y: g.pos.dy, count: 12, color: const Color(0xFFE94641), speed: 85, gravity: 40);
        } else {
          st = maxSt;
          _addScore(15, g.pos.dx, g.pos.dy - 8, color: const Color(0xFF90E8E7));
          _burst(x: g.pos.dx, y: g.pos.dy, count: 14, color: const Color(0xFF3A8FCB), speed: 90, gravity: 40);
        }
        _haptic(light: true);
      }
      return got;
    });

    // Collectibles
    coins.removeWhere((co) {
      final got = h.r.inflate(6).contains(co);
      if (got) {
        _addScore(1, co.dx, co.dy - 6);
        _burst(
          x: co.dx,
          y: co.dy,
          count: 6,
          color: const Color(0xFFFAD158),
          speed: 55,
          gravity: 0,
          size: 2.0,
          life: 0.25,
        );
        _haptic();
      }
      return got;
    });

    for (final dr in drops) {
      dr.age += dt;
      dr.vy = min(dr.vy + 460 * dt, 260);
      _moveBody(dr, dt);
      if (dr.floor) dr.vx *= 0.78;
      if (dr.age > 0.2 && dr.r.inflate(5).overlaps(h.r)) {
        dr.collected = true;
        if (dr.kind == DropKind.coin) {
          _addScore(1, dr.r.center.dx, dr.r.top - 4);
        } else if (dr.kind == DropKind.heart) {
          hp = min(maxHp, hp + 25);
          _floatText('+❤', dr.r.center.dx, dr.r.top - 4, const Color(0xFFE94641));
        } else {
          st = min(maxSt, st + 45);
          _floatText('+⚡', dr.r.center.dx, dr.r.top - 4, const Color(0xFF3A8FCB));
        }
        _haptic();
      }
    }
    drops.removeWhere((dr) => dr.collected || dr.age > 12);

    // Hazards (water spikes & pit fall)
    final hitHazard =
        hazards.any((hz) => h.r.overlaps(hz)) || h.r.top > virtualH + 10;
    if (hitHazard) {
      _burst(
        x: h.r.center.dx,
        y: h.r.bottom,
        count: 12,
        color: const Color(0xFF457786),
        speed: 95,
      );
      _damageHero(h.r.center.dx, hazardHit: true, damage: 35);
      if (phase == GamePhase.playing) {
        h.place(safeSpawn.dx, safeSpawn.dy - 4);
        h.vx = 0;
        h.vy = 0;
      }
    }

    // Chest reward (unlocks glowing portal instead of abrupt level end!)
    if (!chestOpened && h.r.overlaps(chest.inflate(4))) {
      chestOpened = true;
      hp = min(maxHp, hp + 25);
      _addScore(25, chest.center.dx, chest.top - 10);
      for (var i = 0; i < 4; i++) {
        _spawnDrop(chest.center.dx, chest.top, DropKind.coin);
      }
      _floatText(
        'انفتحت البوابة!',
        door.center.dx,
        door.top - 10,
        const Color(0xFF90E8E7),
        size: 10,
      );
      _burst(
        x: chest.center.dx,
        y: chest.center.dy,
        count: 24,
        color: const Color(0xFFFAD158),
        speed: 115,
        gravity: 160,
        size: 3.0,
      );
      _haptic(heavy: true);
    }

    // Level Clear / Victory check (enter lit archway portal!)
    final allEnemiesCleared = foes.every((f) => !f.isAlive);
    if (isBossLevel) {
      if (allEnemiesCleared && h.r.overlaps(door.inflate(4))) {
        _completeLevel(victory: stageNumber % 4 == 0);
      }
    } else if ((chestOpened || allEnemiesCleared) && h.r.overlaps(door)) {
      _completeLevel(victory: false);
    }
  }

  void _stepSkeletonAI(Foe f, double dx, double dist, double dt) {
    f.perceptionTimer = max(0, f.perceptionTimer - dt);
    if (f.perceptionTimer <= 0) {
      f.canSeeHero = dist < 230 &&
          (hero.r.center.dy - f.r.center.dy).abs() < 58 &&
          _hasLineOfSight(f.r.center, hero.r.center);
      if (f.canSeeHero) {
        f.lastKnownX = hero.r.center.dx;
        f.lastKnownY = hero.r.center.dy;
        f.dir = dx >= 0 ? 1 : -1;
      }
      f.perceptionTimer = 0.16;
    }
    f.vx = 0;
    if (f.state == FoeState.windup) {
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = 1.25;
        final aimY = f.lastKnownY - f.r.center.dy;
        projectiles.add(
          Projectile(
            x: f.r.center.dx + f.dir * 8,
            y: f.r.center.dy - 2,
            vx: f.dir * 178.0,
            vy: (aimY * 0.82).clamp(-78.0, 78.0),
            damage: 21,
          ),
        );
        _burst(
          x: f.r.center.dx + f.dir * 10,
          y: f.r.center.dy - 2,
          count: 5,
          color: const Color(0xFFFAD158),
          speed: 42,
          gravity: 0,
        );
      }
    } else if (f.canSeeHero &&
        dist < 230 &&
        (hero.r.center.dy - f.r.center.dy).abs() < 58 &&
        f.attackCooldown <= 0) {
      f.dir = dx >= 0 ? 1 : -1;
      f.state = FoeState.windup;
      f.stateTimer = 0.62;
    } else if (!f.canSeeHero && f.lastKnownX != 0) {
      final memoryDx = f.lastKnownX - f.r.center.dx;
      if (memoryDx.abs() > 18) f.dir = memoryDx >= 0 ? 1 : -1;
    }
  }

  void _stepKnightAI(Foe f, double dx, double dist, double dt) {
    if (f.state == FoeState.windup) {
      f.vx = 0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.charge;
        f.stateTimer = 0.42;
      }
    } else if (f.state == FoeState.charge) {
      f.vx = f.dir * 112.0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = 1.35;
      }
    } else {
      if (dist < 132 &&
          (hero.r.center.dy - f.r.center.dy).abs() < 38 &&
          _hasLineOfSight(f.r.center, hero.r.center) &&
          f.attackCooldown <= 0) {
        f.dir = dx >= 0 ? 1 : -1;
        f.state = FoeState.windup;
        f.stateTimer = 0.46;
      } else if (dist < 145) {
        f.dir = dx >= 0 ? 1 : -1;
        f.vx = f.dir * 34.0;
      } else {
        f.vx = f.dir * 22.0;
      }
      if (f.r.left < f.minX) f.dir = 1;
      if (f.r.right > f.maxX) f.dir = -1;
    }
  }

  void _stepBatAI(Foe f, double dx, double dist, double dt) {
    final dy = hero.r.center.dy - f.r.center.dy;
    if (f.state == FoeState.windup) {
      f.vx *= 0.85;
      f.vy = -18;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.attack;
        f.stateTimer = 0.62;
        final len = max(1.0, sqrt(dx * dx + dy * dy));
        f.vx = (dx / len) * 142.0;
        f.vy = (dy / len) * 126.0;
        f.dir = dx >= 0 ? 1 : -1;
      }
    } else if (f.state == FoeState.attack) {
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = 1.6;
      }
    } else {
      f.state = FoeState.patrol;
      f.vx = f.dir * 38.0;
      if (f.r.left <= f.minX) f.dir = 1;
      if (f.r.right >= f.maxX) f.dir = -1;
      final hoverY = f.baseY + sin(t * 4.2 + f.phaseOffset) * 10.0;
      f.vy = (hoverY - f.r.top) * 4.0;
      if (dist < 115 && dy > -10 && dy < 95 && f.attackCooldown <= 0) {
        f.dir = dx >= 0 ? 1 : -1;
        f.state = FoeState.windup;
        f.stateTimer = 0.38;
      }
    }
  }

  bool _hasLineOfSight(Offset from, Offset to) {
    final delta = to - from;
    final distance = delta.distance;
    final steps = max(1, (distance / 7).ceil());
    for (var i = 1; i < steps; i++) {
      final point = from + delta * (i / steps);
      if (solids.any((solid) => solid.contains(point))) return false;
    }
    return true;
  }

  void _stepGoblinAI(Foe f, double dx, double dist, double dt) {
    // Sample perception at 8 Hz instead of making the decision depend on every render frame.
    f.perceptionTimer = max(0, f.perceptionTimer - dt);
    if (f.perceptionTimer <= 0) {
      f.canSeeHero = dist < 132 &&
          (hero.r.center.dy - f.r.center.dy).abs() < 48 &&
          _hasLineOfSight(f.r.center, hero.r.center);
      if (f.canSeeHero) {
        f.lastKnownX = hero.r.center.dx;
        f.dir = dx >= 0 ? 1 : -1;
        f.alertTimer = 1.35;
      }
      f.perceptionTimer = 0.125;
    }
    if (!f.canSeeHero) {
      f.alertTimer = max(0, f.alertTimer - dt);
    }

    if (f.state == FoeState.windup) {
      f.vx = 0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.attack;
        f.stateTimer = 0.24;
        f.hitDealt = false;
      }
    } else if (f.state == FoeState.attack) {
      f.vx = 0;
      f.stateTimer -= dt;
      final clubHit = Rect.fromLTWH(
        f.r.center.dx + (f.dir > 0 ? 4 : -26),
        f.r.top + 4,
        22,
        22,
      );
      if (!f.hitDealt && dash <= 0 && clubHit.overlaps(hero.r)) {
        f.hitDealt = true;
        _damageHero(
          f.r.center.dx,
          damage: f.isBoss ? 32 : (f.isKnight ? 25 : (f.isSkeleton ? 20 : (f.isBat ? 17 : 15))),
        );
      }
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = 0.82;
      }
    } else {
      f.state = FoeState.patrol;
      if (f.canSeeHero && dist < 28 &&
          (hero.r.center.dy - f.r.center.dy).abs() < 26 &&
          f.attackCooldown <= 0) {
        f.dir = dx >= 0 ? 1 : -1;
        f.state = FoeState.windup;
        f.stateTimer = 0.30;
      } else if (f.canSeeHero) {
        f.vx = f.dir * 48.0;
      } else if (f.alertTimer > 0) {
        // Pursue the last seen position, not the player's live position through cover.
        final memoryDx = f.lastKnownX - f.r.center.dx;
        if (memoryDx.abs() > 8) {
          f.dir = memoryDx >= 0 ? 1 : -1;
          f.vx = f.dir * 42.0;
        } else {
          f.vx = 0;
        }
      } else {
        f.vx = f.dir * 30.0;
      }
    }
  }

  void _stepSlimeAI(Foe f, double dx, double dist, double dt) {
    f.hopTimer -= dt;
    if (f.floor) {
      f.vx *= 0.8;
      if (f.hopTimer <= 0) {
        f.dir = dist < 120 ? (dx >= 0 ? 1 : -1) : f.dir;
        if (f.r.left <= f.minX) f.dir = 1;
        if (f.r.left >= f.maxX) f.dir = -1;
        f.vx = f.dir * 54.0;
        f.vy = -182;
        f.squashX = 0.76;
        f.squashY = 1.28;
        f.hopTimer = 0.78 + _rng.nextDouble() * 0.34;
      }
    }
  }

  void _stepBossAI(Foe f, double dx, double dist, double dt) {
    final enraged = f.hp <= (f.maxHp * 0.5);
    final desperate = f.hp <= (f.maxHp * 0.25);
    final speedMul = desperate ? 1.85 : (enraged ? 1.48 : 1.12);

    if (f.state == FoeState.windup) {
      f.vx = 0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = f.bossPattern == 1 ? FoeState.charge : FoeState.attack;
        f.stateTimer = f.bossPattern == 1 ? 0.72 : 0.42;
        f.hitDealt = false;
        if (f.bossPattern == 0) {
          _shake(5.5, 0.28);
          _haptic(heavy: true);
          _burst(
            x: f.r.center.dx,
            y: f.r.bottom,
            count: 18,
            color: const Color(0xFFFAD158),
            speed: 120,
          );
          shockwaves.add(
            Shockwave(x: f.r.left, y: f.r.bottom, vx: -178 * speedMul),
          );
          shockwaves.add(
            Shockwave(x: f.r.right, y: f.r.bottom, vx: 178 * speedMul),
          );
        } else if (f.bossPattern == 2) {
          final aimX = hero.r.center.dx - f.r.center.dx;
          final aimY = hero.r.center.dy - f.r.center.dy;
          final aimAngle = atan2(aimY, aimX);
          for (final spread in [-0.18, 0.0, 0.18]) {
            final angle = aimAngle + spread;
            projectiles.add(Projectile(
              x: f.r.center.dx,
              y: f.r.center.dy - 8,
              vx: cos(angle) * 205 * speedMul,
              vy: sin(angle) * 205 * speedMul,
              damage: 24,
            ));
          }
          _shake(3.8, 0.2);
        }
      }
    } else if (f.state == FoeState.attack) {
      f.vx = 0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = desperate ? 0.52 : (enraged ? 0.70 : 0.98);
        f.bossPattern = (f.bossPattern + 1) % 3;
      }
    } else if (f.state == FoeState.charge) {
      f.vx = f.dir * 180 * speedMul;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = desperate ? 0.48 : (enraged ? 0.66 : 0.92);
        f.bossPattern = (f.bossPattern + 1) % 3;
      }
    } else {
      f.dir = dx >= 0 ? 1 : -1;
      f.vx = f.dir * 40 * speedMul;
      if (f.attackCooldown <= 0 && dist < 220) {
        f.state = FoeState.windup;
        f.stateTimer = desperate ? 0.34 : (enraged ? 0.40 : 0.52);
      }
    }
  }

  void _updateParticlesAndText(double dt) {
    for (final pt in particles) {
      pt.x += pt.vx * dt;
      pt.y += pt.vy * dt;
      pt.vy += pt.gravity * dt;
      pt.life -= dt;
    }
    particles.removeWhere((pt) => !pt.alive);

    for (final ai in afterimages) {
      ai.life -= dt;
    }
    afterimages.removeWhere((ai) => !ai.alive);

    for (final arc in slashArcs) {
      arc.life -= dt;
    }
    slashArcs.removeWhere((arc) => !arc.alive);

    for (final ft in texts) {
      ft.y -= 26 * dt;
      ft.life -= dt;
    }
    texts.removeWhere((ft) => !ft.alive);
  }

  void _drawImg(Canvas cv, String name, Rect dst) {
    final im = images.fromCache('$name.png');
    cv.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
      dst,
      _paint,
    );
  }

  void _drawSprite(
    Canvas cv,
    String name,
    double x,
    double feet,
    double k, [
    bool flip = false,
    double sx = 1.0,
    double sy = 1.0,
    Paint? overridePaint,
  ]) {
    final im = images.fromCache('$name.png');
    final w = im.width * k;
    final h = im.height * k;
    cv.save();
    cv.translate(x, feet);
    cv.scale((flip ? -1.0 : 1.0) * sx, sy);
    cv.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
      Rect.fromLTWH(-w / 2, -h, w, h),
      overridePaint ?? _paint,
    );
    cv.restore();
  }

  void _drawWoodPlatform(Canvas cv, Rect r) {
    // Grounded drop shadow beneath the wooden plank
    cv.drawRect(
      Rect.fromLTWH(r.left + 2, r.bottom + 1, r.width - 4, 3.5),
      _fxPaint..color = const Color(0x52000000),
    );
    // Draw crisp 2K UHD wooden plank sprite tiled cleanly if very wide
    if (r.width <= 116) {
      _drawImg(cv, 'wood_plank', Rect.fromLTWH(r.left, r.top - 2, r.width, r.height + 7));
    } else {
      final segW = r.width / 2;
      _drawImg(cv, 'wood_plank', Rect.fromLTWH(r.left, r.top - 2, segW + 1, r.height + 7));
      _drawImg(cv, 'wood_plank', Rect.fromLTWH(r.left + segW - 1, r.top - 2, segW + 1, r.height + 7));
    }
  }

  void _drawGroundShadow(Canvas cv, double cx, double footY, double w) {
    cv.drawOval(
      Rect.fromCenter(center: Offset(cx, footY + 0.5), width: w, height: 4.5),
      _fxPaint..color = const Color(0x55000000),
    );
  }

  void _drawBat(Canvas cv, Foe f) {
    final flapFrame = ((t * 11 + f.phaseOffset).toInt().isEven) ? 'bat_0' : 'bat_1';
    final flashPaint = f.hurtTimer > 0
        ? (Paint()
          ..colorFilter = const ColorFilter.mode(Color(0xBBFFF6CC), BlendMode.srcATop))
        : (f.state == FoeState.windup
            ? (Paint()
              ..colorFilter = const ColorFilter.mode(Color(0x55E94641), BlendMode.srcATop))
            : null);
    _drawSprite(
      cv,
      flapFrame,
      f.r.center.dx,
      f.r.bottom + 3,
      0.095,
      f.dir < 0,
      f.squashX,
      f.squashY,
      flashPaint,
    );
  }

  void _drawTileSized(Canvas cv, String name, Rect r, double tileSize) {
    cv.save();
    cv.clipRect(r);
    for (var x = r.left; x < r.right; x += tileSize) {
      for (var y = r.top; y < r.bottom; y += tileSize) {
        _drawImg(cv, name, Rect.fromLTWH(x, y, tileSize + 0.6, tileSize + 0.6));
      }
    }
    cv.restore();
  }

  void _tile(Canvas cv, String name, Rect r) {
    cv.save();
    cv.clipRect(r);
    for (var x = r.left; x < r.right; x += 16) {
      for (var y = r.top; y < r.bottom; y += 16) {
        _drawImg(cv, name, Rect.fromLTWH(x, y, 16.3, 16.3));
      }
    }
    cv.restore();
  }

  TextPainter _getCachedText(String text, double size, int colorVal) {
    final key = '$text|$size|$colorVal';
    final existing = _textCache[key];
    if (existing != null) return existing;
    if (_textCache.length > 180) {
      _textCache.clear();
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.bold,
          color: Color(colorVal),
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    _textCache[key] = tp;
    return tp;
  }

  void _drawText(
    Canvas cv,
    String text,
    Offset at,
    double size, {
    Color color = const Color(0xFFFFFFFF),
    bool shadow = true,
  }) {
    if (shadow) {
      final sp = _getCachedText(text, size, 0xBB000000);
      sp.paint(cv, at - Offset(sp.width / 2 - 1, sp.height / 2 - 1));
    }
    final tp = _getCachedText(text, size, color.toARGB32());
    tp.paint(cv, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void render(Canvas canvas) {
    if (!booted) return;
    final k = min(size.x / virtualW, size.y / virtualH);
    final shakeAmp = reduceShake ? 0.0 : (trauma * trauma) * shakeMaxOffset;
    final sx = shakeAmp > 0 ? (_rng.nextDouble() - 0.5) * 2 * shakeAmp : 0.0;
    final sy = shakeAmp > 0 ? (_rng.nextDouble() - 0.5) * 2 * shakeAmp : 0.0;

    canvas.save();
    canvas.translate((size.x - virtualW * k) / 2, (size.y - virtualH * k) / 2);
    canvas.scale(k);
    canvas.clipRect(const Rect.fromLTWH(0, 0, virtualW, virtualH));
    canvas.translate(sx, sy);

    // Seamless mirrored parallax background scrolling at 0.22x camera speed
    final pOffset = (cameraX * 0.22) % (virtualW * 2);
    for (var tileIdx = -1; tileIdx <= 2; tileIdx++) {
      final bx = tileIdx * virtualW - pOffset;
      if (bx > virtualW || bx + virtualW < 0) continue;
      if (tileIdx.abs().isOdd) {
        canvas.save();
        canvas.translate(bx + virtualW, 0);
        canvas.scale(-1, 1);
        _drawImg(canvas, bgName, const Rect.fromLTWH(0, 0, virtualW, virtualH));
        canvas.restore();
      } else {
        _drawImg(canvas, bgName, Rect.fromLTWH(bx, 0, virtualW, virtualH));
      }
    }

    // Soft atmospheric depth mist separating 2K background from gameplay layer
    final mistColor = ambientKind == 'ember'
        ? const Color(0x443B1510)
        : (ambientKind == 'snow'
            ? const Color(0x38DCEEFF)
            : (ambientKind == 'crystal'
                ? const Color(0x38132B3A)
                : const Color(0x32FFE6B0)));
    canvas.drawRect(
      const Rect.fromLTWH(0, 128, virtualW, virtualH - 128),
      Paint()
        ..shader = Gradient.linear(
          const Offset(0, 128),
          const Offset(0, virtualH),
          [const Color(0x00000000), mistColor],
        ),
    );

    // Begin world-space camera transform
    canvas.save();
    canvas.translate(-cameraX, 0);

    // Mid-level UHD checkpoint banners
    for (var ci = 0; ci < checkpoints.length; ci++) {
      final cp = checkpoints[ci];
      final active = activatedCheckpoints.contains(ci);
      _drawGroundShadow(canvas, cp.dx + 6, cp.dy + 28, 16);
      if (active) {
        canvas.drawCircle(
          Offset(cp.dx + 6, cp.dy + 10),
          18 + sin(t * 5) * 3,
          _fxPaint..color = const Color(0x3A90E8E7),
        );
      }
      _drawSprite(
        canvas,
        active ? 'flag_active' : 'flag_inactive',
        cp.dx + 6,
        cp.dy + 28,
        0.115,
      );
    }

    // Solids with UHD seamless 32x32 textures & sunlit top edge rim
    for (final s in (level['solids'] as List<dynamic>)) {
      final mat = s['material'] as String;
      final stone = mat.startsWith('stone');
      final r = rectFromJson(s);
      _drawTileSized(canvas, stone ? 'stone' : 'dirt', r, 32.0);
      // Subtle depth bevel on vertical left/right walls
      canvas.drawRect(
        Rect.fromLTWH(r.left, r.top, 2, r.height),
        _fxPaint..color = const Color(0x33000000),
      );
      canvas.drawRect(
        Rect.fromLTWH(r.right - 2, r.top, 2, r.height),
        _fxPaint..color = const Color(0x33000000),
      );
      if (mat == 'stone_ruin_bg') {
        canvas.drawRect(r, _fxPaint..color = const Color(0x66000018));
      }
      if (!stone) {
        canvas.save();
        canvas.clipRect(Rect.fromLTWH(r.left - 2, r.top - 10, r.width + 4, 28));
        for (var x = r.left; x < r.right; x += 36) {
          _drawImg(canvas, 'grass', Rect.fromLTWH(x, r.top - 9, 36.6, 18.5));
        }
        canvas.restore();
      } else {
        // Warm golden sunlit top ledge highlight on stone ruins
        canvas.drawRect(
          Rect.fromLTWH(r.left, r.top, r.width, 1.8),
          _fxPaint..color = const Color(0x55FFF6CC),
        );
      }
    }

    // Archway door + unlocked portal glow
    final portalUnlocked = isBossLevel
        ? foes.every((f) => !f.isAlive)
        : (chestOpened || foes.every((f) => !f.isAlive));
    if (portalUnlocked) {
      final pulse = 0.28 + sin(t * 6) * 0.10;
      canvas.drawOval(
        door.inflate(8),
        Paint()..color = Color.fromRGBO(144, 232, 231, pulse),
      );
    }
    _drawImg(canvas, 'arch', door);
    if (portalUnlocked) {
      canvas.drawOval(
        Rect.fromCenter(
          center: door.center.translate(0, 4),
          width: 18 + sin(t * 8) * 2,
          height: 30,
        ),
        _fxPaint..color = const Color(0x6690E8E7),
      );
    }

    // Ladders
    for (final l in ladders) {
      _drawImg(canvas, 'ladder', l);
    }

    // Bridges
    for (final br in bridges) {
      _drawImg(canvas, 'bridge', br);
    }

    // Styled wooden one-way platforms
    for (final p in (level['one_way_platforms'] as List<dynamic>)) {
      if (p['type'] != 'rope_bridge') {
        _drawWoodPlatform(canvas, rectFromJson(p));
      }
    }
    // Moving oscillating wooden platforms
    for (final mp in movingPlatforms) {
      _drawWoodPlatform(canvas, mp.rect);
    }
    // Bounce Spring Pads
    for (final spPad in springs) {
      final squeeze = spPad.compressTimer > 0 ? 0.65 : 1.0;
      _drawGroundShadow(canvas, spPad.rect.center.dx, spPad.rect.bottom, 22);
      _drawSprite(
        canvas,
        'spring_pad',
        spPad.rect.center.dx,
        spPad.rect.bottom,
        0.095,
        false,
        spPad.compressTimer > 0 ? 1.25 : 1.0,
        squeeze,
      );
    }
    // Interactive Blessing Shrines
    for (final sh in shrines) {
      _drawGroundShadow(canvas, sh.x, sh.y, 26);
      if (!sh.used) {
        canvas.drawCircle(
          Offset(sh.x, sh.y - 18),
          20 + sin(t * 4.5) * 3,
          _fxPaint..color = const Color(0x36FAD158),
        );
      }
      _drawSprite(canvas, 'shop_shrine', sh.x, sh.y, 0.12);
    }

    // Hazards (water + spikes) with animated specular surface shimmer
    for (final hz in hazards) {
      _drawImg(
        canvas,
        'hazard_${1 + (t * 6).toInt() % 4}',
        Rect.fromLTWH(hz.left, hz.top + 10, hz.width, hz.height - 10),
      );
      _drawImg(
        canvas,
        'hazard_0',
        Rect.fromLTWH(hz.left, hz.top - 2, hz.width, 20),
      );
      for (var wx = hz.left + 6; wx < hz.right - 10; wx += 18) {
        final glint = 0.25 + (sin(t * 5.0 + wx * 0.2) * 0.5 + 0.5) * 0.4;
        canvas.drawRect(
          Rect.fromLTWH(wx + sin(t * 2.5 + wx) * 2, hz.top + 11, 8, 1.6),
          Paint()..color = Color.fromRGBO(180, 244, 255, glint),
        );
      }
    }

    // Torches + multi-layered dynamic warm flicker glow
    for (final torch in torches) {
      final flick = sin(t * 11 + torch.dx) * 0.04 + sin(t * 17 + torch.dy) * 0.025;
      final rOuter = 34 + sin(t * 8 + torch.dx) * 3.5;
      canvas.drawCircle(
        Offset(torch.dx, torch.dy - 14),
        rOuter,
        Paint()..color = Color.fromRGBO(248, 145, 45, 0.11 + flick),
      );
      canvas.drawCircle(
        Offset(torch.dx, torch.dy - 14),
        19,
        Paint()..color = Color.fromRGBO(255, 198, 92, 0.22 + flick),
      );
      _drawSprite(
        canvas,
        'pickup_${3 + (t * 8).toInt() % 4}',
        torch.dx,
        torch.dy,
        0.16,
      );
    }

    // Breakable props + shadows
    for (final pr in props) {
      _drawGroundShadow(canvas, pr.rect.center.dx, pr.rect.bottom, pr.rect.width + 2);
      final ox = pr.shakeTimer > 0 ? (_rng.nextDouble() - 0.5) * 3 : 0.0;
      _drawImg(
        canvas,
        pr.type == 'crate' ? 'crate_0' : 'barrel',
        pr.rect.shift(Offset(ox, 0)),
      );
    }

    // Treasure Chest + shimmer
    if (!chestOpened) {
      canvas.drawCircle(
        chest.center,
        16 + sin(t * 4) * 3,
        _fxPaint..color = const Color(0x28FAD158),
      );
    }
    _drawGroundShadow(canvas, chest.center.dx, chest.bottom, chest.width + 4);
    _drawImg(canvas, chestOpened ? 'chest_4' : 'chest_2', chest);

    // Rare Ruby & Sapphire Gems
    for (final g in gems) {
      final bob = sin(t * 3.8 + g.pos.dx * 0.1) * 3.0;
      final glowCol = g.kind == GemKind.ruby
          ? const Color(0x33E94641)
          : const Color(0x383A8FCB);
      canvas.drawCircle(g.pos + Offset(0, bob), 11, _fxPaint..color = glowCol);
      _drawSprite(
        canvas,
        g.kind == GemKind.ruby ? 'gem_ruby' : 'gem_sapphire',
        g.pos.dx,
        g.pos.dy + 8 + bob,
        0.085,
      );
    }

    // Arrows / Projectiles
    for (final proj in projectiles) {
      final col = proj.fromHero
          ? const Color(0xFF90E8E7)
          : const Color(0xFFFAD158);
      canvas.drawRect(proj.rect, _fxPaint..color = col);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(proj.x + (proj.vx > 0 ? 5 : -5), proj.y), width: 4, height: 6),
        _fxPaint..color = const Color(0xFFFFFFFF),
      );
    }

    // Floating Coins
    for (final co in coins) {
      final bob = sin(t * 4.5 + co.dx * 0.08) * 2.5;
      _drawSprite(
        canvas,
        'coin_${(t * 10).toInt() % 6}',
        co.dx,
        co.dy + 6 + bob,
        0.14,
      );
    }

    // Dynamic physics drops
    for (final dr in drops) {
      _drawGroundShadow(canvas, dr.r.center.dx, dr.r.bottom, 10);
      if (dr.kind == DropKind.coin) {
        _drawSprite(
          canvas,
          'coin_${(t * 10).toInt() % 6}',
          dr.r.center.dx,
          dr.r.bottom,
          0.12,
        );
      } else if (dr.kind == DropKind.heart) {
        _drawImg(canvas, 'potion_hp', dr.r.inflate(2));
      } else {
        _drawImg(canvas, 'crystal_st', dr.r.inflate(2));
      }
    }

    // Shockwaves
    for (final sw in shockwaves) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(sw.rect, const Radius.circular(4)),
        _fxPaint..color = const Color(0xDDFAD158),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sw.rect.deflate(2), const Radius.circular(3)),
        _fxPaint..color = const Color(0xFFFFF6CC),
      );
    }

    // Enemies + Ground shadows + Mini HP bars
    for (final f in foes) {
      if (!f.isAlive && f.deadTimer > 0.55) continue;
      final i = (t * 8).toInt();
      if (f.isBat) {
        if (f.isAlive) _drawBat(canvas, f);
      } else if (f.isSkeleton) {
        if (f.isAlive) {
          _drawGroundShadow(canvas, f.r.center.dx, f.r.bottom, 16);
          final skPaint = f.hurtTimer > 0
              ? (Paint()..colorFilter = const ColorFilter.mode(Color(0xBBFFF6CC), BlendMode.srcATop))
              : (f.state == FoeState.windup
                  ? (Paint()..colorFilter = const ColorFilter.mode(Color(0x44FAD158), BlendMode.srcATop))
                  : null);
          _drawSprite(canvas, 'skeleton_0', f.r.center.dx, f.r.bottom + 1, 0.115, f.dir < 0, f.squashX, f.squashY, skPaint);
        }
      } else if (f.isKnight) {
        if (f.isAlive) {
          _drawGroundShadow(canvas, f.r.center.dx, f.r.bottom, 24);
          final knPaint = f.hurtTimer > 0
              ? (Paint()..colorFilter = const ColorFilter.mode(Color(0xBBFFF6CC), BlendMode.srcATop))
              : (f.state == FoeState.windup
                  ? (Paint()..colorFilter = const ColorFilter.mode(Color(0x55E94641), BlendMode.srcATop))
                  : null);
          _drawSprite(canvas, 'knight_0', f.r.center.dx, f.r.bottom + 1, 0.125, f.dir < 0, f.squashX, f.squashY, knPaint);
        }
      } else if (f.isBoss) {
        _drawGroundShadow(canvas, f.r.center.dx, f.r.bottom, 34);
        final enraged = f.hp <= f.maxHp ~/ 2;
        if (enraged && f.isAlive) {
          canvas.drawCircle(
            f.r.center,
            28 + sin(t * 10) * 3,
            _fxPaint..color = const Color(0x28E94641),
          );
        }
        int frame = 0;
        if (f.hurtTimer > 0) {
          frame = 4;
        } else if (f.state == FoeState.windup) {
          frame = 1;
        } else if (f.state == FoeState.attack) {
          frame = 2;
        } else if (f.state == FoeState.charge) {
          frame = 3;
        } else {
          frame = (t * 2).toInt().isEven ? 0 : 3;
        }
        _drawSprite(
          canvas,
          'boss_$frame',
          f.r.center.dx,
          f.r.bottom + 2,
          0.20,
          f.dir < 0,
          f.squashX,
          f.squashY,
        );
      } else {
        _drawGroundShadow(
          canvas,
          f.r.center.dx,
          f.r.bottom,
          f.isGoblin ? 16 : 18,
        );
        final who = f.isGoblin ? 'goblin' : 'slime';
        final name = !f.isAlive
            ? '${who}_death_${min(3, (f.deadTimer * 8).toInt())}'
            : f.isGoblin
                ? (f.hurtTimer > 0
                    ? 'goblin_death_0'
                    : f.state == FoeState.windup
                        ? 'goblin_windup_${min(2, ((0.36 - f.stateTimer) * 9).toInt().clamp(0, 2))}'
                        : f.state == FoeState.attack
                            ? 'goblin_slam_${min(2, ((0.24 - f.stateTimer) * 12).toInt().clamp(0, 2))}'
                            : (f.vx.abs() > 2
                                ? 'goblin_walk_${i % 6}'
                                : 'goblin_idle_${i % 4}'))
                : (f.hurtTimer > 0
                    ? 'slime_hurt_${i % 3}'
                    : (!f.floor
                        ? 'slime_jump_${i % 4}'
                        : 'slime_idle_${i % 4}'));
        _drawSprite(
          canvas,
          name,
          f.r.center.dx,
          f.r.bottom,
          f.isGoblin ? 0.27 : 0.18,
          f.dir < 0,
          f.squashX,
          f.squashY,
        );
      }

      // Mini HP bar above damaged regular enemies
      if (!f.isBoss && f.isAlive && f.hp < f.maxHp) {
        const bw = 18.0;
        final bx = f.r.center.dx - bw / 2;
        final by = f.r.top - 7;
        canvas.drawRect(
          Rect.fromLTWH(bx, by, bw, 3),
          _fxPaint..color = const Color(0xBB1E222B),
        );
        canvas.drawRect(
          Rect.fromLTWH(bx + 0.5, by + 0.5, (bw - 1) * (f.hp / f.maxHp), 2),
          _fxPaint..color = const Color(0xFFE94641),
        );
      }
    }

    // Dash cyan afterimages
    for (final ai in afterimages) {
      final alpha = (ai.life / ai.maxLife).clamp(0.0, 1.0) * 0.45;
      _drawSprite(
        canvas,
        ai.sprite,
        ai.x,
        ai.feet,
        0.27,
        ai.dir < 0,
        1.0,
        1.0,
        Paint()
          ..colorFilter = ColorFilter.mode(
            ai.color.withValues(alpha: alpha),
            BlendMode.srcATop,
          ),
      );
    }

    // Hero ground shadow & sprite with squash/stretch
    _drawGroundShadow(canvas, hero.r.center.dx, hero.r.bottom, 16);
    var anim = 'idle_${(t * 6).toInt() % 4}';
    if (atk > 0) {
      anim =
          'attack_${((1 - atk / currentSlashDuration) * 5).toInt().clamp(0, 4)}';
    } else if (climb) {
      anim = 'climb_${(hero.r.top ~/ 8) % 2}';
    } else if (dash > 0) {
      anim = 'climb_2';
    } else if (!hero.floor) {
      anim = hero.vy < 0 ? 'jump_1' : 'jump_3';
    } else if (hero.vx.abs() > 10) {
      anim = 'run_${(t * 12).toInt() % 6}';
    }
    _lastHeroAnim = anim;
    if (inv <= 0 || (t * 18).toInt().isOdd) {
      _drawSprite(
        canvas,
        'hero_$anim',
        hero.r.center.dx,
        hero.r.bottom + 1,
        0.27,
        hero.dir < 0,
        hero.squashX,
        hero.squashY,
      );
    }

    // Dynamic crescent sword slash arcs for combo feel
    for (final arc in slashArcs) {
      final prog = 1.0 - (arc.life / arc.maxLife).clamp(0.0, 1.0);
      final alpha = (arc.life / arc.maxLife).clamp(0.0, 1.0);
      final isFin = arc.comboStep == 3;
      final col = isFin
          ? Color.fromRGBO(250, 209, 88, alpha * 0.92)
          : Color.fromRGBO(144, 232, 231, alpha * 0.85);
      canvas.save();
      canvas.translate(arc.x, arc.y);
      canvas.scale(arc.dir.toDouble(), arc.comboStep == 2 ? -1.0 : 1.0);
      canvas.drawArc(
        Rect.fromCircle(
          center: Offset.zero,
          radius: (isFin ? 22.0 : 16.0) + prog * 4,
        ),
        -1.2 + prog * 0.4,
        isFin ? 2.5 : 1.9,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = (isFin ? 5.5 : 3.8) * alpha
          ..strokeCap = StrokeCap.round
          ..color = col,
      );
      canvas.restore();
    }

    // Particles
    for (final pt in particles) {
      final alpha = (pt.life / pt.maxLife).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(pt.x, pt.y),
          width: pt.size,
          height: pt.size,
        ),
        Paint()..color = pt.color.withValues(alpha: alpha),
      );
    }

    // Floating combat text
    for (final ft in texts) {
      final alpha = (ft.life / ft.maxLife).clamp(0.0, 1.0);
      _drawText(
        canvas,
        ft.text,
        Offset(ft.x, ft.y),
        ft.size,
        color: ft.color.withValues(alpha: alpha),
      );
    }

    // End world-space camera transform before drawing screen-space HUD
    canvas.restore();

    // Diagonal golden-hour God Rays (subtle drifting sunbeams)
    if (ambientKind != 'crystal') {
      final rayColor = ambientKind == 'ember'
          ? const Color(0x0FFF8A45)
          : (ambientKind == 'snow'
              ? const Color(0x10DDF0FF)
              : const Color(0x14FFE6A0));
      final rayPaint = Paint()..color = rayColor;
      for (var ri = 0; ri < 3; ri++) {
        final rx = 60.0 + ri * 145.0 + sin(t * 0.4 + ri * 1.9) * 14.0;
        final ray = Path()
          ..moveTo(rx, 0)
          ..lineTo(rx + 42, 0)
          ..lineTo(rx + 128, virtualH)
          ..lineTo(rx + 68, virtualH)
          ..close();
        canvas.drawPath(ray, rayPaint);
      }
    }

    // Subtle cinematic edge vignette framing the viewport
    canvas.drawRect(
      const Rect.fromLTWH(0, 0, virtualW, virtualH),
      Paint()
        ..shader = Gradient.radial(
          const Offset(virtualW / 2, virtualH / 2),
          virtualW * 0.62,
          [const Color(0x00000000), const Color(0x480A0D14)],
          const [0.62, 1.0],
        ),
    );

    // HUD (shown during active gameplay)
    if (phase == GamePhase.playing || phase == GamePhase.paused) {
      const hpRect = Rect.fromLTWH(8, 7, 126, 15);
      final hpRatio = (hp / maxHp).clamp(0.0, 1.0);
      final critical = hpRatio <= 0.25;
      final hpFill = Rect.fromLTWH(9, 8, 124 * hpRatio, 13);
      canvas.drawRRect(
        RRect.fromRectAndRadius(hpRect, const Radius.circular(4)),
        Paint()..color = const Color(0xF01A1D25),
      );
      if (hpRatio > 0) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(hpFill, const Radius.circular(3)),
          Paint()
            ..shader = LinearGradient(
              colors: critical
                  ? const [Color(0xFFFF6A55), Color(0xFFC91F35)]
                  : (hpRatio <= 0.5
                      ? const [Color(0xFFFFD166), Color(0xFFE07835)]
                      : const [Color(0xFF8CE0A0), Color(0xFF2D9C68)]),
            ).createShader(hpFill),
        );
      }
      for (var segment = 1; segment < 5; segment++) {
        final x = 9 + 124 * segment / 5;
        canvas.drawLine(
          Offset(x, 8),
          Offset(x, 21),
          Paint()..color = const Color(0x88302C2A)..strokeWidth = 1.2,
        );
      }
      canvas.drawRRect(
        RRect.fromRectAndRadius(hpRect, const Radius.circular(4)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.1
          ..color = critical ? const Color(0xFFFF8B78) : const Color(0xFFEAB24E),
      );
      _drawText(
        canvas,
        'HP ${hp.ceil()}/${maxHp.ceil()}',
        const Offset(71, 27),
        7.6,
        color: critical ? const Color(0xFFFF8B78) : const Color(0xFFFFF6CC),
      );
      // Framed blue stamina bar
      const barRect = Rect.fromLTWH(8, 34, 82, 6);
      canvas.drawRRect(
        RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
        Paint()..color = const Color(0xCC1E222B),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(9, 35, 80 * (st / maxSt).clamp(0.0, 1.0), 4),
          const Radius.circular(2),
        ),
        Paint()..color = const Color(0xFF3A8FCB),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(barRect, const Radius.circular(2)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.8
          ..color = const Color(0xFFC8C2B0),
      );
      canvas.drawRect(
        barRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFFC8C2B0),
      );
      // Coin counter
      _drawSprite(canvas, 'coin_0', 14, 51, 0.12);
      _drawText(
        canvas,
        '$score',
        const Offset(30, 45),
        11,
        color: const Color(0xFFFAD158),
      );

      // Stage title & Progress Bar across giant scrolling world
      _drawText(
        canvas,
        stageTitleAr,
        const Offset(240, 11),
        9.5,
        color: const Color(0xFFFFF6CC),
      );
      if (!isBossLevel && worldWidth > virtualW + 20) {
        const pw = 124.0;
        const px = (virtualW - pw) / 2;
        const py = 18.0;
        final prog = (hero.r.center.dx / worldWidth).clamp(0.0, 1.0);
        canvas.drawRect(
          const Rect.fromLTWH(px, py, pw, 4),
          Paint()..color = const Color(0xAA1E222B),
        );
        canvas.drawRect(
          Rect.fromLTWH(px, py, pw * prog, 4),
          Paint()..color = const Color(0xFFFAD158),
        );
        canvas.drawCircle(
          Offset(px + pw * prog, py + 2),
          3.2,
          Paint()..color = const Color(0xFF90E8E7),
        );
      }

      Foe? activeBoss;
      for (final foe in foes) {
        if (foe.isBoss && foe.isAlive) {
          activeBoss = foe;
          break;
        }
      }
      if (activeBoss != null) {
        const bossBar = Rect.fromLTWH(158, 35, 164, 10);
        final bossRatio =
            (activeBoss.hp / activeBoss.maxHp).clamp(0.0, 1.0);
        final bossEnraged = bossRatio <= 0.5;
        _drawText(
          canvas,
          bossRatio <= 0.25 ? 'حارس الأطلال • هائج' : 'حارس الأطلال',
          const Offset(240, 30),
          7.6,
          color: bossEnraged
              ? const Color(0xFFFF8B78)
              : const Color(0xFFFFF0D0),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bossBar, const Radius.circular(3)),
          Paint()..color = const Color(0xEE171820),
        );
        final bossFill = Rect.fromLTWH(
          bossBar.left + 1,
          bossBar.top + 1,
          (bossBar.width - 2) * bossRatio,
          bossBar.height - 2,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bossFill, const Radius.circular(2)),
          Paint()
            ..shader = LinearGradient(
              colors: bossEnraged
                  ? const [Color(0xFFFF795F), Color(0xFF9F142A)]
                  : const [Color(0xFFEAB24E), Color(0xFFB63D32)],
            ).createShader(bossFill),
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(bossBar, const Radius.circular(3)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 0.9
            ..color = const Color(0xFFFFD58A),
        );
      }

      // Off-screen objective directional indicator
      if (!isBossLevel) {
        final targetX = chestOpened ? door.center.dx : chest.center.dx;
        if (targetX > cameraX + virtualW - 8) {
          final bob = sin(t * 7) * 3;
          _drawText(
            canvas,
            chestOpened ? 'بوابة ▶' : '▶',
            Offset(virtualW - 24 + bob, 118),
            12,
            color: chestOpened
                ? const Color(0xFF90E8E7)
                : const Color(0xFFFAD158),
          );
        }
      }

      // Big arrival banner when entering a new stage
      if (stageBannerTimer > 0) {
        final alpha = (stageBannerTimer / 0.6).clamp(0.0, 1.0);
        _drawText(
          canvas,
          stageTitleAr,
          const Offset(240, 86),
          18,
          color: Color.fromRGBO(250, 209, 88, alpha),
        );
      }

      // Combo streak badge
      if (comboCount >= 2) {
        _drawText(
          canvas,
          'كومبو x$comboCount',
          const Offset(420, 48),
          10.5,
          color: const Color(0xFF90E8E7),
        );
      }
      // Subtle objective hint pill
      if (!isBossLevel) {
        _drawText(
          canvas,
          chestOpened ? 'ادخل البوابة المتوهجة!' : 'افتح الصندوق الذهبي',
          const Offset(240, 27),
          7.8,
          color: chestOpened
              ? const Color(0xEE90E8E7)
              : const Color(0xCCEAE2C9),
        );
      }

      // Hurt edge flash
      if (hurtFlash > 0) {
        canvas.drawRect(
          const Rect.fromLTWH(0, 0, virtualW, virtualH),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 14
            ..color = Color.fromRGBO(233, 70, 65, (hurtFlash / 0.35) * 0.65),
        );
      }

      // Boss Health Bar
      if (isBossLevel) {
        final boss = foes.where((f) => f.isBoss).firstOrNull;
        if (boss != null && boss.isAlive) {
          final enraged = boss.hp <= boss.maxHp ~/ 2;
          const bw = 186.0;
          const bx = (virtualW - bw) / 2;
          const by = 24.0;
          canvas.drawRect(
            const Rect.fromLTWH(bx, by, bw, 8),
            Paint()..color = const Color(0xCC1E222B),
          );
          canvas.drawRect(
            Rect.fromLTWH(
              bx + 1,
              by + 1,
              (bw - 2) * (boss.hp / boss.maxHp).clamp(0.0, 1.0),
              6,
            ),
            Paint()
              ..color = enraged
                  ? const Color(0xFFFF3B30)
                  : const Color(0xFFE94641),
          );
          canvas.drawRect(
            const Rect.fromLTWH(bx, by, bw, 8),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = enraged
                  ? const Color(0xFFFFD54F)
                  : const Color(0xFFEAB24E),
          );
          _drawText(
            canvas,
            enraged ? 'زعيم الجوبلن (غاضب!)' : 'زعيم الجوبلن',
            const Offset(240, 38),
            8.5,
            color: const Color(0xFFFAD158),
          );
        }
      }
    }

    canvas.restore();
  }
}
