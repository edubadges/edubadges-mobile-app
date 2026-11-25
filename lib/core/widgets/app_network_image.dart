import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class AppNetworkImage extends StatelessWidget {
  final String imageUrl;
  final double? width;
  final double? height;
  final BoxFit? fit;
  final String? semanticLabel;
  final Widget Function(BuildContext, Object, StackTrace?)? errorBuilder;

  const AppNetworkImage({
    super.key,
    required this.imageUrl,
    this.width,
    this.height,
    this.fit,
    this.semanticLabel,
    this.errorBuilder,
  });

  int? _cacheDimension(double? logicalSize, BuildContext context) {
    if (logicalSize == null || !logicalSize.isFinite || logicalSize <= 0) {
      return null;
    }
    final double devicePixelRatio = MediaQuery.devicePixelRatioOf(context);
    return (logicalSize * devicePixelRatio).round();
  }

  Widget _loadingPlaceholder(BuildContext context, BoxConstraints constraints) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final double? resolvedWidth = width ??
        (constraints.maxWidth.isFinite ? constraints.maxWidth : null);
    final double? resolvedHeight = height ??
        (constraints.maxHeight.isFinite ? constraints.maxHeight : null);

    Widget placeholder = ColoredBox(
      color: colorScheme.surfaceContainerHighest,
      child: const Center(
        child: SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
    );

    if (resolvedWidth != null || resolvedHeight != null) {
      placeholder = SizedBox(
        width: resolvedWidth,
        height: resolvedHeight,
        child: placeholder,
      );
    } else {
      placeholder = AspectRatio(aspectRatio: 1, child: placeholder);
    }

    if (semanticLabel != null) {
      placeholder = Semantics(
        label: semanticLabel,
        child: placeholder,
      );
    }
    return placeholder;
  }

  /// Whether [fit] draws the whole image inside the box, never larger than it.
  bool get _fitsInsideBox => switch (fit) {
    null || BoxFit.contain || BoxFit.scaleDown => true,
    _ => false,
  };

  /// The provider for [imageUrl], decoded at display size where that is safe.
  ///
  /// On native platforms the image is decoded no larger than the box it is
  /// shown in, to save memory. [ResizeImagePolicy.fit] keeps the image's own
  /// aspect ratio; the default `exact` policy would stretch every badge into
  /// the box's proportions.
  ///
  /// That only holds when the whole image fits inside the box. A [fit] that
  /// fills the box, such as [BoxFit.cover], would scale a fit-sized decode back
  /// up and blur it, so those images are decoded at full size.
  ///
  /// On the web the image is decoded at full size. The web engine downscales a
  /// resized image without any filtering, which makes it look pixelated, while
  /// painting the full image into the box uses the widget's filter quality.
  ImageProvider<Object> _imageProvider(BuildContext context) {
    final ImageProvider<Object> network = NetworkImage(imageUrl);
    if (kIsWeb || !_fitsInsideBox) {
      return network;
    }
    final int? cacheWidth = _cacheDimension(width, context);
    final int? cacheHeight = _cacheDimension(height, context);
    if (cacheWidth == null && cacheHeight == null) {
      return network;
    }
    return ResizeImage(
      network,
      width: cacheWidth,
      height: cacheHeight,
      policy: ResizeImagePolicy.fit,
    );
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    return Image(
      image: _imageProvider(context),
      width: width,
      height: height,
      fit: fit,
      semanticLabel: semanticLabel,
      gaplessPlayback: true,
      loadingBuilder:
          (
            BuildContext context,
            Widget child,
            ImageChunkEvent? loadingProgress,
          ) {
            if (loadingProgress == null) {
              return child;
            }
            return LayoutBuilder(
              builder: (BuildContext context, BoxConstraints constraints) {
                return _loadingPlaceholder(context, constraints);
              },
            );
          },
      errorBuilder:
          errorBuilder ??
          (BuildContext context, Object error, StackTrace? stackTrace) {
            return SizedBox(
              width: width,
              height: height,
              child: Icon(
                Icons.image_not_supported_outlined,
                color: colorScheme.onSurfaceVariant,
              ),
            );
          },
    );
  }
}
