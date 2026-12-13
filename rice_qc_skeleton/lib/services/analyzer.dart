import 'dart:math' show Random;
import 'dart:ui' show Rect, Offset;
import '../data/labels.dart';

enum SampleType { rice, paddy }

class Detection {
  final Rect box;
  final String label;
  final double score;
  const Detection(this.box, this.label, this.score);
}

/// Coordinates are fractions of the photo itself, independent of zoom.
class SampleLog {
  final SampleType type;
  final bool simulated;
  final _items = <Detection>[];
  final _pending = <Offset>[];
  final _undo = <void Function()>[];

  SampleLog(this.type, {this.simulated = false}) {
    if (simulated) {
      // A repeatable UI example. No model or photo-derived prediction.
      final random = Random(42);
      for (var i = 0; i < 24; i++) {
        final x = (i % 6 + 0.5) / 6;
        final y = (i ~/ 6 + 0.5) / 4;
        final label = i % 4 == 0 ? labels[1 + random.nextInt(labels.length - 1)] : labels.first;
        _items.add(Detection(Rect.fromCenter(center: Offset(x, y), width: 0.08, height: 0.05), label, 0));
      }
    }
  }

  List<String> get labels => type == SampleType.rice ? riceLabels : paddyLabels;
  List<Detection> get items => List.unmodifiable(_items);
  int get total => _items.length;
  List<Offset> get pending => List.unmodifiable(_pending);
  int get remaining => _pending.length;
  bool get canScan => !simulated && total == 0 && remaining == 0;
  bool get canSave => !simulated && total > 0 && remaining == 0;
  bool get canUndo => _undo.isNotEmpty;

  bool _valid(Offset p) => p.isFinite &&
      p.dx >= 0 && p.dx <= 1 && p.dy >= 0 && p.dy <= 1;

  // Start only on an unmarked photo, so a second scan cannot double count it.
  void suggest(Iterable<Offset> points) {
    if (!canScan) return;
    _pending.addAll(points.where(_valid).toSet());
    if (remaining > 0) _undo.clear();
  }

  Detection _observation(Offset point, String label) => Detection(
    Rect.fromCenter(center: point, width: 0.035, height: 0.035), label, 1,
  );

  void mark(Offset point, String label) {
    if (simulated || !labels.contains(label) || !_valid(point)) return;
    if (_items.any((item) => (item.box.center - point).distanceSquared < 1e-12)) return;
    final index = _pending.indexOf(point);
    if (index >= 0) _pending.removeAt(index);
    _items.add(_observation(point, label));
    _undo.add(() {
      _items.removeLast();
      if (index >= 0) _pending.insert(index, point);
    });
  }

  void reject(int index) {
    if (index < 0 || index >= remaining) return;
    final point = _pending.removeAt(index);
    _undo.add(() => _pending.insert(index, point));
  }

  void removeMark(int index) {
    if (simulated || index < 0 || index >= total) return;
    final item = _items.removeAt(index);
    _undo.add(() => _items.insert(index, item));
  }

  // Null discards the suggestions. Undo always restores the entire batch.
  void finishReview(String? label) {
    if (remaining == 0 || (label != null && !labels.contains(label))) return;
    final batch = pending;
    final start = total;
    if (label != null) {
      for (final point in batch) {
        _items.add(_observation(point, label));
      }
    }
    _pending.clear();
    _undo.add(() {
      _items.removeRange(start, total);
      _pending.addAll(batch);
    });
  }

  void undo() {
    if (canUndo) _undo.removeLast()();
  }

  Map<String, int> get counts {
    final result = <String, int>{};
    for (final item in _items) {
      result.update(item.label, (n) => n + 1, ifAbsent: () => 1);
    }
    return result;
  }

  String percent(int count) => total == 0 ? '0.0' : (100 * count / total).toStringAsFixed(1);

  String report(DateTime when) {
    if (!canSave) throw StateError('Only reviewed samples can be saved.');
    final out = StringBuffer()
      ..writeln('Rice QC | Ghi nhận thủ công | $when')
      ..writeln('type=${type.name}, total_marked=$total')
      ..writeln('Tỷ lệ theo số điểm đánh dấu, không phải tỷ lệ theo khối lượng.');
    counts.forEach((label, count) => out.writeln('$label,$count,${percent(count)}%'));
    out.writeln('label,x_normalized,y_normalized');
    for (final item in _items) {
      out.writeln('${item.label},${item.box.center.dx.toStringAsFixed(5)},${item.box.center.dy.toStringAsFixed(5)}');
    }
    return out.toString();
  }
}
