import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sunlit_ruins/save_data.dart';
import 'package:sunlit_ruins/save_store.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  SaveData snapshot(int coins) => SaveData.fromMap({
        'bankCoins': coins,
        'highestStage': 3,
      });

  test('saves and restores the latest snapshot', () async {
    await SaveStore.save(snapshot(120));
    final restored = await SaveStore.load();
    expect(restored?.bankCoins, 120);
    expect(restored?.highestStage, 3);
  });

  test('falls back to the previous valid snapshot if primary is corrupted', () async {
    await SaveStore.save(snapshot(120));
    await SaveStore.save(snapshot(240));
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('sunlit_ruins.save.v1', '{broken-json');
    final restored = await SaveStore.load();
    expect(restored?.bankCoins, 120);
    expect(preferences.getString('sunlit_ruins.save.v1'),
        preferences.getString('sunlit_ruins.save.v1.bak'));
  });

  test('returns null when no valid snapshot exists', () async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString('sunlit_ruins.save.v1', 'invalid');
    await preferences.setString('sunlit_ruins.save.v1.bak', 'also-invalid');
    expect(await SaveStore.load(), isNull);
  });
  test('does not restore an older backup over a future-version primary', () async {
    final preferences = await SharedPreferences.getInstance();
    final older = snapshot(120).toJsonString();
    await preferences.setString('sunlit_ruins.save.v1.bak', older);
    const future = '{"version": 2, "bankCoins": 900}';
    await preferences.setString('sunlit_ruins.save.v1', future);

    expect(await SaveStore.load(), isNull);
    expect(preferences.getString('sunlit_ruins.save.v1'), future);
  });
}