import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import 'payment_reader.dart';
import 'picture_reader.dart';
import 'trial_score.dart';

/// A throwaway app for the trial in docs/ROADMAP.md. Delete it afterwards.
void main() => runApp(
  MaterialApp(
    title: 'Scan trial',
    theme: ThemeData(colorSchemeSeed: Colors.teal),
    home: const TrialScreen(),
  ),
);

/// Scored apart, because they are read with different rules.
enum _Source {
  screenshots('score_screenshots.txt'),
  receipts('score_receipts_with_items.txt');

  final String fileName;
  const _Source(this.fileName);

  /// Only the outcomes, so closing the app does not lose them.
  /// The temporary folder is emptied by every update of the app.
  File get file => Platform.isAndroid
      ? File('${Directory.systemTemp.parent.path}/files/$fileName')
      : File('${Directory.systemTemp.path}/$fileName');
}

class _Picture {
  final Uint8List bytes;
  final List<String> rows;
  final PaymentRead read;
  const _Picture(this.bytes, this.rows, this.read);
}

class TrialScreen extends StatefulWidget {
  const TrialScreen({super.key});

  @override
  State<TrialScreen> createState() => _TrialScreenState();
}

class _TrialScreenState extends State<TrialScreen> {
  var _source = _Source.screenshots;
  late var _score = _load(_source);
  final _waiting = <_Picture>[];
  bool _busy = false;
  bool? _amountRight, _dateRight, _itemsRight;
  String? _problem;

  static TrialScore _load(_Source source) => TrialScore.parse(
    source.file.existsSync() ? source.file.readAsStringSync() : '',
  );

  @override
  void initState() {
    super.initState();
    _recoverPhoto();
  }

  /// Android may close the app while the camera is open.
  Future<void> _recoverPhoto() async {
    if (!Platform.isAndroid) return;
    final lost = await ImagePicker().retrieveLostData();
    final files = lost.files;
    if (files == null || files.isEmpty || !mounted) return;
    setState(() {
      _source = _Source.receipts;
      _score = _load(_source);
    });
    await _readAll(() async => files);
  }

  void _choose() => _readAll(
    () => openFiles(
      acceptedTypeGroups: const [
        XTypeGroup(
          label: 'Pictures',
          mimeTypes: ['image/png', 'image/jpeg', 'image/webp'],
        ),
      ],
    ),
  );

  void _takePhoto() => _readAll(
    () async => [?await ImagePicker().pickImage(source: ImageSource.camera)],
  );

