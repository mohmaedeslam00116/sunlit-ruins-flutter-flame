import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;

import 'game.dart';
import 'models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();
  final game = RuinsGame();
  runApp(SunlitRuinsApp(game: game));
}

class SunlitRuinsApp extends StatelessWidget {
  const SunlitRuinsApp({super.key, required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'أطلال الشروق — Sunlit Ruins',
      theme: ThemeData.dark(useMaterial3: true),
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            GameWidget(
              game: game,
              loadingBuilder: (_) => const Center(
                child: CircularProgressIndicator(color: Color(0xFFFAD158)),
              ),
              errorBuilder: (_, e) => Center(
                child: Text(
                  'تعذر تحميل اللعبة: $e',
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
            ValueListenableBuilder<int>(
              valueListenable: game.settingsVersion,
              builder: (context, _, __) {
                return ValueListenableBuilder<GamePhase>(
                  valueListenable: game.phaseNotifier,
                  builder: (context, phase, _) {
                    return Stack(
                      children: [
                        if (phase == GamePhase.playing)
                          SafeArea(
                            child: Stack(
                              children: [
                                // Top-right quick HUD controls
                                Positioned(
                                  top: 8,
                                  right: 10,
                                  child: Row(
                                    children: [
                                      _MiniIconButton(
                                        icon: Icons.refresh_rounded,
                                        onTap: game.retryLevel,
                                      ),
                                      const SizedBox(width: 8),
                                      GestureDetector(
                                        onTap: () {
                                          if (game.hapticsEnabled) {
                                            HapticFeedback.selectionClick();
                                          }
                                          game.togglePause();
                                        },
                                        child: Opacity(
                                          opacity: 0.92,
                                          child: Image.asset(
                                            'assets/images/btn_pause.png',
                                            width: 44,
                                            height: 44,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                // Left ergonomic UHD Virtual Analog Joystick
                                Positioned(
                                  left: 12,
                                  bottom: 10,
                                  child: _VirtualJoystick(
                                    game: game,
                                    baseSize: game.joystickSize,
                                    opacity: game.controlsOpacity,
                                  ),
                                ),
                                // Right ergonomic arcade action cluster
                                Positioned(
                                  right: 12,
                                  bottom: 10,
                                  child: SizedBox(
                                    width: 196,
                                    height: 156,
                                    child: Stack(
                                      children: [
                                        Positioned(
                                          right: 2,
                                          top: 0,
                                          child: _ActionButton(
                                            game: game,
                                            action: 'dash',
                                            asset: 'assets/images/btn_dash.png',
                                            size: 62,
                                            glowColor: const Color(0xFF3A8FCB),
                                          ),
                                        ),
                                        Positioned(
                                          left: 6,
                                          bottom: 6,
                                          child: _ActionButton(
                                            game: game,
                                            action: 'jump',
                                            asset: 'assets/images/btn_jump.png',
                                            size: 72,
                                            glowColor: const Color(0xFFFAD158),
                                          ),
                                        ),
                                        Positioned(
                                          right: 4,
                                          bottom: 2,
                                          child: _ActionButton(
                                            game: game,
                                            action: 'attack',
                                            asset:
                                                'assets/images/btn_attack.png',
                                            size: 86,
                                            glowColor: const Color(0xFF90E8E7),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        if (phase == GamePhase.title) _TitleOverlay(game: game),
                        if (phase == GamePhase.paused)
                          _PauseOverlay(game: game),
                        if (phase == GamePhase.levelClear)
                          _LevelClearOverlay(game: game),
                        if (phase == GamePhase.gameOver)
                          _GameOverOverlay(game: game),
                        if (phase == GamePhase.victory)
                          _VictoryOverlay(game: game),
                        if (phase == GamePhase.shop) _ShopOverlay(game: game),
                        if (phase == GamePhase.character)
                          _CharacterOverlay(game: game),
                        if (phase == GamePhase.achievements)
                          _AchievementsOverlay(game: game),
                      ],
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// Tactile 360-degree virtual analog joystick with smooth spring snap-back,
/// deadzone, pointer lock, customizable size/opacity, and analog speed control.
class _VirtualJoystick extends StatefulWidget {
  const _VirtualJoystick({
    required this.game,
    required this.baseSize,
    required this.opacity,
  });
  final RuinsGame game;
  final double baseSize;
  final double opacity;

  @override
  State<_VirtualJoystick> createState() => _VirtualJoystickState();
}

class _VirtualJoystickState extends State<_VirtualJoystick> {
  static const double _deadzone = 0.14;

  int? _pointerId;
  Offset _offset = Offset.zero;
  bool _up = false, _down = false, _left = false, _right = false;

  void _updateFromLocal(Offset local) {
    final maxR = widget.baseSize * 0.34;
    final center = Offset(widget.baseSize / 2, widget.baseSize / 2);
    var delta = local - center;
    final dist = delta.distance;
    if (dist > maxR) {
      delta = Offset(delta.dx / dist * maxR, delta.dy / dist * maxR);
    }

    final nx = delta.dx / maxR;
    final ny = delta.dy / maxR;
    double activeX = 0.0;
    if (nx.abs() >= _deadzone) {
      final norm = ((nx.abs() - _deadzone) / (0.78 - _deadzone)).clamp(0.0, 1.0);
      final curved = norm < 0.5 ? norm * 1.25 : 1.0;
      activeX = (nx > 0 ? 1.0 : -1.0) * (curved > 1.0 ? 1.0 : curved);
    }
    final nextLeft = nx < -_deadzone;
    final nextRight = nx > _deadzone;
    final nextUp = ny < -0.58 && nx.abs() < 0.68;
    final nextDown = ny > 0.72 && nx.abs() < 0.62;

    widget.game.analogX = activeX != 0.0 ? activeX : null;
    _sync('left', _left, nextLeft);
    _sync('right', _right, nextRight);
    _sync('up', _up, nextUp);
    _sync('down', _down, nextDown);

    if (widget.game.hapticsEnabled &&
        (nextLeft != _left ||
            nextRight != _right ||
            nextUp != _up ||
            nextDown != _down)) {
      HapticFeedback.selectionClick();
    }
    setState(() {
      _offset = delta;
      _left = nextLeft;
      _right = nextRight;
      _up = nextUp;
      _down = nextDown;
    });
  }

  void _sync(String action, bool prev, bool next) {
    if (next && !prev) {
      widget.game.press(action);
    } else if (!next && prev) {
      widget.game.release(action);
    }
  }

  void _reset() {
    widget.game.analogX = null;
    _sync('left', _left, false);
    _sync('right', _right, false);
    _sync('up', _up, false);
    _sync('down', _down, false);
    _pointerId = null;
    setState(() {
      _offset = Offset.zero;
      _left = _right = _up = _down = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isActive = _pointerId != null;
    final knobSize = widget.baseSize * 0.46;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) {
        if (_pointerId != null) return;
        _pointerId = e.pointer;
        _updateFromLocal(e.localPosition);
      },
      onPointerMove: (e) {
        if (e.pointer == _pointerId) _updateFromLocal(e.localPosition);
      },
      onPointerUp: (e) {
        if (e.pointer == _pointerId) _reset();
      },
      onPointerCancel: (e) {
        if (e.pointer == _pointerId) _reset();
      },
      child: SizedBox(
        width: widget.baseSize,
        height: widget.baseSize,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              width: widget.baseSize * 0.72,
              height: widget.baseSize * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: const Color(0x44141820),
                boxShadow: isActive
                    ? const [
                        BoxShadow(
                          color: Color(0x55FAD158),
                          blurRadius: 16,
                          spreadRadius: 1,
                        ),
                      ]
                    : null,
              ),
            ),
            Opacity(
              opacity: isActive ? 0.96 : widget.opacity * 0.9,
              child: Image.asset(
                'assets/images/joystick_base.png',
                width: widget.baseSize,
                height: widget.baseSize,
              ),
            ),
            Transform.translate(
              offset: _offset,
              child: AnimatedScale(
                scale: isActive ? 0.94 : 1.0,
                duration: const Duration(milliseconds: 35),
                child: Container(
                  decoration: isActive
                      ? const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(
                              color: Color(0xAA3A8FCB),
                              blurRadius: 14,
                              spreadRadius: 2,
                            ),
                          ],
                        )
                      : null,
                  child: Image.asset(
                    'assets/images/joystick_knob.png',
                    width: knobSize,
                    height: knobSize,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActionButton extends StatefulWidget {
  const _ActionButton({
    required this.game,
    required this.action,
    required this.asset,
    required this.size,
    required this.glowColor,
  });
  final RuinsGame game;
  final String action;
  final String asset;
  final double size;
  final Color glowColor;

  @override
  State<_ActionButton> createState() => _ActionButtonState();
}

class _ActionButtonState extends State<_ActionButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return Listener(
      onPointerDown: (_) {
        setState(() => _pressed = true);
        if (widget.game.hapticsEnabled) HapticFeedback.lightImpact();
        widget.game.press(widget.action);
      },
      onPointerUp: (_) {
        setState(() => _pressed = false);
        widget.game.release(widget.action);
      },
      onPointerCancel: (_) {
        setState(() => _pressed = false);
        widget.game.release(widget.action);
      },
      child: AnimatedScale(
        scale: _pressed ? 0.88 : 1.0,
        duration: const Duration(milliseconds: 35),
        child: AnimatedOpacity(
          opacity: _pressed ? 1.0 : widget.game.controlsOpacity,
          duration: const Duration(milliseconds: 35),
          child: Container(
            decoration: _pressed
                ? BoxDecoration(
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: widget.glowColor.withValues(alpha: 0.72),
                        blurRadius: 18,
                        spreadRadius: 2,
                      ),
                    ],
                  )
                : null,
            child: Image.asset(
              widget.asset,
              width: widget.size,
              height: widget.size,
            ),
          ),
        ),
      ),
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xAA1E222B),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFFEAB24E), width: 1.4),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(icon, color: const Color(0xFFFFF6CC), size: 22),
        ),
      ),
    );
  }
}

class _StarsRow extends StatelessWidget {
  const _StarsRow({required this.stars, this.size = 20});
  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        return Icon(
          i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
          color: i < stars ? const Color(0xFFFAD158) : const Color(0x66EAE2C9),
          size: size,
        );
      }),
    );
  }
}

class _StatChip extends StatelessWidget {
  const _StatChip({
    required this.label,
    required this.value,
    this.iconAsset,
  });
  final String label;
  final String value;
  final String? iconAsset;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xAA12161E),
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: const Color(0x88EAB24E), width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconAsset != null) ...[
            Image.asset(iconAsset!, width: 18, height: 18),
            const SizedBox(width: 4),
          ],
          Text(
            '$label: $value',
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: Color(0xFFFFF6CC),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Decorative gold swallowtail ribbon banner for overlay headers.
class _RibbonHeader extends StatelessWidget {
  const _RibbonHeader({required this.title, this.width = 270});
  final String title;
  final double width;

  @override
  Widget build(BuildContext context) {
    final height = width * (171 / 616);
    return SizedBox(
      width: width,
      height: height,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.asset(
            'assets/images/ui_banner_ribbon.png',
            width: width,
            height: height,
            fit: BoxFit.contain,
          ),
          Padding(
            padding: EdgeInsets.only(bottom: height * 0.14),
            child: Text(
              title,
              textDirection: TextDirection.rtl,
              style: const TextStyle(
                fontSize: 18.5,
                fontWeight: FontWeight.w900,
                color: Color(0xFF2B1808),
                shadows: [
                  Shadow(
                    color: Color(0x88FFE6A0),
                    offset: Offset(0, 1),
                    blurRadius: 1,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ornate dark-slate and hammered antique-gold 9-slice panel window.
class _OverlayCard extends StatelessWidget {
  const _OverlayCard({
    required this.child,
    this.maxWidth = 510,
    this.bannerTitle,
  });
  final Widget child;
  final double maxWidth;
  final String? bannerTitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0xAA0A0D14),
      alignment: Alignment.center,
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Stack(
            alignment: Alignment.topCenter,
            clipBehavior: Clip.none,
            children: [
              Container(
                margin: EdgeInsets.only(top: bannerTitle != null ? 24 : 0),
                constraints: BoxConstraints(maxWidth: maxWidth),
                padding: EdgeInsets.fromLTRB(
                  28,
                  bannerTitle != null ? 36 : 24,
                  28,
                  22,
                ),
                decoration: const BoxDecoration(
                  image: DecorationImage(
                    image: AssetImage('assets/images/ui_panel_frame.png'),
                    centerSlice: Rect.fromLTRB(120, 120, 462, 462),
                    fit: BoxFit.fill,
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black87,
                      blurRadius: 28,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: child,
              ),
              if (bannerTitle != null)
                Positioned(
                  top: -8,
                  child: _RibbonHeader(title: bannerTitle!, width: 268),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Crafted fantasy beveled button using 9-slice gold or slate-iron textures.
class _GoldButton extends StatefulWidget {
  const _GoldButton({
    required this.label,
    required this.onTap,
    this.primary = true,
    this.haptics = true,
    this.enabled = true,
    this.iconAsset,
  });
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final bool haptics;
  final bool enabled;
  final String? iconAsset;

  @override
  State<_GoldButton> createState() => _GoldButtonState();
}

class _GoldButtonState extends State<_GoldButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final isGold = widget.primary && widget.enabled;
    final asset = isGold
        ? 'assets/images/ui_btn_gold.png'
        : 'assets/images/ui_btn_slate.png';
    final slice = isGold
        ? const Rect.fromLTRB(48, 36, 462, 118)
        : const Rect.fromLTRB(48, 36, 458, 117);

    return GestureDetector(
      onTapDown: widget.enabled ? (_) => setState(() => _pressed = true) : null,
      onTapUp: widget.enabled ? (_) => setState(() => _pressed = false) : null,
      onTapCancel:
          widget.enabled ? () => setState(() => _pressed = false) : null,
      onTap: widget.enabled
          ? () {
              if (widget.haptics) HapticFeedback.selectionClick();
              widget.onTap();
            }
          : null,
      child: AnimatedScale(
        scale: _pressed ? 0.94 : 1.0,
        duration: const Duration(milliseconds: 60),
        child: Opacity(
          opacity: widget.enabled ? 1.0 : 0.48,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            decoration: BoxDecoration(
              image: DecorationImage(
                image: AssetImage(asset),
                centerSlice: slice,
                fit: BoxFit.fill,
              ),
              boxShadow: _pressed
                  ? null
                  : const [
                      BoxShadow(
                        color: Colors.black54,
                        blurRadius: 6,
                        offset: Offset(0, 3),
                      ),
                    ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.iconAsset != null) ...[
                  Image.asset(widget.iconAsset!, width: 17, height: 17),
                  const SizedBox(width: 5),
                ],
                Text(
                  widget.label,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w900,
                    color: isGold
                        ? const Color(0xFF281607)
                        : const Color(0xFFFFF6CC),
                    shadows: isGold
                        ? const [
                            Shadow(
                              color: Color(0x66FFEAA8),
                              offset: Offset(0, 1),
                              blurRadius: 1,
                            ),
                          ]
                        : const [
                            Shadow(
                              color: Colors.black87,
                              offset: Offset(0, 1),
                              blurRadius: 2,
                            ),
                          ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TitleOverlay extends StatelessWidget {
  const _TitleOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final labels = ['أطلال الشروق', 'الغابة', 'الأسوار', 'الزعيم'];
    return _OverlayCard(
      maxWidth: 550,
      bannerTitle: 'أطلال الشروق',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/images/emblem.png', width: 58, height: 58),
          const Text(
            'SUNLIT RUINS • v9.0',
            style: TextStyle(
              fontSize: 10.5,
              letterSpacing: 2.4,
              color: Color(0xFFEAE2C9),
            ),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 5,
            alignment: WrapAlignment.center,
            children: [
              _StatChip(
                label: 'المستوى',
                value: '${game.heroLevel}',
                iconAsset: 'assets/images/ui_icon_sword.png',
              ),
              _StatChip(
                label: 'الرصيد',
                value: '${game.bankCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
              if (game.bestScore > 0)
                _StatChip(label: 'أعلى رقم', value: '${game.bestScore}'),
              if (game.highestStage > 1)
                _StatChip(label: 'أبعد مرحلة', value: '${game.highestStage}'),
              _StatChip(
                label: 'الإنجازات',
                value: '${game.unlockedAchievements.length}/6',
                iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _GoldButton(
                label: 'ابدأ المغامرة',
                haptics: game.hapticsEnabled,
                onTap: () => game.startNewGame(levelIndex: 0),
              ),
              _GoldButton(
                label: 'عالم عشوائي ∞',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: () => game.startNewGame(
                  levelIndex: 0,
                  customSeed: DateTime.now().millisecondsSinceEpoch % 99999,
                ),
              ),
              _GoldButton(
                label: 'لوحة البطل',
                primary: false,
                iconAsset: 'assets/images/eq_armor_paladin.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openCharacter(returnTo: GamePhase.title),
              ),
              _GoldButton(
                label: 'متجر التطوير',
                primary: false,
                iconAsset: 'assets/images/ui_icon_sword.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openShop(returnTo: GamePhase.title),
              ),
              _GoldButton(
                label: 'الإنجازات',
                primary: false,
                iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
                haptics: game.hapticsEnabled,
                onTap: game.openAchievements,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: List.generate(4, (i) {
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _GoldButton(
                    label: '${i + 1}. ${labels[i]}',
                    primary: false,
                    haptics: game.hapticsEnabled,
                    onTap: () => game.startNewGame(levelIndex: i),
                  ),
                  const SizedBox(height: 2),
                  _StarsRow(stars: game.getStarsForStage(i + 1), size: 14),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _ShopOverlay extends StatelessWidget {
  const _ShopOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final items = [
      (
        id: 'sword',
        iconAsset: 'assets/images/ui_icon_sword.png',
        title: 'نصل الشروق',
        desc: 'يزيد ضرر السيف والضربة الأخيرة',
        level: game.swordLevel,
        maxLevel: 5,
        cost: game.swordCost,
      ),
      (
        id: 'vitality',
        iconAsset: 'assets/images/ui_icon_heart.png',
        title: 'قلب الحارس',
        desc: 'يضيف قلباً إضافياً للحد الأقصى للصحة',
        level: game.vitalityLevel,
        maxLevel: 4,
        cost: game.vitalityCost,
      ),
      (
        id: 'stamina',
        iconAsset: 'assets/images/ui_icon_stamina.png',
        title: 'طاقة الاندفاع',
        desc: 'يرفع اللياقة ويسرّع تجدّدها',
        level: game.staminaLevel,
        maxLevel: 4,
        cost: game.staminaCost,
      ),
      (
        id: 'agility',
        iconAsset: 'assets/images/ui_icon_agility.png',
        title: 'رشاقة الرياح',
        desc: 'يزيد سرعة الجري ويقلل انتظار الاندفاع',
        level: game.agilityLevel,
        maxLevel: 3,
        cost: game.agilityCost,
      ),
      (
        id: 'magnet',
        iconAsset: 'assets/images/ui_icon_magnet.png',
        title: 'مغناطيس الكنوز',
        desc: 'يجذب العملات والجواهر القريبة تلقائياً',
        level: game.magnetLevel,
        maxLevel: 3,
        cost: game.magnetCost,
      ),
    ];

    return _OverlayCard(
      maxWidth: 560,
      bannerTitle: 'متجر التطوير',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StatChip(
                label: 'الرصيد المتاح',
                value: '${game.bankCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...items.map((it) {
            final isMax = it.level >= it.maxLevel;
            final canAfford = !isMax && game.bankCoins >= it.cost;
            return Container(
              margin: const EdgeInsets.only(bottom: 7),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xBB12161E),
                borderRadius: BorderRadius.circular(11),
                border: Border.all(
                  color: isMax
                      ? const Color(0xAAFAD158)
                      : const Color(0x55EAB24E),
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  _GoldButton(
                    label: isMax ? 'مكتمل' : '${it.cost}',
                    iconAsset: isMax ? null : 'assets/images/ui_icon_coin.png',
                    primary: canAfford,
                    enabled: canAfford,
                    haptics: game.hapticsEnabled,
                    onTap: () => game.buyUpgrade(it.id),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${it.title} (${it.level}/${it.maxLevel})',
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            color: Color(0xFFFFF6CC),
                            fontSize: 13.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          it.desc,
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            color: Color(0xBBEAE2C9),
                            fontSize: 11.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: List.generate(it.maxLevel, (p) {
                            final filled = p < it.level;
                            return Container(
                              width: 18,
                              height: 5,
                              margin: const EdgeInsets.only(left: 3),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(3),
                                color: filled
                                    ? const Color(0xFFFAD158)
                                    : const Color(0x44EAE2C9),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    width: 48,
                    height: 48,
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: const Color(0xAA0C0F16),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: const Color(0x66EAB24E),
                      ),
                    ),
                    child: Image.asset(it.iconAsset, fit: BoxFit.contain),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 6),
          _GoldButton(
            label: 'رجوع',
            primary: false,
            haptics: game.hapticsEnabled,
            onTap: game.closeSubOverlay,
          ),
        ],
      ),
    );
  }
}

class _AchievementsOverlay extends StatelessWidget {
  const _AchievementsOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    const achievements = [
      (
        id: 'stage1',
        title: 'الخطوة الأولى',
        desc: 'أكمل المرحلة الأولى في أطلال الشروق',
      ),
      (
        id: 'slayer',
        title: 'صائد الوحوش',
        desc: 'اهزم 15 عدواً في مجموع رحلاتك',
      ),
      (
        id: 'combo',
        title: 'مقاتل متسلسل',
        desc: 'حقق كومبو متواصل يصل إلى x6',
      ),
      (
        id: 'rich',
        title: 'جامع الكنوز',
        desc: 'اجمع 150 عملة إجمالية عبر مغامراتك',
      ),
      (
        id: 'boss',
        title: 'قاهر الزعيم',
        desc: 'انتصر على زعيم الحلبة لأول مرة',
      ),
      (
        id: 'upgrade',
        title: 'بداية التطوير',
        desc: 'اشترِ أول ترقية من متجر التطوير',
      ),
    ];

    final unlocked = game.unlockedAchievements;
    return _OverlayCard(
      maxWidth: 560,
      bannerTitle: 'الإنجازات',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StatChip(
            label: 'المكتملة',
            value: '${unlocked.length}/6',
            iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: achievements.map((a) {
              final done = unlocked.contains(a.id);
              return Container(
                width: 236,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: done
                      ? const Color(0xCC2A281A)
                      : const Color(0xAA12161E),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: done
                        ? const Color(0xFFFAD158)
                        : const Color(0x44EAE2C9),
                    width: done ? 1.5 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            a.title,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: done
                                  ? const Color(0xFFFFF6CC)
                                  : const Color(0xAAEAE2C9),
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            a.desc,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: Color(0x99EAE2C9),
                              fontSize: 10.8,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Image.asset(
                      done
                          ? 'assets/images/ui_icon_ach_unlocked.png'
                          : 'assets/images/ui_icon_ach_locked.png',
                      width: 36,
                      height: 36,
                      fit: BoxFit.contain,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          _GoldButton(
            label: 'رجوع',
            primary: false,
            haptics: game.hapticsEnabled,
            onTap: game.closeSubOverlay,
          ),
        ],
      ),
    );
  }
}

class _PauseOverlay extends StatelessWidget {
  const _PauseOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return _OverlayCard(
      bannerTitle: 'إيقاف مؤقت',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            game.runSeed != null
                ? 'المرحلة ${game.stageNumber} • بذرة العالم: ${game.runSeed}'
                : 'المرحلة ${game.stageNumber}',
            textDirection: TextDirection.rtl,
            style: const TextStyle(color: Color(0xCCEAE2C9), fontSize: 12),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _GoldButton(
                label: 'الاهتزاز: ${game.hapticsEnabled ? "مفعّل" : "مغلق"}',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.toggleHaptics,
              ),
              _GoldButton(
                label: 'رجّة الشاشة: ${game.reduceShake ? "مخفّضة" : "كاملة"}',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.toggleReduceShake,
              ),
              _GoldButton(
                label: 'شفافية الأزرار: ${(game.controlsOpacity * 100).round()}%',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.toggleControlsOpacity,
              ),
              _GoldButton(
                label: 'حجم العصا: ${game.joystickSize > 140 ? "كبير" : "مدمج"}',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.toggleJoystickSize,
              ),
            ],
          ),
          const SizedBox(height: 12),
          _GoldButton(
            label: 'متابعة اللعب',
            haptics: game.hapticsEnabled,
            onTap: game.togglePause,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              if (game.hasActiveCheckpoint)
                _GoldButton(
                  label: 'نقطة الحفظ',
                  primary: false,
                  haptics: game.hapticsEnabled,
                  onTap: game.retryFromCheckpoint,
                ),
              _GoldButton(
                label: 'إعادة المرحلة',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.retryLevel,
              ),
              _GoldButton(
                label: 'القائمة',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.goToTitle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LevelClearOverlay extends StatelessWidget {
  const _LevelClearOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final secs = game.levelTime.round();
    return _OverlayCard(
      bannerTitle: 'أكملت المرحلة ${game.stageNumber}',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StarsRow(stars: game.lastLevelStars, size: 32),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _StatChip(label: 'العملات', value: '${game.score}'),
              _StatChip(
                label: 'الرصيد',
                value: '${game.bankCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
              _StatChip(label: 'مكافأة', value: '+${game.levelCoinsEarned}'),
              _StatChip(label: 'القتلى', value: '${game.levelKills}'),
              _StatChip(label: 'أعلى كومبو', value: 'x${game.maxComboThisLevel}'),
              _StatChip(label: 'الوقت', value: '${secs}ث'),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _GoldButton(
                label: 'المرحلة التالية',
                haptics: game.hapticsEnabled,
                onTap: game.nextLevel,
              ),
              _GoldButton(
                label: 'لوحة البطل',
                primary: false,
                iconAsset: 'assets/images/eq_armor_paladin.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openCharacter(returnTo: GamePhase.levelClear),
              ),
              _GoldButton(
                label: 'متجر التطوير',
                primary: false,
                iconAsset: 'assets/images/ui_icon_sword.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openShop(returnTo: GamePhase.levelClear),
              ),
              _GoldButton(
                label: 'إعادة المرحلة',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.retryLevel,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GameOverOverlay extends StatelessWidget {
  const _GameOverOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return _OverlayCard(
      bannerTitle: 'سقطت في الأطلال',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 5,
            alignment: WrapAlignment.center,
            children: [
              _StatChip(
                label: 'العملات',
                value: '${game.score}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
              _StatChip(label: 'القتلى', value: '${game.levelKills}'),
            ],
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              if (game.hasActiveCheckpoint)
                _GoldButton(
                  label: 'العودة لنقطة الحفظ',
                  haptics: game.hapticsEnabled,
                  onTap: game.retryFromCheckpoint,
                ),
              _GoldButton(
                label: 'حاول مجدداً',
                primary: !game.hasActiveCheckpoint,
                haptics: game.hapticsEnabled,
                onTap: game.retryLevel,
              ),
              _GoldButton(
                label: 'القائمة',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.goToTitle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _VictoryOverlay extends StatelessWidget {
  const _VictoryOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final secs = game.levelTime.round();
    return _OverlayCard(
      bannerTitle: 'انتصار عظيم!',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/images/trophy.png', width: 62, height: 62),
          _StarsRow(stars: game.lastLevelStars, size: 28),
          const SizedBox(height: 4),
          Text(
            'لقد هزمت زعيم المرحلة ${game.stageNumber}!',
            textDirection: TextDirection.rtl,
            style: const TextStyle(color: Color(0xFFEAE2C9), fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _StatChip(label: 'مجموع العملات', value: '${game.score}'),
              _StatChip(
                label: 'الرصيد',
                value: '${game.bankCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
              _StatChip(label: 'أعلى رقم', value: '${game.bestScore}'),
              _StatChip(label: 'أعلى كومبو', value: 'x${game.maxComboThisLevel}'),
              _StatChip(label: 'الوقت', value: '${secs}ث'),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _GoldButton(
                label: 'واصل المغامرة ∞',
                haptics: game.hapticsEnabled,
                onTap: game.nextLevel,
              ),
              _GoldButton(
                label: 'لوحة البطل',
                primary: false,
                iconAsset: 'assets/images/eq_armor_paladin.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openCharacter(returnTo: GamePhase.victory),
              ),
              _GoldButton(
                label: 'متجر التطوير',
                primary: false,
                iconAsset: 'assets/images/ui_icon_sword.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openShop(returnTo: GamePhase.victory),
              ),
              _GoldButton(
                label: 'القائمة',
                primary: false,
                haptics: game.hapticsEnabled,
                onTap: game.goToTitle,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _GearSlotCard extends StatelessWidget {
  const _GearSlotCard({
    required this.slotLabel,
    required this.item,
    required this.onTap,
  });
  final String slotLabel;
  final GearItem? item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor =
        item != null ? item!.rarityColor : const Color(0x44EAE2C9);
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 58,
            height: 58,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              image: const DecorationImage(
                image: AssetImage('assets/images/ui_slot_frame.png'),
                fit: BoxFit.fill,
              ),
              borderRadius: BorderRadius.circular(10),
              boxShadow: item != null
                  ? [
                      BoxShadow(
                        color: borderColor.withValues(alpha: 0.45),
                        blurRadius: 10,
                        spreadRadius: 1,
                      ),
                    ]
                  : null,
            ),
            child: item != null
                ? Image.asset(item!.iconAsset, fit: BoxFit.contain)
                : const Center(
                    child: Icon(
                      Icons.add_rounded,
                      color: Color(0x55EAE2C9),
                      size: 20,
                    ),
                  ),
          ),
          const SizedBox(height: 2),
          Text(
            slotLabel,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: item != null
                  ? item!.rarityColor
                  : const Color(0x99EAE2C9),
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatTile extends StatelessWidget {
  const _MiniStatTile({
    required this.label,
    required this.value,
    required this.color,
  });
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xBB10141C),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.45)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 13.5,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: Color(0xCCEAE2C9),
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

class _CharacterOverlay extends StatelessWidget {
  const _CharacterOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final xpPct = (game.heroXp / game.xpToNextLevel).clamp(0.0, 1.0);
    final totalHp = (4 + (game.vitalityLevel - 1) + game.gearHpBonus);
    final totalSt = (100 + (game.staminaLevel - 1) * 25 + game.gearStaminaBonus.round());
    final totalSpd = (152 + (game.agilityLevel - 1) * 18 + game.gearSpeedBonus.round());
    final totalMag =
        ((game.magnetLevel == 1 ? 0 : (game.magnetLevel == 2 ? 48 : 88)) +
            game.gearMagnetBonus.round());
    final cdrPct = (game.gearDashCdReduction * 100).round();

    return _OverlayCard(
      maxWidth: 680,
      bannerTitle: 'لوحة البطل والمعدات',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _StatChip(
                label: 'الرصيد',
                value: '${game.bankCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
              const SizedBox(width: 8),
              _StatChip(
                label: 'المستوى',
                value: '${game.heroLevel}',
                iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Top Split: Hero Portrait + 4 Equipped Slots | Stats Grid
          LayoutBuilder(
            builder: (context, constraints) {
              return Wrap(
                spacing: 12,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // Portrait & XP Card
                  Container(
                    width: 248,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xBB10141C),
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: const Color(0x88EAB24E),
                        width: 1.4,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Stack(
                          alignment: Alignment.topRight,
                          children: [
                            Image.asset(
                              'assets/images/hero_portrait_rpg.png',
                              height: 132,
                              fit: BoxFit.contain,
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xEEFAD158),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                'Lv.${game.heroLevel}',
                                style: const TextStyle(
                                  color: Color(0xFF281607),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '${game.heroXp}/${game.xpToNextLevel} XP',
                              style: const TextStyle(
                                color: Color(0xBBEAE2C9),
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const Text(
                              'مستكشف الأطلال',
                              textDirection: TextDirection.rtl,
                              style: TextStyle(
                                color: Color(0xFFFFF6CC),
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 3),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(5),
                          child: LinearProgressIndicator(
                            value: xpPct,
                            minHeight: 7,
                            backgroundColor: const Color(0x44EAE2C9),
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              Color(0xFFFAD158),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 4 Equipped Slots + Live Stats
                  SizedBox(
                    width: 340,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                          children: [
                            _GearSlotCard(
                              slotLabel: 'سلاح',
                              item: findGearById(
                                game.equippedGear[GearSlot.weapon],
                              ),
                              onTap: null,
                            ),
                            _GearSlotCard(
                              slotLabel: 'درع',
                              item: findGearById(
                                game.equippedGear[GearSlot.armor],
                              ),
                              onTap: () => game.unequipSlot(GearSlot.armor),
                            ),
                            _GearSlotCard(
                              slotLabel: 'حذاء',
                              item: findGearById(
                                game.equippedGear[GearSlot.boots],
                              ),
                              onTap: () => game.unequipSlot(GearSlot.boots),
                            ),
                            _GearSlotCard(
                              slotLabel: 'تعويذة',
                              item: findGearById(
                                game.equippedGear[GearSlot.relic],
                              ),
                              onTap: () => game.unequipSlot(GearSlot.relic),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            _MiniStatTile(
                              label: 'الهجوم',
                              value: '${game.totalAttackPower}',
                              color: const Color(0xFFFAD158),
                            ),
                            _MiniStatTile(
                              label: 'القلوب',
                              value: '$totalHp',
                              color: const Color(0xFFFF6B6B),
                            ),
                            _MiniStatTile(
                              label: 'الطاقة',
                              value: '$totalSt',
                              color: const Color(0xFF4EC2F5),
                            ),
                            _MiniStatTile(
                              label: 'السرعة',
                              value: '$totalSpd',
                              color: const Color(0xFF6BE5A0),
                            ),
                            _MiniStatTile(
                              label: 'الجذب',
                              value: '$totalMag',
                              color: const Color(0xFFD5A6FF),
                            ),
                            _MiniStatTile(
                              label: 'سرعة اندفاع',
                              value: '$cdrPct%',
                              color: const Color(0xFF90E8E7),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          const Align(
            alignment: Alignment.centerRight,
            child: Text(
              'مخزون المعدات والأسلحة',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: Color(0xFFFAD158),
                fontSize: 13.5,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 6),
          // 8-Item Equipment Armory List
          Wrap(
            spacing: 8,
            runSpacing: 7,
            alignment: WrapAlignment.center,
            children: kAllGearItems.map((item) {
              final owned = game.ownedGearIds.contains(item.id);
              final equipped = game.equippedGear[item.slot] == item.id;
              final canAfford = game.bankCoins >= item.cost;

              return Container(
                width: 294,
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color: equipped
                      ? const Color(0xCC2A281A)
                      : const Color(0xBB12161E),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: equipped
                        ? item.rarityColor
                        : item.rarityColor.withValues(alpha: 0.4),
                    width: equipped ? 1.8 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    _GoldButton(
                      label: equipped
                          ? 'مُرتدى'
                          : (owned ? 'ارتداء' : '${item.cost}'),
                      iconAsset: (equipped || owned)
                          ? null
                          : 'assets/images/ui_icon_coin.png',
                      primary: equipped
                          ? false
                          : (owned ? true : canAfford),
                      enabled: !equipped && (owned || canAfford),
                      haptics: game.hapticsEnabled,
                      onTap: () {
                        if (owned) {
                          game.equipGear(item.id);
                        } else {
                          game.buyGear(item.id);
                        }
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            item.name,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: item.rarityColor,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${item.slotLabel} • ${item.rarityLabel}',
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: Color(0x99EAE2C9),
                              fontSize: 10,
                            ),
                          ),
                          Text(
                            item.statsSummary,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: Color(0xFFFFF6CC),
                              fontSize: 10.2,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      width: 44,
                      height: 44,
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        image: DecorationImage(
                          image: AssetImage('assets/images/ui_slot_frame.png'),
                          fit: BoxFit.fill,
                        ),
                      ),
                      child: Image.asset(item.iconAsset, fit: BoxFit.contain),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
          _GoldButton(
            label: 'رجوع',
            primary: false,
            haptics: game.hapticsEnabled,
            onTap: game.closeSubOverlay,
          ),
        ],
      ),
    );
  }
}
