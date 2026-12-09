import 'package:flutter/material.dart';

/// Press feedback shared by cards, chips and rows: the child settles to
/// [scale] while a finger is down and eases back on release.
///
/// When [onTap] is null the child keeps its own gestures; this only adds the
/// visual response. The movement is skipped when the device asks for reduced
/// motion.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.scale = 0.97,
    this.enabled = true,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double scale;
  final bool enabled;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 110),
    lowerBound: widget.scale,
    upperBound: 1.0,
    value: 1.0,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _down(_) {
    if (!widget.enabled) return;
    if (MediaQuery.maybeOf(context)?.disableAnimations ?? false) return;
    _controller.reverse();
  }

  void _up() {
    if (!widget.enabled) return;
    _controller.forward();
  }

  @override
  Widget build(BuildContext context) {
    final scale = ScaleTransition(scale: _controller, child: widget.child);
    if (widget.onTap == null) {
      return Listener(
        onPointerDown: _down,
        onPointerUp: (_) => _up(),
        onPointerCancel: (_) => _up(),
        child: scale,
      );
    }
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: _down,
      onTapUp: (_) {
        _up();
        widget.onTap!();
      },
      onTapCancel: _up,
      child: scale,
    );
  }
}
