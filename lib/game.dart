import 'dart:convert';
import 'dart:math';
import 'dart:ui';

import 'package:flame/game.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter/painting.dart' show TextPainter, TextSpan, TextStyle;

class Body {
  Body(double x, double y, this.w, this.h) : r = Rect.fromLTWH(x, y, w, h);
  final double w, h;
  Rect r;
  double vx = 0, vy = 0;
  bool floor = false;
  int dir = 1;
  void place(double x, double y) => r = Rect.fromLTWH(x, y, w, h);
}

class Foe extends Body {
  Foe(double x, double y, this.goblin, this.min, this.max)
    : hp = goblin ? 2 : 1,
      super(x, y, goblin ? 16 : 18, goblin ? 26 : 14);
  final bool goblin;
  final double min, max;
  int hp;
  double hurt = 0, dead = 0;
}

double n(dynamic v) => (v as num).toDouble();
Rect rect(dynamic d) =>
    Rect.fromLTWH(n(d['x']), n(d['y']), n(d['w']), n(d['h']));

class RuinsGame extends FlameGame {
  late Map<String, dynamic> c, level;
  final held = <String>{}, pressed = <String>{};
  final solids = <Rect>[], platforms = <Rect>[], swing = <Foe>{};
  final ladders = const [
    Rect.fromLTWH(92, 98, 16, 114),
    Rect.fromLTWH(390, 106, 16, 106),
  ];
  final chest = const Rect.fromLTWH(440, 64, 24, 18);
  final door = const Rect.fromLTWH(402, 158, 36, 54);
  final paint = Paint()..filterQuality = FilterQuality.medium;
  late Body hero;
  var foes = <Foe>[];
  var coins = <dynamic>[], crates = <dynamic>[];
  double hp = 4,
      st = 100,
      inv = 0,
      atk = 0,
      dash = 0,
      cool = 0,
      coyote = 0,
      buf = 0,
      t = 0;
  bool climb = false, won = false, booted = false;
  int score = 0;

  void press(String a) {
    held.add(a);
    pressed.add(a);
  }

  @override
  Future<void> onLoad() async {
    await images.loadAllImages();
    c = jsonDecode(await rootBundle.loadString('assets/data/constants.json'));
    level = jsonDecode(await rootBundle.loadString('assets/data/level.json'));
    for (final s in level['solids']) {
      if (s['material'] != 'stone_ruin_bg') solids.add(rect(s));
    }
    for (final s in level['one_way_platforms']) {
      platforms.add(rect(s));
    }
    platforms.add(const Rect.fromLTWH(316, 190, 36, 8));
    reset();
    booted = true;
  }

  void reset() {
    hero = Body(150, 184, 14, 28);
    hp = 4;
    st = 100;
    inv = atk = dash = cool = coyote = buf = 0;
    climb = won = false;
    score = 0;
    foes = [
      for (final e in level['enemies'])
        Foe(
          n(e['x']),
          n(e['y']),
          e['type'] == 'goblin',
          n(e['patrol_min_x']),
          n(e['patrol_max_x']),
        ),
    ];
    coins = List.of(level['coins']);
    crates = [
      for (final p in level['props'])
        if (p['type'] == 'crate' || p['type'] == 'barrel') p,
    ];
  }

  void move(Body b, double dt, {bool ghost = false}) {
    b.place((b.r.left + b.vx * dt).clamp(0, 480 - b.w).toDouble(), b.r.top);
    if (!ghost) {
      for (final s in solids) {
        if (b.r.overlaps(s))
          b.place(b.vx > 0 ? s.left - b.w : s.right, b.r.top);
      }
    }
    final oldBottom = b.r.bottom;
    b.place(b.r.left, b.r.top + b.vy * dt);
    b.floor = false;
    if (ghost) return;
    for (final s in [...solids, ...platforms]) {
      if (!b.r.overlaps(s)) continue;
      if (b.vy >= 0 && oldBottom <= s.top + 1) {
        b.place(b.r.left, s.top - b.h);
        b.vy = 0;
        b.floor = true;
      } else if (b.vy < 0 && !platforms.contains(s)) {
        b.place(b.r.left, s.bottom);
        b.vy = 0;
      }
    }
  }

  void damage(double fromX) {
    if (inv > 0) return;
    final p = c['player'], k = p['knockback_velocity'];
    hp--;
    inv = n(p['invulnerability_sec']);
    hero.vx = n(k['x']) * (hero.r.center.dx >= fromX ? 1 : -1);
    hero.vy = n(k['y']);
    climb = false;
    if (hp <= 0) reset();
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (!booted) return;
    step(min(dt, 1 / 30));
    pressed.clear();
  }

