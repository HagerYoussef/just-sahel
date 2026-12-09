import 'package:flutter/material.dart';

/// A soft shimmering placeholder, used instead of a bare spinner while a
/// screen is loading. It keeps the layout still and says what is coming.
///
/// The shimmer stops moving when the device asks for reduced motion; the
/// placeholder itself stays visible.
class AppSkeleton extends StatefulWidget {
  const AppSkeleton({
    super.key,
    this.width,
    this.height = 14,
    this.radius = 10,
  });

  final double? width;
  final double height;
  final double radius;

  @override
  State<AppSkeleton> createState() => _AppSkeletonState();
}

class _AppSkeletonState extends State<AppSkeleton> with SingleTickerProviderStateMixin {
  static const Color _base = Color(0xFFF3E7DE);
  static const Color _highlight = Color(0xFFFBF5F0);

  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.radius);
    final reduceMotion = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (reduceMotion) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(color: _base, borderRadius: radius),
      );
    }
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final shift = -1.6 + 3.2 * _controller.value;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              colors: const [_base, _highlight, _base],
              stops: const [0.2, 0.5, 0.8],
              begin: Alignment(shift - 1, 0),
              end: Alignment(shift + 1, 0),
            ),
          ),
        );
      },
    );
  }
}

/// A card-shaped placeholder: image block, title line and two short lines.
class AppSkeletonCard extends StatelessWidget {
  const AppSkeletonCard({super.key, this.imageHeight = 190});

  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDCC0BE).withValues(alpha: 0.5)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSkeleton(height: imageHeight, radius: 0),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 14, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppSkeleton(width: 190, height: 18),
                SizedBox(height: 10),
                AppSkeleton(width: 130, height: 11),
                SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppSkeleton(width: 44, height: 22, radius: 20),
                    AppSkeleton(width: 34, height: 22, radius: 20),
                    AppSkeleton(width: 40, height: 22, radius: 20),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A vertical stack of card placeholders, for list screens.
class AppSkeletonList extends StatelessWidget {
  const AppSkeletonList({
    super.key,
    this.count = 3,
    this.padding = const EdgeInsets.symmetric(vertical: 8),
    this.imageHeight = 190,
  });

  final int count;
  final EdgeInsets padding;
  final double imageHeight;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: i == count - 1 ? EdgeInsets.zero : const EdgeInsets.only(bottom: 16),
            child: AppSkeletonCard(imageHeight: imageHeight),
          ),
      ],
    ).withPadding(padding);
  }
}

/// A grid of card placeholders, for the browse screens.
class AppSkeletonGrid extends StatelessWidget {
  const AppSkeletonGrid({
    super.key,
    this.count = 4,
    this.crossAxisCount = 2,
    this.childAspectRatio = 0.72,
    this.spacing = 16,
    this.padding = EdgeInsets.zero,
  });

  final int count;
  final int crossAxisCount;
  final double childAspectRatio;
  final double spacing;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: padding,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        crossAxisSpacing: spacing,
        mainAxisSpacing: spacing,
        childAspectRatio: childAspectRatio,
      ),
      itemCount: count,
      itemBuilder: (context, index) => const AppSkeletonCard(imageHeight: 130),
    );
  }
}

/// A horizontal strip of card placeholders, for the home carousels.
class AppSkeletonRow extends StatelessWidget {
  const AppSkeletonRow({
    super.key,
    this.count = 3,
    this.height = 200,
    this.width = 170,
    this.padding = const EdgeInsets.symmetric(horizontal: 24),
  });

  final int count;
  final double height;
  final double width;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        padding: padding,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: count,
        separatorBuilder: (_, __) => const SizedBox(width: 16),
        itemBuilder: (context, index) => AppSkeleton(width: width, height: height, radius: 20),
      ),
    );
  }
}

/// Rows of text placeholders, for the tables inside the dashboards.
class AppSkeletonRows extends StatelessWidget {
  const AppSkeletonRows({
    super.key,
    this.count = 3,
    this.height = 72,
    this.padding = const EdgeInsets.symmetric(vertical: 8),
  });

  final int count;
  final double height;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          Padding(
            padding: EdgeInsets.only(bottom: i == count - 1 ? 0 : 12),
            child: AppSkeleton(height: height, radius: 16),
          ),
      ],
    ).withPadding(padding);
  }
}

extension on Widget {
  Widget withPadding(EdgeInsets padding) => Padding(padding: padding, child: this);
}
