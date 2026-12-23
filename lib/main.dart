import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:video_player/video_player.dart';

import 'game.dart';
import 'models.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();
  final game = RuinsGame();
  runApp(SunlitRuinsApp(game: game));
}

// Unified modern dark-obsidian & antique-gold RPG palette
class _UiTheme {
  static const Color gold = Color(0xFFF5C85B);
  static const Color goldSoft = Color(0xFFEAB24E);
  static const Color cream = Color(0xFFFFF7E0);
  static const Color muted = Color(0xFFB5B0A2);
  static const Color obsidian = Color(0xFF0C1018);
  static const Color panel = Color(0xE8131924);
  static const Color card = Color(0xCC1B2230);
  static const Color cardActive = Color(0xDD272419);
  static const Color line = Color(0x44EAB24E);
  static const Color lineStrong = Color(0xBBFAD158);
  static const Color cyan = Color(0xFF4EC2F5);
  static const Color red = Color(0xFFE9534F);
  static const Color green = Color(0xFF6BE5A0);
}

class SunlitRuinsApp extends StatefulWidget {
  const SunlitRuinsApp({super.key, required this.game});
  final RuinsGame game;

  @override
  State<SunlitRuinsApp> createState() => _SunlitRuinsAppState();
}

class _SunlitRuinsAppState extends State<SunlitRuinsApp> with WidgetsBindingObserver {
  bool _showIntro = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      widget.game.saveProgress();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.game.saveProgress();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'أطلال الشروق — Sunlit Ruins',
      theme: ThemeData.dark(useMaterial3: true).copyWith(
        scaffoldBackgroundColor: _UiTheme.obsidian,
      ),
      home: Scaffold(
        backgroundColor: _UiTheme.obsidian,
        body: Stack(
          children: [
            GameWidget(
              game: game,
              loadingBuilder: (_) => const Center(
                child: CircularProgressIndicator(color: _UiTheme.gold),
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
                          _PlayingHud(game: game),
                        if (phase == GamePhase.title) _TitleScreen(game: game),
                        if (phase == GamePhase.paused)
                          _PauseModal(game: game),
                        if (phase == GamePhase.shop) _ShopModal(game: game),
                        if (phase == GamePhase.character)
                          _CharacterModal(game: game),
                        if (phase == GamePhase.achievements)
                          _AchievementsModal(game: game),
                        if (phase == GamePhase.levelClear)
                          _ResultModal(game: game, isVictory: false),
                        if (phase == GamePhase.victory)
                          _ResultModal(game: game, isVictory: true),
                        if (phase == GamePhase.rewardChoice)
                          _RunRewardModal(game: game),
                        if (phase == GamePhase.gameOver)
                          _GameOverModal(game: game),
                      ],
                    );
                  },
                );
              },
            ),
            if (_showIntro)
              _CinematicIntroOverlay(
                onFinished: () {
                  if (mounted) {
                    setState(() => _showIntro = false);
                  }
                },
              ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// IN-GAME HUD & TOUCH CONTROLS
// ============================================================================

class _PlayingHud extends StatelessWidget {
  const _PlayingHud({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          // Sleek translucent top-right control capsule
          Positioned(
            top: 8,
            right: 12,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xA810151F),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _UiTheme.line, width: 1.1),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x33F5C85B),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Lv.${game.heroLevel}',
                      style: const TextStyle(
                        color: _UiTheme.gold,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                    decoration: BoxDecoration(
                      color: const Color(0x33E9534F),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0x66E9534F)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.lock_clock_rounded, color: _UiTheme.gold, size: 13),
                        const SizedBox(width: 4),
                        Text(
                          '${game.runCoins}',
                          style: const TextStyle(
                            color: _UiTheme.gold,
                            fontSize: 11,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 4),
                  _HudIconBtn(
                    icon: Icons.shield_outlined,
                    tooltip: 'البطل',
                    onTap: () => game.openCharacter(returnTo: GamePhase.paused),
                  ),
                  _HudIconBtn(
                    icon: Icons.pause_rounded,
                    tooltip: 'إيقاف',
                    onTap: () {
                      if (game.hapticsEnabled) {
                        HapticFeedback.selectionClick();
                      }
                      game.togglePause();
                    },
                  ),
                ],
              ),
            ),
          ),
          // Left Analog Joystick
          Positioned(
            left: 12,
            bottom: 10,
            child: _VirtualJoystick(
              game: game,
              baseSize: game.joystickSize,
              opacity: game.controlsOpacity,
            ),
          ),
          // Right Ergonomic Action Cluster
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
                      glowColor: _UiTheme.gold,
                    ),
                  ),
                  Positioned(
                    right: 4,
                    bottom: 2,
                    child: _ActionButton(
                      game: game,
                      action: 'attack',
                      asset: 'assets/images/btn_attack.png',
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
    );
  }
}

class _HudIconBtn extends StatelessWidget {
  const _HudIconBtn({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, color: _UiTheme.cream, size: 19),
          ),
        ),
      ),
    );
  }
}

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
      final norm =
          ((nx.abs() - _deadzone) / (0.78 - _deadzone)).clamp(0.0, 1.0);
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
                child: Image.asset(
                  'assets/images/joystick_knob.png',
                  width: knobSize,
                  height: knobSize,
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
                        color: widget.glowColor.withValues(alpha: 0.7),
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

// ============================================================================
// SHARED MODERN RPG COMPONENTS
// ============================================================================

class _ResourcePill extends StatelessWidget {
  const _ResourcePill({
    required this.value,
    this.iconAsset,
    this.iconData,
    this.accent = _UiTheme.gold,
  });
  final String value;
  final String? iconAsset;
  final IconData? iconData;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xBB0D121B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: accent.withValues(alpha: 0.45), width: 1.1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconAsset != null) ...[
            Image.asset(iconAsset!, width: 16, height: 16),
            const SizedBox(width: 5),
          ] else if (iconData != null) ...[
            Icon(iconData, color: accent, size: 15),
            const SizedBox(width: 5),
          ],
          Text(
            value,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: _UiTheme.cream,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _StarsRow extends StatelessWidget {
  const _StarsRow({required this.stars, this.size = 16});
  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(3, (i) {
        return Icon(
          i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
          color: i < stars ? _UiTheme.gold : const Color(0x44EAE2C9),
          size: size,
        );
      }),
    );
  }
}

