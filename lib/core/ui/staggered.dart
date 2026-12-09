import 'package:flutter/material.dart';

import '../widgets/fade_in_up.dart';

/// One item of a list that enters slightly after the one above it, so a page
/// arrives as a ripple instead of all at once.
class StaggeredItem extends StatelessWidget {
  const StaggeredItem({
    super.key,
    required this.index,
    required this.child,
    this.step = 60,
    this.maxDelay = 420,
    this.duration = 0.45,
  });

  final int index;
  final Widget child;
  final int step;
  final int maxDelay;
  final double duration;

  @override
  Widget build(BuildContext context) {
    final delay = (index * step).clamp(0, maxDelay);
    return FadeInUp(delay: delay, duration: duration, child: child);
  }
}
