import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart'
    show FontWeight, TextPainter, TextSpan, TextStyle;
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

class RuinsGame extends FlameGame with KeyboardEvents {
  static const int totalLevels = 4;
  static const double virtualW = 480;
  static const double virtualH = 270;

  late Map<String, dynamic> c;
  late Map<String, dynamic> level;
  final List<Map<String, dynamic>> levelsData = [];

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
  bool isBossLevel = false;
  bool chestOpened = false;

  double worldWidth = virtualW;
  double cameraX = 0;
  double stageBannerTimer = 0;
  int stageNumber = 1;
  int? runSeed;
  String stageTitleAr = 'أطلال الشروق';
  final checkpoints = <Offset>[];
  final activatedCheckpoints = <int>{};

  int currentLevelIndex = 0;
  int score = 0;
  int bestScore = 0;
  int levelStartScore = 0;
  int levelCoinsEarned = 0;
  double levelTime = 0;

  late Body hero;
  Offset safeSpawn = const Offset(148, 182);
  List<Foe> foes = [];
  List<Offset> coins = [];
  List<PropItem> props = [];
  List<DropItem> drops = [];
  List<Particle> particles = [];
  List<FloatingText> texts = [];
  List<Shockwave> shockwaves = [];

  double hp = 4;
  double maxHp = 4;
  double st = 100;
  double maxSt = 100;
  double inv = 0;
  double atk = 0;
  double dash = 0;
  double dashCool = 0;
  double coyote = 0;
  double jumpBuf = 0;
  double hitStop = 0;
  double shakeTimer = 0;
  double shakeIntensity = 0;
  double dropThroughTimer = 0;
  double t = 0;
  bool climb = false;
  bool booted = false;

  // v4.0 Combo, Stars, Juice & Settings
  int comboStep = 0; // 1, 2, or 3 (heavy finisher)
  double comboWindow = 0;
  int comboCount = 0;
  double comboStreakTimer = 0;
  double hurtFlash = 0;
  int lastLevelStars = 0;
  final List<int> levelStars = [0, 0, 0, 0];
  bool hapticsEnabled = true;
  double controlsOpacity = 0.85;
  double joystickSize = 148;
  final settingsVersion = ValueNotifier<int>(0);

  final _rng = Random();
  final _paint = Paint()..filterQuality = FilterQuality.medium;

  void press(String action) {
    held.add(action);
    pressed.add(action);
  }

  void release(String action) => held.remove(action);

  @override
  Future<void> onLoad() async {
    await images.loadAllImages();
    c = jsonDecode(await rootBundle.loadString('assets/data/constants.json'));
    for (var i = 1; i <= totalLevels; i++) {
      final raw = await rootBundle.loadString('assets/data/levels/level_$i.json');
      levelsData.add(jsonDecode(raw) as Map<String, dynamic>);
    }
    _loadLevel(0, resetTotalScore: true);
    phase = GamePhase.title;
    booted = true;
  }

  void startNewGame({int levelIndex = 0, int? customSeed}) {
    runSeed = customSeed;
    stageNumber = levelIndex + 1;
    _loadProceduralOrStage(stageNumber, resetTotalScore: true);
    phase = GamePhase.playing;
  }

  void retryLevel() {
    score = levelStartScore;
    _loadProceduralOrStage(stageNumber, resetTotalScore: false);
    phase = GamePhase.playing;
  }

