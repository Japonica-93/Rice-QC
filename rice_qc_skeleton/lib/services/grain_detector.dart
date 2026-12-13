import 'dart:math' show max, min;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show compute;

const _limit = 1024;

/// Use the same decoder as Image.file, keeping the orientation and aspect ratio.
Future<List<ui.Offset>> scanPhoto(Uint8List bytes, double aspect) async {
  final codec = await ui.instantiateImageCodec(
    bytes,
    targetWidth: aspect >= 1 ? _limit : null,
    targetHeight: aspect < 1 ? _limit : null,
    allowUpscaling: false,
  );
  try {
    final image = (await codec.getNextFrame()).image;
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) throw const FormatException('No pixels');
      return compute(findGrains, (
        width: image.width,
        height: image.height,
        rgba: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
      ));
    } finally {
      image.dispose();
    }
  } finally {
    codec.dispose();
  }
}

typedef GrainFrame = ({int width, int height, Uint8List rgba});

// Otsu's between-class variance, with a minimum contrast against the tray.
int _threshold(Uint32List hist, int n, int sum, int floor) {
  var count = 0;
  var partial = 0;
  var best = 0.0;
  var cut = floor;
  for (var i = 0; i < 255; i++) {
    count += hist[i];
    partial += hist[i] * i;
    if (count == 0 || count == n) continue;
    final delta = partial / count - (sum - partial) / (n - count);
    final score = delta * delta * count * (n - count);
    if (score > best) {
      best = score;
      cut = max(floor, i + 1);
    }
  }
  return cut;
}

/// Propose centers only. No defect, quality or weight inference.
List<ui.Offset> findGrains(GrainFrame frame) {
  final w = frame.width;
  final h = frame.height;
  final n = w * h;
  final rgba = frame.rgba;
  final points = <ui.Offset>[];
  if (w < 24 || h < 24 || w > _limit || h > _limit || rgba.length != 4 * n) {
    return points;
  }
  final hist = Uint32List(256);
  final edge = Uint32List(256);
  final light = Uint8List(n);
  var sum = 0;
  var border = 0;
  for (var i = 0; i < n; i++) {
    final k = 4 * i;
    // White rice and yellow husks both reflect red and green. Suppress blue mats.
    final warm = min(rgba[k], rgba[k + 1]);
    final value = max(0, warm - max(0, rgba[k + 2] - warm) ~/ 2);
    light[i] = value;
    hist[value]++;
    sum += value;
    if (i < w * 3 || i >= n - w * 3 || i % w < 3 || i % w >= w - 3) {
      edge[value]++;
      border++;
    }
  }
  var background = 0;
  var seen = edge[0];
  while (seen * 2 < border) {
    background++;
    seen += edge[background];
  }
  if (background > 145) return points;
  final cut = _threshold(hist, n, sum, background + 44);

  // A zero frame keeps all eight neighbor reads in bounds. Distances are in
  // chamfer units (3 orthogonally, 4 diagonally).
  final distance = Uint16List(n);
  var foreground = 0;
  for (var i = w + 1; i < n - w - 1; i++) {
    if (light[i] < cut || i % w == 0 || i % w == w - 1) continue;
    foreground++;
    distance[i] = min(
      3 + min(distance[i - 1], distance[i - w]),
      4 + min(distance[i - w - 1], distance[i - w + 1]),
    );
  }
  if (foreground == 0 || foreground > n * 0.42) return points;
  for (var i = n - w - 2; i > w; i--) {
    if (distance[i] == 0) continue;
    distance[i] = min(distance[i], min(
      3 + min(distance[i + 1], distance[i + w]),
      4 + min(distance[i + w + 1], distance[i + w - 1]),
    ));
  }

  // Flood-fill each bright component once, then find connected cores above
  // a fraction of its own peak. Thin bridges between grains can disappear.
  final state = Uint8List(n);
  final component = Int32List(foreground);
  final core = Int32List(foreground);
  final neighbors = [-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1];
  final minimum = max(12, n ~/ 50000);
  for (var i = w + 1; i < n - w - 1; i++) {
    if (distance[i] == 0 || state[i] != 0) continue;
    var area = 1;
    var peak = 0;
    var clipped = false;
    state[i] = 1;
    component[0] = i;
    for (var j = 0; j < area; j++) {
      final p = component[j];
      peak = max(peak, distance[p]);
      if (p < 2 * w || p >= n - 2 * w || p % w == 1 || p % w == w - 2) {
        clipped = true;
      }
      for (final step in neighbors) {
        final q = p + step;
        if (distance[q] > 0 && state[q] == 0) {
          state[q] = 1;
          component[area++] = q;
        }
      }
    }
    if (clipped || area < minimum || area > n * 0.07 || peak < 6) continue;
    final level = max(6, (peak * 3 + 4) ~/ 5);
    for (var j = 0; j < area; j++) {
      final start = component[j];
      if (state[start] == 2 || distance[start] < level) continue;
      state[start] = 2;
      core[0] = start;
      var size = 1;
      var sx = 0;
      var sy = 0;
      for (var k = 0; k < size; k++) {
        final p = core[k];
        sx += p % w;
        sy += p ~/ w;
        for (final step in neighbors) {
          final q = p + step;
          if (distance[q] >= level && state[q] == 1) {
            state[q] = 2;
            core[size++] = q;
          }
        }
      }
      if (size < max(3, minimum ~/ 4)) continue;
      final x = sx / size;
      final y = sy / size;
      // Skip crescents and other shapes whose center falls on the tray.
      if (distance[y.round() * w + x.round()] == 0) continue;
      points.add(ui.Offset((x + 0.5) / w, (y + 0.5) / h));
      if (points.length > 1000) return [];
    }
  }
  return points;
}
