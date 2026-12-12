import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rice_qc/main.dart';
import 'package:rice_qc/services/analyzer.dart';

void main() {
  test('counts marked grains and reports deterministic percentages', () {
    final log = SampleLog(SampleType.rice);
    for (final x in [0.2, 0.4, 0.6]) {
      log.mark(Offset(x, 0.5), 'good');
    }
    log.mark(const Offset(0.8, 0.5), 'broken');
    expect(log.total, 4);
    expect(log.counts, {'good': 3, 'broken': 1});
    expect(log.report(DateTime.utc(2026)), contains('broken,1,25.0%'));
    expect(log.report(DateTime.utc(2026)), contains('broken,0.80000,0.50000'));
    log.undo();
    expect(log.counts, {'good': 3});
    expect(log.percent(3), '100.0');
  });

  test('empty data and simulated data cannot be saved as observations', () {
    final log = SampleLog(SampleType.paddy);
    log.undo();
    expect(log.percent(0), '0.0');
    expect(() => log.report(DateTime.now()), throwsStateError);
    final demo = SampleLog(SampleType.paddy, simulated: true);
    demo.mark(const Offset(0.5, 0.5), 'good');
    demo.undo();
    expect(demo.total, 24);
    expect(demo.canSave, isFalse);
    expect(() => demo.report(DateTime.now()), throwsStateError);
  });

  test('keeps paddy separate from rice and rejects invalid points', () {
    final log = SampleLog(SampleType.paddy);
    log.mark(const Offset(0.5, 0.5), 'broken');
    log.mark(const Offset(-0.1, 0.5), 'good');
    log.mark(const Offset(0.1, double.nan), 'good');
    expect(log.total, 0);
    log.mark(const Offset(0.8, 0.2), 'sprouted');
    expect(log.counts, {'sprouted': 1});
    expect(log.report(DateTime.now()), contains('type=paddy'));
    expect(SampleLog(SampleType.rice).total, 0);
  });

  testWidgets('small screens start with no saved or simulated results', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const RiceQcApp());
    await tester.pumpAndSettle();
    expect(find.text('0 điểm'), findsOneWidget);
    expect(find.text('Mô phỏng'), findsNothing);
    expect(tester.widget<TextButton>(find.widgetWithText(TextButton, 'Lưu')).onPressed, isNull);
    await tester.tap(find.text('Lúa'));
    await tester.pumpAndSettle();
    expect(tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Lúa')).selected, isTrue);
    expect(find.text('0 điểm'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
