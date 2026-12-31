import 'dart:math';

/// A line of text in a picture. The corners go clockwise from the top left of
/// the text.
typedef FoundText = ({String text, List<Point<int>> corners});

/// Finds the text in a picture that the user takes or chooses. The app never
/// keeps the picture.
abstract interface class PictureReader {
  /// Null when the user goes back without a picture.
  Future<List<FoundText>?> read({required bool camera});

  /// Deletes a photo that was taken just before Android closed the app.
  Future<void> deleteLeftovers();
}

/// A line of text on flat, straight paper.
class PictureLine {
  final String text;

  /// The middle of the line.
  final double x, y;
  final double width, height;
  const PictureLine(this.text, this.x, this.y, this.width, this.height);
  double get left => x - width / 2;
  double get right => x + width / 2;
}

/// Turns the lines back by their usual angle, and then flattens what is left,
/// because paper curves.
List<PictureLine> straightened(List<FoundText> found) {
  final texts = [
    for (final text in found)
      if (text.corners.length == 4) text,
  ];
  if (texts.isEmpty) return const [];
  double width(FoundText text) => text.corners[0].distanceTo(text.corners[1]);
  double angleOf(FoundText text) => atan2(
    text.corners[1].y - text.corners[0].y,
    text.corners[1].x - text.corners[0].x,
  );
  // Short lines say little about the angle.
  final longest = [...texts]..sort((a, b) => width(b).compareTo(width(a)));
  final angles = longest.take((texts.length + 1) ~/ 2).map(angleOf).toList()
    ..sort();
  final usual = angles[angles.length ~/ 2];

  final turned = [
    for (final text in texts)
      () {
        final x = text.corners.fold(0, (sum, p) => sum + p.x) / 4;
        final y = text.corners.fold(0, (sum, p) => sum + p.y) / 4;
        return (
          line: PictureLine(
            text.text,
            x * cos(usual) + y * sin(usual),
            y * cos(usual) - x * sin(usual),
            width(text),
            text.corners[0].distanceTo(text.corners[3]),
          ),
          angle: angleOf(text) - usual,
        );
      }(),
  ];
  final heights = [for (final t in turned) t.line.height]..sort();
  // Lines within about this distance curve in the same way.
  final near = max(1, heights[heights.length ~/ 2] * 4);
  final middle =
      (turned.map((t) => t.line.left).reduce(min) +
          turned.map((t) => t.line.right).reduce(max)) /
      2;
  return [
    for (final (:line, angle: _) in turned)
      () {
        var sum = 0.0, weights = 0.0;
        for (final other in turned) {
          // Much more than this is a line across the paper, such as a logo.
          if (other.angle.abs() > .15) continue;
          final away = (other.line.y - line.y) / near;
          final weight = other.line.width * exp(-away * away);
          sum += other.angle * weight;
          weights += weight;
        }
        final angle = weights == 0 ? 0 : sum / weights;
        return PictureLine(
          line.text,
          line.x,
          line.y - (line.x - middle) * tan(angle),
          line.width,
          line.height,
        );
      }(),
  ];
}

/// Lines beside each other become one row, with two spaces between them, so a
/// label is with its value.
List<String> rowsOf(List<PictureLine> lines) {
  final rows = <List<PictureLine>>[];
  for (final line in [...lines]..sort((a, b) => a.y.compareTo(b.y))) {
    final first = rows.lastOrNull?.first;
    if (first != null &&
        (line.y - first.y).abs() < min(first.height, line.height) / 2) {
      rows.last.add(line);
    } else {
      rows.add([line]);
    }
  }
  return [
    for (final row in rows)
      (row..sort((a, b) => a.left.compareTo(b.left)))
          .map((line) => line.text.trim())
          .join('  '),
  ];
}
