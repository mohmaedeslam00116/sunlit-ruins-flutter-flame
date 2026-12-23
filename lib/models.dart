import 'dart:ui';

enum GamePhase {
  title,
  playing,
  paused,
  shop,
  character,
  achievements,
  levelClear,
  gameOver,
  victory,
}

enum GearSlot { weapon, armor, boots, relic }

enum GearRarity { common, rare, epic }

class GearItem {
  const GearItem({
    required this.id,
    required this.name,
    required this.desc,
    required this.slot,
    required this.rarity,
    required this.iconAsset,
    required this.cost,
    this.atkBonus = 0,
    this.hpBonus = 0,
    this.speedBonus = 0,
    this.staminaBonus = 0,
    this.magnetBonus = 0,
    this.dashCdReduction = 0,
  });

  final String id;
  final String name;
  final String desc;
  final GearSlot slot;
  final GearRarity rarity;
  final String iconAsset;
  final int cost;
  final int atkBonus;
  final int hpBonus;
  final double speedBonus;
  final double staminaBonus;
  final double magnetBonus;
  final double dashCdReduction;

  String get slotLabel {
    switch (slot) {
      case GearSlot.weapon:
        return 'سلاح';
      case GearSlot.armor:
        return 'درع';
      case GearSlot.boots:
        return 'حذاء';
      case GearSlot.relic:
        return 'تعويذة';
    }
  }

  String get rarityLabel {
    switch (rarity) {
      case GearRarity.common:
        return 'شائع';
      case GearRarity.rare:
        return 'نادر';
      case GearRarity.epic:
        return 'ملحمي';
    }
  }

  Color get rarityColor {
    switch (rarity) {
      case GearRarity.common:
        return const Color(0xFFC8C2B4);
      case GearRarity.rare:
        return const Color(0xFF4EC2F5);
      case GearRarity.epic:
        return const Color(0xFFFAD158);
    }
  }

  String get statsSummary {
    final parts = <String>[];
    if (atkBonus > 0) parts.add('+$atkBonus هجوم');
    if (hpBonus > 0) parts.add('+$hpBonus قلب');
    if (speedBonus > 0) parts.add('+${speedBonus.round()} سرعة');
    if (staminaBonus > 0) parts.add('+${staminaBonus.round()} طاقة');
    if (magnetBonus > 0) parts.add('+${magnetBonus.round()} جذب');
    if (dashCdReduction > 0) {
      parts.add('-${(dashCdReduction * 100).round()}% انتظار اندفاع');
    }
    return parts.join(' • ');
  }
}

const List<GearItem> kAllGearItems = [
  GearItem(
    id: 'blade_iron',
    name: 'نصل الحديد القديم',
    desc: 'سيف موثوق للمستكشفين الأوائل',
    slot: GearSlot.weapon,
    rarity: GearRarity.common,
    iconAsset: 'assets/images/eq_blade_iron.png',
    cost: 0,
    atkBonus: 1,
  ),
  GearItem(
    id: 'blade_dawn',
    name: 'سيف الفجر الذهبي',
    desc: 'نصل مشحون برموز الشروق المضيئة',
    slot: GearSlot.weapon,
    rarity: GearRarity.rare,
    iconAsset: 'assets/images/eq_blade_dawn.png',
    cost: 65,
    atkBonus: 2,
    staminaBonus: 15,
  ),
  GearItem(
    id: 'blade_obsidian',
    name: 'نصل البركان الأسود',
    desc: 'سلاح ملحمي يتوهج بنار الأطلال',
    slot: GearSlot.weapon,
    rarity: GearRarity.epic,
    iconAsset: 'assets/images/eq_blade_obsidian.png',
    cost: 140,
    atkBonus: 4,
    speedBonus: 10,
  ),
  GearItem(
    id: 'armor_scout',
    name: 'سترة المستكشف',
    desc: 'درع جلدي خفيف يمنح حرية حركة',
    slot: GearSlot.armor,
    rarity: GearRarity.common,
    iconAsset: 'assets/images/eq_armor_scout.png',
    cost: 0,
    staminaBonus: 10,
  ),
  GearItem(
    id: 'armor_paladin',
    name: 'درع حارس الأطلال',
    desc: 'صفائح ذهبية متينة تحمي من الضربات',
    slot: GearSlot.armor,
    rarity: GearRarity.epic,
    iconAsset: 'assets/images/eq_armor_paladin.png',
    cost: 110,
    hpBonus: 2,
    staminaBonus: 25,
  ),
  GearItem(
    id: 'boots_wind',
    name: 'خف الرياح المجنح',
    desc: 'يسرّع الجري ويختصر وقت الاندفاع',
    slot: GearSlot.boots,
    rarity: GearRarity.rare,
    iconAsset: 'assets/images/eq_boots_wind.png',
    cost: 75,
    speedBonus: 24,
    dashCdReduction: 0.08,
  ),
  GearItem(
    id: 'ring_sun',
    name: 'خاتم الشمس',
    desc: 'يعزز قوة النصل ويجذب العملات القريبة',
    slot: GearSlot.relic,
    rarity: GearRarity.rare,
    iconAsset: 'assets/images/eq_ring_sun.png',
    cost: 80,
    atkBonus: 1,
    magnetBonus: 36,
  ),
  GearItem(
    id: 'amulet_emerald',
    name: 'تعويذة الزمرد',
    desc: 'تمنح حياة إضافية وجذباً واسعاً للكنوز',
    slot: GearSlot.relic,
    rarity: GearRarity.epic,
    iconAsset: 'assets/images/eq_amulet_emerald.png',
    cost: 120,
    hpBonus: 1,
    staminaBonus: 20,
    magnetBonus: 54,
  ),
];

