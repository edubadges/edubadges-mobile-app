import 'dart:math' as math;

import 'package:edubadges/core/widgets/browser_resized_image.dart';
import 'package:edubadges/core/widgets/snap_to_device_pixels.dart';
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
    // At least one pixel: a box under half a pixel wide, as at the start of a
    // size animation, would otherwise ask for an image without pixels.
    return math.max(1, (logicalSize * devicePixelRatio).round());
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
  /// On the web the browser resizes the image to the box instead (see
  /// [browserResizedNetworkImage]). Flutter's own decode-time resize is
  /// unfiltered there, and shrinking the full image while painting it blurs
  /// small logos.
  ///
  /// The box is [width] x [height] as the parent's [constraints] allow, since
  /// a tight parent, such as an [Expanded], overrides the requested size.
  ImageProvider<Object> _imageProvider(
    BuildContext context,
    BoxConstraints constraints,
  ) {
    final ImageProvider<Object> network = NetworkImage(imageUrl);
    final bool cover = fit == BoxFit.cover;
    if (!_fitsInsideBox && !(kIsWeb && cover)) {
      return network;
    }
    final int? cacheWidth = _cacheDimension(
      width == null ? null : constraints.constrainWidth(width!),
      context,
    );
    final int? cacheHeight = _cacheDimension(
      height == null ? null : constraints.constrainHeight(height!),
      context,
    );
    if (kIsWeb) {
      if (cacheWidth == null || cacheHeight == null) {
        return network;
      }
      return browserResizedNetworkImage(
        imageUrl,
        boxWidth: cacheWidth,
        boxHeight: cacheHeight,
        fit: fit ?? BoxFit.scaleDown,
        scale: MediaQuery.devicePixelRatioOf(context),
      );
    }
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
    return LayoutBuilder(builder: _buildImage);
  }

  Widget _buildImage(BuildContext context, BoxConstraints constraints) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final ImageProvider<Object> image = _imageProvider(context, constraints);
    // A browser-resized image already is the box, in device pixels, with [fit]
    // applied. It is copied to the screen as is: not fitted again, unfiltered,
    // and on whole pixels (see [SnapToDevicePixels]).
    final bool browserResized = kIsWeb && image is! NetworkImage;
    final Widget result = Image(
      image: image,
      width: width,
      height: height,
      fit: browserResized ? BoxFit.none : fit,
      semanticLabel: semanticLabel,
      filterQuality: browserResized ? FilterQuality.none : FilterQuality.medium,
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
    if (!browserResized) {
      return result;
    }
    return SnapToDevicePixels(
      devicePixelRatio: MediaQuery.devicePixelRatioOf(context),
      child: result,
    );
  }
}
