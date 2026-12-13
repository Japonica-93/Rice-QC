import 'dart:convert';
import 'dart:io';
import 'package:rice_qc/history.dart';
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

  final when = DateTime(2026, 12, 12, 8, 30);
  SampleLog markedRice() => SampleLog(SampleType.rice)
    ..mark(const Offset(0.2, 0.3), 'good')
    ..mark(const Offset(0.6, 0.7), 'broken');

  test('preserves 0.2 reports and rejects incomplete or simulated samples', () {
    final original = markedRice().report(when);
    final saved = SavedSample.parse(original, 'QC-123');
    expect(saved.code, 'QC-123');
    expect(saved.total, 2);
    expect(saved.percentage(saved.counts['good']!), '50.0');
    expect(() => SavedSample.parse(original.replaceFirst('total_marked=2', 'total_marked=8'), 'QC-123'), throwsFormatException);
    expect(() => SavedSample.parse('rICE qc result @ $when\ncounts={good: 4}', 'QC-123'), throwsFormatException);
    expect(() => SavedSample.parse(original.replaceFirst('0.20000', 'NaN'), 'QC-123'), throwsFormatException);
  });

  test('stores a unique sample once and leaves malformed files untouched', () async {
    final dir = await Directory.systemTemp.createTemp('rice_qc_test_');
    addTearDown(() => dir.delete(recursive: true));
    final broken = File('${dir.path}/rice_qc_9.txt');
    await broken.writeAsString('incomplete');
    await saveManual(dir, markedRice(), 'TAL6011201N', when);
    await expectLater(saveManual(dir, markedRice(), 'TAL6011201N', when.add(const Duration(minutes: 1))), throwsFormatException);
    await expectLater(saveManual(dir, markedRice(), '=1+1', when), throwsFormatException);
    await expectLater(saveManual(dir, SampleLog(SampleType.rice, simulated: true), 'QC-9', when), throwsStateError);
    final all = await LocalHistory.load(dir);
    expect(all.skipped, 1);
    expect(await broken.readAsString(), 'incomplete');
    expect(all.rows.single.code, 'TAL6011201N');
    expect(all.rows.single.counts, {'good': 1, 'broken': 1});
    expect(all.select('tal6', SampleType.rice).length, 1);
    expect(all.select('2026-12-12', SampleType.paddy), isEmpty);
  });

  test('CSV includes a UTF-8 BOM, one row per sample and numeric counts', () {
    final saved = SavedSample.parse(markedRice().report(when), 'QC-123');
    final bytes = csvBytes([saved]);
    expect(bytes.take(3).toList(), [239, 187, 191]);
    final lines = const LineSplitter().convert(utf8.decode(bytes));
    expect(lines.length, 2);
    expect(lines[0], startsWith('"Mã mẫu","Ngày giờ","Loại mẫu"'));
    expect(lines[1], contains('"Gạo","2","1","1"'));
    expect(lines[1], endsWith('"50.0"'));
    expect(lines[0].split(',').length, lines[1].split(',').length);
    expect(validCode('@BAD'), isFalse);
    expect(validCode('-BAD'), isFalse);
    expect(validCode('QC/A'), isFalse);
    expect(defaultCode(when), 'QC-20261212083000');
  });

  testWidgets('search and sample type control the export set', (tester) async {
    final rice = SavedSample.parse(markedRice().report(when), 'R-001');
    final paddy = SampleLog(SampleType.paddy)..mark(const Offset(0.3, 0.4), 'sprouted');
    final other = SavedSample.parse(paddy.report(when), 'P-002');
    await tester.pumpWidget(MaterialApp(home: HistoryPage(LocalHistory([rice, other], 0))));
    await tester.pumpAndSettle();
    expect(find.text('Xuất CSV (2 mẫu)'), findsOneWidget);
    await tester.tap(find.text('Lúa'));
    await tester.pumpAndSettle();
    expect(find.text('Xuất CSV (1 mẫu)'), findsOneWidget);
    expect(find.text('R-001'), findsNothing);
    await tester.enterText(find.byType(TextField), 'r-0');
    await tester.pumpAndSettle();
    expect(find.text('Không có mẫu phù hợp.'), findsOneWidget);
    expect(find.text('Xuất CSV (0 mẫu)'), findsOneWidget);
    expect(tester.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton)).onPressed, isNull);
    expect(tester.takeException(), isNull);
  });
}
