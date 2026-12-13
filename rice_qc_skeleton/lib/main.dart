import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'services/analyzer.dart';
import 'history.dart';
import 'widgets/boxes_painter.dart';

void main() => runApp(const RiceQcApp());

class RiceQcApp extends StatelessWidget {
  const RiceQcApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Rice QC',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(colorSchemeSeed: const Color(0xff14623f), useMaterial3: true),
    home: const HomePage(),
  );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _picker = ImagePicker();
  final _zoom = TransformationController();
  SampleLog _log = SampleLog(SampleType.rice);
  File? _photo;
  double _ratio = 1;
  String _label = 'good';
  bool _busy = false;
  bool _dirty = false;

  @override
  void dispose() {
    _zoom.dispose();
    super.dispose();
  }

  void _notice(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<bool> _mayReset() async {
    if (!_dirty) return true;
    return await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bỏ các điểm chưa lưu?'),
        content: const Text('Ở lại để lưu kết quả trước khi đổi mẫu hoặc chế độ.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Ở lại')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Bỏ và đổi')),
        ],
      ),
    ) ?? false;
  }

  void _reset(SampleType type, {bool simulate = false}) {
    _zoom.value = Matrix4.identity();
    _log = SampleLog(type, simulated: simulate);
    _label = 'good';
    _dirty = false;
  }

  Future<void> _switch(SampleType type, {bool simulate = false}) async {
    if (_busy || !await _mayReset() || !mounted) return;
    setState(() => _reset(type, simulate: simulate));
  }

  Future<void> _pick(ImageSource source) async {
    if (_busy || !await _mayReset() || !mounted) return;
    setState(() => _busy = true);
    try {
      final picked = await _picker.pickImage(source: source, maxWidth: 2560, maxHeight: 2560);
      if (picked == null || !mounted) return;
      final file = File(picked.path);
      final decoded = await decodeImageFromList(await file.readAsBytes());
      final ratio = decoded.width / decoded.height;
      decoded.dispose();
      if (!mounted) return;
      setState(() {
        _photo = file;
        _ratio = ratio;
        _reset(_log.type);
      });
    } catch (_) {
      _notice('Không thể mở ảnh. Hãy kiểm tra camera hoặc chọn ảnh khác.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _showHistory() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final history = await LocalHistory.load(await getApplicationDocumentsDirectory());
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(builder: (_) => HistoryPage(history)),
      );
    } catch (_) {
      _notice('Không mở được lịch sử. Vui lòng thử lại.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (_busy || !_dirty || !_log.canSave) return;
    setState(() => _busy = true);
    try {
      final code = await askCode(context);
      if (code == null || !mounted) return;
      final dir = await getApplicationDocumentsDirectory();
      await saveManual(dir, _log, code, DateTime.now());
      if (!mounted) return;
      setState(() => _dirty = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Đã lưu mẫu $code'),
        action: SnackBarAction(label: 'Xem', onPressed: _showHistory),
      ));
    } on FormatException {
      _notice('Mã mẫu đã có. Hãy dùng mã khác để giữ cả hai kết quả.');
    } catch (_) {
      _notice('Chưa lưu được. Các điểm vẫn được giữ trên màn hình.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _canvas(File file) => Center(
    child: AspectRatio(
      aspectRatio: _ratio,
      child: InteractiveViewer(
        transformationController: _zoom,
        maxScale: 8,
        child: LayoutBuilder(builder: (context, bounds) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapUp: _busy || _log.simulated ? null : (tap) {
              final p = tap.localPosition;
              setState(() {
                _log.mark(Offset(p.dx / bounds.maxWidth, p.dy / bounds.maxHeight), _label);
                _dirty = _log.canSave;
              });
            },
            child: ClipRect(child: Stack(fit: StackFit.expand, children: [
              Image.file(file, fit: BoxFit.contain, gaplessPlayback: false),
              CustomPaint(painter: BoxesPainter(_log.items)),
            ])),
          );
        }),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final sim = _log.simulated;
    final counts = _log.counts;
    final photo = _photo;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Rice QC'),
        leading: Padding(padding: const EdgeInsets.all(10), child: Image.asset('assets/logo-aan.png')),
        actions: [
          IconButton(tooltip: 'Lịch sử mẫu', onPressed: _busy ? null : _showHistory,
            icon: const Icon(Icons.history)),
          if (photo != null) TextButton(
            onPressed: _busy ? null : () => _switch(_log.type, simulate: !sim),
            child: Text(sim ? 'Đếm thủ công' : 'Mô phỏng'),
          ),
        ],
      ),
      body: SafeArea(child: Column(children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final type in SampleType.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: ChoiceChip(
                label: Text(type == SampleType.rice ? 'Gạo' : 'Lúa'),
                selected: _log.type == type,
                onSelected: _busy ? null : (selected) { if (selected) _switch(type); },
              ),
            ),
          const SizedBox(width: 10),
          Text('${_log.total} điểm', style: Theme.of(context).textTheme.titleMedium),
        ]),
        if (_busy) const LinearProgressIndicator(),
        if (sim) const ColoredBox(
          color: Color(0xffffe5ad),
          child: SizedBox(width: double.infinity, child: Padding(
            padding: EdgeInsets.all(6),
            child: Text('MÔ PHỎNG • Dữ liệu minh họa, không dùng đánh giá mẫu.',
              textAlign: TextAlign.center, style: TextStyle(color: Color(0xff672f00))),
          )),
        ),
        Expanded(child: photo == null
          ? const Center(child: Padding(padding: EdgeInsets.all(24), child: Text(
              'Chụp hoặc chọn ảnh mẫu để đếm thủ công.\nChọn nhóm rồi chạm từng hạt trên ảnh.',
              textAlign: TextAlign.center)))
          : _canvas(photo)),
        if (photo != null) ...[
          if (!sim) const Text('Chạm để đếm • Dùng hai ngón tay để phóng to',
            textAlign: TextAlign.center, style: TextStyle(fontSize: 12)),
          SizedBox(height: 54, child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            scrollDirection: Axis.horizontal,
            children: [
              for (final label in _log.labels)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: !sim && _label == label,
                    onSelected: sim || _busy ? null : (_) => setState(() => _label = label),
                    label: Text('${grainNames[label] ?? label} · ${counts[label] ?? 0} (${_log.percent(counts[label] ?? 0)}%)'),
                  ),
                ),
            ],
          )),
        ],
        Padding(padding: const EdgeInsets.only(bottom: 6), child: Row(children: [
          _action(Icons.photo_camera_outlined, 'Chụp', () => _pick(ImageSource.camera)),
          _action(Icons.photo_library_outlined, 'Chọn ảnh', () => _pick(ImageSource.gallery)),
          _action(Icons.undo, 'Hoàn tác', !_log.canSave ? null : () => setState(() {
            _log.undo();
            _dirty = _log.canSave;
          })),
          _action(Icons.save_outlined, 'Lưu', _log.canSave && _dirty ? _save : null),
        ])),
      ])),
    );
  }

  Widget _action(IconData icon, String text, VoidCallback? action) => Expanded(
    child: TextButton(
      onPressed: _busy ? null : action,
      style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 2)),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon),
        Text(text, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
      ]),
    ),
  );
}
