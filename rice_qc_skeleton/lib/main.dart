import 'dart:io';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'services/analyzer.dart';
import 'services/grain_detector.dart';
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

  Future<void> _scan() async {
    final photo = _photo;
    if (_busy || photo == null || !_log.canScan) return;
    setState(() => _busy = true);
    try {
      final points = await scanPhoto(await photo.readAsBytes(), _ratio);
      if (!mounted) return;
      setState(() => _log.suggest(points));
      if (points.isEmpty) {
        _notice('Chưa dò được hạt. Thử rải thưa trên nền tối, đủ sáng hoặc chạm để đếm.');
      }
    } catch (_) {
      _notice('Không dò được ảnh này. Bạn vẫn có thể đếm thủ công.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _reviewAll() async {
    if (_busy || _log.remaining == 0) return;
    final n = _log.remaining;
    final label = _label;
    final name = grainNames[label] ?? label;
    final accept = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Gán $n điểm vào nhóm “$name”?'),
        content: const Text('Hãy kiểm tra từng vòng vàng trước khi xác nhận. '
            'Ứng dụng chỉ tìm vị trí, chưa phân loại chất lượng hạt.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Xem lại')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Xác nhận')),
        ],
      ),
    );
    if (!mounted || accept != true) return;
    setState(() {
      _log.finishReview(label);
      _dirty = true;
    });
  }

  void _touch(Offset local, Size size, {bool remove = false}) {
    if (_busy || _log.simulated || size.isEmpty || !(Offset.zero & size).contains(local)) return;
    final pending = _log.pending;
    final items = _log.items;
    final scale = _zoom.value.getMaxScaleOnAxis();
    var nearest = 10.0 / scale;
    var index = -1;
    var isHint = false;
    void consider(Offset p, int i, bool hint) {
      final distance = (Offset(p.dx * size.width, p.dy * size.height) - local).distance;
      if (distance < nearest) {
        index = i;
        nearest = distance;
        isHint = hint;
      }
    }

    for (var i = 0; i < pending.length; i++) {
      consider(pending[i], i, true);
    }
    for (var i = 0; i < items.length; i++) {
      consider(items[i].box.center, i, false);
    }

    if (index >= 0 && !isHint && !remove) {
      _notice('Đã đếm hạt này. Nhấn giữ để xóa hoặc phóng to để chọn hạt bên cạnh.');
      return;
    }
    if (index < 0 && remove) return;
    setState(() {
      if (remove) {
        if (isHint) {
          _log.reject(index);
        } else {
          _log.removeMark(index);
        }
      } else {
        final point = isHint ? pending[index] : Offset(local.dx / size.width, local.dy / size.height);
        _log.mark(point, _label);
      }
      _dirty = _log.total > 0;
    });
  }

  Widget _reviewBar() {
    if (_log.remaining == 0) {
      return Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        if (_log.canScan)
          FilledButton.tonalIcon(
            icon: const Icon(Icons.center_focus_strong),
            label: const Text('Dò hạt'),
            onPressed: _busy ? null : _scan,
          ),
        const SizedBox(width: 8),
        Flexible(child: Text(
          _log.canScan ? 'Hoặc chạm để đếm thủ công' : 'Chạm để đếm • Nhấn giữ để xóa • Dùng hai ngón để phóng to',
          textAlign: TextAlign.center, style: const TextStyle(fontSize: 12),
        )),
      ]);
    }
    return ColoredBox(
      color: const Color(0xfffff4d8),
      child: Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(6, 4, 6, 0),
          child: Text('Chọn nhóm rồi chạm vòng vàng để đếm. Nhấn giữ để bỏ.',
            style: TextStyle(fontSize: 12), textAlign: TextAlign.center),
        ),
        Row(children: [
          const SizedBox(width: 8),
          Expanded(child: Text('Còn ${_log.remaining} điểm', style: const TextStyle(fontWeight: FontWeight.bold))),
          TextButton(
            onPressed: _busy ? null : () => setState(() => _log.finishReview(null)),
            child: const Text('Bỏ gợi ý'),
          ),
          FilledButton(
            onPressed: _busy ? null : _reviewAll,
            child: const Text('Duyệt hết'),
          ),
          const SizedBox(width: 6),
        ]),
      ]),
    );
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
            onTapUp: _busy || _log.simulated ? null :
                (tap) => _touch(tap.localPosition, bounds.biggest),
            onLongPressStart: _busy || _log.simulated ? null :
                (press) => _touch(press.localPosition, bounds.biggest, remove: true),
            child: ClipRect(child: Stack(fit: StackFit.expand, children: [
              Image.file(file, fit: BoxFit.contain, gaplessPlayback: false),
              CustomPaint(painter: BoxesPainter(_log.items, _log.pending, _zoom)),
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
            child: Text(sim ? 'Đếm hạt' : 'Mô phỏng'),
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
              'Rải hạt cách nhau trên nền tối, ánh sáng đều.\nChụp từ trên xuống hoặc chọn ảnh, rồi bấm Dò hạt.\nBạn cũng có thể chạm từng hạt để đếm.',
              textAlign: TextAlign.center)))
          : _canvas(photo)),
        if (photo != null) ...[
          if (!sim) _reviewBar(),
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
          _action(Icons.undo, 'Hoàn tác', !_log.canUndo ? null : () => setState(() {
            _log.undo();
            _dirty = _log.total > 0;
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
