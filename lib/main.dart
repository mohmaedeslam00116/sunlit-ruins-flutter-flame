import 'package:flame/flame.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import 'game.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Flame.device.fullScreen();
  await Flame.device.setLandscape();
  final game = RuinsGame();
  runApp(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            GameWidget(
              game: game,
              loadingBuilder: (_) =>
                  const Center(child: CircularProgressIndicator()),
              errorBuilder: (_, e) => Center(
                child: Text(
                  'تعذر تحميل اللعبة: $e',
                  textDirection: TextDirection.rtl,
                  style: const TextStyle(color: Colors.white),
                ),
              ),
            ),
            Positioned(
              left: 16,
              bottom: 16,
              child: Row(
                children: [
                  Pad(game, 'left', 0),
                  Pad(game, 'right', 1),
                  Pad(game, 'down', 3),
                ],
              ),
            ),
            Positioned(
              right: 16,
              bottom: 16,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Pad(game, 'dash', 5),
                  Row(children: [Pad(game, 'jump', 2), Pad(game, 'attack', 4)]),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class Pad extends StatelessWidget {
  const Pad(this.game, this.action, this.icon, {super.key});
  final RuinsGame game;
  final String action;
  final int icon;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => game.press(action),
    onPointerUp: (_) => game.held.remove(action),
    onPointerCancel: (_) => game.held.remove(action),
    child: Padding(
      padding: const EdgeInsets.all(5),
      child: Opacity(
        opacity: .75,
        child: Image.asset('assets/images/btn_$icon.png', width: 68),
      ),
    ),
  );
}
