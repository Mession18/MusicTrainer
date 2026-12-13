import 'package:cello_practice/core/audio/audio_recorder_service.dart';
import 'package:cello_practice/main.dart';
import 'package:cello_practice/ui/practice_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Browsing lessons and switching modes never starts recording', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 800);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final input = AudioRecorderService();
    final events = <AudioServiceState>[];
    final subscription = input.stateStream.listen(events.add);
    addTearDown(subscription.cancel);

    await tester.pumpWidget(const CelloPracticeApp());
    await tester.pumpAndSettle();
    expect(find.text('今日练琴'), findsOneWidget);
    await tester.tap(find.text('开始第一课'));
    await tester.pumpAndSettle();
    expect(find.byType(PracticeScreen), findsOneWidget);
    expect(find.text('准备跟练'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '听示范'));
    await tester.pumpAndSettle();
    expect(find.text('播放'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, '逐音练'));
    await tester.pumpAndSettle();
    expect(find.textContaining('拉准后前进'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('今日练琴'), findsOneWidget);
    expect(input.state, AudioServiceState.stopped);
    expect(events, isEmpty);
  });
}
