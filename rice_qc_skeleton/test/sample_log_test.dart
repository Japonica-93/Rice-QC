import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:rice_qc/services/grain_detector.dart';
import 'package:rice_qc/history.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:rice_qc/main.dart';
import 'package:rice_qc/services/analyzer.dart';

GrainFrame tray(List<(int, int, int, int, int)> grains, {int base = 18}) {
  const w = 256;
  const h = 160;
  final pixels = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final k = 4 * (y * w + x);
      final v = base + x ~/ 16;
      pixels[k] = pixels[k + 1] = v;
      pixels[k + 2] = v + 15;
      pixels[k + 3] = 255;
      for (final (cx, cy, rx, ry, light) in grains) {
        final dx = (x - cx) / rx;
        final dy = (y - cy) / ry;
        if (dx * dx + dy * dy <= 1) {
          pixels[k] = pixels[k + 1] = light;
          pixels[k + 2] = light - 30;
        }
      }
    }
  }
  return (width: w, height: h, rgba: pixels);
}

void main() {
  test('returns normalized centers, ignoring dust and partially cropped grains', () {
    final frame = tray([
      (38, 30, 14, 5, 228), (98, 72, 5, 15, 193),
      (194, 115, 13, 6, 147), (1, 40, 10, 4, 208),
    ]);
    final dust = 4 * (70 * frame.width + 140);
    frame.rgba.fillRange(dust, dust + 3, 255);
    final hits = findGrains(frame);
    expect(hits, hasLength(3));
    for (final (x, y) in [(38, 30), (98, 72), (194, 115)]) {
      expect(hits.where((p) => (p.dx * frame.width - x).abs() < 1 &&
          (p.dy * frame.height - y).abs() < 1), hasLength(1));
    }
  });

  test('separates two grains with a narrow contact', () {
    final hits = findGrains(tray([(80, 55, 14, 6, 210), (107, 55, 14, 6, 210)]));
    expect(hits, hasLength(2));
    expect(hits.first.dx * 256, closeTo(80, 1));
    expect(hits.last.dx * 256, closeTo(107, 1));
  });

  test('rejects blank, low contrast, overly bright, dense and invalid frames', () {
    expect(findGrains(tray([])), isEmpty);
    expect(findGrains(tray([(120, 50, 11, 4, 41)])), isEmpty);
    expect(findGrains(tray([(120, 50, 11, 4, 240)], base: 165)), isEmpty);
    expect(findGrains(tray([(128, 80, 119, 70, 221)])), isEmpty);
    expect(findGrains((width: 100, height: 100, rgba: Uint8List(2))), isEmpty);
  });

  const a = Offset(0.2, 0.4);
  const b = Offset(0.7, 0.3);
  const c = Offset(0.5, 0.6);
  test('unreviewed points cannot be counted twice or exported', () {
    final log = SampleLog(SampleType.rice)..suggest([a, a, b, const Offset(-1, 0)]);
    expect(log.total, 0);
    expect(log.remaining, 2);
    log.suggest([c]);
    log.mark(a, 'good');
    log.mark(a, 'good');
    expect(log.remaining, 1);
    expect(log.counts, {'good': 1});
    expect(log.canSave, isFalse);
    expect(() => log.report(DateTime.now()), throwsStateError);
    log.reject(0);
    expect(log.canSave, isTrue);
    expect(log.canScan, isFalse);
    log.undo();
    expect(log.pending, [b]);
    log.undo();
    expect(log.pending, [a, b]);
    expect(log.total, 0);
  });

  test('batch review, missed marks, deletion and discard undo independently', () {
    final log = SampleLog(SampleType.paddy)..suggest([a, b]);
    log.mark(c, 'sprouted');
    log.finishReview('broken');
    expect(log.remaining, 2);
    log.finishReview('good');
    expect(log.counts, {'sprouted': 1, 'good': 2});
    final saved = SavedSample.parse(log.report(DateTime.utc(2026)), 'QC-456');
    expect(saved.total, 3);
    log.removeMark(1);
    expect(log.total, 2);
    log.undo();
    expect(log.total, 3);
    log.undo();
    expect(log.pending, [a, b]);
    log.finishReview(null);
    expect(log.counts, {'sprouted': 1});
    expect(log.canSave, isTrue);
    log.undo();
    expect(log.canSave, isFalse);
    final demo = SampleLog(SampleType.rice, simulated: true)..suggest([a, b]);
    demo.removeMark(0);
    expect(demo.pending, isEmpty);
    expect(demo.total, 24);
  });

  // Optional, local JPEGs only. The app and normal tests need no network.
  final photos = Platform.environment['RICE_QC_FIXTURES'];
  if (photos != null) {
    for (var i = 1; i <= 5; i++) {
      test('public photo $i decodes and yields reviewable locations', () async {
        final data = await File('$photos/image_$i.jpg').readAsBytes();
        final hits = await scanPhoto(data, 1.5);
        expect(hits, isNotEmpty);
        expect(hits.every((p) => p.dx > 0 && p.dx < 1 && p.dy > 0 && p.dy < 1), isTrue);
        final review = SampleLog(SampleType.rice)..suggest(hits);
        expect(review.remaining, hits.length);
        expect(review.total, 0);
        expect(review.canSave, isFalse);
        debugPrint('Public photo $i produced ${hits.length} suggestions before review.');
      });
    }
  }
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
