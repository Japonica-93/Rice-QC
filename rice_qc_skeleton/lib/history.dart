import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_file_dialog/flutter_file_dialog.dart';
import 'services/analyzer.dart';

const grainNames = {
  'good': 'Hạt tốt', 'broken': 'Hạt gãy', 'chalky_belly': 'Bạc bụng',
  'yellow': 'Hạt vàng', 'damaged': 'Hư hỏng', 'impurity': 'Tạp chất',
  'mixed_variety': 'Lẫn giống', 'immature_green': 'Hạt xanh non',
  'chalky_or_light': 'Bạc hoặc nhẹ', 'cracked': 'Nứt',
  'sprouted': 'Nảy mầm', 'empty_shriveled': 'Lép', 'odd_shape': 'Dị dạng',
};

String dateLabel(DateTime time) => time.toLocal().toString().split('.').first;
String typeLabel(SampleType type) => type == SampleType.rice ? 'Gạo' : 'Lúa';
String defaultCode(DateTime now) => 'QC-${dateLabel(now).replaceAll(RegExp(r'[- :]'), '')}';

bool validCode(String value) => RegExp(r'^[A-Z0-9][A-Z0-9_.-]{0,39}$').hasMatch(value);

class SavedSample {
  final String code;
  final DateTime date;
  final SampleType type;
  final Map<String, int> counts;
  SavedSample._(this.code, this.date, this.type, this.counts);
  int get total => counts.values.fold(0, (a, b) => a + b);
  String percentage(int n) => (n * 100 / total).toStringAsFixed(1);

  // Read manual reports from both 0.2 and 0.3. Never import old simulations.
  factory SavedSample.parse(String text, String fallback) {
    final lines = const LineSplitter().convert(text);
    const prefix = 'Rice QC | Ghi nhận thủ công | ';
    if (lines.length < 5 || !lines.first.startsWith(prefix)) {
      throw const FormatException('Unknown sample');
    }
    final date = DateTime.parse(lines.first.substring(prefix.length));
    final code = lines[1].startsWith('sample_code=') ? lines[1].substring(12) : fallback;
    if (!validCode(code)) throw const FormatException('Invalid sample ID');
    final index = lines[1].startsWith('sample_code=') ? 2 : 1;
    final header = RegExp(r'^type=(rice|paddy), total_marked=(\d+)$').firstMatch(lines[index]);
    if (header == null) throw const FormatException('Invalid count');
    final type = SampleType.values.byName(header[1]!);
    final labels = SampleLog(type).labels;
    final start = lines.indexOf('label,x_normalized,y_normalized');
    if (start <= index) throw const FormatException('Missing points');
    final count = <String, int>{};
    for (final row in lines.skip(start + 1)) {
      final fields = row.split(',');
      if (fields.length != 3 || !labels.contains(fields.first)) {
        throw const FormatException('Invalid label');
      }
      for (final field in fields.skip(1)) {
        final n = double.parse(field);
        if (!n.isFinite || n < 0 || n > 1) throw const FormatException('Invalid position');
      }
      count.update(fields.first, (n) => n + 1, ifAbsent: () => 1);
    }
    final result = SavedSample._(code, date, type, Map.unmodifiable(count));
    if (result.total == 0 || result.total != int.parse(header[2]!)) {
      throw const FormatException('Incomplete sample');
    }
    return result;
  }
}

class LocalHistory {
  final List<SavedSample> rows;
  final int skipped;
  const LocalHistory(this.rows, this.skipped);

  static Future<LocalHistory> load(Directory dir) async {
    final saved = <SavedSample>[];
    int skipped = 0;
    await for (final file in dir.list(followLinks: false)) {
      if (file is! File) continue;
      final match = RegExp(r'^rice_qc_(\d+)\.txt$').firstMatch(file.uri.pathSegments.last);
      if (match == null) continue;
      try {
        saved.add(SavedSample.parse(await file.readAsString(), 'QC-${match[1]}'));
      } on Exception {
        skipped++;
      }
    }
    saved.sort((a, b) => b.date.compareTo(a.date));
    return LocalHistory(saved, skipped);
  }

  List<SavedSample> select(String search, SampleType? type) {
    final q = search.trim().toUpperCase();
    return rows.where((r) => (type == null || r.type == type) &&
      (r.code.contains(q) || dateLabel(r.date).contains(q))).toList();
  }
}

Future<void> saveManual(Directory dir, SampleLog log, String code, DateTime now) async {
  if (!validCode(code)) throw const FormatException('Invalid ID');
  final text = log.report(now).replaceFirst('type=', 'sample_code=$code\ntype=');
  final history = await LocalHistory.load(dir);
  if (history.rows.any((s) => s.code == code)) throw const FormatException('Duplicate ID');
  final dest = File('${dir.path}/rice_qc_${now.microsecondsSinceEpoch}.txt');
  // Never overwrite another observation, including after a clock reset.
  await dest.create(exclusive: true);
  await dest.writeAsString(text, flush: true);
}

