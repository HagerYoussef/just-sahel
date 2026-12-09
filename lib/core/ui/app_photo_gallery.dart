import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';

import 'app_skeleton.dart';

/// A swipeable photo gallery in her style: snapping pages, a shimmer where a
/// photo is still loading, and one indicator shared by every screen that shows
/// photos.
///
/// Up to six photos show as dots under the image; more than that show a counter
/// pill, so the row never sprawls. The first photo can carry a hero tag so a
/// card's image flies into the gallery.
class AppPhotoGallery extends StatefulWidget {
  const AppPhotoGallery({
    super.key,
    required this.photos,
    this.heroTag,
    this.borderRadius = BorderRadius.zero,
    this.placeholderIcon = Icons.home_outlined,
    this.showIndicator = true,
    this.overlay,
    this.onPageChanged,
  });

  final List<String> photos;
  final String? heroTag;
  final BorderRadius borderRadius;
  final IconData placeholderIcon;
  final bool showIndicator;

  /// Painted over the photos, e.g. a dark gradient behind a title.
  final Widget? overlay;
  final ValueChanged<int>? onPageChanged;

  @override
  State<AppPhotoGallery> createState() => _AppPhotoGalleryState();
}

class _AppPhotoGalleryState extends State<AppPhotoGallery> {
  final PageController _controller = PageController();
  int _index = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _photo(String url, int index) {
    final image = url.isEmpty
        ? ColoredBox(
            color: const Color(0xFFF2E9E3),
            child: Icon(widget.placeholderIcon, size: 44, color: const Color(0xFF897270)),
          )
        : CachedNetworkImage(
            imageUrl: url,
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            fadeInDuration: const Duration(milliseconds: 220),
            placeholder: (_, __) => const AppSkeleton(height: double.infinity, radius: 0),
            errorWidget: (_, __, ___) => ColoredBox(
              color: const Color(0xFFF2E9E3),
              child: Icon(widget.placeholderIcon, size: 44, color: const Color(0xFF897270)),
            ),
          );
    if (index != 0 || widget.heroTag == null) return image;
    return Hero(tag: widget.heroTag!, child: image);
  }

  Widget _indicator(int count) {
    if (count > 6) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.42),
          borderRadius: BorderRadius.circular(100),
        ),
        child: Text(
          '${_index + 1}/$count',
          style: const TextStyle(
            fontFamily: 'Aeonik',
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.24),
        borderRadius: BorderRadius.circular(100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: const Duration(milliseconds: 260),
              curve: Curves.easeOutCubic,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: _index == i ? 20 : 7,
              height: 7,
              decoration: BoxDecoration(
                color: _index == i ? const Color(0xFFF1D6A7) : Colors.white.withValues(alpha: 0.62),
                borderRadius: BorderRadius.circular(4),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final photos = widget.photos;
    if (photos.isEmpty) {
      return ClipRRect(
        borderRadius: widget.borderRadius,
        child: ColoredBox(
          color: const Color(0xFFF2E9E3),
          child: Center(
            child: Icon(widget.placeholderIcon, size: 44, color: const Color(0xFF897270)),
          ),
        ),
      );
    }
    return Stack(
      fit: StackFit.expand,
      children: [
        ClipRRect(
          borderRadius: widget.borderRadius,
          child: PageView.builder(
            controller: _controller,
            physics: const PageScrollPhysics(),
            pageSnapping: true,
            itemCount: photos.length,
            onPageChanged: (index) {
              setState(() => _index = index);
              widget.onPageChanged?.call(index);
            },
            itemBuilder: (context, index) => _photo(photos[index], index),
          ),
        ),
        if (widget.overlay != null) IgnorePointer(child: widget.overlay!),
        if (widget.showIndicator && photos.length > 1)
          Positioned(
            bottom: 12,
            left: 0,
            right: 0,
            child: Center(child: _indicator(photos.length)),
          ),
      ],
    );
  }
}
