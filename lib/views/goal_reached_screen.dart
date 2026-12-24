import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/view/app_theme.dart';
import '../core/view/motion.dart';

/// Celebrates a finished savings goal over the whole screen.
Future<void> showGoalReached(BuildContext context, String name, String amount) {
  HapticFeedback.mediumImpact();
  return Navigator.push(
    context,
    PageRouteBuilder<void>(
      fullscreenDialog: true,
      transitionDuration: motion(context, 200),
      reverseTransitionDuration: motion(context, 200),
      pageBuilder: (_, _, _) => GoalReachedScreen(name: name, amount: amount),
      transitionsBuilder: (_, animation, _, child) =>
          FadeTransition(opacity: animation, child: child),
    ),
  );
}

class GoalReachedScreen extends StatefulWidget {
  final String name, amount;
  const GoalReachedScreen({
    super.key,
    required this.name,
    required this.amount,
  });

  @override
  State<GoalReachedScreen> createState() => _GoalReachedScreenState();
}

class _GoalReachedScreenState extends State<GoalReachedScreen>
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
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Center(
                      child: SingleChildScrollView(
                        child: Column(
                          children: [
                            Semantics(
                              header: true,
                              liveRegion: true,
                              child: Text(
                                'Goal reached',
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
                                  style: TextStyle(
                                    fontSize: 88,
                                    height: 1,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -3,
                                    color: colors.onCover,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'saved for ${widget.name}',
                              textAlign: TextAlign.center,
                              style: styles.bodyLarge?.copyWith(
                                color: colors.onCoverMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: colors.onCover,
                      foregroundColor: colors.cover,
                    ),
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Done'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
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