  void nextLevel() {
    stageNumber++;
    _loadProceduralOrStage(stageNumber, resetTotalScore: false);
    phase = GamePhase.playing;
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

  void _applyLevelMap(Map<String, dynamic> data, int index, {required bool resetTotalScore}) {
    currentLevelIndex = index.clamp(0, 3).toInt();
    level = data;
    worldWidth = data['world_width'] != null ? toDoubleVal(data['world_width']) : virtualW;
    cameraX = 0;
    stageBannerTimer = 2.4;
    stageTitleAr = (data['name_ar'] as String?) ?? 'أطلال الشروق';
    checkpoints
      ..clear()
      ..addAll(
        ((data['checkpoints'] as List<dynamic>?) ?? [])
            .map((e) => Offset(toDoubleVal(e['x']), toDoubleVal(e['y']))),
      );
    activatedCheckpoints.clear();
    bgName = (level['background'] as String?) ?? 'bg';
    isBossLevel = (level['is_boss_level'] as bool?) ?? false;

    if (resetTotalScore) {
      score = 0;
    }
    levelStartScore = score;
    levelCoinsEarned = 0;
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
    maxHp = toDoubleVal(p['max_health_hearts']);
    hp = maxHp;
    maxSt = toDoubleVal(p['max_stamina']);
    st = maxSt;
    inv = atk = dash = dashCool = coyote = jumpBuf = hitStop = shakeTimer = 0;
    dropThroughTimer = 0;
    comboStep = 0;
    comboWindow = 0;
    comboCount = 0;
    comboStreakTimer = 0;
    hurtFlash = 0;
    climb = false;

    foes = [
      for (final e in (level['enemies'] as List<dynamic>))
        Foe(
          toDoubleVal(e['x']),
          toDoubleVal(e['y']),
          e['type'] == 'boss'
              ? FoeKind.boss
              : (e['type'] == 'goblin' ? FoeKind.goblin : FoeKind.slime),
          toDoubleVal(e['patrol_min_x']),
          toDoubleVal(e['patrol_max_x']),
        ),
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

    drops.clear();
    particles.clear();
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

  void _haptic({bool heavy = false}) {
    if (!hapticsEnabled) return;
    if (heavy) {
      HapticFeedback.heavyImpact();
    } else {
      HapticFeedback.selectionClick();
    }
  }

  void _completeLevel({required bool victory}) {
    int stars = 1;
    if (hp >= maxHp - 1) stars++;
    if (chestOpened || levelCoinsEarned >= 12) stars++;
    lastLevelStars = stars;
    if (stars > levelStars[currentLevelIndex]) {
      levelStars[currentLevelIndex] = stars;
    }
    _haptic(heavy: true);
    phase = victory ? GamePhase.victory : GamePhase.levelClear;
  }

  void toggleHaptics() {
    hapticsEnabled = !hapticsEnabled;
    settingsVersion.value++;
  }

  void toggleControlsOpacity() {
    controlsOpacity = controlsOpacity > 0.78 ? 0.62 : 0.92;
    settingsVersion.value++;
  }

  void toggleJoystickSize() {
    joystickSize = joystickSize > 140 ? 124 : 156;
    settingsVersion.value++;
  }

  void _shake(double intensity, double duration) {
    shakeIntensity = max(shakeIntensity, intensity);
    shakeTimer = max(shakeTimer, duration);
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

  void _floatText(String text, double x, double y, Color color, {double size = 10}) {
    texts.add(FloatingText(text: text, x: x, y: y, color: color, size: size));
  }

  void _addScore(int pts, double x, double y, {Color color = const Color(0xFFFAD158)}) {
    score += pts;
    levelCoinsEarned += pts;
    if (score > bestScore) bestScore = score;
    _floatText('+$pts', x, y, color, size: pts >= 5 ? 11 : 9);
  }

  void _spawnDrop(double x, double y, DropKind kind) {
    final vx = (_rng.nextDouble() - 0.5) * 65;
    final vy = -110 - _rng.nextDouble() * 45;
    drops.add(DropItem(x - 5, y - 5, kind, vx, vy));
  }

  void _moveBody(Body b, double dt, {bool ghost = false, bool allowDrop = false}) {
    b.place(
      (b.r.left + b.vx * dt).clamp(0, worldWidth - b.w).toDouble(),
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
        b.place(b.r.left, s.bottom);
        b.vy = 0;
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
    }
  }

  void _damageHero(double fromX, {bool hazardHit = false}) {
    if (inv > 0 && !hazardHit) return;
    final p = c['player'];
    final k = p['knockback_velocity'];
    hp = max(0, hp - 1);
    inv = toDoubleVal(p['invulnerability_sec']);
    hero.vx = toDoubleVal(k['x']) * (hero.r.center.dx >= fromX ? 1 : -1);
    hero.vy = toDoubleVal(k['y']);
    climb = false;
    hitStop = 0.045;
    hurtFlash = 0.35;
    comboCount = 0;
    comboStreakTimer = 0;
    _shake(4.0, 0.18);
    _burst(
      x: hero.r.center.dx,
      y: hero.r.center.dy,
      count: 10,
      color: const Color(0xFFE94641),
      speed: 95,
    );
    HapticFeedback.heavyImpact();
    if (hp <= 0) {
      phase = GamePhase.gameOver;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!booted) return;
    final clamped = min(dt, 1 / 30);
    t += clamped;

    // Gentle ambient particles even on title screen
    if (_rng.nextDouble() < 0.25) {
      for (final torch in torches) {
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
      if (shakeTimer > 0) {
        shakeTimer = max(0, shakeTimer - clamped);
        if (shakeTimer <= 0) shakeIntensity = 0;
      }
      if (hitStop > 0) {
        hitStop = max(0, hitStop - clamped);
        pressed.clear();
        return;
      }
      _stepGameplay(clamped);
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
    final maxCam = max(0.0, worldWidth - virtualW);
    final lookAhead = hero.dir * 42.0;
    final targetCam = (hero.r.center.dx - virtualW * 0.42 + lookAhead).clamp(0.0, maxCam);
    cameraX += (targetCam - cameraX) * min(1.0, dt * 6.5);
    // Mid-level checkpoint activation
    for (var ci = 0; ci < checkpoints.length; ci++) {
      if (activatedCheckpoints.contains(ci)) continue;
      final cp = checkpoints[ci];
      if ((hero.r.center.dx - cp.dx).abs() < 26 && (hero.r.bottom - (cp.dy + 28)).abs() < 42) {
        activatedCheckpoints.add(ci);
        safeSpawn = Offset(cp.dx, cp.dy);
        _floatText('نقطة حفظ ✓', cp.dx, cp.dy - 14, const Color(0xFF90E8E7), size: 10);
        _burst(x: cp.dx, y: cp.dy + 8, count: 14, color: const Color(0xFFFAD158), speed: 75);
        _haptic();
      }
    }
    if (_rng.nextDouble() < 0.08) {
      particles.add(
        Particle(
          x: cameraX + _rng.nextDouble() * virtualW,
          y: _rng.nextDouble() * virtualH * 0.75,
          vx: 4 + _rng.nextDouble() * 8,
          vy: -3 + _rng.nextDouble() * 6,
          life: 1.4,
          size: 1.4,
          color: const Color(0x88FFF6CC),
        ),
      );
    }
    st = min(maxSt, st + toDoubleVal(p['stamina_regen_per_sec']) * dt);

    final keyX =
        ((held.contains('right') ? 1 : 0) - (held.contains('left') ? 1 : 0)).toDouble();
    final double xInput = analogX != null && analogX!.abs() > 0.01 ? analogX! : keyX;
    if (xInput.abs() > 0.05) h.dir = xInput > 0 ? 1 : -1;

    final onLadder = ladders.any(
      (l) => Rect.fromLTRB(l.left, l.top - 6, l.right, l.bottom).overlaps(h.r),
    );
    if (onLadder &&
        (held.contains('up') || held.contains('jump') || (held.contains('down') && !h.floor))) {
      climb = true;
    }
    if (!onLadder) climb = false;

    if (h.floor) {
      coyote = toDoubleVal(p['coyote_time_sec']);
      // Track safe ledge checkpoint away from hazards
      final overSolid = solids.any(
        (sol) => (h.r.bottom - sol.top).abs() < 3 && h.r.right > sol.left + 4 && h.r.left < sol.right - 4,
      );
      if (overSolid) {
        safeSpawn = Offset(h.r.left, h.r.top);
      }
    }

    if (pressed.contains('jump')) jumpBuf = toDoubleVal(p['jump_buffer_sec']);
    if (pressed.contains('down') && h.floor && !climb) {
      dropThroughTimer = 0.16;
    }

    final accel = toDoubleVal(h.floor ? p['accel_ground'] : p['accel_air']) * dt;
    h.vx += (xInput * toDoubleVal(p['move_speed']) - h.vx).clamp(-accel, accel);
    h.vy = min(h.vy + toDoubleVal(ph['gravity']) * dt, toDoubleVal(ph['max_fall_speed']));

    if (climb) {
      final climbingUp = held.contains('up') || held.contains('jump');
      h.vy = ((held.contains('down') ? 1 : 0) - (climbingUp ? 1 : 0)) *
          toDoubleVal(p['ladder_climb_speed']);
    } else if (jumpBuf > 0 && coyote > 0) {
      h.vy = toDoubleVal(p['jump_velocity']);
      jumpBuf = coyote = 0;
      _burst(
        x: h.r.center.dx,
        y: h.r.bottom,
        count: 5,
        color: const Color(0xFFEAE2C9),
        speed: 42,
        gravity: 40,
        size: 2.0,
        life: 0.25,
      );
      HapticFeedback.lightImpact();
      if (!held.contains('jump')) {
        h.vy *= toDoubleVal(p['jump_cut_multiplier']);
      }
    } else if (!held.contains('jump') && h.vy < -130) {
      h.vy = -130;
    }

    if (pressed.contains('dash') &&
        dashCool <= 0 &&
        st >= toDoubleVal(d['stamina_cost'])) {
      st -= toDoubleVal(d['stamina_cost']);
      dash = toDoubleVal(d['duration_sec']);
      dashCool = toDoubleVal(d['cooldown_sec']);
      climb = false;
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
      HapticFeedback.selectionClick();
    }
    if (dash > 0) {
      h.vx = h.dir * toDoubleVal(d['speed']);
      h.vy = 0;
      if (_rng.nextDouble() < 0.65) {
        particles.add(
          Particle(
            x: h.r.center.dx,
            y: h.r.center.dy + (_rng.nextDouble() - 0.5) * 14,
            vx: -h.dir * 35,
            vy: 0,
            life: 0.16,
            size: 2.2,
            color: const Color(0xFF90E8E7),
          ),
        );
      }
    }

    final slashCooldown = toDoubleVal(s['cooldown_sec']);
    if (pressed.contains('attack') &&
        atk <= 0 &&
        st >= toDoubleVal(s['stamina_cost'])) {
      st -= toDoubleVal(s['stamina_cost']);
      comboStep = comboWindow > 0 ? (comboStep % 3) + 1 : 1;
      comboWindow = 0.55;
      atk = comboStep == 3 ? slashCooldown + 0.05 : slashCooldown;
      _hitThisSwing.clear();
      _propsHitThisSwing.clear();
      _haptic();
    }

    final wasOnFloor = h.floor;
    _moveBody(h, dt, ghost: climb, allowDrop: dropThroughTimer > 0);
    if (!wasOnFloor && h.floor) {
      _burst(
        x: h.r.center.dx,
        y: h.r.bottom,
        count: 4,
        color: const Color(0xFFD6CBB0),
        speed: 38,
        gravity: 40,
        size: 1.8,
        life: 0.2,
      );
    }

    // Sword hitbox
    final isFinisher = comboStep == 3;
    final hitW = isFinisher ? 38.0 : 30.0;
    final hitBox = Rect.fromLTWH(
      h.r.center.dx + (h.dir > 0 ? 4 : -(hitW + 4)),
      h.r.center.dy - (isFinisher ? 18 : 14),
      hitW,
      isFinisher ? 32 : 26,
    );
    final sinceSlash = slashCooldown - atk;
    final slashing = atk > 0 &&
        sinceSlash >= toDoubleVal(s['active_window_sec']['start']) &&
        sinceSlash <= toDoubleVal(s['active_window_sec']['end']);

    if (slashing) {
      for (final pr in props) {
        if (pr.broken || !hitBox.overlaps(pr.rect) || !_propsHitThisSwing.add(pr)) {
          continue;
        }
        pr.hp--;
        pr.shakeTimer = 0.15;
        hitStop = 0.025;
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
            _spawnDrop(pr.rect.center.dx, pr.rect.center.dy, roll < 0.35 ? DropKind.heart : DropKind.coin);
          } else {
            _spawnDrop(pr.rect.center.dx, pr.rect.center.dy, roll < 0.45 ? DropKind.stamina : DropKind.coin);
          }
          HapticFeedback.mediumImpact();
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
      f.vy = min(f.vy + toDoubleVal(ph['gravity']) * dt, toDoubleVal(ph['max_fall_speed']));

      final dx = h.r.center.dx - f.r.center.dx;
      final dist = dx.abs();

      if (f.hurtTimer > 0) {
        f.vx *= 0.88;
      } else if (f.isBoss) {
        _stepBossAI(f, dx, dist, dt);
      } else if (f.isGoblin) {
        _stepGoblinAI(f, dx, dist, dt);
      } else {
        _stepSlimeAI(f, dx, dist, dt);
      }

      _moveBody(f, dt);

      // Keep patrolling enemies within bounds when patrolling
      if (f.state == FoeState.patrol && f.isGoblin) {
        if (f.r.left < f.minX) {
          f.place(f.minX, f.r.top);
          f.dir = 1;
        } else if (f.r.left > f.maxX) {
          f.place(f.maxX, f.r.top);
          f.dir = -1;
        }
      }

      // Hero hits enemy
      if (slashing && hitBox.overlaps(f.r) && _hitThisSwing.add(f)) {
        final dmg = isFinisher ? 2 : 1;
        f.hp -= dmg;
        comboCount++;
        comboStreakTimer = 2.8;
        f.hurtTimer = f.isBoss ? 0.16 : 0.30;
        if (!f.isBoss) f.state = FoeState.hurt;
        f.vx = h.dir * (f.isBoss ? (isFinisher ? 72.0 : 48.0) : (isFinisher ? 155.0 : 115.0));
        f.vy = f.isBoss ? -60 : (isFinisher ? -125 : -95);
        hitStop = isFinisher ? 0.065 : 0.042;
        _shake(isFinisher ? 4.5 : (f.isBoss ? 3.5 : 2.5), isFinisher ? 0.18 : 0.14);
        _burst(
          x: f.r.center.dx,
          y: f.r.center.dy,
          count: isFinisher ? 18 : (f.isSlime ? 12 : 9),
          color: isFinisher ? const Color(0xFF90E8E7) : (f.isSlime ? const Color(0xFF81CB69) : const Color(0xFFFAD158)),
          speed: isFinisher ? 135 : 105,
        );
        _floatText(
          isFinisher ? '-2!' : '-1',
          f.r.center.dx,
          f.r.top - 4,
          isFinisher ? const Color(0xFFFAD158) : const Color(0xFFFFF6CC),
          size: isFinisher ? 12 : 10,
        );
        HapticFeedback.mediumImpact();

        if (f.hp <= 0) {
          f.state = FoeState.dead;
          f.deadTimer = 0.001;
          final reward = f.isBoss ? 50 : (f.isGoblin ? 8 : 5);
          _addScore(reward, f.r.center.dx, f.r.top - 10);
          _burst(
            x: f.r.center.dx,
            y: f.r.center.dy,
            count: f.isBoss ? 30 : 14,
            color: f.isSlime ? const Color(0xFF81CB69) : const Color(0xFFF4F1E8),
            speed: f.isBoss ? 150 : 95,
          );
          final dropCount = f.isBoss ? 5 : (f.isGoblin ? 2 : 1);
          for (var i = 0; i < dropCount; i++) {
            _spawnDrop(f.r.center.dx, f.r.center.dy, DropKind.coin);
          }
          if (f.isBoss) {
            _shake(6.0, 0.45);
          }
        }
      } else if (f.hurtTimer <= 0 &&
          f.isAlive &&
          dash <= 0 &&
          h.r.overlaps(f.r.deflate(2))) {
        _damageHero(f.r.center.dx);
      }
    }

    // Shockwaves (Boss attack)
    for (final sw in shockwaves) {
      sw.x += sw.vx * dt;
      sw.life -= dt;
      if (!sw.hitHero && dash <= 0 && sw.rect.overlaps(h.r)) {
        sw.hitHero = true;
        _damageHero(sw.x);
      }
    }
    shockwaves.removeWhere((sw) => !sw.alive || sw.x < -20 || sw.x > worldWidth + 20);

    // Collectibles
    coins.removeWhere((co) {
      final got = h.r.inflate(5).contains(co);
      if (got) {
        _addScore(1, co.dx, co.dy - 6);
        _burst(x: co.dx, y: co.dy, count: 6, color: const Color(0xFFFAD158), speed: 55, gravity: 0, size: 2.0, life: 0.25);
        HapticFeedback.selectionClick();
      }
      return got;
    });

    for (final dr in drops) {
      dr.age += dt;
      dr.vy = min(dr.vy + 460 * dt, 260);
      _moveBody(dr, dt);
      if (dr.floor) dr.vx *= 0.78;
      if (dr.age > 0.2 && dr.r.inflate(4).overlaps(h.r)) {
        dr.collected = true;
        if (dr.kind == DropKind.coin) {
          _addScore(1, dr.r.center.dx, dr.r.top - 4);
        } else if (dr.kind == DropKind.heart) {
          hp = min(maxHp, hp + 1);
          _floatText('+❤', dr.r.center.dx, dr.r.top - 4, const Color(0xFFE94641));
        } else {
          st = min(maxSt, st + 45);
          _floatText('+⚡', dr.r.center.dx, dr.r.top - 4, const Color(0xFF3A8FCB));
        }
        HapticFeedback.selectionClick();
      }
    }
    drops.removeWhere((dr) => dr.collected || dr.age > 12);

    // Hazards (water spikes & pit fall)
    final hitHazard = hazards.any((hz) => h.r.overlaps(hz)) || h.r.top > virtualH + 10;
    if (hitHazard) {
      _burst(x: h.r.center.dx, y: h.r.bottom, count: 12, color: const Color(0xFF457786), speed: 95);
      _damageHero(h.r.center.dx, hazardHit: true);
      if (phase == GamePhase.playing) {
        h.place(safeSpawn.dx, safeSpawn.dy - 4);
        h.vx = 0;
        h.vy = 0;
      }
    }

    // Chest reward
    if (!chestOpened && h.r.overlaps(chest.inflate(4))) {
      chestOpened = true;
      hp = min(maxHp, hp + 1);
      _addScore(25, chest.center.dx, chest.top - 8);
      _burst(
        x: chest.center.dx,
        y: chest.center.dy,
        count: 20,
        color: const Color(0xFFFAD158),
        speed: 110,
        gravity: 160,
        size: 3.0,
      );
      HapticFeedback.heavyImpact();
    }

    // Level Clear / Victory check
    final allEnemiesCleared = foes.every((f) => !f.isAlive);
    if (isBossLevel) {
      if (allEnemiesCleared && (chestOpened || h.r.overlaps(door))) {
        _completeLevel(victory: stageNumber == 4 && runSeed == null);
      }
    } else if (chestOpened || (allEnemiesCleared && h.r.overlaps(door))) {
      _completeLevel(victory: false);
    }
  }

  void _stepGoblinAI(Foe f, double dx, double dist, double dt) {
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
        _damageHero(f.r.center.dx);
      }
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = 1.05;
      }
    } else {
      f.state = FoeState.patrol;
      if (dist < 28 && (hero.r.center.dy - f.r.center.dy).abs() < 26 && f.attackCooldown <= 0) {
        f.dir = dx >= 0 ? 1 : -1;
        f.state = FoeState.windup;
        f.stateTimer = 0.36;
      } else if (dist < 88 && (hero.r.center.dy - f.r.center.dy).abs() < 34) {
        f.dir = dx >= 0 ? 1 : -1;
        f.vx = f.dir * 48.0;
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
        f.vx = f.dir * 44.0;
        f.vy = -165;
        f.hopTimer = 0.95 + _rng.nextDouble() * 0.45;
      }
    }
  }

  void _stepBossAI(Foe f, double dx, double dist, double dt) {
    final enraged = f.hp <= f.maxHp ~/ 2;
    final speedMul = enraged ? 1.35 : 1.0;

    if (f.state == FoeState.windup) {
      f.vx = 0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = f.bossPattern == 0 ? FoeState.attack : FoeState.charge;
        f.stateTimer = f.bossPattern == 0 ? 0.32 : 0.65;
        f.hitDealt = false;
        if (f.bossPattern == 0) {
          _shake(5.0, 0.28);
          HapticFeedback.heavyImpact();
          _burst(
            x: f.r.center.dx,
            y: f.r.bottom,
            count: 16,
            color: const Color(0xFFFAD158),
            speed: 120,
          );
          shockwaves.add(Shockwave(x: f.r.left, y: f.r.bottom, vx: -135 * speedMul));
          shockwaves.add(Shockwave(x: f.r.right, y: f.r.bottom, vx: 135 * speedMul));
        }
      }
    } else if (f.state == FoeState.attack) {
      f.vx = 0;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = enraged ? 1.0 : 1.5;
        f.bossPattern = (f.bossPattern + 1) % 2;
      }
    } else if (f.state == FoeState.charge) {
      f.vx = f.dir * 135 * speedMul;
      f.stateTimer -= dt;
      if (f.stateTimer <= 0) {
        f.state = FoeState.patrol;
        f.attackCooldown = enraged ? 0.95 : 1.4;
        f.bossPattern = (f.bossPattern + 1) % 2;
      }
    } else {
      f.dir = dx >= 0 ? 1 : -1;
      f.vx = f.dir * 38 * speedMul;
      if (f.attackCooldown <= 0 && dist < 210) {
        f.state = FoeState.windup;
        f.stateTimer = enraged ? 0.45 : 0.65;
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
  ]) {
    final im = images.fromCache('$name.png');
    final w = im.width * k;
    final h = im.height * k;
    cv.save();
    cv.translate(x, feet);
    if (flip) cv.scale(-1, 1);
    _drawImg(cv, name, Rect.fromLTWH(-w / 2, -h, w, h));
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

  void _drawText(
    Canvas cv,
    String text,
    Offset at,
    double size, {
    Color color = const Color(0xFFFFFFFF),
    bool shadow = true,
  }) {
    if (shadow) {
      final sp = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontSize: size,
            fontWeight: FontWeight.bold,
            color: const Color(0xBB000000),
          ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      sp.paint(cv, at - Offset(sp.width / 2 - 1, sp.height / 2 - 1));
    }
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: size,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(cv, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void render(Canvas canvas) {
    if (!booted) return;
    final k = min(size.x / virtualW, size.y / virtualH);
    final sx = shakeTimer > 0 ? (_rng.nextDouble() - 0.5) * 2 * shakeIntensity : 0.0;
    final sy = shakeTimer > 0 ? (_rng.nextDouble() - 0.5) * 2 * shakeIntensity : 0.0;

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

    // Begin world-space camera transform
    canvas.save();
    canvas.translate(-cameraX, 0);

    // Mid-level glowing checkpoints
    for (var ci = 0; ci < checkpoints.length; ci++) {
      final cp = checkpoints[ci];
      final active = activatedCheckpoints.contains(ci);
      canvas.drawRect(
        Rect.fromLTWH(cp.dx - 1, cp.dy, 2, 28),
        Paint()..color = const Color(0xFF794F34),
      );
      canvas.drawRect(
        Rect.fromLTWH(cp.dx + 1, cp.dy + 2, 13, 9),
        Paint()..color = active ? const Color(0xFF90E8E7) : const Color(0xFFEAB24E),
      );
      if (active) {
        canvas.drawCircle(
          Offset(cp.dx + 6, cp.dy + 6),
          14 + sin(t * 6) * 2,
          Paint()..color = const Color(0x3390E8E7),
        );
      }
    }

    // Solids
    for (final s in (level['solids'] as List<dynamic>)) {
      final mat = s['material'] as String;
      final stone = mat.startsWith('stone');
      final r = rectFromJson(s);
      _tile(canvas, stone ? 'stone' : 'dirt', r);
      if (mat == 'stone_ruin_bg') {
        canvas.drawRect(r, Paint()..color = const Color(0x66000018));
      }
      if (!stone) {
        _tile(canvas, 'grass', Rect.fromLTWH(r.left, r.top - 3, r.width, 16));
      }
    }

    // Archway door
    _drawImg(canvas, 'arch', door);

    // Ladders
    for (final l in ladders) {
      _drawImg(canvas, 'ladder', l);
    }

    // Bridges
    for (final br in bridges) {
      _drawImg(canvas, 'bridge', br);
    }

    // Wood one-way platforms (skip rope bridges already drawn)
    for (final p in (level['one_way_platforms'] as List<dynamic>)) {
      if (p['type'] != 'rope_bridge') {
        _tile(canvas, 'dirt', rectFromJson(p));
      }
    }

    // Hazards (water + spikes)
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
    }

    // Torches + warm glow halo
    for (final torch in torches) {
      final pulse = 0.22 + sin(t * 9 + torch.dx) * 0.05;
      canvas.drawCircle(
        Offset(torch.dx, torch.dy - 14),
        22,
        Paint()..color = Color.fromRGBO(248, 161, 65, pulse),
      );
      _drawSprite(canvas, 'pickup_${3 + (t * 8).toInt() % 4}', torch.dx, torch.dy, 0.16);
    }

    // Breakable props
    for (final pr in props) {
      final ox = pr.shakeTimer > 0 ? (_rng.nextDouble() - 0.5) * 3 : 0.0;
      _drawImg(
        canvas,
        pr.type == 'crate' ? 'crate_0' : 'barrel',
        pr.rect.shift(Offset(ox, 0)),
      );
    }

    // Treasure Chest
    _drawImg(canvas, chestOpened ? 'chest_4' : 'chest_2', chest);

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
      if (dr.kind == DropKind.coin) {
        _drawSprite(canvas, 'coin_${(t * 10).toInt() % 6}', dr.r.center.dx, dr.r.bottom, 0.12);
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
        Paint()..color = const Color(0xDDFAD158),
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(sw.rect.deflate(2), const Radius.circular(3)),
        Paint()..color = const Color(0xFFFFF6CC),
      );
    }

    // Enemies
    for (final f in foes) {
      if (!f.isAlive && f.deadTimer > 0.55) continue;
      final i = (t * 8).toInt();
      if (f.isBoss) {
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
        );
      } else {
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
                            : (f.vx.abs() > 2 ? 'goblin_walk_${i % 6}' : 'goblin_idle_${i % 4}'))
                : (f.hurtTimer > 0
                    ? 'slime_hurt_${i % 3}'
                    : (!f.floor ? 'slime_jump_${i % 4}' : 'slime_idle_${i % 4}'));
        _drawSprite(
          canvas,
          name,
          f.r.center.dx,
          f.r.bottom,
          f.isGoblin ? 0.27 : 0.18,
          f.dir < 0,
        );
      }
    }

    // Hero
    var anim = 'idle_${(t * 6).toInt() % 4}';
    if (atk > 0) {
      anim = 'attack_${((1 - atk / 0.26) * 5).toInt().clamp(0, 4)}';
    } else if (climb) {
      anim = 'climb_${(hero.r.top ~/ 8) % 2}';
    } else if (dash > 0) {
      anim = 'climb_2';
    } else if (!hero.floor) {
      anim = hero.vy < 0 ? 'jump_1' : 'jump_3';
    } else if (hero.vx.abs() > 10) {
      anim = 'run_${(t * 12).toInt() % 6}';
    }
    if (inv <= 0 || (t * 18).toInt().isOdd) {
      _drawSprite(
        canvas,
        'hero_$anim',
        hero.r.center.dx,
        hero.r.bottom + 1,
        0.27,
        hero.dir < 0,
      );
    }

    // Particles
    for (final pt in particles) {
      final alpha = (pt.life / pt.maxLife).clamp(0.0, 1.0);
      canvas.drawRect(
        Rect.fromCenter(center: Offset(pt.x, pt.y), width: pt.size, height: pt.size),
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

    // HUD (shown during active gameplay)
    if (phase == GamePhase.playing || phase == GamePhase.paused) {
      for (var i = 0; i < maxHp.toInt(); i++) {
        _drawImg(
          canvas,
          i < hp ? 'heart_0' : 'heart_4',
          Rect.fromLTWH(8 + i * 17, 7, 15, 14),
        );
      }
      // Framed blue stamina bar
      final barRect = const Rect.fromLTWH(8, 24, 72, 6);
      canvas.drawRect(barRect, Paint()..color = const Color(0xCC1E222B));
      canvas.drawRect(
        Rect.fromLTWH(9, 25, 70 * (st / maxSt).clamp(0.0, 1.0), 4),
        Paint()..color = const Color(0xFF3A8FCB),
      );
      canvas.drawRect(
        barRect,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = const Color(0xFFC8C2B0),
      );
      // Coin counter
      _drawSprite(canvas, 'coin_0', 14, 45, 0.12);
      _drawText(canvas, '$score', const Offset(30, 39), 11, color: const Color(0xFFFAD158));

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
          10,
          color: const Color(0xFF90E8E7),
        );
      }
      // Subtle objective hint pill
      if (!isBossLevel && !chestOpened) {
        _drawText(
          canvas,
          'افتح الصندوق الذهبي',
          const Offset(240, 24),
          8,
          color: const Color(0xCCEAE2C9),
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

      // Boss Health Bar on Level 4
      if (isBossLevel) {
        final boss = foes.where((f) => f.isBoss).firstOrNull;
        if (boss != null && boss.isAlive) {
          const bw = 180.0;
          const bx = (virtualW - bw) / 2;
          const by = 24.0;
          canvas.drawRect(
            const Rect.fromLTWH(bx, by, bw, 8),
            Paint()..color = const Color(0xCC1E222B),
          );
          canvas.drawRect(
            Rect.fromLTWH(bx + 1, by + 1, (bw - 2) * (boss.hp / boss.maxHp), 6),
            Paint()..color = const Color(0xFFE94641),
          );
          canvas.drawRect(
            const Rect.fromLTWH(bx, by, bw, 8),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1
              ..color = const Color(0xFFEAB24E),
          );
          _drawText(canvas, 'زعيم الجوبلن', const Offset(240, 38), 8.5, color: const Color(0xFFFAD158));
        }
      }
    }

    canvas.restore();
  }
}