Uint8List csvBytes(List<SavedSample> rows) {
  String quote(String v) => '"${v.replaceAll('"', '""')}"';
  final result = StringBuffer('\uFEFF');
  void line(Iterable<String> fields) => result.write('${fields.map(quote).join(',')}\r\n');
  line(['Mã mẫu', 'Ngày giờ', 'Loại mẫu', 'Tổng điểm', ...grainNames.values, 'Hạt tốt (%)']);
  for (final row in rows) {
    final labels = SampleLog(row.type).labels;
    line([row.code, dateLabel(row.date), typeLabel(row.type), row.total.toString(),
      for (final key in grainNames.keys)
        labels.contains(key) ? (row.counts[key] ?? 0).toString() : '',
      row.percentage(row.counts['good'] ?? 0)]);
  }
  return Uint8List.fromList(utf8.encode(result.toString()));
}

Future<String?> askCode(BuildContext context) {
  final suggested = defaultCode(DateTime.now());
  var value = '';
  final form = GlobalKey<FormState>();
  return showDialog<String>(context: context, builder: (ctx) => AlertDialog(
    title: const Text('Lưu mẫu thủ công'),
    content: Form(key: form, child: TextFormField(
      autofocus: true,
      textCapitalization: TextCapitalization.characters,
      maxLength: 40,
      decoration: InputDecoration(labelText: 'Mã mẫu', hintText: suggested, errorMaxLines: 3,
        helperText: 'Để trống để lấy mã theo thời gian.', helperMaxLines: 2),
      onChanged: (s) => value = s.trim().toUpperCase(),
      validator: (_) => value.isEmpty || validCode(value) ? null : 'Dùng A–Z, 0–9, dấu chấm, gạch nối hoặc gạch dưới. Bắt đầu bằng chữ hoặc số.',
    )),
    actions: [
      TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Hủy')),
      FilledButton(onPressed: () {
        if (form.currentState!.validate()) Navigator.pop(ctx, value.isEmpty ? suggested : value);
      }, child: const Text('Lưu mẫu')),
    ],
  ));
}

class HistoryPage extends StatefulWidget {
  final LocalHistory data;
  const HistoryPage(this.data, {super.key});
  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  String query = '';
  SampleType? type;
  bool exporting = false;

  Future<void> export(List<SavedSample> rows) async {
    if (rows.isEmpty || exporting) return;
    final message = ScaffoldMessenger.of(context);
    setState(() => exporting = true);
    try {
      final params = SaveFileDialogParams(
        data: csvBytes(rows),
        fileName: 'RiceQC_${DateTime.now().millisecondsSinceEpoch}.csv',
        mimeTypesFilter: ['text/csv'],
        localOnly: true,
      );
      final dest = await FlutterFileDialog.saveFile(params: params);
      if (mounted && dest != null) {
        message.showSnackBar(SnackBar(content: Text('Đã xuất ${rows.length} mẫu.')));
      }
    } catch (_) {
      if (mounted) message.showSnackBar(const SnackBar(content: Text('Chưa xuất được CSV. Hãy chọn thư mục khác.')));
    } finally {
      if (mounted) setState(() => exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = widget.data.select(query, type);
    return Scaffold(
      appBar: AppBar(title: const Text('Lịch sử mẫu')),
      body: SafeArea(child: Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: TextField(
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search),
            hintText: 'Mã mẫu hoặc ngày YYYY-MM-DD', border: OutlineInputBorder()),
          onChanged: (q) => setState(() => query = q),
        )),
        Wrap(spacing: 6, children: [
          for (final t in <SampleType?>[null, ...SampleType.values])
            ChoiceChip(label: Text(t == null ? 'Tất cả' : typeLabel(t)),
              selected: type == t, onSelected: (_) => setState(() => type = t)),
        ]),
        if (widget.data.skipped > 0)
          Text('Bỏ qua ${widget.data.skipped} tệp lỗi. Tệp gốc vẫn còn trên máy.'),
        Expanded(child: rows.isEmpty
          ? Center(child: Text(widget.data.rows.isEmpty ? 'Chưa lưu mẫu nào.' : 'Không có mẫu phù hợp.'))
          : ListView.builder(itemCount: rows.length, itemBuilder: (context, i) {
              final row = rows[i];
              return ExpansionTile(
                key: ValueKey('${row.code}-${row.date}'),
                title: Text(row.code),
                subtitle: Text('${typeLabel(row.type)} · ${row.total} điểm\n${dateLabel(row.date)}'),
                children: [for (final e in row.counts.entries)
                  ListTile(dense: true, title: Text(grainNames[e.key] ?? e.key),
                    trailing: Text('${e.value}  ·  ${row.percentage(e.value)}%'))],
              );
            })),
        Padding(padding: const EdgeInsets.all(10), child: FilledButton.icon(
          icon: const Icon(Icons.download),
          onPressed: rows.isEmpty || exporting ? null : () => export(rows),
          label: Text('Xuất CSV (${rows.length} mẫu)'),
        )),
      ])),
    );
  }
}
