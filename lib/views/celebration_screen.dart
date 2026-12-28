import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/motion.dart';

/// Celebrates something rare over the whole screen, like a finished savings
/// goal or a debt that is paid off. [actions] replaces the button that closes
/// it.
Future<void> showCelebration(
  BuildContext context, {
  required String title,
  required String amount,
  required String caption,
  Widget? actions,
}) {
  HapticFeedback.mediumImpact();
  return Navigator.push(
    context,
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: motion(context, 200),
      reverseTransitionDuration: motion(context, 200),
      pageBuilder: (_, _, _) => CelebrationScreen(
        title: title,
        amount: amount,
        caption: caption,
        actions: actions,
      ),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class CelebrationScreen extends StatefulWidget {
  final String title, amount, caption;
  final Widget? actions;
  const CelebrationScreen({
    super.key,
    required this.title,
    required this.amount,
    required this.caption,
    this.actions,
  });

  @override
  State<CelebrationScreen> createState() => _CelebrationScreenState();
}

class _CelebrationScreenState extends State<CelebrationScreen>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late final _burst = CurvedAnimation(
    parent: _controller,
    curve: Curves.easeOutCubic,
  );
  late final _grow = Tween(
    begin: .7,
    end: 1.0,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutBack));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller.duration != null) return;
    // Longer than everyday motion, because this happens so rarely.
    _controller.duration = motion(context, 700);
    _controller.forward();
  }

  @override
  void dispose() {
    _burst.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final styles = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: colors.cover,
      body: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _BurstPainter(_burst, colors.onCover)),
          SafeArea(
            // Fills the screen, and scrolls when large text needs more.
            child: CustomScrollView(
              slivers: [
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Semantics(
                                  header: true,
                                  liveRegion: true,
                                  child: Text(
                                    widget.title,
                                    textAlign: TextAlign.center,
                                    style: styles.headlineMedium?.copyWith(
                                      color: colors.onCover,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                ScaleTransition(
                                  scale: _grow,
                                  child: FittedBox(
                                    child: Text(
                                      widget.amount,
                                      style: displayStyle(colors.onCover),
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  widget.caption,
                                  textAlign: TextAlign.center,
                                  style: styles.bodyLarge?.copyWith(
                                    color: colors.onCoverMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        widget.actions ??
                            CoverButton(
                              label: 'Done',
                              onPressed: () => Navigator.pop(context),
                            ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The main button on the coloured cover.
class CoverButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  const CoverButton({super.key, required this.label, required this.onPressed});

  @override
  Widget build(BuildContext context) => FilledButton(
    style: FilledButton.styleFrom(
      backgroundColor: context.colors.onCover,
      foregroundColor: context.colors.cover,
    ),
    onPressed: onPressed,
    child: Text(label),
  );
}

/// Flat dots that fly from the middle to the top and bottom, clear of the text.
class _BurstPainter extends CustomPainter {
  /// Where each dot ends, as a share of the screen, and its radius.
  static const _dots = [
    (.12, .10, 18.0),
    (.34, .20, 10.0),
    (.52, .07, 14.0),
    (.71, .17, 22.0),
    (.90, .09, 10.0),
    (.08, .27, 9.0),
    (.93, .28, 14.0),
    (.10, .74, 14.0),
    (.30, .82, 20.0),
    (.52, .75, 9.0),
    (.70, .84, 12.0),
    (.91, .73, 18.0),
  ];
  final Animation<double> progress;
  final Color ink;
  _BurstPainter(this.progress, this.ink) : super(repaint: progress);

  @override
  void paint(Canvas canvas, Size size) {
    final colors = [papaya, cottonCandy, Colors.white, ink];
    for (final (i, (x, y, radius)) in _dots.indexed) {
      canvas.drawCircle(
        Offset.lerp(
          size.center(Offset.zero),
          Offset(x * size.width, y * size.height),
          progress.value,
        )!,
        radius * progress.value,
        Paint()..color = colors[i % colors.length],
      );
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) =>
      old.progress != progress || old.ink != ink;
}
