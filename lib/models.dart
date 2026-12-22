import 'dart:ui';

enum GamePhase { title, playing, paused, levelClear, gameOver, victory }

enum FoeKind { goblin, slime, boss }

enum FoeState { patrol, windup, attack, charge, hurt, dead }

enum DropKind { coin, heart, stamina }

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
  Foe(double x, double y, this.kind, this.minX, this.maxX)
      : maxHp = kind == FoeKind.boss ? 12 : (kind == FoeKind.goblin ? 3 : 2),
        hp = kind == FoeKind.boss ? 12 : (kind == FoeKind.goblin ? 3 : 2),
        super(
          x,
          y,
          kind == FoeKind.boss ? 34 : (kind == FoeKind.goblin ? 16 : 18),
          kind == FoeKind.boss ? 52 : (kind == FoeKind.goblin ? 26 : 14),
        );

  final FoeKind kind;
  final double minX, maxX;
  final int maxHp;
  int hp;
  FoeState state = FoeState.patrol;
  double stateTimer = 0;
  double hurtTimer = 0;
  double deadTimer = 0;
  double hopTimer = 0.6;
  double attackCooldown = 0.8;
  bool hitDealt = false;
  int bossPattern = 0;

  bool get isGoblin => kind == FoeKind.goblin;
  bool get isSlime => kind == FoeKind.slime;
  bool get isBoss => kind == FoeKind.boss;
  bool get isAlive => state != FoeState.dead;
}

class PropItem {
  PropItem({
    required this.type,
    required this.rect,
    this.hp = 1,
    this.maxHp = 1,
  });
  final String type;
  final Rect rect;
  int hp;
  final int maxHp;
  double shakeTimer = 0;
  bool get broken => hp <= 0;
}

class DropItem extends Body {
  DropItem(double x, double y, this.kind, double vx, double vy)
      : super(x, y, 10, 10) {
    this.vx = vx;
    this.vy = vy;
  }
  final DropKind kind;
  double age = 0;
  bool collected = false;
}

class Particle {
  Particle({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.size,
    required this.color,
    this.gravity = 0,
  }) : maxLife = life;

  double x, y, vx, vy, life, size, gravity;
  final double maxLife;
  final Color color;

  bool get alive => life > 0;
}

class FloatingText {
  FloatingText({
    required this.text,
    required this.x,
    required this.y,
    required this.color,
    this.size = 10,
    this.life = 0.75,
  }) : maxLife = life;

  final String text;
  double x, y, life;
  final double maxLife, size;
  final Color color;
  bool get alive => life > 0;
}

class Shockwave {
  Shockwave({
    required this.x,
    required this.y,
    required this.vx,
    this.life = 0.9,
  });
  double x, y, vx, life;
  bool hitHero = false;
  Rect get rect => Rect.fromCenter(center: Offset(x, y - 6), width: 16, height: 14);
  bool get alive => life > 0;
}

double toDoubleVal(dynamic v) => (v as num).toDouble();

Rect rectFromJson(dynamic d) => Rect.fromLTWH(
      toDoubleVal(d['x']),
      toDoubleVal(d['y']),
      toDoubleVal(d['w']),
      toDoubleVal(d['h']),
    );
