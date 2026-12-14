import 'package:cello_practice/core/audio/latency_calibration.dart';
import 'package:cello_practice/ui/latency_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final size in [const Size(320, 568), const Size(568, 320)]) {
    testWidgets('delay preview is local until applied at $size', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      tester.platformDispatcher.textScaleFactorTestValue = 1.35;
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final prefs = LatencySettings.instance;
      await prefs.apply(ListeningRoute.speaker, 0);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const LatencyScreen(),
                  ),
                ),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );
      Future<void> choose(Finder f) async {
        await tester.ensureVisible(f);
        await tester.pumpAndSettle();
        await tester.tap(f);
        await tester.pumpAndSettle();
      }

      await choose(find.text('Open'));
      await choose(find.text('蓝牙耳机'));
      final slider = find.byType(Slider);
      await tester.ensureVisible(slider);
      await tester.pumpAndSettle();
      await tester.tapAt(tester.getCenter(slider));
      await tester.pumpAndSettle();
      expect(prefs.active, ListeningRoute.speaker);
      expect(prefs.delayMs, 0);
      expect(find.text('保存并应用 · 225 毫秒'), findsOneWidget);
      await tester.dragUntilVisible(
        find.text('跟拍估算'),
        find.byType(ListView),
        const Offset(0, -80),
      );
      await tester.pumpAndSettle();
      expect(find.text('测量外放延迟'), findsNothing);
      await choose(find.text('保存并应用 · 225 毫秒'));
      expect(prefs.active, ListeningRoute.bluetooth);
      expect(prefs.delayMs, 225);
      await choose(find.text('Open'));
      await choose(find.text('恢复为零'));
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(prefs.delayMs, 225);
      expect(tester.takeException(), isNull);
      await prefs.apply(ListeningRoute.bluetooth, 0);
      await prefs.apply(ListeningRoute.speaker, 0);
    });
  }
}
