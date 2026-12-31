import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:scan_trial/payment_reader.dart';
import 'package:scan_trial/picture_reader.dart';

/// Draws a made-up picture and reads it with ML Kit on the phone.
Future<List<ReadLine>> draw(
  List<(String, double, double, double)> texts, {
  double turn = 0,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)
    ..drawColor(Colors.white, BlendMode.src)
    ..translate(540, 700)
    ..rotate(turn)
    ..translate(-540, -700);
  for (final (text, x, y, size) in texts) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(color: Colors.black, fontSize: size),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, Offset(x, y));
  }
  final image = await recorder.endRecording().toImage(1080, 1400);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('${Directory.systemTemp.path}/made_up.png');
  try {
    await file.writeAsBytes(bytes!.buffer.asUint8List());
    return await readPicture(file.path, straighten: turn != 0);
  } finally {
    if (file.existsSync()) await file.delete();
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final today = DateTime(2026, 12, 29);

  testWidgets('reads a made-up payment', (tester) async {
    await tester.runAsync(() async {
      final lines = await draw([
        ('Payment Successful', 300, 300, 48),
        ('RM 12.50', 350, 450, 96),
        ('Merchant', 60, 750, 40),
        ('Kedai Contoh', 640, 750, 40),
        ('Date/Time', 60, 850, 40),
        ('24/12/2026 14:30:05', 640, 850, 40),
      ]);
      final read = readPayment(lines, today: today);
      expect(read.amount, 1250, reason: rowsOf(lines).join('\n'));
      expect(read.date, DateTime(2026, 12, 24));
    });
  });

  testWidgets('reads a made-up receipt at an angle', (tester) async {
    await tester.runAsync(() async {
      final lines = await draw([
        ('KEDAI CONTOH', 380, 250, 48),
        ('Date', 160, 370, 40),
        ('24/12/2026', 640, 370, 40),
        ('Roti', 160, 470, 40),
        ('4.50', 800, 470, 40),
        ('Susu', 160, 540, 40),
        ('8.00', 800, 540, 40),
        ('Total', 160, 640, 40),
        ('12.50', 800, 640, 40),
        ('Cash', 160, 710, 40),
        ('20.00', 800, 710, 40),
        ('Change', 160, 780, 40),
        ('7.50', 800, 780, 40),
      ], turn: .12);
      final read = readReceipt(lines, today: today);
      expect(read.amount, 1250, reason: rowsOf(lines).join('\n'));
      expect(read.date, DateTime(2026, 12, 24));
    });
  });
}