  void step(double dt) {
    t += dt;
    if (won) {
      if (pressed.contains('attack')) reset();
      return;
    }
    final p = c['player'],
        ph = c['physics'],
        s = c['combat']['sword_slash'],
        d = p['dash'];
    final h = hero;
    inv = max(0, inv - dt);
    atk = max(0, atk - dt);
    dash = max(0, dash - dt);
    cool = max(0, cool - dt);
    coyote = max(0, coyote - dt);
    buf = max(0, buf - dt);
    st = min(n(p['max_stamina']), st + n(p['stamina_regen_per_sec']) * dt);
    final x =
        (held.contains('right') ? 1 : 0) - (held.contains('left') ? 1 : 0);
    if (x != 0) h.dir = x;
    final onLadder = ladders.any(
      (l) => Rect.fromLTRB(l.left, l.top - 6, l.right, l.bottom).overlaps(h.r),
    );
    if (onLadder &&
        (held.contains('jump') || (held.contains('down') && !h.floor)))
      climb = true;
    if (!onLadder) climb = false;
    if (h.floor) coyote = n(p['coyote_time_sec']);
    if (pressed.contains('jump')) buf = n(p['jump_buffer_sec']);
    final accel = n(h.floor ? p['accel_ground'] : p['accel_air']) * dt;
    h.vx += (x * n(p['move_speed']) - h.vx).clamp(-accel, accel);
    h.vy = min(h.vy + n(ph['gravity']) * dt, n(ph['max_fall_speed']));
    if (climb) {
      h.vy =
          ((held.contains('down') ? 1 : 0) - (held.contains('jump') ? 1 : 0)) *
          n(p['ladder_climb_speed']);
    } else if (buf > 0 && coyote > 0) {
      h.vy = n(p['jump_velocity']);
      buf = coyote = 0;
      // short tap: the button is already up
      if (!held.contains('jump')) h.vy *= n(p['jump_cut_multiplier']);
    } else if (!held.contains('jump') && h.vy < -130) {
      h.vy = -130;
    }
    if (pressed.contains('dash') && cool <= 0 && st >= n(d['stamina_cost'])) {
      st -= n(d['stamina_cost']);
      dash = n(d['duration_sec']);
      cool = n(d['cooldown_sec']);
    }
    if (dash > 0) {
      h.vx = h.dir * n(d['speed']);
      h.vy = 0;
    }
    if (pressed.contains('attack') && atk <= 0 && st >= n(s['stamina_cost'])) {
      st -= n(s['stamina_cost']);
      atk = n(s['cooldown_sec']);
      swing.clear();
    }
    move(h, dt, ghost: climb);
    final hit = Rect.fromLTWH(
      h.r.center.dx + (h.dir > 0 ? 4 : -32),
      h.r.center.dy - 14,
      28,
      24,
    );
    final since = n(s['cooldown_sec']) - atk;
    final slashing =
        atk > 0 &&
        since >= n(s['active_window_sec']['start']) &&
        since <= n(s['active_window_sec']['end']);
    if (slashing) {
      crates.removeWhere((cr) {
        final broken = hit.overlaps(rect(cr));
        if (broken) score++;
        return broken;
      });
    }
    for (final f in foes) {
      if (f.dead > 0) {
        f.dead += dt;
        continue;
      }
      f.hurt = max(0, f.hurt - dt);
      f.vy = min(f.vy + n(ph['gravity']) * dt, n(ph['max_fall_speed']));
      if (f.hurt <= 0) {
        if (f.r.left <= f.min) f.dir = 1;
        if (f.r.left >= f.max) f.dir = -1;
        f.vx = f.dir * (f.goblin ? 34.0 : 22.0);
      }
      move(f, dt);
      if (slashing && hit.overlaps(f.r) && swing.add(f)) {
        f.hp--;
        f.hurt = .3;
        f.vx = h.dir * 90.0;
        f.vy = -90;
        if (f.hp <= 0) {
          f.dead = dt;
          score += 5;
        }
      } else if (f.hurt <= 0 && h.r.overlaps(f.r)) {
        damage(f.r.center.dx);
      }
    }
    coins.removeWhere((co) {
      final got = h.r.inflate(4).contains(Offset(n(co['x']), n(co['y'])));
      if (got) score++;
      return got;
    });
    if (h.r.overlaps(rect(level['hazards'][0])) || h.r.top > 270) {
      inv = 0;
      damage(h.r.center.dx);
      hero.place(250, 184);
      hero.vx = hero.vy = 0;
    }
    if (h.r.overlaps(chest) ||
        (foes.every((f) => f.dead > 0) && h.r.overlaps(door)))
      won = true;
  }

  void box(Canvas cv, String name, Rect dst) {
    final im = images.fromCache('$name.png');
    cv.drawImageRect(
      im,
      Rect.fromLTWH(0, 0, im.width.toDouble(), im.height.toDouble()),
      dst,
      paint,
    );
  }

  void sprite(
    Canvas cv,
    String name,
    double x,
    double feet,
    double k, [
    bool flip = false,
  ]) {
    final im = images.fromCache('$name.png');
    final w = im.width * k, h = im.height * k;
    cv.save();
    cv.translate(x, feet);
    if (flip) cv.scale(-1, 1);
    box(cv, name, Rect.fromLTWH(-w / 2, -h, w, h));
    cv.restore();
  }