class _RpgButton extends StatefulWidget {
  const _RpgButton({
    required this.label,
    required this.onTap,
    this.primary = true,
    this.enabled = true,
    this.haptics = true,
    this.icon,
    this.iconAsset,
    this.compact = false,
  });
  final String label;
  final VoidCallback onTap;
  final bool primary;
  final bool enabled;
  final bool haptics;
  final IconData? icon;
  final String? iconAsset;
  final bool compact;

  @override
  State<_RpgButton> createState() => _RpgButtonState();
}

class _RpgButtonState extends State<_RpgButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final activeGold = widget.primary && widget.enabled;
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
        scale: _pressed ? 0.95 : 1.0,
        duration: const Duration(milliseconds: 65),
        child: Opacity(
          opacity: widget.enabled ? 1.0 : 0.45,
          child: Container(
            padding: EdgeInsets.symmetric(
              horizontal: widget.compact ? 14 : 20,
              vertical: widget.compact ? 8 : 11,
            ),
            decoration: BoxDecoration(
              gradient: activeGold
                  ? const LinearGradient(
                      colors: [Color(0xFFFAD874), Color(0xFFD99A2E)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    )
                  : const LinearGradient(
                      colors: [Color(0xFF232C3D), Color(0xFF171D28)],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: activeGold
                    ? const Color(0xFFFFEAB0)
                    : _UiTheme.line,
                width: activeGold ? 1.4 : 1.1,
              ),
              boxShadow: activeGold && !_pressed
                  ? const [
                      BoxShadow(
                        color: Color(0x44FAD158),
                        blurRadius: 14,
                        offset: Offset(0, 4),
                      ),
                    ]
                  : const [
                      BoxShadow(
                        color: Color(0x55000000),
                        blurRadius: 6,
                        offset: Offset(0, 2),
                      ),
                    ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.iconAsset != null) ...[
                  Image.asset(widget.iconAsset!, width: 17, height: 17),
                  const SizedBox(width: 6),
                ] else if (widget.icon != null) ...[
                  Icon(
                    widget.icon,
                    size: 16,
                    color: activeGold
                        ? const Color(0xFF241505)
                        : _UiTheme.gold,
                  ),
                  const SizedBox(width: 6),
                ],
                Text(
                  widget.label,
                  textDirection: TextDirection.rtl,
                  style: TextStyle(
                    fontSize: widget.compact ? 12 : 13.5,
                    fontWeight: FontWeight.w800,
                    color: activeGold
                        ? const Color(0xFF241505)
                        : _UiTheme.cream,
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

/// Full-bleed dark-glass modal shell with fixed header bar and scrollable body.
class _GlassModal extends StatelessWidget {
  const _GlassModal({
    required this.title,
    required this.body,
    required this.onBack,
    this.trailing,
    this.maxWidth = 760,
  });
  final String title;
  final Widget body;
  final VoidCallback onBack;
  final Widget? trailing;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return BackdropFilter(
      filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
      child: Container(
        color: const Color(0x99070A10),
        alignment: Alignment.center,
        child: SafeArea(
          child: Container(
            constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: 420),
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: _UiTheme.panel,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _UiTheme.line, width: 1.4),
              boxShadow: const [
                BoxShadow(
                  color: Color(0xAA000000),
                  blurRadius: 30,
                  offset: Offset(0, 12),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Fixed Top Header Bar
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0x660B0F17),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(17),
                    ),
                    border: Border(
                      bottom: BorderSide(color: _UiTheme.line, width: 1),
                    ),
                  ),
                  child: Row(
                    children: [
                      Material(
                        color: const Color(0x22FFFFFF),
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: onBack,
                          child: const Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.arrow_back_rounded,
                                  color: _UiTheme.cream,
                                  size: 16,
                                ),
                                SizedBox(width: 4),
                                Text(
                                  'رجوع',
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    color: _UiTheme.cream,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      if (trailing != null) trailing!,
                      const Spacer(),
                      Text(
                        title,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: _UiTheme.gold,
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                // Scrollable Content Area
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(14),
                    child: body,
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

// ============================================================================
// MODERN FULL-BLEED TITLE SCREEN (Shows Live World + Clean Dock)
// ============================================================================

class _TitleScreen extends StatefulWidget {
  const _TitleScreen({required this.game});
  final RuinsGame game;

  @override
  State<_TitleScreen> createState() => _TitleScreenState();
}

class _TitleScreenState extends State<_TitleScreen> {
  bool _showStages = false;

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final labels = ['أطلال الشروق', 'الغابة', 'الأسوار', 'حلبة الزعيم'];

    return Stack(
      children: [
        // Cinematic gradient vignette letting the live game world shine through!
        Positioned.fill(
          child: IgnorePointer(
            child: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Color(0xD80A0E16),
                    Color(0x880A0E16),
                    Color(0x280A0E16),
                  ],
                ),
              ),
            ),
          ),
        ),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Top Bar: Player Coins, Level & Quick Stats
                Row(
                  children: [
                    _ResourcePill(
                      value: 'Lv.${game.heroLevel}',
                      iconData: Icons.shield_rounded,
                      accent: _UiTheme.gold,
                    ),
                    const SizedBox(width: 8),
                    _ResourcePill(
                      value: '${game.bankCoins}',
                      iconAsset: 'assets/images/ui_icon_coin.png',
                      accent: _UiTheme.gold,
                    ),
                    const SizedBox(width: 8),
                    _ResourcePill(
                      value: '${game.unlockedAchievements.length}/6',
                      iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
                      accent: _UiTheme.cyan,
                    ),
                    const Spacer(),
                    if (game.bestScore > 0)
                      _ResourcePill(
                        value: 'أعلى رقم: ${game.bestScore}',
                        iconData: Icons.emoji_events_rounded,
                        accent: _UiTheme.muted,
                      ),
                  ],
                ),
                const Spacer(),
                // Main Hero Title & Primary CTAs (Left/Start anchored)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    // Right visual: subtle hero portrait standing proud on the open canvas
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset(
                                'assets/images/emblem.png',
                                width: 52,
                                height: 52,
                              ),
                              const SizedBox(width: 10),
                              const Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'أطلال الشروق',
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      fontSize: 34,
                                      height: 1.05,
                                      fontWeight: FontWeight.w900,
                                      color: _UiTheme.gold,
                                      shadows: [
                                        Shadow(
                                          color: Color(0xAA000000),
                                          blurRadius: 16,
                                          offset: Offset(0, 4),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    'SUNLIT RUINS • ACTION RPG',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      letterSpacing: 2.6,
                                      fontWeight: FontWeight.w600,
                                      color: _UiTheme.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              _RpgButton(
                                label: 'ابدأ المغامرة',
                                icon: Icons.play_arrow_rounded,
                                haptics: game.hapticsEnabled,
                                onTap: () => game.startNewGame(levelIndex: 0),
                              ),
                              _RpgButton(
                                label: 'عالم عشوائي ∞',
                                primary: false,
                                icon: Icons.all_inclusive_rounded,
                                haptics: game.hapticsEnabled,
                                onTap: () => game.startNewGame(
                                  levelIndex: 0,
                                  customSeed:
                                      DateTime.now().millisecondsSinceEpoch %
                                          99999,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 3,
                      child: Align(
                        alignment: Alignment.bottomRight,
                        child: Opacity(
                          opacity: 0.94,
                          child: Image.asset(
                            'assets/images/hero_portrait_rpg.png',
                            height: 195,
                            fit: BoxFit.contain,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                // Clean Bottom Navigation Dock
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xCC0D121B),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _UiTheme.line, width: 1.1),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      _DockItem(
                        label: 'البطل والمعدات',
                        iconAsset: 'assets/images/eq_armor_paladin.png',
                        onTap: () =>
                            game.openCharacter(returnTo: GamePhase.title),
                      ),
                      _DockItem(
                        label: 'متجر التطوير',
                        iconAsset: 'assets/images/ui_icon_sword.png',
                        onTap: () => game.openShop(returnTo: GamePhase.title),
                      ),
                      _DockItem(
                        label: 'المراحل',
                        iconData: Icons.map_rounded,
                        active: _showStages,
                        onTap: () =>
                            setState(() => _showStages = !_showStages),
                      ),
                      _DockItem(
                        label: 'الإنجازات',
                        iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
                        onTap: game.openAchievements,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        // Slide-out Clean Stage Select Modal
        if (_showStages)
          _GlassModal(
            title: 'اختيار المرحلة',
            maxWidth: 600,
            onBack: () => setState(() => _showStages = false),
            body: Wrap(
              spacing: 10,
              runSpacing: 10,
              alignment: WrapAlignment.center,
              children: List.generate(4, (i) {
                return GestureDetector(
                  onTap: () => game.startNewGame(levelIndex: i),
                  child: Container(
                    width: 126,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: _UiTheme.card,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _UiTheme.line, width: 1.3),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '${i + 1}',
                          style: const TextStyle(
                            color: _UiTheme.gold,
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          labels[i],
                          textDirection: TextDirection.rtl,
                          style: const TextStyle(
                            color: _UiTheme.cream,
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        _StarsRow(
                          stars: game.getStarsForStage(i + 1),
                          size: 16,
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
      ],
    );
  }
}

class _DockItem extends StatelessWidget {
  const _DockItem({
    required this.label,
    required this.onTap,
    this.iconAsset,
    this.iconData,
    this.active = false,
  });
  final String label;
  final VoidCallback onTap;
  final String? iconAsset;
  final IconData? iconData;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0x33F5C85B) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconAsset != null)
              Image.asset(iconAsset!, width: 22, height: 22)
            else if (iconData != null)
              Icon(iconData, color: _UiTheme.gold, size: 21),
            const SizedBox(width: 6),
            Text(
              label,
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: active ? _UiTheme.gold : _UiTheme.cream,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ============================================================================
// CHARACTER SHEET & EQUIPMENT MODAL
// ============================================================================

class _CharacterModal extends StatelessWidget {
  const _CharacterModal({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final xpPct = (game.heroXp / game.xpToNextLevel).clamp(0.0, 1.0);
    return _GlassModal(
      title: 'لوحة البطل والمعدات',
      maxWidth: 780,
      onBack: game.closeSubOverlay,
      trailing: _ResourcePill(
        value: '${game.bankCoins}',
        iconAsset: 'assets/images/ui_icon_coin.png',
      ),
      body: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Column: Portrait + Level/XP + 4 Equipped Slots
              Expanded(
                flex: 5,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _UiTheme.card,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _UiTheme.line),
                  ),
                  child: Column(
                    children: [
                      Image.asset(
                        'assets/images/hero_portrait_rpg.png',
                        height: 112,
                        fit: BoxFit.contain,
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '${game.heroXp}/${game.xpToNextLevel} XP',
                            style: const TextStyle(
                              color: _UiTheme.muted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'المستوى ${game.heroLevel}',
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: _UiTheme.gold,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: xpPct,
                          minHeight: 7,
                          backgroundColor: const Color(0x33FFFFFF),
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            _UiTheme.gold,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                        children: [
                          _EquipSlotTile(
                            label: 'سلاح',
                            item: findGearById(
                              game.equippedGear[GearSlot.weapon],
                            ),
                            onTap: null,
                          ),
                          _EquipSlotTile(
                            label: 'درع',
                            item: findGearById(
                              game.equippedGear[GearSlot.armor],
                            ),
                            onTap: () => game.unequipSlot(GearSlot.armor),
                          ),
                          _EquipSlotTile(
                            label: 'حذاء',
                            item: findGearById(
                              game.equippedGear[GearSlot.boots],
                            ),
                            onTap: () => game.unequipSlot(GearSlot.boots),
                          ),
                          _EquipSlotTile(
                            label: 'تعويذة',
                            item: findGearById(
                              game.equippedGear[GearSlot.relic],
                            ),
                            onTap: () => game.unequipSlot(GearSlot.relic),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              // Right Column: Live Computed Stats
              Expanded(
                flex: 4,
                child: Column(
                  children: [
                    _StatRowTile(
                      label: 'قوة الهجوم',
                      value: '${game.totalAttackPower}',
                      color: _UiTheme.gold,
                    ),
                    _StatRowTile(
                      label: 'القلوب القصوى',
                      value: '${game.totalMaxHp}',
                      color: _UiTheme.red,
                    ),
                    _StatRowTile(
                      label: 'الطاقة القصوى',
                      value: '${game.totalMaxStamina}',
                      color: _UiTheme.cyan,
                    ),
                    _StatRowTile(
                      label: 'سرعة الحركة',
                      value: '${game.totalMoveSpeed}',
                      color: _UiTheme.green,
                    ),
                    _StatRowTile(
                      label: 'مدى الجذب',
                      value: '${game.totalMagnetRange}',
                      color: const Color(0xFFD5A6FF),
                    ),
                    _StatRowTile(
                      label: 'انتظار الاندفاع',
                      value: '${game.totalDashCooldown.toStringAsFixed(2)}s',
                      color: const Color(0xFF90E8E7),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Align(
            alignment: Alignment.centerRight,
            child: Text(
              'المعدات والأسلحة المتاحة',
              textDirection: TextDirection.rtl,
              style: TextStyle(
                color: _UiTheme.gold,
                fontSize: 13.5,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: kAllGearItems.map((item) {
              final owned = game.ownedGearIds.contains(item.id);
              final equipped = game.equippedGear[item.slot] == item.id;
              final canAfford = game.bankCoins >= item.cost;
              return Container(
                width: 344,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: equipped ? _UiTheme.cardActive : _UiTheme.card,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: equipped
                        ? item.rarityColor
                        : item.rarityColor.withValues(alpha: 0.35),
                    width: equipped ? 1.6 : 1.0,
                  ),
                ),
                child: Row(
                  children: [
                    _RpgButton(
                      label: equipped
                          ? 'مُرتدى'
                          : (owned ? 'ارتداء' : '${item.cost}'),
                      iconAsset: (equipped || owned)
                          ? null
                          : 'assets/images/ui_icon_coin.png',
                      compact: true,
                      primary: !equipped && (owned || canAfford),
                      enabled: !equipped && (owned || canAfford),
                      haptics: game.hapticsEnabled,
                      onTap: () => owned
                          ? game.equipGear(item.id)
                          : game.buyGear(item.id),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            item.name,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              color: item.rarityColor,
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${item.slotLabel} • ${item.rarityLabel}',
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: _UiTheme.muted,
                              fontSize: 10.2,
                            ),
                          ),
                          Text(
                            item.statsSummary,
                            textDirection: TextDirection.rtl,
                            style: const TextStyle(
                              color: _UiTheme.cream,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Container(
                      width: 46,
                      height: 46,
                      padding: const EdgeInsets.all(5),
                      decoration: BoxDecoration(
                        color: const Color(0xAA0C1018),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: item.rarityColor.withValues(alpha: 0.55),
                        ),
                      ),
                      child: Image.asset(item.iconAsset, fit: BoxFit.contain),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _EquipSlotTile extends StatelessWidget {
  const _EquipSlotTile({
    required this.label,
    required this.item,
    required this.onTap,
  });
  final String label;
  final GearItem? item;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: const Color(0xCC0D121B),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: item != null
                    ? item!.rarityColor
                    : const Color(0x33EAE2C9),
                width: item != null ? 1.5 : 1.0,
              ),
            ),
            child: item != null
                ? Image.asset(item!.iconAsset, fit: BoxFit.contain)
                : const Icon(
                    Icons.add_rounded,
                    color: Color(0x44EAE2C9),
                    size: 18,
                  ),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: item != null ? item!.rarityColor : _UiTheme.muted,
              fontSize: 10,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatRowTile extends StatelessWidget {
  const _StatRowTile({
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
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: _UiTheme.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 14,
              fontWeight: FontWeight.w900,
            ),
          ),
          Text(
            label,
            textDirection: TextDirection.rtl,
            style: const TextStyle(
              color: _UiTheme.cream,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

// ============================================================================
// UPGRADE SHOP MODAL
// ============================================================================

class _ShopModal extends StatelessWidget {
  const _ShopModal({required this.game});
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
        desc: 'يزيد سرعة الجري ويختصر انتظار الاندفاع',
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

    return _GlassModal(
      title: 'متجر التطوير',
      maxWidth: 660,
      onBack: game.closeSubOverlay,
      trailing: _ResourcePill(
        value: '${game.bankCoins}',
        iconAsset: 'assets/images/ui_icon_coin.png',
      ),
      body: Column(
        children: items.map((it) {
          final isMax = it.level >= it.maxLevel;
          final canAfford = !isMax && game.bankCoins >= it.cost;
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: _UiTheme.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isMax ? _UiTheme.lineStrong : _UiTheme.line,
              ),
            ),
            child: Row(
              children: [
                _RpgButton(
                  label: isMax ? 'مكتمل' : '${it.cost}',
                  iconAsset: isMax ? null : 'assets/images/ui_icon_coin.png',
                  compact: true,
                  primary: canAfford,
                  enabled: canAfford,
                  haptics: game.hapticsEnabled,
                  onTap: () => game.buyUpgrade(it.id),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${it.title}  (${it.level}/${it.maxLevel})',
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: _UiTheme.cream,
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        it.desc,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: _UiTheme.muted,
                          fontSize: 11.2,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: List.generate(it.maxLevel, (p) {
                          return Container(
                            width: 24,
                            height: 5,
                            margin: const EdgeInsets.only(left: 4),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: p < it.level
                                  ? _UiTheme.gold
                                  : const Color(0x33FFFFFF),
                            ),
                          );
                        }),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Container(
                  width: 48,
                  height: 48,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: const Color(0xAA0C1018),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _UiTheme.line),
                  ),
                  child: Image.asset(it.iconAsset, fit: BoxFit.contain),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ============================================================================
// ACHIEVEMENTS MODAL
// ============================================================================

class _AchievementsModal extends StatelessWidget {
  const _AchievementsModal({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    const list = [
      (id: 'stage1', title: 'الخطوة الأولى', desc: 'أكمل المرحلة الأولى'),
      (id: 'slayer', title: 'صائد الوحوش', desc: 'اهزم 15 عدواً'),
      (id: 'combo', title: 'مقاتل متسلسل', desc: 'حقق كومبو x6'),
      (id: 'rich', title: 'جامع الكنوز', desc: 'اجمع 150 عملة إجمالية'),
      (id: 'boss', title: 'قاهر الزعيم', desc: 'اهزم زعيم الحلبة'),
      (id: 'upgrade', title: 'بداية التطوير', desc: 'اشترِ أول ترقية أو معدة'),
    ];
    final unlocked = game.unlockedAchievements;

    return _GlassModal(
      title: 'الإنجازات',
      maxWidth: 620,
      onBack: game.closeSubOverlay,
      trailing: _ResourcePill(
        value: '${unlocked.length}/6',
        iconAsset: 'assets/images/ui_icon_ach_unlocked.png',
      ),
      body: Wrap(
        spacing: 10,
        runSpacing: 10,
        alignment: WrapAlignment.center,
        children: list.map((a) {
          final done = unlocked.contains(a.id);
          return Container(
            width: 274,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: done ? _UiTheme.cardActive : _UiTheme.card,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: done ? _UiTheme.gold : _UiTheme.line,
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
                          color: done ? _UiTheme.cream : _UiTheme.muted,
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        a.desc,
                        textDirection: TextDirection.rtl,
                        style: const TextStyle(
                          color: _UiTheme.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                Image.asset(
                  done
                      ? 'assets/images/ui_icon_ach_unlocked.png'
                      : 'assets/images/ui_icon_ach_locked.png',
                  width: 36,
                  height: 36,
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ============================================================================
// PAUSE, LEVEL CLEAR, VICTORY & GAME OVER MODALS
// ============================================================================

class _PauseModal extends StatelessWidget {
  const _PauseModal({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return _GlassModal(
      title: 'إيقاف مؤقت',
      maxWidth: 520,
      onBack: game.togglePause,
      trailing: _ResourcePill(
        value: 'المرحلة ${game.stageNumber}',
        iconData: Icons.flag_rounded,
      ),
      body: Column(
        children: [
          if (game.runPerkStacks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                'تعزيزات الجولة: ${game.runPerkStacks.entries.map((e) => '${game.runRewardTitle(e.key)} ×${e.value}').join(' • ')}',
                textDirection: TextDirection.rtl,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: _UiTheme.gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          const Text(
            'مغادرة الجولة تنهيها وتفقدك العملات غير المؤمّنة.',
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(color: _UiTheme.red, fontSize: 11),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _RpgButton(
                label: 'الاهتزاز: ${game.hapticsEnabled ? "مفعّل" : "مغلق"}',
                primary: false,
                compact: true,
                haptics: game.hapticsEnabled,
                onTap: game.toggleHaptics,
              ),
              _RpgButton(
                label: 'رجّة الشاشة: ${game.reduceShake ? "مخفّضة" : "كاملة"}',
                primary: false,
                compact: true,
                haptics: game.hapticsEnabled,
                onTap: game.toggleReduceShake,
              ),
              _RpgButton(
                label: 'شفافية الأزرار: ${(game.controlsOpacity * 100).round()}%',
                primary: false,
                compact: true,
                haptics: game.hapticsEnabled,
                onTap: game.toggleControlsOpacity,
              ),
              _RpgButton(
                label: 'حجم العصا: ${game.joystickSize > 140 ? "كبير" : "مدمج"}',
                primary: false,
                compact: true,
                haptics: game.hapticsEnabled,
                onTap: game.toggleJoystickSize,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _RpgButton(
                label: 'متابعة اللعب',
                icon: Icons.play_arrow_rounded,
                haptics: game.hapticsEnabled,
                onTap: game.togglePause,
              ),
              _RpgButton(
                label: 'لوحة البطل',
                primary: false,
                iconAsset: 'assets/images/eq_armor_paladin.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openCharacter(returnTo: GamePhase.paused),
              ),
              _RpgButton(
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

class _ResultModal extends StatelessWidget {
  const _ResultModal({required this.game, required this.isVictory});
  final RuinsGame game;
  final bool isVictory;

  @override
  Widget build(BuildContext context) {
    final secs = game.levelTime.round();
    final returnPhase = isVictory ? GamePhase.victory : GamePhase.levelClear;
    return _GlassModal(
      title: isVictory
          ? 'انتصار عظيم!'
          : 'أكملت المرحلة ${game.stageNumber}',
      maxWidth: 540,
      onBack: game.goToTitle,
      body: Column(
        children: [
          if (isVictory)
            Image.asset('assets/images/trophy.png', width: 58, height: 58),
          _StarsRow(stars: game.lastLevelStars, size: 30),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _ResourcePill(
                value: 'الرصيد: ${game.bankCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
              ),
              _ResourcePill(
                value: 'مكافأة: +${game.levelCoinsEarned}',
                iconData: Icons.add_circle_outline_rounded,
                accent: _UiTheme.green,
              ),
              _ResourcePill(
                value: 'القتلى: ${game.levelKills}',
                iconData: Icons.flash_on_rounded,
                accent: _UiTheme.red,
              ),
              _ResourcePill(
                value: 'كومبو x${game.maxComboThisLevel}',
                iconData: Icons.bolt_rounded,
                accent: _UiTheme.cyan,
              ),
              _ResourcePill(
                value: '${secs}ث',
                iconData: Icons.timer_outlined,
                accent: _UiTheme.muted,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _RpgButton(
                label: 'اختر مكافأة الجولة',
                icon: Icons.card_giftcard_rounded,
                haptics: game.hapticsEnabled,
                onTap: game.openRewardChoice,
              ),
              _RpgButton(
                label: 'لوحة البطل',
                primary: false,
                iconAsset: 'assets/images/eq_armor_paladin.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openCharacter(returnTo: returnPhase),
              ),
              _RpgButton(
                label: 'المتجر',
                primary: false,
                iconAsset: 'assets/images/ui_icon_sword.png',
                haptics: game.hapticsEnabled,
                onTap: () => game.openShop(returnTo: returnPhase),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _RunRewardModal extends StatelessWidget {
  const _RunRewardModal({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return _GlassModal(
      title: 'اختر مكافأة للجولة',
      maxWidth: 680,
      onBack: game.closeRewardChoice,
      trailing: _ResourcePill(
        value: 'المرحلة ${game.stageNumber + 1}',
        iconData: Icons.flag_rounded,
      ),
      body: Column(
        children: [
          const Text(
            'اختر تعزيزاً واحداً. ستبقى قوته حتى تموت أو تنهي الجولة.',
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(color: _UiTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            alignment: WrapAlignment.center,
            children: game.pendingRunRewards.map((id) {
              return Container(
                width: 190,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _UiTheme.card,
                  borderRadius: BorderRadius.circular(13),
                  border: Border.all(color: _UiTheme.lineStrong),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.auto_awesome_rounded,
                      color: _UiTheme.gold,
                      size: 28,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      game.runRewardTitle(id),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _UiTheme.gold,
                        fontWeight: FontWeight.w900,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      game.runRewardDescription(id),
                      textDirection: TextDirection.rtl,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: _UiTheme.cream,
                        fontSize: 11,
                        height: 1.3,
                      ),
                    ),
                    const SizedBox(height: 12),
                    _RpgButton(
                      label: 'اختيار',
                      compact: true,
                      haptics: game.hapticsEnabled,
                      onTap: () => game.chooseRunReward(id),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _GameOverModal extends StatelessWidget {
  const _GameOverModal({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    return _GlassModal(
      title: 'سقطت في الأطلال',
      maxWidth: 460,
      onBack: game.goToTitle,
      body: Column(
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              _ResourcePill(
                value: 'وصلت إلى المرحلة: ${game.stageNumber}',
                iconData: Icons.flag_rounded,
              ),
              _ResourcePill(
                value: 'النقاط: ${game.score}',
                iconData: Icons.emoji_events_rounded,
              ),
              _ResourcePill(
                value: 'العملات المفقودة: ${game.runCoins}',
                iconAsset: 'assets/images/ui_icon_coin.png',
                accent: _UiTheme.red,
              ),
              _ResourcePill(
                value: 'قتلى الجولة: ${game.runKills}',
                iconData: Icons.flash_on_rounded,
                accent: _UiTheme.red,
              ),
            ],
          ),
          const SizedBox(height: 16),
          const Text(
            'انتهت الجولة. العملات غير المؤمّنة والمكافآت المؤقتة ضاعت.',
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.center,
            style: TextStyle(color: _UiTheme.muted, fontSize: 12),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            alignment: WrapAlignment.center,
            children: [
              _RpgButton(
                label: 'ابدأ جولة جديدة',
                haptics: game.hapticsEnabled,
                onTap: () => game.startNewGame(),
              ),
              _RpgButton(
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


// ============================================================================
// CINEMATIC LAUNCH INTRO (ShadowDev Motion Video / Fallback -> Sunlit Ruins)
// ============================================================================

class _IntroEmber {
  const _IntroEmber({
    required this.x,
    required this.y,
    required this.speed,
    required this.radius,
    required this.phase,
    required this.alpha,
  });

  final double x;
  final double y;
  final double speed;
  final double radius;
  final double phase;
  final double alpha;
}

class _CinematicIntroOverlay extends StatefulWidget {
  const _CinematicIntroOverlay({required this.onFinished});
  final VoidCallback onFinished;

  @override
  State<_CinematicIntroOverlay> createState() => _CinematicIntroOverlayState();
}

class _CinematicIntroOverlayState extends State<_CinematicIntroOverlay>
    with SingleTickerProviderStateMixin {
  static const int _totalMs = 5800;
  static const String _studioVideoAsset = 'assets/video/shadowdev_intro.mp4';

  late final AnimationController _ctrl;
  late final List<_IntroEmber> _embers;
  VideoPlayerController? _videoCtrl;

  bool _finishing = false;
  bool _videoActive = false;
  bool _videoDone = false;
  bool _ctrlStarted = false;
  double _skipFade = 1.0;

  @override
  void initState() {
    super.initState();
    final rng = math.Random(2026);
    _embers = List<_IntroEmber>.generate(
      42,
      (_) => _IntroEmber(
        x: rng.nextDouble(),
        y: rng.nextDouble(),
        speed: 0.08 + rng.nextDouble() * 0.22,
        radius: 1.2 + rng.nextDouble() * 2.6,
        phase: rng.nextDouble() * math.pi * 2,
        alpha: 0.25 + rng.nextDouble() * 0.65,
      ),
    );

    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _totalMs),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_finishing) {
          _finish();
        }
      });

    _tryInitStudioVideo();

    // Safety fallback if video init stalls or file is missing
    Future<void>.delayed(const Duration(milliseconds: 900), () {
      if (!mounted || _finishing || _videoActive || _videoDone || _ctrlStarted) {
        return;
      }
      _startProceduralIntro(from: 0.0);
    });
  }

  Future<void> _tryInitStudioVideo() async {
    VideoPlayerController? candidate;
    try {
      candidate = VideoPlayerController.asset(_studioVideoAsset);
      await candidate.initialize();
      if (!mounted || _finishing || _ctrlStarted) {
        await candidate.dispose();
        return;
      }
      _videoCtrl = candidate;
      _videoCtrl!.addListener(_onVideoTick);
      setState(() {
        _videoActive = true;
      });
      await _videoCtrl!.setVolume(1.0);
      await _videoCtrl!.play();
    } catch (_) {
      await candidate?.dispose();
      if (!mounted || _finishing || _ctrlStarted || _videoActive) return;
      _startProceduralIntro(from: 0.0);
    }
  }

  void _onVideoTick() {
    final vc = _videoCtrl;
    if (vc == null || _videoDone || _finishing) return;
    final val = vc.value;
    if (val.isInitialized &&
        val.duration > Duration.zero &&
        val.position >= val.duration - const Duration(milliseconds: 120)) {
      _videoDone = true;
      vc.removeListener(_onVideoTick);
      if (mounted) {
        setState(() {
          _videoActive = false;
        });
      }
      // Continue directly into Act 2 (Sunlit Ruins Motion Crest)
      _startProceduralIntro(from: 0.41);
    }
  }

  void _startProceduralIntro({required double from}) {
    if (_ctrlStarted || _finishing || !mounted) return;
    _ctrlStarted = true;
    _ctrl.forward(from: from);
  }

  @override
  void dispose() {
    _videoCtrl?.removeListener(_onVideoTick);
    _videoCtrl?.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  void _finish() {
    if (_finishing) return;
    _finishing = true;
    _videoCtrl?.pause();
    widget.onFinished();
  }

  void _skip() {
    if (_finishing) return;
    if (!_videoActive && _ctrl.value < 0.05) return;
    _videoCtrl?.pause();
    setState(() => _skipFade = 0.0);
    Future<void>.delayed(const Duration(milliseconds: 240), _finish);
  }

  double _seg(double t, double start, double end) {
    if (t <= start) return 0.0;
    if (t >= end) return 1.0;
    return (t - start) / (end - start);
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _skip,
      child: AnimatedOpacity(
        opacity: _skipFade,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOut,
        child: _videoActive && _videoCtrl != null && _videoCtrl!.value.isInitialized
            ? _buildVideoStage(_videoCtrl!)
            : _buildProceduralStage(),
      ),
    );
  }

  Widget _buildVideoStage(VideoPlayerController vc) {
    return Container(
      color: const Color(0xFF000000),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Center(
            child: AspectRatio(
              aspectRatio: vc.value.aspectRatio > 0 ? vc.value.aspectRatio : 16 / 9,
              child: VideoPlayer(vc),
            ),
          ),
          _buildSkipPill(),
        ],
      ),
    );
  }

  Widget _buildSkipPill() {
    return Positioned(
      right: 18,
      bottom: 14,
      child: SafeArea(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.42),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _UiTheme.gold.withValues(alpha: 0.38),
            ),
          ),
          child: const Text(
            'تخطي  ▸',
            textDirection: TextDirection.rtl,
            style: TextStyle(
              color: _UiTheme.cream,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildProceduralStage() {
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, _) {
        final t = _ctrl.value;

        // Act 1: ShadowDev Studio (0.00 -> 0.42) — skipped cleanly when video played
        final sIn = Curves.easeOutCubic.transform(_seg(t, 0.03, 0.16));
        final sOut = Curves.easeInCubic.transform(_seg(t, 0.34, 0.43));
        final sOpacity = _videoDone ? 0.0 : (sIn * (1.0 - sOut)).clamp(0.0, 1.0);
        final sScale = 0.86 + 0.14 * sIn + 0.04 * sOut;
        final sDriftY = (1.0 - sIn) * 18.0 - sOut * 10.0;
        final sSheen = _seg(t, 0.14, 0.30);

        // Transition horizon flare between Act 1 and Act 2
        final flashMid =
            math.sin(_seg(t, 0.38, 0.50) * math.pi).clamp(0.0, 1.0);

        // Act 2: Sunlit Ruins Crest Motion Reveal (0.42 -> 0.90)
        final rInRaw = _seg(t, 0.42, 0.58);
        final rIn = Curves.easeOutBack.transform(rInRaw);
        final rOpacity = (Curves.easeOut.transform(_seg(t, 0.42, 0.50)) *
                (1.0 - Curves.easeIn.transform(_seg(t, 0.88, 0.98))))
            .clamp(0.0, 1.0);
        final rScale = 1.24 - 0.24 * rIn;
        final rRing = Curves.easeOutCubic.transform(_seg(t, 0.43, 0.65));
        final rRingAlpha = ((1.0 - rRing) * 0.85 * rOpacity).clamp(0.0, 1.0);
        final rSheen = _seg(t, 0.60, 0.78);
        final rTitleIn = Curves.easeOutCubic.transform(_seg(t, 0.54, 0.68));
        final rRaySpin = t * math.pi * 0.45;

        // Global overlay fade out into live Title Screen
        final bgOpacity =
            (1.0 - Curves.easeInOut.transform(_seg(t, 0.87, 1.0)))
                .clamp(0.0, 1.0);

        return Opacity(
          opacity: bgOpacity,
          child: Container(
            color: const Color(0xFF04050A),
            child: Stack(
              fit: StackFit.expand,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.05),
                      radius: 0.95,
                      colors: [
                        Color.lerp(
                          const Color(0x38C79434),
                          const Color(0x55F5C85B),
                          _seg(t, 0.40, 0.55),
                        )!,
                        const Color(0x181A2233),
                        const Color(0xFF04050A),
                      ],
                      stops: const [0.0, 0.42, 1.0],
                    ),
                  ),
                ),

                RepaintBoundary(
                  child: CustomPaint(
                    painter: _IntroEmbersPainter(
                      embers: _embers,
                      progress: t,
                      intensity: 0.65 + 0.35 * _seg(t, 0.42, 0.55),
                    ),
                  ),
                ),

                if (t >= 0.40)
                  RepaintBoundary(
                    child: Opacity(
                      opacity: (rOpacity * 0.75).clamp(0.0, 1.0),
                      child: CustomPaint(
                        painter: _SunburstPainter(angle: rRaySpin),
                      ),
                    ),
                  ),

                if (rRingAlpha > 0.01)
                  Center(
                    child: Container(
                      width: 120 + rRing * 360,
                      height: 120 + rRing * 360,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: _UiTheme.gold.withValues(alpha: rRingAlpha),
                          width: 3.0 * (1.0 - rRing) + 0.6,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _UiTheme.gold
                                .withValues(alpha: rRingAlpha * 0.45),
                            blurRadius: 24,
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),

                if (sOpacity > 0.01)
                  Center(
                    child: Transform.translate(
                      offset: Offset(0, sDriftY),
                      child: Transform.scale(
                        scale: sScale,
                        child: Opacity(
                          opacity: sOpacity,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'PRESENTED BY',
                                style: TextStyle(
                                  color: _UiTheme.gold.withValues(alpha: 0.72),
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 4.5,
                                ),
                              ),
                              const SizedBox(height: 14),
                              _ShimmerMasked(
                                progress: sSheen,
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 215,
                                    maxWidth: 260,
                                  ),
                                  child: Image.asset(
                                    'assets/images/logo_shadowdev.png',
                                    fit: BoxFit.contain,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                if (rOpacity > 0.01)
                  Center(
                    child: Opacity(
                      opacity: rOpacity,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Transform.scale(
                            scale: rScale,
                            child: _ShimmerMasked(
                              progress: rSheen,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  maxHeight: 225,
                                  maxWidth: 320,
                                ),
                                child: Image.asset(
                                  'assets/images/logo_sunlit_ruins.png',
                                  fit: BoxFit.contain,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Transform.translate(
                            offset: Offset(0, (1.0 - rTitleIn) * 16.0),
                            child: Opacity(
                              opacity: rTitleIn,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text(
                                    'أطلال الشروق',
                                    textDirection: TextDirection.rtl,
                                    style: TextStyle(
                                      color: _UiTheme.cream,
                                      fontSize: 30,
                                      fontWeight: FontWeight.w900,
                                      height: 1.05,
                                      shadows: [
                                        Shadow(
                                          color: Color(0xCC000000),
                                          blurRadius: 12,
                                          offset: Offset(0, 3),
                                        ),
                                        Shadow(
                                          color: Color(0x99EAB24E),
                                          blurRadius: 22,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Container(
                                    width: 48 + 132 * rTitleIn,
                                    height: 1.8,
                                    decoration: const BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          _UiTheme.gold,
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'SUNLIT RUINS',
                                    style: TextStyle(
                                      color:
                                          _UiTheme.gold.withValues(alpha: 0.92),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      letterSpacing: 5.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                if (flashMid > 0.01)
                  IgnorePointer(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          radius: 0.55 + flashMid * 0.55,
                          colors: [
                            const Color(0xFFFFE59E)
                                .withValues(alpha: flashMid * 0.55),
                            _UiTheme.gold.withValues(alpha: flashMid * 0.25),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),

                if (t > 0.06 && t < 0.88) _buildSkipPill(),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ShimmerMasked extends StatelessWidget {
  const _ShimmerMasked({required this.progress, required this.child});
  final double progress;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (progress <= 0.0 || progress >= 1.0) return child;
    final pos = -0.6 + progress * 2.2;
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) {
        return LinearGradient(
          begin: Alignment(-1.2 + pos, -0.4),
          end: Alignment(-0.4 + pos, 0.4),
          colors: [
            Colors.transparent,
            const Color(0x66FFF4CC),
            const Color(0xAAFFE49C),
            const Color(0x66FFF4CC),
            Colors.transparent,
          ],
          stops: const [0.0, 0.35, 0.5, 0.65, 1.0],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}

class _IntroEmbersPainter extends CustomPainter {
  _IntroEmbersPainter({
    required this.embers,
    required this.progress,
    required this.intensity,
  });

  final List<_IntroEmber> embers;
  final double progress;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..style = PaintingStyle.fill;
    for (final e in embers) {
      final yNorm = (e.y - progress * (1.2 + e.speed * 2.6)) % 1.0;
      final xWobble = math.sin(progress * 8.0 + e.phase) * 0.018;
      final xNorm = (e.x + xWobble).clamp(0.0, 1.0);
      final twinkle = 0.55 + 0.45 * math.sin(progress * 18.0 + e.phase * 2.0);
      final a = (e.alpha * twinkle * intensity).clamp(0.0, 1.0);
      paint.color = const Color(0xFFF5C85B).withValues(alpha: a);
      canvas.drawCircle(
        Offset(xNorm * size.width, yNorm * size.height),
        e.radius,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _IntroEmbersPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.intensity != intensity;
}

class _SunburstPainter extends CustomPainter {
  _SunburstPainter({required this.angle});
  final double angle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.44);
    final radius = math.max(size.width, size.height) * 0.72;
    final rayPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0x36F5C85B),
          const Color(0x14EAB24E),
          Colors.transparent,
        ],
        stops: const [0.0, 0.45, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(angle);
    const rayCount = 14;
    const sweep = (math.pi * 2) / rayCount;
    for (int i = 0; i < rayCount; i++) {
      final a0 = i * sweep;
      final a1 = a0 + sweep * 0.36;
      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(math.cos(a0) * radius, math.sin(a0) * radius)
        ..lineTo(math.cos(a1) * radius, math.sin(a1) * radius)
        ..close();
      canvas.drawPath(path, rayPaint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SunburstPainter oldDelegate) =>
      oldDelegate.angle != angle;
}
