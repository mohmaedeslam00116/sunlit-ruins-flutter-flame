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
                        if (phase == GamePhase.playing) ...[
                          // Top-right quick HUD controls
                          Positioned(
                            top: 10,
                            right: 12,
                            child: Row(
                              children: [
                                _MiniIconButton(
                                  icon: Icons.refresh_rounded,
                                  onTap: game.retryLevel,
                                ),
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () {
                                    if (game.hapticsEnabled) HapticFeedback.selectionClick();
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
                            left: 16,
                            bottom: 14,
                            child: _VirtualJoystick(
                              game: game,
                              baseSize: game.joystickSize,
                              opacity: game.controlsOpacity,
                            ),
                          ),
                          // Right ergonomic arcade action cluster
                          Positioned(
                            right: 16,
                            bottom: 12,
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
                        if (phase == GamePhase.title) _TitleOverlay(game: game),
                        if (phase == GamePhase.paused) _PauseOverlay(game: game),
                        if (phase == GamePhase.levelClear) _LevelClearOverlay(game: game),
                        if (phase == GamePhase.gameOver) _GameOverOverlay(game: game),
                        if (phase == GamePhase.victory) _VictoryOverlay(game: game),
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
  static const double _deadzone = 0.20;

  int? _pointerId;
  Offset _offset = Offset.zero;
  bool _up = false, _down = false, _left = false, _right = false;

  void _updateFromLocal(Offset local) {
    final maxR = widget.baseSize * 0.28;
    final center = Offset(widget.baseSize / 2, widget.baseSize / 2);
    var delta = local - center;
    final dist = delta.distance;
    if (dist > maxR) {
      delta = Offset(delta.dx / dist * maxR, delta.dy / dist * maxR);
    }

    final nx = delta.dx / maxR;
    final ny = delta.dy / maxR;
    final activeX = nx.abs() >= _deadzone ? nx : 0.0;
    final nextLeft = nx < -_deadzone;
    final nextRight = nx > _deadzone;
    final nextUp = ny < -0.42;
    final nextDown = ny > 0.42;

    widget.game.analogX = activeX != 0.0 ? activeX : null;
    _sync('left', _left, nextLeft);
    _sync('right', _right, nextRight);
    _sync('up', _up, nextUp);
    _sync('down', _down, nextDown);

    if (widget.game.hapticsEnabled &&
        (nextLeft != _left || nextRight != _right || nextUp != _up || nextDown != _down)) {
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
                        BoxShadow(color: Color(0x55FAD158), blurRadius: 16, spreadRadius: 1),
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
                duration: const Duration(milliseconds: 60),
                child: Container(
                  decoration: isActive
                      ? const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: [
                            BoxShadow(color: Color(0xAA3A8FCB), blurRadius: 14, spreadRadius: 2),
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
        duration: const Duration(milliseconds: 60),
        child: AnimatedOpacity(
          opacity: _pressed ? 1.0 : widget.game.controlsOpacity,
          duration: const Duration(milliseconds: 60),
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
            child: Image.asset(widget.asset, width: widget.size, height: widget.size),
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

class _OverlayCard extends StatelessWidget {
  const _OverlayCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: const Color(0x990D1017),
      alignment: Alignment.center,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 460),
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
        decoration: BoxDecoration(
          color: const Color(0xEE1E222B),
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFEAB24E), width: 2),
          boxShadow: const [
            BoxShadow(color: Colors.black54, blurRadius: 20, offset: Offset(0, 8)),
          ],
        ),
        child: child,
      ),
    );
  }
}

class _GoldButton extends StatelessWidget {
  const _GoldButton({required this.label, required this.onTap, this.primary = true});
  final String label;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    return ElevatedButton(
      onPressed: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: primary ? const Color(0xFFEAB24E) : const Color(0xFF394150),
        foregroundColor: primary ? const Color(0xFF1E222B) : Colors.white,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      child: Text(
        label,
        textDirection: TextDirection.rtl,
        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _TitleOverlay extends StatelessWidget {
  const _TitleOverlay({required this.game});
  final RuinsGame game;

  @override
  Widget build(BuildContext context) {
    final labels = ['أطلال الشروق', 'الأسوار', 'كهف البلورات', 'الزعيم'];
    return _OverlayCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/images/emblem.png', width: 76, height: 76),
          const SizedBox(height: 4),
          const Text(
            'أطلال الشروق',
            textDirection: TextDirection.rtl,
            style: TextStyle(
              fontSize: 27,
              fontWeight: FontWeight.bold,
              color: Color(0xFFFAD158),
            ),
          ),
          const Text(
            'SUNLIT RUINS',
            style: TextStyle(fontSize: 11.5, letterSpacing: 3, color: Color(0xFFEAE2C9)),
          ),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _GoldButton(label: 'ابدأ المغامرة', onTap: () => game.startNewGame(levelIndex: 0)),
              const SizedBox(width: 8),
              _GoldButton(
                label: 'عالم عشوائي ∞',
                primary: false,
                onTap: () => game.startNewGame(
                  levelIndex: 0,
                  customSeed: DateTime.now().millisecondsSinceEpoch % 99999,
                ),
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
                    onTap: () => game.startNewGame(levelIndex: i),
                  ),
                  _StarsRow(stars: game.levelStars[i], size: 14),
                ],
              );
            }),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'إيقاف مؤقت',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: Color(0xFFFAD158)),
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
                onTap: game.toggleHaptics,
              ),
              _GoldButton(
                label: 'شفافية الأزرار: ${(game.controlsOpacity * 100).round()}%',
                primary: false,
                onTap: game.toggleControlsOpacity,
              ),
              _GoldButton(
                label: 'حجم العصا: ${game.joystickSize > 140 ? "كبير" : "مدمج"}',
                primary: false,
                onTap: game.toggleJoystickSize,
              ),
            ],
          ),
          const SizedBox(height: 14),
          _GoldButton(label: 'متابعة اللعب', onTap: game.togglePause),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _GoldButton(label: 'إعادة المرحلة', primary: false, onTap: game.retryLevel),
              const SizedBox(width: 8),
              _GoldButton(label: 'القائمة', primary: false, onTap: game.goToTitle),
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
    return _OverlayCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StarsRow(stars: game.lastLevelStars, size: 34),
          const SizedBox(height: 6),
          Text(
            'أكملت المرحلة ${game.stageNumber}!',
            textDirection: TextDirection.rtl,
            style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFFFAD158)),
          ),
          const SizedBox(height: 8),
          Text(
            'العملات: ${game.score}  |  مكافأة المرحلة: +${game.levelCoinsEarned}',
            textDirection: TextDirection.rtl,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
          const SizedBox(height: 14),
          _GoldButton(label: 'المرحلة التالية', onTap: game.nextLevel),
          const SizedBox(height: 8),
          _GoldButton(label: 'إعادة المرحلة', primary: false, onTap: game.retryLevel),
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'سقطت في الأطلال!',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFFE94641)),
          ),
          const SizedBox(height: 8),
          Text(
            'العملات: ${game.score}',
            textDirection: TextDirection.rtl,
            style: const TextStyle(color: Colors.white, fontSize: 15),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _GoldButton(label: 'حاول مجدداً', onTap: game.retryLevel),
              const SizedBox(width: 8),
              _GoldButton(label: 'القائمة', primary: false, onTap: game.goToTitle),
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
    return _OverlayCard(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset('assets/images/trophy.png', width: 70, height: 70),
          _StarsRow(stars: game.lastLevelStars, size: 28),
          const SizedBox(height: 4),
          const Text(
            'انتصار عظيم!',
            textDirection: TextDirection.rtl,
            style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold, color: Color(0xFFFAD158)),
          ),
          const SizedBox(height: 4),
          const Text(
            'لقد هزمت زعيم الجوبلن وحررت قلعة الشروق',
            textDirection: TextDirection.rtl,
            style: TextStyle(color: Color(0xFFEAE2C9), fontSize: 13.5),
          ),
          const SizedBox(height: 8),
          Text(
            'مجموع العملات: ${game.score}  |  أعلى رقم: ${game.bestScore}',
            textDirection: TextDirection.rtl,
            style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 14),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _GoldButton(label: 'واصل المغامرة ∞', onTap: game.nextLevel),
              const SizedBox(width: 8),
              _GoldButton(label: 'القائمة', primary: false, onTap: game.goToTitle),
            ],
          ),
        ],
      ),
    );
  }
}