  void tile(Canvas cv, String name, Rect r) {
    cv.save();
    cv.clipRect(r);
    for (var x = r.left; x < r.right; x += 16) {
      for (var y = r.top; y < r.bottom; y += 16) {
        box(cv, name, Rect.fromLTWH(x, y, 16.3, 16.3));
      }
    }
    cv.restore();
  }

  void label(Canvas cv, String text, Offset at, double size) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(fontSize: size, color: const Color(0xFFFFFFFF)),
      ),
      textDirection: TextDirection.rtl,
    )..layout();
    tp.paint(cv, at - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  void render(Canvas canvas) {
    if (!booted) return;
    final k = min(size.x / 480, size.y / 270);
    canvas.save();
    canvas.translate((size.x - 480 * k) / 2, (size.y - 270 * k) / 2);
    canvas.scale(k);
    canvas.clipRect(const Rect.fromLTWH(0, 0, 480, 270));
    box(canvas, 'bg', const Rect.fromLTWH(0, 0, 480, 270));
    for (final s in level['solids']) {
      final stone = (s['material'] as String).startsWith('stone');
      final r = rect(s);
      tile(canvas, stone ? 'stone' : 'dirt', r);
      if (s['material'] == 'stone_ruin_bg')
        canvas.drawRect(r, Paint()..color = const Color(0x77000018));
      if (!stone)
        tile(canvas, 'grass', Rect.fromLTWH(r.left, r.top - 3, r.width, 16));
    }
    box(canvas, 'arch', door);
    for (final l in ladders) {
      box(canvas, 'ladder', l);
    }
    box(canvas, 'bridge', const Rect.fromLTWH(84, 74, 112, 40));
    for (final p in platforms.skip(1)) {
      tile(canvas, 'dirt', p);
    }
    box(
      canvas,
      'hazard_${1 + (t * 6).toInt() % 4}',
      const Rect.fromLTWH(278, 236, 110, 34),
    );
    box(canvas, 'hazard_0', const Rect.fromLTWH(278, 224, 110, 20));
    sprite(canvas, 'pickup_${3 + (t * 8).toInt() % 4}', 378, 170, .16);
    for (final cr in crates) {
      box(canvas, cr['type'] == 'crate' ? 'crate_0' : 'chest_0', rect(cr));
    }
    box(canvas, won ? 'chest_4' : 'chest_2', chest);
    for (final co in coins) {
      sprite(
        canvas,
        'coin_${(t * 10).toInt() % 6}',
        n(co['x']),
        n(co['y']) + 6,
        .14,
      );
    }
    for (final f in foes) {
      if (f.dead > .5) continue;
      final i = (t * 8).toInt();
      final who = f.goblin ? 'goblin' : 'slime';
      final name = f.dead > 0
          ? '${who}_death_${min(3, (f.dead * 8).toInt())}'
          : f.goblin
          ? (f.hurt > 0 ? 'goblin_death_0' : 'goblin_walk_${i % 6}')
          : (f.hurt > 0 ? 'slime_hurt_${i % 3}' : 'slime_jump_${i % 4}');
      sprite(
        canvas,
        name,
        f.r.center.dx,
        f.r.bottom,
        f.goblin ? .27 : .18,
        f.dir < 0,
      );
    }
    var a = 'idle_${(t * 6).toInt() % 4}';
    if (atk > 0) {
      a = 'attack_${((1 - atk / .26) * 5).toInt().clamp(0, 4)}';
    } else if (climb) {
      a = 'climb_${(hero.r.top ~/ 8) % 2}';
    } else if (dash > 0) {
      a = 'climb_2';
    } else if (!hero.floor) {
      a = hero.vy < 0 ? 'jump_1' : 'jump_3';
    } else if (hero.vx.abs() > 10) {
      a = 'run_${(t * 12).toInt() % 6}';
    }
    if (inv <= 0 || (t * 16).toInt().isOdd) {
      sprite(
        canvas,
        'hero_$a',
        hero.r.center.dx,
        hero.r.bottom + 1,
        .27,
        hero.dir < 0,
      );
    }
    for (var i = 0; i < 4; i++) {
      box(
        canvas,
        i < hp ? 'heart_0' : 'heart_4',
        Rect.fromLTWH(8 + i * 18, 8, 16, 15),
      );
    }
    canvas.drawRect(
      Rect.fromLTWH(8, 27, .7 * st, 5),
      Paint()..color = const Color(0xFF4AA8FF),
    );
    label(canvas, '★ $score', const Offset(445, 14), 14);
    if (won) {
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 480, 270),
        Paint()..color = const Color(0x88000000),
      );
      label(canvas, 'فزت! اضغط زر السيف للإعادة', const Offset(240, 130), 20);
    }
    canvas.restore();
  }
}
