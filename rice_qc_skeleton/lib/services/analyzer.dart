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
  bool get canSave => !simulated && _items.isNotEmpty;

  void mark(Offset point, String label) {
    if (simulated || !labels.contains(label) || !point.isFinite ||
        point.dx < 0 || point.dx > 1 || point.dy < 0 || point.dy > 1) return;
    final box = Rect.fromCenter(center: point, width: 0.035, height: 0.035);
    _items.add(Detection(box, label, 1));
  }

  void undo() {
    if (canSave) _items.removeLast();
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
    if (!canSave) throw StateError('Only manually marked samples can be saved.');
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
