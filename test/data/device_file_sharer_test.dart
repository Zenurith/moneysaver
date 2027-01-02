import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pratical/data/device_file_sharer.dart';

void main() {
  const channel = MethodChannel('dev.fluttercommunity.plus/share');
  final messenger =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;
  late Directory cache;
  late List<String> shared;
  late DeviceFileSharer sharer;
  setUp(() {
    cache = Directory.systemTemp.createTempSync('sharer');
    shared = [];
    sharer = DeviceFileSharer(() async => cache);
    messenger.setMockMethodCallHandler(channel, (call) async {
      final arguments = call.arguments as Map<Object?, Object?>;
      shared.addAll((arguments['paths']! as List<Object?>).cast<String>());
      return 'done';
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    cache.deleteSync(recursive: true);
  });
  Future<void> share(String name) =>
      sharer.share(name, const [1, 2], mimeType: 'text/csv');

  test('keeps only the latest file, for the app that receives it', () async {
    await share('a.csv');
    final first = File(shared.single);
    expect(first.path, endsWith('a.csv'));
    expect(first.readAsBytesSync(), [1, 2]);
    await share('b.csv');
    expect(first.existsSync(), isFalse);
    expect(File(shared.last).existsSync(), isTrue);
  });

  test(
    "deletes the files, and the plugin's copies, but nothing else",
    () async {
      await share('a.csv');
      File('${cache.path}/share_plus/a.csv').createSync(recursive: true);
      final other = File('${cache.path}/other.txt')..createSync();
      await sharer.deleteFiles();
      expect(cache.listSync(), hasLength(1));
      expect(other.existsSync(), isTrue);
      await sharer.deleteFiles();
    },
  );
}