GearItem? findGearById(String? id) {
  if (id == null) return null;
  for (final g in kAllGearItems) {
    if (g.id == id) return g;
  }
  return null;
}

enum FoeKind { goblin, slime, bat, skeleton, knight, boss }

enum FoeState { patrol, windup, attack, charge, hurt, dead }

enum DropKind { coin, heart, stamina }

enum GemKind { ruby, sapphire }

class Body {
  Body(double x, double y, this.w, this.h) : r = Rect.fromLTWH(x, y, w, h);
  final double w, h;
  Rect r;
  double vx = 0, vy = 0;
  bool floor = false;
  int dir = 1;
  double squashX = 1.0;
  double squashY = 1.0;
  void place(double x, double y) => r = Rect.fromLTWH(x, y, w, h);
}

class Foe extends Body {
  Foe(
    double x,
    double y,
    this.kind,
    this.minX,
    this.maxX, {
    int? hpOverride,
  })  : maxHp = hpOverride ??
            (kind == FoeKind.boss
                ? 240
                : (kind == FoeKind.knight
                    ? 100
                    : (kind == FoeKind.skeleton
                        ? 55
                        : (kind == FoeKind.goblin
                            ? 45
                            : (kind == FoeKind.bat ? 30 : 35))))),
        hp = hpOverride ??
            (kind == FoeKind.boss
                ? 240
                : (kind == FoeKind.knight
                    ? 100
                    : (kind == FoeKind.skeleton
                        ? 55
                        : (kind == FoeKind.goblin
                            ? 45
                            : (kind == FoeKind.bat ? 30 : 35))))),
        baseY = y,
        super(
          x,
          y,
          kind == FoeKind.boss
              ? 34
              : (kind == FoeKind.knight
                  ? 22
                  : (kind == FoeKind.skeleton
                      ? 16
                      : (kind == FoeKind.goblin ? 16 : 18))),
          kind == FoeKind.boss
              ? 52
              : (kind == FoeKind.knight
                  ? 32
                  : (kind == FoeKind.skeleton
                      ? 28
                      : (kind == FoeKind.goblin ? 26 : 14))),
        );

  final FoeKind kind;
  final double minX, maxX;
  final double baseY;
  final int maxHp;
  int hp;
  FoeState state = FoeState.patrol;
  double stateTimer = 0;
  double hurtTimer = 0;
  double deadTimer = 0;
  double hopTimer = 0.6;
  double attackCooldown = 0.9;
  // Goblin perception is sampled at 8 Hz; alert memory prevents instant forgetfulness.
  double perceptionTimer = 0;
  double alertTimer = 0;
  double lastKnownX = 0;
  bool canSeeHero = false;
  bool hitDealt = false;
  int bossPattern = 0;
  double phaseOffset = 0;

  bool get isGoblin => kind == FoeKind.goblin;
  bool get isSlime => kind == FoeKind.slime;
  bool get isBat => kind == FoeKind.bat;
  bool get isSkeleton => kind == FoeKind.skeleton;
  bool get isKnight => kind == FoeKind.knight;
  bool get isBoss => kind == FoeKind.boss;
  bool get isAlive => state != FoeState.dead;
}

class Projectile {
  Projectile({
    required this.x,
    required this.y,
    required this.vx,
    this.vy = 0,
    this.fromHero = false,
    this.life = 2.6,
  });
  double x, y, vx, vy, life;
  bool fromHero;
  Rect get rect =>
      Rect.fromCenter(center: Offset(x, y), width: 12, height: 4);
  bool get alive => life > 0;
}

class SpringPad {
  SpringPad({required this.rect});
  final Rect rect;
  double compressTimer = 0;
}

class MovingPlatform {
  MovingPlatform({
    required this.startX,
    required this.startY,
    required this.w,
    required this.h,
    required this.dxRange,
    required this.dyRange,
    required this.speed,
    this.phase = 0,
  })  : x = startX,
        y = startY;

  final double startX, startY, w, h, dxRange, dyRange, speed, phase;
  double x, y;
  double deltaX = 0;
  double deltaY = 0;
  Rect get rect => Rect.fromLTWH(x, y, w, h);
}

class GemItem {
  GemItem({required this.pos, required this.kind});
  final Offset pos;
  final GemKind kind;
}

class Shrine {
  Shrine({required this.x, required this.y});
  final double x, y;
  bool used = false;
  Rect get rect => Rect.fromLTWH(x - 16, y - 34, 32, 34);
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

class Afterimage {
  Afterimage({
    required this.x,
    required this.feet,
    required this.dir,
    required this.sprite,
    required this.life,
    required this.color,
  }) : maxLife = life;

  final double x, feet;
  final int dir;
  final String sprite;
  double life;
  final double maxLife;
  final Color color;
  bool get alive => life > 0;
}

class SlashArc {
  SlashArc({
    required this.x,
    required this.y,
    required this.dir,
    required this.comboStep,
    this.life = 0.19,
  }) : maxLife = life;

  final double x, y;
  final int dir;
  final int comboStep;
  double life;
  final double maxLife;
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
    this.life = 0.95,
  });
  double x, y, vx, life;
  bool hitHero = false;
  Rect get rect =>
      Rect.fromCenter(center: Offset(x, y - 6), width: 16, height: 14);
  bool get alive => life > 0;
}

double toDoubleVal(dynamic v) => (v as num).toDouble();

int toIntVal(dynamic v) => (v as num).toInt();

Rect rectFromJson(dynamic d) => Rect.fromLTWH(
      toDoubleVal(d['x']),
      toDoubleVal(d['y']),
      toDoubleVal(d['w']),
      toDoubleVal(d['h']),
    );
