import 'dart:math';
import 'dart:ui';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'payment_reader.dart';

/// Reads the text of the picture at [path] on the phone. With [straighten], the
/// lines are placed as if the photo was not taken at an angle.
Future<List<ReadLine>> readPicture(
  String path, {
  bool straighten = false,
}) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final result = await recognizer.processImage(InputImage.fromFilePath(path));
    final lines = [for (final block in result.blocks) ...block.lines];
    if (!straighten) {
      return [for (final line in lines) ReadLine(line.text, line.boundingBox)];
    }
    return straightened([
      for (final line in lines)
        if (line.cornerPoints.length == 4) (line.text, line.cornerPoints),
    ]);
  } finally {
    await recognizer.close();
  }
}

/// Turns the lines back by their usual angle, and then flattens what is left,
/// because paper curves. The corners of each go clockwise from the top left.
List<ReadLine> straightened(List<(String, List<Point<int>>)> lines) {
  if (lines.isEmpty) return const [];
  double width(List<Point<int>> corners) => corners[0].distanceTo(corners[1]);
  double angleOf(List<Point<int>> corners) =>
      atan2(corners[1].y - corners[0].y, corners[1].x - corners[0].x);
  // Short lines say little about the angle.
  final longest = [for (final (_, corners) in lines) corners]
    ..sort((a, b) => width(b).compareTo(width(a)));
  final angles = longest.take((lines.length + 1) ~/ 2).map(angleOf).toList()
    ..sort();
  final usual = angles[angles.length ~/ 2];

  final turned = [
    for (final (text, corners) in lines)
      () {
        final x = corners.fold(0, (sum, p) => sum + p.x) / 4;
        final y = corners.fold(0, (sum, p) => sum + p.y) / 4;
        return (
          line: ReadLine(
            text,
            Rect.fromCenter(
              center: Offset(
                x * cos(usual) + y * sin(usual),
                y * cos(usual) - x * sin(usual),
              ),
              width: width(corners),
              height: corners[0].distanceTo(corners[3]),
            ),
          ),
          angle: angleOf(corners) - usual,
        );
      }(),
  ];
  final heights = [for (final t in turned) t.line.box.height]..sort();
  // Lines within about this distance curve in the same way.
  final near = max(1, heights[heights.length ~/ 2] * 4);
  final left = turned.map((t) => t.line.box.left).reduce(min);
  final right = turned.map((t) => t.line.box.right).reduce(max);
  return [
    for (final (:line, angle: _) in turned)
      () {
        var sum = 0.0, weights = 0.0;
        for (final other in turned) {
          // Much more than this is a line across the paper, such as a logo.
          if (other.angle.abs() > .15) continue;
          final away = (other.line.box.center.dy - line.box.center.dy) / near;
          final weight = other.line.box.width * exp(-away * away);
          sum += other.angle * weight;
          weights += weight;
        }
        final angle = weights == 0 ? 0 : sum / weights;
        return ReadLine(
          line.text,
          line.box.translate(
            0,
            -(line.box.center.dx - (left + right) / 2) * tan(angle),
          ),
        );
      }(),
  ];
}
