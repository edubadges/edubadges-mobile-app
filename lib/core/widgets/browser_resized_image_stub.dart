import 'package:flutter/painting.dart';

/// Only the web build resizes images in the browser; see
/// `browser_resized_image_web.dart`. Elsewhere the image is loaded as is.
ImageProvider<Object> browserResizedNetworkImage(
  String url, {
  required int boxWidth,
  required int boxHeight,
  required BoxFit fit,
  required double scale,
}) {
  return NetworkImage(url);
}