  Future<void> _readAll(Future<List<XFile>> Function() open) async {
    final receipt = _source == _Source.receipts;
    setState(() {
      _busy = true;
      _problem = null;
    });
    var failed = 0;
    String? problem;
    try {
      for (final file in await open()) {
        try {
          final bytes = await file.readAsBytes();
          final lines = await readPicture(file.path, straighten: receipt);
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          _waiting.add(
            _Picture(
              bytes,
              rowsOf(lines),
              receipt
                  ? readReceipt(lines, today: today)
                  : readPayment(lines, today: today),
            ),
          );
        } catch (_) {
          failed++;
        } finally {
          // Android gives the app a copy, which must not stay.
          if (Platform.isAndroid) {
            try {
              await File(file.path).delete();
            } on FileSystemException {
              // Android clears the cache itself in time.
            }
          }
        }
      }
    } catch (_) {
      problem = 'The camera or the pictures could not be opened.';
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _problem = failed > 0 ? '$failed pictures could not be read.' : problem;
    });
  }

  void _saveScore(TrialScore score) {
    _score = score;
    try {
      _source.file.writeAsStringSync(score.text, flush: true);
    } on FileSystemException {
      _problem = 'The score could not be saved. Keep the app open.';
    }
  }

  /// Without an [outcome] the picture is left out.
  void _next([Outcome? outcome]) => setState(() {
    if (outcome != null) _saveScore(TrialScore([..._score.outcomes, outcome]));
    _waiting.removeAt(0);
    _amountRight = _dateRight = _itemsRight = null;
  });

  Outcome? _outcome(PaymentRead read) {
    if (read.amount != null && _amountRight == null) return null;
    if (read.date != null && _dateRight == null) return null;
    if (read.items.isNotEmpty && _itemsRight == null) return null;
    if (_amountRight == false) return Outcome.wrongAmount;
    final itemsRight = _source != _Source.receipts || _itemsRight == true;
    return _amountRight == true && _dateRight == true && itemsRight
        ? Outcome.right
        : Outcome.incomplete;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scan trial')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<_Source>(
            segments: const [
              ButtonSegment(
                value: _Source.screenshots,
                label: Text('Screenshots'),
              ),
              ButtonSegment(value: _Source.receipts, label: Text('Receipts')),
            ],
            selected: {_source},
            onSelectionChanged: _busy || _waiting.isNotEmpty
                ? null
                : (sources) => setState(() {
                    _source = sources.single;
                    _score = _load(_source);
                    _problem = null;
                  }),
          ),
          const SizedBox(height: 16),
          _summary(),
          if (_problem case final problem?) ...[
            const SizedBox(height: 12),
            Text(
              problem,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ],
          const SizedBox(height: 16),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else if (_waiting.isNotEmpty)
            ..._review(_waiting.first)
          else if (!_score.done) ...[
            if (_source == _Source.receipts) ...[
              FilledButton(
                onPressed: _takePhoto,
                child: const Text('Take a photo'),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: _choose,
                child: const Text('Choose photos'),
              ),
            ] else
              FilledButton(
                onPressed: _choose,
                child: const Text('Choose screenshots'),
              ),
          ],
          if (!_busy && _waiting.isEmpty && _score.outcomes.isNotEmpty)
            TextButton(
              onPressed: _confirmRestart,
              child: const Text('Start over'),
            ),
        ],
      ),
    ),
  );

  Widget _summary() {
    final result = !_score.done
        ? _source == _Source.receipts
              ? 'Fit the whole receipt in the photo, flat and in good light.'
              : 'Use Touch \'n Go payments only. You can choose several at once.'
        : _score.passed
        ? 'Passed. The feature is worth building.'
        : 'Not passed.';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${_score.outcomes.length} of ${TrialScore.pictures} checked',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 4),
        Text(
          '${_score.count(Outcome.right)} right '
          '(${TrialScore.needed} needed), '
          '${_score.count(Outcome.incomplete)} incomplete, '
          '${_score.count(Outcome.wrongAmount)} wrong amount (0 allowed)',
        ),
        const SizedBox(height: 4),
        Text(result),
      ],
    );
  }

  List<Widget> _review(_Picture picture) {
    final read = picture.read;
    final outcome = _outcome(read);
    return [
      if (read.kind != PaymentKind.spending)
        Text(
          read.kind == PaymentKind.received
              ? 'Looks like money received, so nothing is filled in.'
              : 'Looks like a reload, so nothing is filled in.',
        )
      else
        _field(
          _source == _Source.receipts ? 'Total' : 'Amount',
          switch (read) {
            PaymentRead(:final amount?) => _rm(amount),
            PaymentRead(choices: []) => 'Not found',
            PaymentRead(:final choices) =>
              'Unclear: ${choices.map(_rm).join(' or ')}',
          },
          clear: read.amount != null,
          right: _amountRight,
          onChanged: (right) => setState(() => _amountRight = right),
        ),
      _field(
        'Date',
        switch (read.date) {
          final date? => '${date.day}/${date.month}/${date.year}',
          null => 'Not found, or unclear',
        },
        clear: read.date != null,
        right: _dateRight,
        onChanged: (right) => setState(() => _dateRight = right),
      ),
      if (_source == _Source.receipts) ..._items(read),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: outcome == null ? null : () => _next(outcome),
        child: Text(
          _waiting.length > 1 ? 'Next (${_waiting.length - 1} left)' : 'Done',
        ),
      ),
      TextButton(
        onPressed: _next,
        child: Text(
          _source == _Source.receipts
              ? 'Not a receipt, leave it out'
              : 'Not a payment, leave it out',
        ),
      ),
      ExpansionTile(
        key: ObjectKey(picture),
        title: const Text('Text it read'),
        childrenPadding: const EdgeInsets.all(16),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [for (final row in picture.rows) Text(row)],
      ),
      const SizedBox(height: 8),
      Image.memory(picture.bytes, cacheWidth: 1080),
    ];
  }

  List<Widget> _items(PaymentRead read) => [
    const SizedBox(height: 8),
    const Text('Products'),
    if (read.items.isEmpty)
      Text('Not found', style: Theme.of(context).textTheme.titleLarge)
    else ...[
      for (final item in read.items)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  (item.quantity ?? 1) > 1
                      ? '${item.quantity} x ${item.name}'
                      : item.name,
                ),
              ),
              const SizedBox(width: 16),
              Text(_rm(item.price)),
            ],
          ),
        ),
      Text(
        read.itemsAddUp
            ? 'The prices add up.'
            : 'The prices do not add up, so check them.',
      ),
      _verdict(_itemsRight, (right) => setState(() => _itemsRight = right)),
    ],
  ];

  Widget _verdict(bool? right, ValueChanged<bool> onChanged) => Wrap(
    spacing: 8,
    children: [
      ChoiceChip(
        label: const Text('Right'),
        selected: right == true,
        onSelected: (_) => onChanged(true),
      ),
      ChoiceChip(
        label: const Text('Wrong'),
        selected: right == false,
        onSelected: (_) => onChanged(false),
      ),
    ],
  );

  Widget _field(
    String label,
    String value, {
    required bool clear,
    required bool? right,
    required ValueChanged<bool> onChanged,
  }) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        Text(value, style: Theme.of(context).textTheme.titleLarge),
        if (clear) _verdict(right, onChanged),
      ],
    ),
  );

  static String _rm(int amount) =>
      '${amount < 0 ? '-' : ''}RM ${amount.abs() ~/ 100}.${(amount.abs() % 100).toString().padLeft(2, '0')}';

  Future<void> _confirmRestart() async {
    final restart = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear the score?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (restart == true && mounted) {
      setState(() => _saveScore(const TrialScore([])));
    }
  }
}
